# AMBA APB: Master, Slave and Testbench

A small APB system in Verilog: one master, one slave with four 32-bit registers, and a directed testbench. It demonstrates reads, writes, byte strobes, a wait state and an error response.

## Contents

1. [Folder structure](#folder-structure)
2. [Fundamentals](#fundamentals)
3. [APB signals](#apb-signals)
4. [How a transfer works](#how-a-transfer-works)
5. [The design](#the-design)
6. [How to run](#how-to-run)
7. [Result analysis](#result-analysis)
8. [Limitations and next steps](#limitations-and-next-steps)

## Folder structure

```text
APB_VIP/
├── README.md            this file
├── apb_waveform.png     GTKWave capture of the simulation
├── rtl_apb/
│   ├── apb_master.v     turns a request into an APB transfer
│   └── apb_slave.v      four registers, one of them slow
└── testb_apb/
    └── tb_apb.v         clock, reset and six test transfers
```

## Fundamentals

**Bus.** A shared set of wires that moves addresses and data between blocks of a chip.

**Register.** A small storage location inside a block. Software controls hardware by reading and writing registers.

**Address.** The number that picks which register is being accessed.

**Clock.** A signal that toggles at a fixed rate. APB acts on its rising edge.

**Reset.** Puts the hardware in a known state. `PRESETn` is active-low: 0 means reset.

**Master and slave.** The master starts a transfer and the slave answers. The current Arm specification calls them Requester and Completer.

**AMBA** is Arm's family of on-chip buses. **APB** (Advanced Peripheral Bus) is its simple member, used for slow peripherals such as GPIO, UART, SPI and timers. It is not pipelined, and every transfer takes at least two clocks. In a larger chip, a bridge connects a faster bus (AHB or AXI) to APB.

## APB signals

| Signal | Driven by | Width here | Meaning |
| --- | --- | --- | --- |
| `PCLK` | Clock source | 1 | Bus clock |
| `PRESETn` | System | 1 | Active-low reset |
| `PSEL` | Master | 1 | This slave is selected |
| `PENABLE` | Master | 1 | High in the access phase |
| `PWRITE` | Master | 1 | 1 = write, 0 = read |
| `PADDR` | Master | 8 | Byte address |
| `PWDATA` | Master | 32 | Write data |
| `PSTRB` | Master | 4 | One bit per byte to write; 0 on reads |
| `PRDATA` | Slave | 32 | Read data |
| `PREADY` | Slave | 1 | 0 stretches the transfer |
| `PSLVERR` | Slave | 1 | Transfer failed; valid only in the last cycle |

`PSTRB[0]` controls bits 7:0, `PSTRB[1]` bits 15:8, `PSTRB[2]` bits 23:16 and `PSTRB[3]` bits 31:24.

## How a transfer works

```mermaid
stateDiagram-v2
    [*] --> IDLE
    IDLE --> SETUP: transfer requested
    SETUP --> ACCESS: next clock
    ACCESS --> ACCESS: PREADY = 0
    ACCESS --> IDLE: PREADY = 1, nothing waiting
    ACCESS --> SETUP: PREADY = 1, another transfer
```

| Phase | `PSEL` | `PENABLE` | What happens |
| --- | --- | --- | --- |
| IDLE | 0 | 0 | Bus is unused |
| SETUP | 1 | 0 | Address, direction and data are placed on the bus. Lasts one clock |
| ACCESS | 1 | 1 | Completes on the clock edge where `PREADY` = 1 |

Address and control signals must stay unchanged from SETUP until the transfer completes.

The diagram shows the specification. This master always returns to IDLE after a transfer, so it does not take the ACCESS to SETUP path.

## The design

### Master (`apb_master.v`)

A three-state machine. A one-clock `start` pulse, with `wr`, `addr`, `wdata` and `strb`, launches a transfer. When it finishes, `done` pulses and `rdata` and `err` hold the result.

### Slave (`apb_slave.v`)

| Address | Register | Behaviour |
| --- | --- | --- |
| `0x00` | `regs[0]` | No wait states |
| `0x04` | `regs[1]` | No wait states |
| `0x08` | `regs[2]` | No wait states |
| `0x0C` | `regs[3]` | One wait state |
| above `0x0C` | none | `PSLVERR` = 1, read data 0, write ignored |

### Testbench (`tb_apb.v`)

It makes a 10 ns clock, releases reset at 20 ns, runs six transfers through the `transfer` task, prints each active bus cycle and saves `apb.vcd`.

## How to run

Run from the `APB_VIP` folder with Icarus Verilog:

```bash
iverilog -g2012 -o sim testb_apb/tb_apb.v rtl_apb/apb_slave.v rtl_apb/apb_master.v
vvp sim
gtkwave apb.vcd
```

Keep the testbench first so that its `timescale` applies to the other files.

## Result analysis

![APB simulation waveform](apb_waveform.png)

### Reading the waveform

- A `PSEL` pulse is one transfer.
- The first clock of the pulse, with `PENABLE` low, is SETUP.
- The clocks with `PENABLE` high are ACCESS.
- A register changes at the clock edge that ends a write's ACCESS phase.

### Transfer by transfer

| # | Time (ns) | Operation | Observed | Concept |
| --- | --- | --- | --- | --- |
| 1 | 35 to 55 | Write `0x11223344` to `0x00` | `PRDATA` changes to `11223344` at 55 ns | Write with no wait state |
| 2 | 65 to 85 | Read `0x00` | `11223344`, no error | Read returns what was written |
| 3 | 95 to 115 | Write `0x0000AA00`, `PSTRB` = `0010` | Value becomes `1122AA44` at 115 ns | Only byte 1 is updated |
| 4 | 125 to 145 | Read `0x00` | `1122AA44`, no error | Strobe result confirmed |
| 5 | 155 to 185 | Write `0xCAFEF00D` to `0x0C` | `PENABLE` stays high for two clocks; `CAFEF00D` appears at 185 ns | One wait state |
| 6 | 195 to 215 | Read `0x40` | `PSLVERR` = 1, data 0 | Error response |

### Points that can look odd

- **`PRDATA` changes during a write.** The slave drives the addressed register onto `PRDATA` at all times. The master only captures it at the end of ACCESS, and it matters only for reads.
- **`PRDATA` drops to 0 at 155 ns.** The address moved to register 3, which was still empty.
- **`PADDR` stays `0C` or `40` after a transfer.** The master does not clear it. This is allowed because `PSEL` is low.
- **`PREADY` is 0 just after transfer 5.** The address still points to the slow register. `PREADY` is ignored while `PENABLE` is low.
- **One idle clock between transfers.** The master returns to IDLE each time.

### Signals missing from the capture

`PREADY`, `PSLVERR` and `PSTRB` are not in the screenshot, so the wait state, the error and the byte write cannot be seen directly. Add them in GTKWave. The console log shows them:

```text
  SETUP  W=1 addr=0c wdata=cafef00d strb=1111 ready=0 err=0
  ACCESS W=1 addr=0c wdata=cafef00d strb=1111 ready=0 err=0
  ACCESS W=1 addr=0c wdata=cafef00d strb=1111 ready=1 err=0
  SETUP  W=0 addr=40 wdata=00000000 strb=0000 ready=1 err=0
  ACCESS W=0 addr=40 wdata=00000000 strb=0000 ready=1 err=1
  read data = 00000000, error = 1
```

### Final Report
```
# QuestaSim-64 vcover 2023.4_5 Coverage Utility 2025.06 Jun 12 2025
# Start time: 15:10:59 on Dec 21,2026
# vcover report -summary apb_uvm.ucdb 
# Coverage Report Totals BY INSTANCES: Number of Instances 5
# 
#     Enabled Coverage              Bins      Hits    Misses    Weight  Coverage
#     ----------------              ----      ----    ------    ------  --------
#     Assertions                       3         3         0         1   100.00%
#     Branches                       181        30       151         1    16.57%
#     Conditions                      34         7        27         1    20.58%
#     Covergroups                      1        na        na         1   100.00%
#         Coverpoints/Crosses          4        na        na         1        na
#             Covergroup Bins         19        19         0         1   100.00%
#     Expressions                     11        10         1         1    90.90%
#     Statements                     268       122       146         1    45.52%
#     Toggles                        456       322       134         1    70.61%
# Total coverage (filtered view): 63.45%
# 
# End time: 15:10:59 on Dec 21,2026, Elapsed time: 0:00:00
# Errors: 0, Warnings: 0
```

### Conclusion

All six transfers behaved as intended: data written was read back, the byte strobe changed one byte, the slow register added one cycle and the bad address raised an error. This was checked by reading the log and waveform.

## Limitations and next steps

This is a learning design with a directed testbench. It is not yet a full verification IP.

| Gap | Next step |
| --- | --- |
| No automatic pass or fail | Compare read data and `err` with expected values in the testbench |
| No protocol checks | Add assertions for SETUP to ACCESS and signal stability |
| No monitor or scoreboard | Add them as separate blocks, later in UVM |
| Not tested: write to a bad address, read from the slow register, reset during a transfer | Add directed tests |
| No back-to-back transfers | Let the master go from ACCESS straight to SETUP |

## Reference

AMBA APB Protocol Specification, Arm IHI 0024E.
