# Putting your VIPs into the 1-TOPS RISC-V SoC

## Part 1: The ideas, in simple words

**SoC.** One chip with a CPU, memories and peripherals, joined by buses.

**Bus.** A shared road. The CPU says "address X, read or write", and whoever owns X answers.

```
          Debug UART     CPU fetch     CPU load/store
               \             |             /
                +---- obi2ahb + arbiter ---+      one driver at a time
                             |
   ======================== AHB ============================   fast road
      |          |          |                |
   Boot ROM    I-RAM      D-RAM        AHB-APB bridge
                                             |
   ======================== APB ============================   slow, simple road
     GPIO     CLINT     PLIC     UART     SPI     SPI boot flash
    PSEL0     PSEL1    PSEL2    PSEL3    PSEL4        PSEL5
```

**AHB** overlaps work: while the data of transfer 1 moves, the address of transfer 2 is already on the bus.

**APB** does one thing at a time: SETUP (PSEL=1), then ACCESS (PENABLE=1) until PREADY=1.

**Bridge.** A translator. It makes AHB wait while it performs the APB transfer.

**VIP (Verification IP).** A reusable test kit for one interface:

| Part | Plain meaning |
|---|---|
| sequence | the list of things to try |
| driver | wiggles the wires |
| monitor | only watches, and reports what happened |
| scoreboard | decides right or wrong |
| coverage | records what you actually tried |
| agent | box holding the driver and monitor |

### The one idea that makes integration work: active and passive

In your block tests, the VIP **is** the bus master. In the SoC, the CPU is the master. If the VIP also drives, two drivers fight on the same wires. So:

| Where | Who drives it | VIP mode at SoC level |
|---|---|---|
| AHB | CPU and debugger | **passive** (watch only) |
| APB | the bridge | **passive** |
| GPIO pins | the outside world | **active** |
| UART RX pin | your PC | **active** (TX is only watched) |
| SPI MISO | the flash chip | a **flash model** answers |

Rule: **inside the chip, watch. Outside the chip, drive.**

## Part 2: What was changed in each VIP, and why

| VIP | Problem found | Fix |
|---|---|---|
| AHB-Lite | Byte and halfword writes always took data from the low bits. AHB puts it on the lane that matches the address. | RTL, scoreboard and sequence use byte lanes |
| AHB-Lite | A read directly after a write to the same address returned old data. The driver never overlapped transfers, so the test could not see it. | RTL reads in the data phase; driver is now pipelined |
| AHB-Lite | No ERROR response for bad addresses | added `ahb_default_slave.v`; ROM mode with `READ_ONLY` |
| APB | `sim1/run.do` could not run (shell text inside it, typo in a path) | rewritten |
| APB | Could not be passive; byte strobes ignored | `is_active`, `strb` support, two more assertions |
| GPIO | APB pins were tied to 0, so no register was ever tested. The scoreboard only looked for X values. | reuses the APB VIP; checks registers, pins and interrupt |
| SPI | The scoreboard passed everything that had no PSLVERR; RX was read before the byte finished | waits for `done`, compares sent and received in all 4 modes |
| SPI | CS went high after every byte, so a flash read (`0x03` + address + data) was impossible | new CTRL bit 4 = CS hold; added flash model and test |
| UART | Fixed to 16 clocks per bit and needed a parallel port the SoC does not expose | 87 clocks per bit (115200 at 10 MHz), `serial_only` mode, terminal printer |

Clocks in the testbenches are now 10 MHz, the typical value in the master document. APB and AHB drivers and monitors now sample on the clock edge instead of through clocking blocks, because the free simulator used here samples clocking blocks differently from the standard.

### Results (Verilator 5.054 with UVM)

| Test | Result |
|---|---|
| AHB, original RTL against the new stricter testbench | 18 pass, **15 fail** |
| AHB, fixed RTL | 33 pass, 0 fail |
| APB, directed and random | 0 errors, random functional coverage 100% |
| GPIO | 82 pass, 0 fail (functional coverage 60%) |
| SPI | 72 pass, 0 fail, functional coverage 100% |
| SPI flash read | pass |
| UART | TX 16/16, RX 17/17, directed test passed |
| SoC smoke test on the stand-in | 0 errors, 1992 checks, map coverage 96.7% |

**Not run:** QuestaSim, VCS, SpyGlass. The scripts are provided but untested there.

## Part 3: Integration, step by step

The folder `soc_integration/` holds all of this.

**Step 1. Run each block test first.** A broken VIP at SoC level is very hard to debug.

```
cd APB_VIP/sim1  && vsim -c -do run.do
cd GPIO_VIP/sim  && vsim -c -do run.do
```

**Step 2. Write the memory map once.** `env/soc_map_pkg.sv` holds every address, the PSEL number and the allowed access size. Every checker reads it. If the document changes, you change one file.

| Block | Address | Access size |
|---|---|---|
| Boot ROM | `0x0000_1000` to `0x0000_1FFF` | any, writes ignored |
| I-RAM / D-RAM | `0x8000_0000` / `0x8001_0000` | any |
| GPIO (PSEL0) | `0x1006_0000` | word |
| CLINT (PSEL1) | `0x0200_0000` | word (assumed) |
| PLIC (PSEL2) | `0x0C00_0000` | word |
| UART (PSEL3) | `0x1000_0000` | byte |
| SPI (PSEL4) | `0x1004_0000` | word |
| Boot SPI (PSEL5) | `0x0001_3000` | word |

Anything else, or a wrong size, must give a two-cycle ERROR.

**Step 3. Make the environment.** `env/soc_env.sv` creates one AHB agent, six APB agents (one per PSEL), the GPIO agent, the UART environment and one SoC scoreboard. These are your VIP classes, reused without copying.

**Step 4. Connect wires to interfaces.** An interface is a bundle of wires the VIP can see. The testbench top copies design signals into it:

```systemverilog
always @* p_if[i].PSEL = dut.psel[i];          // watch an inside signal
```

**Step 5. Hand each interface to its agent** through `uvm_config_db`:

```systemverilog
uvm_config_db#(virtual ahb_if)::set(null, "uvm_test_top.env.ahb.*", "vif", h_if);
```

**Step 6. Set active or passive** in the test:

```systemverilog
uvm_config_db#(uvm_active_passive_enum)::set(this, "env.ahb", "is_active", UVM_PASSIVE);
```

**Step 7. Let the SoC scoreboard judge.** It checks three things:
1. A legal access gets OKAY, an illegal one gets ERROR.
2. RAM returns what was written.
3. Each AHB access to a peripheral appears exactly once on the right PSEL.

**Step 8. Practise on the stand-in SoC.** `rtl_stub/mini_soc.sv` follows your memory map but has no CPU: the AHB agent plays the CPU.

```
cd soc_integration
make questa          # or: make vcs
```

It runs the bus checks, GPIO boot pins, a UART "hello" and the first flash read.

**Step 9. Move to the real SoC.** The master document says the RTL is complete and frozen, so **use the SoC's own RTL**. The `rtl_*` folders in the VIPs are practice designs, and the real register maps may differ.

1. Copy `tb/soc_real_tb_top.sv.template` to `.sv`.
2. Replace every `<...>` with real signal names from the RTL.
3. In `soc.f`, swap the stand-in and practice RTL for the SoC file list.
4. Put a boot image in `tb/flash_image.hex` (the bytes there now are dummy data).
5. Run `make questa TEST=soc_passive_test`.

In this mode the firmware drives the chip and the VIPs watch.

**Step 10. Add tests in this order:** hello, bus, GPIO, UART, SPI, boot from flash, interrupts. Then merge coverage and look for the holes.

### If something fails

| Symptom | Look at |
|---|---|
| `NOVIF` / `NO_VIF` fatal | the path string in `uvm_config_db::set` |
| Monitor sees nothing | agent name, reset, hierarchy path in the `always @*` |
| UART framing errors | clocks per bit and the real baud setting |
| Every GPIO input reads 0 | `INPUT_EN` not written (true for the practice RTL) |
| Count mismatch on a PSEL | decoder or bridge; open the waveform at that PSEL |

## Part 4: Check these with your guide or RTL team

These come from reading the master document. They affect what the testbench should expect.

1. **SPI addresses.** The first table calls `0x1004_0000` "Boot flash". The second gives boot flash as `0x0001_3000`. This package follows the second.
2. **Window sizes.** GPIO and UART are 4 kB in the first table, 256 B and 8 B in the second. This package follows the second.
3. **Application UART baud.** It is listed as a 16550. A standard 16550 divides by 16 x divisor, and 10 MHz / (16 x 115200) = 5.43. Divisor 5 is 8.5% fast and 6 is 9.6% slow, so 115200 will not work unless this UART has a fractional divider. 9600 (divisor 65) is fine.
4. **Instruction bus errors.** The exception table says they are not reported to the core. The implementation notes say ERROR must reach the core for both instruction and data buses.
5. **mtvec.** The CSR table says vectored (BASE + 4n). The "minimum CSRs" list says direct mode.
6. **mie / mip.** The "minimum CSRs" list needs them, but the CSR tables do not include them. FreeRTOS timer interrupts depend on this.
7. **Boot pins.** In the practice GPIO, inputs read 0 until `INPUT_EN` is set. Check that the boot ROM enables pins 31:30 before reading them, or confirm the real GPIO differs.

## Still missing

- No VIP or check for CLINT, PLIC or the debug UART, and no SoC-level interrupt test.
- The stand-in UART only sends; it is not a 16550.
- The boot image header (magic, lengths, checksum) is not defined in the document, so take it from the boot ROM source.
- The older README files in each VIP folder describe the code before these changes.
