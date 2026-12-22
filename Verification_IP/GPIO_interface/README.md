# GPIO Interface Verification IP (APB GPIO + UVM)

A 32-bit APB GPIO with interrupts and its UVM testbench, built during the **IIT Bhubaneswar (IITBBS) Winter Internship** on RISC-V SoC verification. The target system is the [neumann RISC-V SoC](https://github.com/biswajeet-g/neumann).

> **Status:** the pad-side UVM environment runs cleanly (0 `UVM_ERROR`), but the APB pins of the DUT are tied off. No register is programmed by this testbench yet, so it does **not** verify GPIO function. See [Results](#8-results) and [Next steps](#12-next-steps).

## Contents

1. [Where this fits in the internship](#1-where-this-fits-in-the-internship)
2. [GPIO in simple words](#2-gpio-in-simple-words)
3. [Folder structure](#3-folder-structure)
4. [The design under test](#4-the-design-under-test)
5. [Register map](#5-register-map)
6. [The UVM testbench](#6-the-uvm-testbench)
7. [How to run](#7-how-to-run)
8. [Results](#8-results)
9. [GPIO in the neumann SoC](#9-gpio-in-the-neumann-soc)
10. [This GPIO vs. the neumann GPIO](#10-this-gpio-vs-the-neumann-gpio)
11. [Connecting the other VIPs](#11-connecting-the-other-vips)
12. [Next steps](#12-next-steps)
13. [Glossary](#13-glossary)

---

## 1. Where this fits in the internship

The internship work moves from single blocks up to the whole chip and then to hardware.

```mermaid
flowchart LR
    A["RTL study<br/>neumann SoC"] --> B["Lint / CDC / DFT<br/>Verilator, SpyGlass"]
    B --> C["Block-level VIPs<br/>APB, UART, GPIO"]
    C --> D["SoC and core-level<br/>testing"]
    D --> E["FPGA testing<br/>Vivado"]
    style C fill:#ffe8a3,stroke:#b8860b,color:#000
```

| Folder in `Verification_IP/` | State in this repository | Link to GPIO |
| --- | --- | --- |
| `GPIO_interface/` | RTL and UVM testbench (this README) | |
| `APB_VIP/` | APB master and slave RTL, UVM environment | Programs the GPIO registers |
| `UART_VIP/` | UART RTL and testbench | Debug boot mode is selected by GPIO pins |
| `SPI_VIP/` | Placeholder (empty README) | Flash boot mode is selected by GPIO pins |
| `AHB_VIP/` | Placeholder (empty README) | AHB to APB bridge sits above GPIO |

## 2. GPIO in simple words

**GPIO** (General Purpose Input/Output) is a set of pins that software controls directly.

* **Output:** software writes a bit, the pin goes high or low (for example, to light an LED).
* **Input:** software reads the level on the pin (for example, a button).
* **Output enable:** decides whether the chip is driving the pin.
* **Interrupt:** the block can signal the CPU when a pin rises, falls, is high or is low, so software does not have to keep polling.

## 3. Folder structure

```text
GPIO_interface/
├── README.md
├── gpio_waveform.png         QuestaSim waveform capture
├── rtl_gpio/
│   └── gpio_apb.sv           the DUT: APB GPIO with interrupts
├── testb_gpio/
│   ├── gpio_uvm_top.sv       clock, reset, DUT, interface, run_test()
│   ├── gpio_if.sv            pad signals, clocking blocks, modports
│   ├── gpio_pkg.sv           includes all the classes below
│   ├── gpio_seq_item.sv      one stimulus / observation
│   ├── gpio_base_seq.sv      boot modes, corners, walking 1s, random
│   ├── gpio_sequencer.sv
│   ├── gpio_driver.sv        drives gpio_i
│   ├── gpio_monitor.sv       samples pads and irq on change
│   ├── gpio_agent.sv
│   ├── gpio_scoreboard.sv    X/Z check
│   ├── gpio_coverage.sv      functional covergroup
│   ├── gpio_env.sv
│   └── gpio_base_test.sv
└── sim/
    ├── run.do                compile, simulate, coverage
    ├── transcript            log of the last run
    ├── gpio_uvm.wlf          waveform database
    ├── gpio_cov.ucdb         coverage database
    └── cov_html/             HTML coverage report
```

## 4. The design under test

### 4.1 Block diagram

```mermaid
flowchart LR
    APB["APB pins<br/>psel, penable, pwrite<br/>paddr, pwdata"] --> REG["Registers<br/>input_en, output_en, output_val<br/>4 x IE, 4 x IP"]
    REG -->|prdata| APB
    REG -->|output_val| OUT["gpio_o"]
    REG -->|output_en| OE["gpio_oe_o"]
    IN["gpio_i"] --> S1["sync1"] --> S2["sync2"] --> PREV["prev"]
    S2 --> DET["Edge and level detect<br/>masked by input_en"]
    PREV --> DET
    DET -->|sets pending bits| REG
    REG --> IRQ["OR of IP and IE<br/>gpio_irq_o"]
```

### 4.2 Ports

| Port | Direction | Width | Meaning |
| --- | --- | --- | --- |
| `clk_i`, `rst_ni` | in | 1 | Clock; active-low asynchronous reset |
| `psel_i`, `penable_i`, `pwrite_i` | in | 1 | APB control |
| `paddr_i` | in | 8 | Register offset |
| `pwdata_i` / `prdata_o` | in / out | 32 | Write / read data |
| `pready_o` | out | 1 | Always 1 (no wait states) |
| `gpio_i` | in | `GPIO_WIDTH` | Pin inputs |
| `gpio_o`, `gpio_oe_o` | out | `GPIO_WIDTH` | Pin outputs and output enables |
| `gpio_irq_o` | out | 1 | Combined interrupt |

There is no `PSTRB` or `PSLVERR`.

### 4.3 Input path and interrupt workflow

`gpio_i` is asynchronous to the clock, so it passes through two flip-flops before the logic uses it. A third flop holds the previous value for edge detection.

```mermaid
sequenceDiagram
    participant Pin as gpio_i
    participant G as gpio_apb
    participant P as PLIC
    participant C as CPU
    Note over C,G: Setup: input_en = 1, rise_ie = 1
    Pin->>G: 0 to 1
    G->>G: sync1, then sync2
    G->>G: rise_edge sets rise_ip
    G->>P: gpio_irq_o = 1 (source 3)
    P->>C: machine external interrupt (id 11)
    C->>P: claim (returns 3)
    C->>G: write 1 to RISE_IP to clear
    G->>P: gpio_irq_o = 0
    C->>P: complete (write 3)
```

The PLIC and CPU steps happen in the SoC. They are not part of this block-level testbench.

## 5. Register map

Base address in neumann: `0x1006_0000`. Access registers as 32-bit words. All reset to 0.

| Offset | Name | Access | Purpose |
| --- | --- | --- | --- |
| `0x00` | `INPUT_VAL` | RO | Synchronised pin values, masked by `INPUT_EN` |
| `0x04` | `INPUT_EN` | RW | 1 = input enabled |
| `0x08` | `OUTPUT_EN` | RW | 1 = pin is driven |
| `0x0C` | `OUTPUT_VAL` | RW | Output data |
| `0x18` / `0x1C` | `RISE_IE` / `RISE_IP` | RW / W1C | Rising edge enable / pending |
| `0x20` / `0x24` | `FALL_IE` / `FALL_IP` | RW / W1C | Falling edge enable / pending |
| `0x28` / `0x2C` | `HIGH_IE` / `HIGH_IP` | RW / W1C | High level enable / pending |
| `0x30` / `0x34` | `LOW_IE` / `LOW_IP` | RW / W1C | Low level enable / pending |

**W1C** (write 1 to clear): writing 1 clears a pending bit, writing 0 leaves it unchanged. A level interrupt sets again on the next clock if the level is still there.

**Software sequence**

```c
#define REG32(a)        (*(volatile unsigned int *)(a))
#define GPIO_BASE       0x10060000u
#define GPIO_INPUT_EN   REG32(GPIO_BASE + 0x04)
#define GPIO_OUTPUT_EN  REG32(GPIO_BASE + 0x08)
#define GPIO_OUTPUT_VAL REG32(GPIO_BASE + 0x0C)
#define GPIO_RISE_IE    REG32(GPIO_BASE + 0x18)
#define GPIO_RISE_IP    REG32(GPIO_BASE + 0x1C)

GPIO_OUTPUT_EN  = 0x000000FF;   /* pins 7:0 are outputs          */
GPIO_OUTPUT_VAL = 0x000000A5;   /* drive a pattern               */
GPIO_INPUT_EN   = 0x00000100;   /* pin 8 is an input             */
GPIO_RISE_IP    = 0x00000100;   /* clear anything old            */
GPIO_RISE_IE    = 0x00000100;   /* interrupt on pin 8 rising     */
```

For the CPU to take the interrupt, also set the PLIC priority and enable for source 3, `mie.MEIE` and `mstatus.MIE`.

## 6. The UVM testbench

### 6.1 Architecture

```mermaid
flowchart TB
    subgraph TEST["gpio_base_test"]
        SEQ["gpio_base_seq"]
        subgraph ENV["gpio_env"]
            subgraph AGT["gpio_agent"]
                SQR["sequencer"] --> DRV["driver"]
                MON["monitor"]
            end
            SCB["scoreboard"]
            COV["coverage"]
        end
    end
    SEQ --> SQR
    DRV -->|gpio_i| IF["gpio_if"]
    IF --> MON
    MON -->|analysis port| SCB
    MON -->|analysis port| COV
    IF <--> DUT["gpio_apb"]
    TIE["APB inputs tied to 0"] --> DUT
```

### 6.2 Stimulus

| Step | What is driven on `gpio_i` | Items |
| --- | --- | --- |
| Boot modes | Bits `[31:30]` = 00, 01, 10, 11 | 4 |
| Corners | All 0s, then all 1s | 2 |
| Walking 1 | Bits `[7:0]`, one at a time (upper bits keep their last value) | 8 |
| Random | Any 32-bit value, held 1 to 10 cycles | 15 |

### 6.3 Checking

The scoreboard fails a sample only if `gpio_o`, `gpio_oe_o` or `gpio_irq` is X or Z. It has no reference model, so a wrong but known value passes.

## 7. How to run

Tool used: QuestaSim 2023.4_5 with its built-in UVM 1.1d.

```bash
cd Verification_IP/GPIO_interface/sim
vsim -c -do run.do
```

```mermaid
flowchart LR
    A["vlib work"] --> B["vlog -sv +cover<br/>RTL and testbench"] --> C["vsim<br/>gpio_base_test"] --> D["run -all"] --> E["gpio_cov.ucdb<br/>gpio_uvm.wlf"] --> F["vcover report"]
```

Useful follow-ups:

```bash
vsim -view gpio_uvm.wlf                                      # waveforms
vcover report -html -output cov_html gpio_cov.ucdb           # HTML report
```

## 8. Results

Source: `sim/transcript` and `sim/cov_html/`.

| Item | Value |
| --- | --- |
| Simulated time | 1405 ns |
| Scoreboard | PASS = 28, FAIL = 0 (X/Z check only) |
| `UVM_WARNING` / `ERROR` / `FATAL` | 0 / 0 / 0 |
| Tool warnings | 1 (`+acc` turns off some optimisation) |
| Functional coverage | 58.33% (9 of 15 bins) |
| Total coverage, whole testbench | 22.60% |
| DUT (`gpio_apb`) coverage | 23.12% total: statement 56.36%, branch 18.18%, toggle 17.96% |

### 8.1 Waveform

![GPIO waveform](gpio_waveform.png)

* `gpio_i` changes as the driver runs, and the three internal flops follow it one clock apart. The synchroniser works.
* `gpio_o` and `gpio_oe_o` stay at `0x00000000` because nothing writes `OUTPUT_VAL` or `OUTPUT_EN`.

### 8.2 Why coverage is low

| Coverpoint | Hit | Missed | Reason |
| --- | --- | --- | --- |
| `cp_boot_mode` | 4 / 4 | | |
| `cp_pin_in` | 2 / 3 | `lsb_high` | Walking 1 runs after all-ones, so bits 31:8 stay high |
| `cp_pin_oe` | 1 / 2 | `all_output` | `OUTPUT_EN` is never written |
| `cp_irq` | 1 / 2 | `high` | No interrupt is ever enabled |
| `cross_oe_irq` | 1 / 4 | 3 combinations | Same two reasons |

To hit `lsb_high`, drive all 32 bits in the walking-1 loop (`drive_mask = 32'hFFFF_FFFF`).

## 9. GPIO in the neumann SoC

### 9.1 System view

```mermaid
flowchart TB
    CORE["RV32 core<br/>instruction and data"] --> BR["OBI to AHB bridges"]
    DBG["UART debug unit"] --> BR
    BR --> EBU["ebu3<br/>3-master arbiter"]
    EBU --> AHB["AHB-Lite uncore"]
    AHB --> MEM["IRAM, DRAM, boot ROM"]
    AHB --> BRG["AHB to APB bridge"]
    BRG --> GPIO["GPIO<br/>0x1006_0000"]
    BRG --> UART["UART<br/>0x1000_0000"]
    BRG --> SPI["SPI<br/>0x1004_0000"]
    BRG --> SDC["SDC<br/>0x0001_3000"]
    BRG --> CLINT["CLINT<br/>0x0200_0000"]
    BRG --> PLIC["PLIC<br/>0x0C00_0000"]
    GPIO -->|source 3| PLIC
    UART -->|source 10| PLIC
    SPI -->|source 6| PLIC
    SDC -->|source 9| PLIC
    PLIC --> CORE
    PADS["gpio_i, gpio_o, gpio_oe_o"] <--> GPIO
    style GPIO fill:#ffe8a3,stroke:#b8860b,color:#000
```

### 9.2 Boot-mode pins

The boot ROM (`sw/boot/rom.S`) enables inputs 31:30, reads `INPUT_VAL` and picks a boot path. This is why the testbench drives all four values.

```mermaid
flowchart TD
    R["Reset: boot ROM starts"] --> E["INPUT_EN = 0xC000_0000"]
    E --> V["Read INPUT_VAL"]
    V --> B31{"gpio_i 31 = 1?"}
    B31 -->|yes| D["1x: UART debug boot<br/>wait for image and entry address"]
    B31 -->|no| B30{"gpio_i 30 = 1?"}
    B30 -->|yes| I["01: direct boot<br/>jump to IRAM + 0x80"]
    B30 -->|no| S["00: flash boot over SDC port"]
    S -->|bad magic, length or checksum| D
```

### 9.3 GPIO tests already in neumann

`verification/soc_level/Test_periph_irq/` tests the SoC GPIO from software, with `gpio_i` looped back from `gpio_o` on driven pins:

| Program | GPIO coverage |
| --- | --- |
| `periph` | Loopback, rise and fall pending, W1C, level interrupts, PLIC claim |
| `gpio32` | Walking 1 and 0 on all 32 pins, `out_xor`, input and output masks, all-pin interrupts |
| `irq` | GPIO interrupt priority, threshold and stress with timer and software interrupts |

The neumann README for that folder reports 10 / 10 passes under Verilator 5 (5 programs, 2 clock-gating settings). Those results apply to neumann's GPIO, **not** to the `gpio_apb.sv` here.

## 10. This GPIO vs. the neumann GPIO

The DUT here has the same name and core register offsets as neumann's `rtl/peripherals/src/uncore/gpio_apb.sv` (from CORE-V-Wally), but it is a **separate, simpler implementation**. neumann does not instantiate this file.

| Feature | This DUT | neumann |
| --- | --- | --- |
| `IOF_EN`, `IOF_SEL`, `OUT_XOR` (`0x38` to `0x40`) | Not present | Present |
| `PSTRB` | Not present | Port present; registers are word access |
| Reset | Asynchronous | Synchronous |
| Read data | Combinational | Registered |
| Address decode | All 8 bits | Word aligned (`PADDR[7:2]`) |
| `input_en` applied | After the synchroniser | Before the synchroniser |
| `LOW_IP` on a disabled input | Stays 0 | Gets set |
| Enabling an input that is already high | No rise pending | Rise pending is set |
| Edge arriving on the same clock as a W1C | **Edge is lost** | Edge is kept |

### Known issue: a clear can lose an interrupt

The pending-clear writes are of the form:

```systemverilog
rise_ip_q <= (rise_ip_q | rise_edge) & ~pwdata_i;   // clears the new edge too
```

A directed simulation (Icarus Verilog) confirmed it: with an edge and a clear on the same clock, `RISE_IP` read back 0. Suggested fix, to be applied to all four pending registers:

```systemverilog
rise_ip_q <= (rise_ip_q & ~pwdata_i) | rise_edge;   // new event wins
```

## 11. Connecting the other VIPs

### 11.1 Target environment

This is the **proposed** design. It is not yet in the repository.

```mermaid
flowchart TB
    VSEQ["Virtual sequence"] --> APBA["APB agent<br/>from APB_VIP"]
    VSEQ --> GPIOA["GPIO agent<br/>this folder"]
    APBA -->|registers| DUT["gpio_apb"]
    GPIOA -->|gpio_i| DUT
    APBA -->|APB transactions| SB["Scoreboard<br/>register reference model"]
    GPIOA -->|pad and irq samples| SB
```

### 11.2 Step 1: APB master RTL with GPIO (checked)

`APB_VIP/rtl_apb/apb_master.v` connects to this GPIO with no RTL changes. Tie `PSLVERR` to 0 and leave `PSTRB` unconnected at the GPIO.

```systemverilog
apb_master u_mst (
  .PCLK, .PRESETn, .start, .wr, .addr, .wdata, .strb(4'hF), .done, .rdata, .err,
  .PSEL, .PENABLE, .PWRITE, .PADDR, .PWDATA, .PSTRB, .PRDATA, .PREADY, .PSLVERR(1'b0));

gpio_apb u_gpio (
  .clk_i(PCLK), .rst_ni(PRESETn),
  .psel_i(PSEL), .penable_i(PENABLE), .pwrite_i(PWRITE),
  .paddr_i(PADDR), .pwdata_i(PWDATA), .prdata_o(PRDATA), .pready_o(PREADY),
  .gpio_i, .gpio_o, .gpio_oe_o, .gpio_irq_o);
```

A directed test of this wiring in Icarus Verilog gave: `gpio_o = 0x000000A5`, `gpio_oe_o = 0x000000FF`, a rising edge on pin 8 raised the interrupt, `RISE_IP` read `0x00000100`, and W1C cleared it.

### 11.3 Step 2: APB UVM agent with GPIO UVM agent (not yet compiled)

In `gpio_uvm_top.sv`, replace the tie-offs:

```systemverilog
apb_if a_if (.PCLK(clk_i), .PRESETn(rst_ni));
assign a_if.PSLVERR = 1'b0;

gpio_apb u_dut (
  .clk_i, .rst_ni,
  .psel_i(a_if.PSEL), .penable_i(a_if.PENABLE), .pwrite_i(a_if.PWRITE),
  .paddr_i(a_if.PADDR[7:0]), .pwdata_i(a_if.PWDATA),
  .prdata_o(a_if.PRDATA), .pready_o(a_if.PREADY),
  .gpio_i(g_if.gpio_i), .gpio_o(g_if.gpio_o), .gpio_oe_o(g_if.gpio_oe_o),
  .gpio_irq_o(g_if.gpio_irq));

initial uvm_config_db#(virtual apb_if)::set(null, "*", "vif", a_if);
```

In a new environment that imports `apb_pkg` and `gpio_pkg`:

```systemverilog
apb_agent  apb;      // apb  = apb_agent::type_id::create("apb", this);
gpio_agent gpio;     // gpio = gpio_agent::type_id::create("gpio", this);

// connect_phase
apb.mon.ap.connect(sb.apb_imp);    // declare with `uvm_analysis_imp_decl(_apb)
gpio.ap.connect(sb.gpio_imp);      // declare with `uvm_analysis_imp_decl(_gpio)
```

A sequence item for a register write:

```systemverilog
tr = apb_seq_item::type_id::create("tr");
tr.c_addr.constraint_mode(0);          // APB_VIP limits addresses to 0x00-0x1C
start_item(tr);
if (!tr.randomize() with { addr == 32'h08; write == 1; data == 32'hFF; })
  `uvm_error("SEQ", "randomize failed")
finish_item(tr);
```

Compile `apb_if.sv` and `apb_pkg.sv` with `+incdir+../../APB_VIP/testb_apb`. The assertions in `apb_if` then check the GPIO bus too.

### 11.4 UART, SPI and AHB

These do not connect to GPIO pin to pin. They meet it at SoC level.

| VIP | Shared point with GPIO | Test idea |
| --- | --- | --- |
| UART | Boot pins `1x`; PLIC | Set `gpio_i[31] = 1`, load a program over the debug UART, have it toggle `gpio_o` |
| SPI | Boot pins `00`; PLIC | Set `gpio_i[31:30] = 00`, boot from a SPI flash model, check `gpio_o` |
| AHB | AHB to APB bridge | Drive GPIO addresses from an AHB master and check the APB side |

The debug UART (`dbg_rx_i`, `dbg_tx_o`) is separate from the application UART (`uart_rx_i`, `uart_tx_o`).

```mermaid
flowchart LR
    AHBV["AHB VIP<br/>(to be written)"] --> BR["AHB to APB bridge"] --> G["GPIO"]
    BR --> U["UART"]
    BR --> S["SPI / SDC"]
    PADS["GPIO agent"] <--> G
    UV["UART VIP"] <--> U
    SV["SPI VIP<br/>(to be written)"] <--> S
    G --> P["PLIC"]
    U --> P
    S --> P
```

## 12. Next steps

```mermaid
flowchart LR
    A["1. Connect APB agent"] --> B["2. Add reference model"] --> C["3. Fix W1C"] --> D["4. Directed register<br/>and interrupt tests"] --> E["5. Close coverage"] --> F["6. SoC-level run<br/>in neumann"]
```

- [ ] Replace the APB tie-offs with the APB agent
- [ ] Scoreboard: predict `gpio_o`, `gpio_oe_o`, read data and `gpio_irq`
- [ ] Fix the W1C race and keep a test for it
- [ ] Test reset values, read/write of every register, and unused offsets
- [ ] Test all four interrupt types, W1C, and masking by IE and `input_en`
- [ ] Drive all 32 bits in the walking-1 sequence
- [ ] Add register-address and per-pin coverage
- [ ] Decide whether the DUT should become neumann's GPIO, which would add IOF and `out_xor`
- [ ] Add `sim/work/`, `*.wlf` and `transcript` to `.gitignore` (keep a report copy if needed)

## 13. Glossary

| Term | Meaning |
| --- | --- |
| APB | Arm's simple peripheral bus |
| DUT | Design under test |
| UVM | Universal Verification Methodology, a SystemVerilog class library for testbenches |
| VIP | Verification IP, reusable testbench components |
| PLIC | Platform-Level Interrupt Controller |
| W1C | Write 1 to clear |
| IOF | I/O function: a peripheral taking over a pin |
| Loopback | Outputs wired back to inputs for testing |

## References

* [neumann RISC-V SoC](https://github.com/biswajeet-g/neumann): `rtl/top/neumann_soc.sv`, `config/config.vh`, `sw/boot/rom.S`, `verification/soc_level/`
* [IITBBS RISC-V SoC Verification](https://github.com/biswajeet-g/IITBBS-RISC-V-SoC-Verification): `Verification_IP/`
