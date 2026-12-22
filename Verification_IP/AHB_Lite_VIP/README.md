# AHB-Lite Verification IP (UVM)

A small UVM environment that verifies an AHB-Lite memory slave. It is part of the IITBBS internship project on RISC-V SoC verification, which goes in this order: **Verification IPs → SoC-level tests → FPGA core tests**. The SoC it prepares for is [neumann](https://github.com/biswajeet-g/neumann).

**Contents:** [Basics](#1-basics-for-beginners) · [Files](#2-folder-layout) · [Design](#3-the-design-under-test) · [Testbench](#4-testbench-architecture) · [Running](#5-how-to-run) · [Results](#6-results) · [Known issues](#7-known-issues-and-next-fixes) · [neumann](#8-relation-to-neumann) · [Other VIPs](#9-connecting-other-vips-through-ahb-lite)

## 1. Basics for beginners

| Term | Meaning |
|---|---|
| DUT | Design Under Test, the hardware being checked |
| VIP | Verification IP, reusable test code for one protocol |
| AHB-Lite | Arm's on-chip bus: a master asks, a slave answers |
| APB | A simpler, slower Arm bus for peripherals |
| UVM | A SystemVerilog class library for building testbenches |
| Coverage | A measure of which cases the tests actually exercised |

Every AHB-Lite transfer has two steps. In the **address phase** the master says where and how. In the **data phase**, one clock or more later, the data moves. The phases overlap: the next address can be sent while the current data moves.

```
clk      | T1          | T2          | T3          |
HADDR    | A (address) | B (address) |             |
HWDATA   |             | data for A  | data for B  |
HREADY   | 1           | 1           | 1           |
```

| Signal | Meaning |
|---|---|
| `HADDR` | byte address |
| `HTRANS` | 00 IDLE, 01 BUSY, 10 NONSEQ (first transfer), 11 SEQ (next beat of a burst) |
| `HWRITE` | 1 write, 0 read |
| `HSIZE` | 000 byte, 001 halfword, 010 word |
| `HBURST` | 000 SINGLE, 001 INCR, others are longer bursts |
| `HWDATA` / `HRDATA` | write data / read data |
| `HSEL` | the decoder selects this slave |
| `HREADY` / `HREADYOUT` | bus is ready / this slave is ready |
| `HRESP` | 0 OKAY, 1 ERROR |

## 2. Folder layout

```
AHB_Lite_VIP/
├── README.md
├── ahb_lite_waveform.png
├── rtl_ahb/ahb_lite_slave.v     DUT
├── testb_ahb/
│   ├── ahb_uvm_top.sv           clock, reset, DUT + interface
│   ├── ahb_if.sv                bus signals and clocking blocks
│   ├── ahb_pkg.sv               includes all classes
│   ├── ahb_seq_item.sv          one transfer
│   ├── ahb_base_seq.sv          stimulus
│   ├── ahb_driver.sv            transfer -> pin activity
│   ├── ahb_monitor.sv           pin activity -> transfer
│   ├── ahb_scoreboard.sv        checks read data
│   ├── ahb_coverage.sv          functional coverage
│   ├── ahb_env.sv               builds and connects the parts
│   └── ahb_base_test.sv         starts the sequence
└── sim/run.do                   Questa script
```

## 3. The design under test

`ahb_lite_slave` is a word-organised memory.

| Property | Value |
|---|---|
| Size | 256 words of 32 bits (1 KB), indexed by `HADDR[9:2]` |
| Accesses | byte, halfword, word |
| Wait states | none (`HREADYOUT` is always 1) |
| Errors | none (`HRESP` is always OKAY) |
| Reset | active-low `hresetn`, clears the memory |

```mermaid
flowchart LR
  M["AHB-Lite master (UVM driver)"] -->|"HSEL, HADDR, HTRANS, HWRITE, HSIZE"| A["Address-phase registers"]
  M -->|HWDATA| W["Write lane logic"]
  A --> W
  W --> R[("256 x 32 memory")]
  R -->|HRDATA| M
```

Note: `HADDR[31:10]` is ignored, so addresses 1 KB apart reach the same word. An address decoder must drive `HSEL`.

## 4. Testbench architecture

```mermaid
flowchart TB
  subgraph TOP["ahb_uvm_top"]
    subgraph TEST["ahb_base_test"]
      SEQ["ahb_base_seq"]
      subgraph ENV["ahb_env"]
        SQR["sequencer"] --> DRV["driver"]
        MON["monitor"] --> SCB["scoreboard"]
        MON --> COV["coverage"]
      end
      SEQ --> SQR
    end
    DRV --> IF["ahb_if"]
    IF --> MON
    IF <--> DUT["ahb_lite_slave"]
  end
```

One transfer, step by step:

```mermaid
sequenceDiagram
  participant S as Sequence
  participant D as Driver
  participant T as DUT
  participant M as Monitor
  participant C as Scoreboard and coverage
  S->>D: transfer item
  D->>T: address phase
  M->>M: capture address and control
  D->>T: data phase (HWDATA for a write)
  T-->>D: HRDATA for a read
  M->>C: completed transfer
```

**Stimulus in `ahb_base_seq`**

1. Word write and read back at `0x04`.
2. Two halfword writes at `0x10` and `0x12`, then a word read.
3. A byte write at `0x20`, then a word read.
4. Ten random writes, each followed by a word read of the same address.

**Checking.** The scoreboard keeps its own copy of the memory. Writes update the copy, and reads are compared with it.

**Functional coverage.** Read/write, size, transfer type, burst, address region, and the cross of read/write with size.

## 5. How to run

### QuestaSim

```bash
cd sim
vsim -c -do run.do
vcover report -html -output ahb_cov_html ahb_cov.ucdb
vsim -view ahb_uvm.wlf          # open the waveform
```

`run.do` compiles the RTL, interface, package and top, then runs `ahb_base_test`.

For RTL code coverage too, add `+cover=bcesft` to the `vlog` line. The current script does not collect it.

### Synopsys VCS (not yet tried on this VIP)

```bash
cd sim
vcs -full64 -sverilog -ntb_opts uvm-1.2 -timescale=1ns/1ps +incdir+../testb_ahb \
    ../rtl_ahb/ahb_lite_slave.v ../testb_ahb/ahb_if.sv \
    ../testb_ahb/ahb_pkg.sv ../testb_ahb/ahb_uvm_top.sv -l compile.log
./simv +UVM_TESTNAME=ahb_base_test -l sim.log
```

The Questa report shows UVM 1.1d, so check this step for version differences.

### SpyGlass and VS Code

Lint only `rtl_ahb/ahb_lite_slave.v` (top `ahb_lite_slave`) with the `lint/lint_rtl` goal. The UVM classes are not synthesizable. In VS Code, open the `AHB_Lite_VIP` folder and use a SystemVerilog extension for highlighting.

### Debug workflow

```mermaid
flowchart LR
  A["Edit"] --> B["Compile"]
  B -->|errors| A
  B --> C["Simulate"]
  C --> D{"Scoreboard FAIL or UVM_ERROR?"}
  D -->|yes| E["Open waveform at that time"] --> A
  D -->|no| F["Read coverage"]
  F -->|holes| G["Add stimulus"] --> B
  F -->|goal met| H["Commit"]
```

## 6. Results

![AHB-Lite waveform](ahb_lite_waveform.png)

The run ends at 885 ns. `cafebabe` is written and then read back.

| Metric (Questa 2023.4) | Value |
|---|---|
| Covergroup coverage | 86.11% (15 of 18 bins) |
| Assertion coverage | 100% (only one: the `randomize()` check, no protocol assertions) |
| Total reported | 93.05% |
| RTL code coverage | not collected |

The three missing bins, worked out from the stimulus and the score: `HBURST = INCR`, byte read, and halfword read. All reads in the sequence are word reads.

From the code, the expected scoreboard result is PASS=27, FAIL=0. Only 13 of those are real read checks, because each write is also counted as a pass. Confirm this from your simulation log.

## 7. Known issues and next fixes

| Priority | Issue | Fix |
|---|---|---|
| High | **Byte lanes.** The slave takes byte data from `HWDATA[7:0]` and halfword data from `HWDATA[15:0]` at every address. AHB-Lite places data on the lane that matches the address (halfword at offset 2 uses `[31:16]`). The scoreboard copies the same mistake, so the test passes. | Write each lane from its own bits of `HWDATA` in both RTL and scoreboard; drive the lanes correctly in the sequence |
| High | **Back-to-back write then read** of one address returns old data. The driver leaves IDLE cycles, so this is never tested. | Forward write data to the read path, or add a wait state; then pipeline the driver |
| Medium | Sequence sends `SEQ` with no burst before it, and random items use any `HBURST` value. | Until bursts are supported, constrain `trans` to NONSEQ and `burst` to SINGLE, and update the coverage bins |
| Medium | No protocol assertions | Add SVA, e.g. address and control stay stable while `HREADY` is low |
| Medium | No wait states or ERROR response | Add both, plus tests |
| Low | Reset loop clears the whole memory, which will not map to block RAM on FPGA | Remove the memory reset for the FPGA version |

Lane fix for byte and halfword writes:

```verilog
// byte at offset n
mem[word_addr_d][8*byte_off_d +: 8]      <= hwdata[8*byte_off_d +: 8];
// halfword at offset 0 or 2
mem[word_addr_d][16*byte_off_d[1] +: 16] <= hwdata[16*byte_off_d[1] +: 16];
```

## 8. Relation to neumann

neumann is a RISC-V (RV32IC + Zicsr) microcontroller SoC with an AHB-Lite + APB uncore.

```mermaid
flowchart LR
  IF["Instruction fetch (m0)"] --> EBU["ebu3 bus unit"]
  LS["Load/store (m1)"] --> EBU
  DBG["UART debug (m2)"] --> EBU
  EBU -->|AHB-Lite| DEC["Uncore: decoder and response mux"]
  DEC --> ROM["Boot ROM 0x0000_1000"]
  DEC --> IRAM["IRAM 0x8000_0000"]
  DEC --> DRAM["DRAM 0x8001_0000"]
  DEC --> BR["AHB to APB bridge"]
  BR --> P["CLINT, PLIC, UART, GPIO, SPI, SDC"]
```

Bus priority is DBG > LSU > IFU.

| Topic | This VIP | neumann |
|---|---|---|
| Masters | one UVM driver | three, through `ebu3` |
| Narrow writes | low bits of `HWDATA` | `obi2ahb_d` copies byte/halfword data to all lanes and also provides `HWSTRB` |
| Errors | never | ERROR for unmapped address or wrong size, which the core traps |
| Pipelining, wait states | not tested | part of real bus traffic |

Because neumann copies the data to all lanes, the lane issue in section 7 would be **hidden** with neumann's own bridge. Still fix it, since another compliant master would corrupt data.

Ways to use this VIP on neumann:

1. **Passive monitoring:** connect `ahb_monitor` to the internal bus to log and check transfers. This needs an agent with an active/passive switch.
2. **Slave testing:** drive neumann's AHB RAM (`ram_ahb`) with this driver and scoreboard, after adding `HWSTRB` and resizing the reference memory.
3. **SoC tests:** neumann already has suites in `verification/soc_level/`. Add bus coverage alongside them.

The 1 KB slave here is a learning model. It is too small to replace neumann's 8 KB DRAM in software tests.

## 9. Connecting other VIPs through AHB-Lite

This is the **proposed** integration plan. The code below has not been simulated.

UART, SPI and GPIO registers sit on APB, so their VIPs do not connect to AHB directly. The AHB side reaches the registers through the bridge, and each VIP watches or drives the external pins.

```mermaid
flowchart LR
  AV["AHB-Lite VIP (master)"] --> IC["Decoder + mux"]
  IC --> MEM["ahb_lite_slave"]
  IC --> BR["AHB to APB bridge"]
  IC --> DS["Default slave (ERROR)"]
  BR --> APBV["APB monitor"]
  BR --> U["UART"]
  BR --> S["SPI"]
  BR --> G["GPIO"]
  UV["UART VIP"] <--> U
  SV["SPI VIP"] <--> S
  GV["GPIO VIP"] <--> G
```

| VIP | Connects to | Example check |
|---|---|---|
| APB | bridge output | each AHB access gives one correct APB access |
| UART | `uart_rx_i`, `uart_tx_o` | byte written over AHB appears on TX |
| SPI | `spi_sck_o`, `spi_mosi_o`, `spi_miso_i`, `spi_cs_o` | frame data and chip select |
| GPIO | `gpio_i`, `gpio_o`, `gpio_oe_o` | pin values match registers |
| Interrupt | CLINT, PLIC outputs | a peripheral event raises the right interrupt |

A UART reference used in this project is [mbits-mirafra/uart_avip](https://github.com/mbits-mirafra/uart_avip).

### Decoder, response mux and default slave

```verilog
// Address phase: choose a slave
wire sel_mem = (haddr[31:10] == 22'h200040);   // 0x8001_0000, 1 KB
wire sel_apb = (haddr[31:28] == 4'h1);         // peripheral region
wire sel_def = !(sel_mem || sel_apb);

// Data phase: remember who was chosen
reg d_mem, d_apb, d_def;
always @(posedge hclk or negedge hresetn)
  if (!hresetn)    {d_mem, d_apb, d_def} <= 3'b000;
  else if (hready) {d_mem, d_apb, d_def} <= {sel_mem, sel_apb, sel_def};

// Default slave: two-cycle ERROR response
reg err1, err2;
always @(posedge hclk or negedge hresetn)
  if (!hresetn) {err1, err2} <= 2'b00;
  else begin
    err1 <= sel_def && htrans[1] && hready;
    err2 <= err1;
  end

assign hready = d_mem ? rdy_mem : d_apb ? rdy_apb : d_def ? !err1 : 1'b1;
assign hresp  = d_mem ? rsp_mem : d_apb ? rsp_apb : d_def ? (err1 || err2) : 1'b0;
assign hrdata = d_mem ? rdata_mem : d_apb ? rdata_apb : 32'd0;
```

`rdy_*`, `rsp_*` and `rdata_*` are each slave's `HREADYOUT`, `HRESP` and `HRDATA`. Connect `sel_mem` to the memory's `hsel` and the shared `hready` to its `hready`.

### Integration workflow

```mermaid
flowchart LR
  A["1. Fix AHB issues"] --> B["2. Verify each VIP alone"]
  B --> C["3. Add decoder and bridge"]
  C --> D["4. Shared env and virtual sequence"]
  D --> E["5. SoC tests on neumann"]
  E --> F["6. FPGA core tests"]
```
