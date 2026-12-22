# SPI VIP (APB SPI Master + UVM)

An 8-bit SPI master with an APB register interface, and a UVM testbench for it, part of the **IIT Bhubaneswar (IITBBS) Winter Internship** on RISC-V SoC verification. The target system is the [neumann RISC-V SoC](https://github.com/biswajeet-g/neumann).

> **Status:** the RTL transfers data correctly in all four SPI modes when software waits for `DONE` (checked in Icarus Verilog). The current UVM sequence does **not** wait, so only the first transfer starts and the simulation ends before it finishes. The scoreboard does not compare data. See [Results](#8-results) and [Fixing the testbench](#9-fixing-the-testbench).

## Contents

1. [Where this fits in the internship](#1-where-this-fits-in-the-internship)
2. [SPI in simple words](#2-spi-in-simple-words)
3. [Folder structure](#3-folder-structure)
4. [The design under test](#4-the-design-under-test)
5. [Register map and programming](#5-register-map-and-programming)
6. [The UVM testbench](#6-the-uvm-testbench)
7. [How to run](#7-how-to-run)
8. [Results](#8-results)
9. [Fixing the testbench](#9-fixing-the-testbench)
10. [SPI in the neumann SoC](#10-spi-in-the-neumann-soc)
11. [Connecting the other VIPs](#11-connecting-the-other-vips)
12. [Next steps](#12-next-steps)
13. [Glossary](#13-glossary)

---

## 1. Where this fits in the internship

```mermaid
flowchart LR
    A["RTL study<br/>neumann SoC"] --> B["Lint / CDC / DFT<br/>Verilator, SpyGlass"]
    B --> C["Block-level VIPs<br/>APB, UART, GPIO, SPI"]
    C --> D["SoC and core-level<br/>testing"]
    D --> E["FPGA testing<br/>Vivado"]
    style C fill:#ffe8a3,stroke:#b8860b,color:#000
```

| Folder in `Verification_IP/` | What it holds | Link to SPI |
| --- | --- | --- |
| `SPI_VIP/` | RTL and UVM testbench (this README) | |
| `APB_VIP/` | APB master, slave and testbench | Can program the SPI registers |
| `GPIO_interface/` | APB GPIO and UVM testbench | Boot pins, extra chip selects, LEDs |
| `UART_VIP/` | UART RTL and testbench | Source and sink for bytes sent over SPI |
| `AHB_VIP/` | Placeholder | AHB to APB bridge sits above SPI |

## 2. SPI in simple words

**SPI** (Serial Peripheral Interface) moves data between a **master** and a **slave** on a shared clock. It is **full duplex**: for every bit the master sends, it receives one.

| Wire | Driven by | Meaning |
| --- | --- | --- |
| `sclk` | Master | Serial clock |
| `cs_n` | Master | Chip select, 0 = slave is selected |
| `mosi` | Master | Master Out, Slave In |
| `miso` | Slave | Master In, Slave Out |

```mermaid
flowchart LR
    subgraph M["Master (this DUT)"]
        TX["shift_tx"]
        RX["shift_rx"]
    end
    subgraph S["Slave (flash, sensor, SD card)"]
        SR["shift register"]
    end
    TX -- mosi --> SR
    SR -- miso --> RX
    M -- "sclk, cs_n" --> S
```

### The four modes

`CPOL` is the level of `sclk` when idle. `CPHA` picks which edge samples data.

| Mode | CPOL | CPHA | Idle `sclk` | Sample on | Change data on |
| --- | --- | --- | --- | --- | --- |
| 0 | 0 | 0 | Low | Rising | Falling |
| 1 | 0 | 1 | Low | Falling | Rising |
| 2 | 1 | 0 | High | Falling | Rising |
| 3 | 1 | 1 | High | Rising | Falling |

Master and slave must use the same mode.

## 3. Folder structure

```text
SPI_VIP/
├── README.md
├── spi_waveform.png          QuestaSim waveform capture
├── rtl_spi/
│   └── spi_top.v             DUT: APB registers + SPI shift engine
├── testb_spi/
│   ├── spi_if.sv             APB, SPI and irq signals
│   ├── spi_seq_item.sv       one transaction
│   ├── spi_base_seq.sv       stimulus: configure, then 4 test bytes
│   ├── spi_sequencer.sv
│   ├── spi_driver.sv         drives the APB side
│   ├── spi_monitor.sv        watches completed APB transfers
│   ├── spi_agent.sv
│   ├── spi_scoreboard.sv     pass / fail counting
│   ├── spi_coverage.sv       functional coverage
│   ├── spi_env.sv
│   ├── spi_base_test.sv
│   ├── spi_pkg.sv            includes all classes
│   └── spi_uvm_top.sv        clock, reset, DUT, MOSI→MISO loopback
└── sim/
    ├── run.do                QuestaSim script
    ├── spi_uvm.wlf           waveform database
    ├── spi_cov.ucdb          coverage database
    └── cov_html/             coverage report
```

## 4. The design under test

### 4.1 Block diagram

```mermaid
flowchart LR
    APB["APB bus"] --> REG["Registers<br/>CTRL, DIV, TX"]
    REG -- "tx_reg, start_tx" --> ENG["Shift engine<br/>idle / busy"]
    REG -- "clk_div" --> DIV["Clock divider<br/>div_cnt"]
    DIV --> ENG
    ENG --> PINS["sclk, cs_n, mosi"]
    MISO["miso"] --> ENG
    ENG -- "rx_reg, busy, done" --> RD["Read mux"]
    RD --> APB
    ENG -- "done AND ie" --> IRQ["irq"]
```

### 4.2 Ports

| Port | Dir | Width | Meaning |
| --- | --- | --- | --- |
| `pclk`, `presetn` | in | 1 | Clock, active-low reset |
| `psel`, `penable`, `pwrite` | in | 1 | APB control |
| `paddr`, `pwdata` | in | 32 | APB address and write data |
| `prdata` | out | 32 | APB read data |
| `pready` | out | 1 | Always 1 (no wait states) |
| `pslverr` | out | 1 | Always 0 (no errors) |
| `sclk`, `cs_n`, `mosi` | out | 1 | SPI outputs |
| `miso` | in | 1 | SPI input |
| `irq` | out | 1 | `done & ie` |

### 4.3 Transfer workflow

```mermaid
stateDiagram-v2
    [*] --> IDLE
    IDLE --> LEADING: TX written while en = 1
    LEADING --> TRAILING: divider expires, sclk toggles
    TRAILING --> LEADING: bits left
    TRAILING --> IDLE: bit 0 done, set DONE, load rx_reg
```

The RTL implements this with a `busy` flag and a `phase` bit.

* `SCLK frequency = PCLK / (2 × (DIV + 1))`. At 100 MHz with `DIV = 4`, SCLK is 10 MHz.
* One byte keeps `cs_n` low for `16 × (DIV + 1)` clocks: 80 clocks = 800 ns with `DIV = 4`.
* Data goes MSB first.

## 5. Register map and programming

Only `paddr[3:0]` is decoded, so the four registers repeat every 16 bytes.

| Offset | Name | Access | Bits | Reset |
| --- | --- | --- | --- | --- |
| `0x0` | `CTRL` | R/W | 0 `en`, 1 `cpol`, 2 `cpha`, 3 `ie`, 8 `busy` (read), 9 `done` (read, write 1 to clear) | 0 |
| `0x4` | `DIV` | R/W | 7:0 clock divider | 4 |
| `0x8` | `TX` | R/W | 7:0 byte to send. Writing starts a transfer | 0 |
| `0xC` | `RX` | R | 7:0 last byte received | 0 |

Rules for software:

1. Write `CTRL` with `en = 1` and the mode before writing `TX`.
2. **Do not write `TX` while `busy = 1`.** The value is stored but no transfer starts, with no error.
3. Wait for `done = 1` (or `irq`) before reading `RX`.
4. Clearing `done` is a write to `CTRL`, so write the `en`, `cpol`, `cpha` and `ie` values again with it.

```mermaid
flowchart TD
    A["Write DIV"] --> B["Write CTRL: en, mode"]
    B --> C["Write TX"]
    C --> D{"CTRL bit 9<br/>done = 1?"}
    D -- no --> D
    D -- yes --> E["Read RX"]
    E --> F{"More bytes?"}
    F -- yes --> C
    F -- no --> G["Finished"]
```

## 6. The UVM testbench

### 6.1 Architecture

```mermaid
flowchart TB
    subgraph TEST["spi_base_test"]
        SEQ["spi_base_seq"]
        subgraph ENV["spi_env"]
            subgraph AGT["spi_agent"]
                SQR["sequencer"] --> DRV["driver"]
                MON["monitor"]
            end
            SCB["scoreboard"]
            COV["coverage"]
        end
    end
    SEQ --> SQR
    DRV -- "APB" --> IF["spi_if"]
    IF --> MON
    MON -- "analysis port" --> SCB
    MON -- "analysis port" --> COV
    IF <--> DUT["spi_top"]
    DUT -- "mosi looped to miso" --> DUT
```

### 6.2 Stimulus

`spi_base_seq` makes 10 APB transfers: `CTRL = 0x1` (mode 0), `DIV = 4`, then for each of `00, 55, AA, FF`: write `TX`, read `RX`.

### 6.3 Checking

| Component | What it does today | Gap |
| --- | --- | --- |
| Scoreboard | Fails only if `pslverr` is 1 | `pslverr` is tied to 0, so it can never fail. No TX/RX compare |
| Monitor | Samples APB fields and `cs_n` | Never samples `sclk`, `mosi`, `miso`; never sets `cpol`, `cpha`, `clk_div` |
| Coverage | `pwrite`, mode, divider, TX data, `cs_n` | Mode is always recorded as 0, divider always as 0 |
| Assertions | None | Protocol timing is unchecked |

## 7. How to run

With QuestaSim on your `PATH`:

```bash
cd Verification_IP/SPI_VIP/sim
vsim -c -do run.do
```

The script compiles the RTL and testbench, runs `spi_base_test`, saves `spi_cov.ucdb` and builds `cov_html/`. Open `cov_html/index.html` to read the report, or `vsim -view spi_uvm.wlf` for waveforms.

A quick RTL-only compile check with Icarus Verilog:

```bash
iverilog -g2012 -o spi_check rtl_spi/spi_top.v
```

## 8. Results

### 8.1 Waveform

![SPI simulation waveform](spi_waveform.png)

What it shows:

* Reset releases, then 10 APB transfers follow each other.
* `cs_n` falls and `busy` rises once, at the first `TX` write (byte `0x00`).
* `prdata` stays 0, `done` never rises.
* The run ends at 555 ns with `busy = 1`. The transfer needs 800 ns.

**Why:** the sequence reads `RX` right after writing `TX`, then writes the next byte while the engine is still busy. Bytes `55`, `AA` and `FF` are never sent.

### 8.2 Coverage (from `sim/cov_html`)

| Metric | Value |
| --- | --- |
| Functional (covergroup) | 65 % |
| DUT instance `dut` | 52.40 % |
| Total, including testbench code | 36.68 % |

| Coverpoint | Bins hit | Reason |
| --- | --- | --- |
| `cp_pwrite` | 2 / 2 | |
| `cp_mode` | 1 / 4 | Monitor leaves `cpol`, `cpha` at 0 |
| `cp_clk_div` | 0 / 3 | Monitor leaves `clk_div` at 0, which is in no bin |
| `cp_tx_data` | 4 / 4 | Taken from `pwdata` on every transfer, reads included, so it does not prove the bytes were sent |
| `cp_cs_n` | 2 / 2 | |

### 8.3 Extra RTL checks (Icarus Verilog, not UVM)

Temporary testbenches, not part of this folder. Bytes `00, 55, AA, FF`, `DIV = 4`, waiting for `done`:

| Check | Result |
| --- | --- |
| Current sequence order (no waiting) | 1 transfer started, `busy = 1`, `done = 0` at 555 ns, same as the waveform |
| Loopback, modes 0 to 3 | 4 / 4 bytes per mode |
| Separate slave model (returns `0x3C`), modes 0 to 3 | Both directions correct, 4 / 4 per mode |
| `apb_master` driving this SPI and the GPIO | Passed, see [section 11](#11-connecting-the-other-vips) |

A loopback alone cannot catch a wrong clock edge in every case, which is why the slave-model check matters.

## 9. Fixing the testbench

The snippets below are suggested changes. They have **not been compiled with UVM**.

**1. Wait for `done` (`spi_base_seq.sv`).** Add this task and call it between the `TX` write and the `RX` read. The driver already returns `prdata` in the same item.

```systemverilog
task wait_done();
  spi_seq_item req;
  int tries = 0;
  do begin
    req = spi_seq_item::type_id::create("poll");
    start_item(req);
    req.pwrite = 1'b0;
    req.paddr  = ADDR_CTRL;
    finish_item(req);
    if (++tries > 1000) `uvm_fatal("SPI_SEQ", "done never set")
  end while (!req.prdata[9]);
endtask
```

**2. Record the settings (`spi_monitor.sv`).** Keep copies of what was written and put them in every item.

```systemverilog
// class members
bit       m_cpol, m_cpha;
bit [7:0] m_div = 8'h04;

// after the item is filled, before ap.write(tr)
if (tr.pwrite && tr.paddr[3:0] == 4'h0) {m_cpha, m_cpol} = tr.pwdata[2:1];
if (tr.pwrite && tr.paddr[3:0] == 4'h4) m_div = tr.pwdata[7:0];
tr.cpol = m_cpol;  tr.cpha = m_cpha;  tr.clk_div = m_div;
```

**3. Compare data (`spi_scoreboard.sv`).** With loopback, `RX` must equal the last `TX`.

```systemverilog
bit [7:0] expected;

function void write(spi_seq_item tr);
  if (tr.pwrite && tr.paddr[3:0] == 4'h8) expected = tr.pwdata[7:0];
  if (!tr.pwrite && tr.paddr[3:0] == 4'hC) begin
    if (tr.prdata[7:0] === expected) pass_cnt++;
    else begin
      fail_cnt++;
      `uvm_error("SPI_SCB", $sformatf("RX %02h, expected %02h", tr.prdata[7:0], expected))
    end
  end
endfunction
```

Also sample `cp_tx_data` only on `TX` writes.

## 10. SPI in the neumann SoC

### 10.1 System view

neumann has **two** SPI masters, both instances of `spi_apb` (from CORE-V-Wally, modelled on the SiFive FU540 SPI).

```mermaid
flowchart LR
    CORE["RV32IC core"] --> AHB["ebu3<br/>AHB-Lite"]
    DBG["UART debug unit"] --> AHB
    AHB --> BRG["AHB to APB bridge"]
    BRG --> SPI["SPI<br/>0x1004_0000"]
    BRG --> SDC["SDC (2nd SPI)<br/>0x0001_3000"]
    BRG --> GPIO["GPIO<br/>0x1006_0000"]
    SPI -->|source 6| PLIC["PLIC"]
    SDC -->|source 9| PLIC
    PLIC --> CORE
    SPI --- DEV["spi_cs_o, spi_sck_o,<br/>spi_mosi_o, spi_miso_i"]
    SDC --- FLASH["SPI boot flash<br/>sdc_* pins, CS0"]
```

### 10.2 Boot from SPI flash

The boot ROM (`sw/boot/rom.S`) reads `gpio_i[31:30]`. `00` means boot from a flash on the **SDC** port, `01` direct boot, `1x` debug UART.

```mermaid
flowchart TD
    A["Reset, boot pins = 00"] --> B["SCKDIV = 1<br/>SCK = clk / 4, mode 0"]
    B --> C["Send 0xAB<br/>wake the flash"]
    C --> D["CSMODE = HOLD<br/>send 0x03 + 24-bit address"]
    D --> E["Read 8-word header"]
    E --> F{"Magic and<br/>lengths OK?"}
    F -- no --> X["BOOT_STATUS = E1 / E2<br/>go to debug boot"]
    F -- yes --> G["Copy to IRAM and DRAM"]
    G --> H{"Checksum OK?"}
    H -- no --> Y["BOOT_STATUS = E3<br/>go to debug boot"]
    H -- yes --> I["Jump to entry"]
```

### 10.3 This SPI vs. the neumann SPI

neumann does **not** instantiate `spi_top`. This is a simpler design for learning.

| Feature | `spi_top` | neumann `spi_apb` |
| --- | --- | --- |
| Registers | 4 | SiFive-style set: `SCKDIV`, `CSMODE`, `FMT`, `TXDATA`, `RXDATA`, ... |
| Buffering | One byte | 8-entry TX and RX FIFOs |
| Chip selects | 1 | 4 |
| Keep CS low across bytes | No | Yes (`CSMODE = HOLD`) |
| SCLK divider | 8 bits | 12 bits |
| Bit order | MSB first | MSB or LSB first |
| Interrupt | Transfer done | TX / RX FIFO watermarks |

So `spi_top` **cannot run the neumann boot ROM**: the register map differs, and a flash read needs `cs_n` held low for the whole command.

### 10.4 SPI tests already in neumann

| Folder in `verification/soc_level/` | SPI part |
| --- | --- |
| `Test_via_sdc/` | Flash model on the SDC port; good boot plus bad magic, length and checksum |
| `Test_boot_programs/` | Six programs booted from flash and over debug UART |
| `Test_periph_irq/` | SPI port against `tb/spi_mem.sv` (write `0x02`, read `0x03`), watermarks and PLIC interrupt |

These tests apply to neumann's `spi_apb`, not to the DUT here.

## 11. Connecting the other VIPs

### 11.1 Target environment

```mermaid
flowchart LR
    UART["UART_VIP<br/>uart_top"] -. "bytes (to build)" .-> CTRL["Control logic or<br/>UVM virtual sequence"]
    AHB["AHB_VIP<br/>(planned)"] -. "AHB to APB bridge" .-> DEC
    CTRL -.-> M["APB_VIP<br/>apb_master"]
    M --> DEC["Address decoder"]
    DEC --> SPI["SPI_VIP<br/>spi_top"]
    DEC --> GPIO["GPIO_interface<br/>gpio_apb"]
    SPI --> SLV["SPI slave model"]
```

Solid lines are checked in simulation (with MOSI looped to MISO in place of the slave). Dotted lines are plans.

### 11.2 APB master + SPI + GPIO (checked)

`apb_master` has an 8-bit address, so use bit 7 to choose the block.

| Address | Block |
| --- | --- |
| `0x00` to `0x7F` | GPIO |
| `0x80` to `0x8F` | SPI (`CTRL` 0x80, `DIV` 0x84, `TX` 0x88, `RX` 0x8C) |

```verilog
wire sel_spi  = PSEL &  PADDR[7];
wire sel_gpio = PSEL & ~PADDR[7];

// into apb_master
.PRDATA (PADDR[7] ? prdata_spi : prdata_gpio),
.PREADY (PADDR[7] ? pready_spi : pready_gpio),
.PSLVERR(PADDR[7] & slverr_spi)

// spi_top takes a 32-bit address and has no PSTRB
.psel(sel_spi), .paddr({24'h0, PADDR})
```

The test sequence: set GPIO 0 high as an activity LED, enable SPI with its interrupt, send `0xA5`, wait for `irq`, read `0xA5` back, clear `done`, turn the LED off. It passed with 0 errors.

### 11.3 How each VIP helps

| VIP | Reuse for SPI | Effort |
| --- | --- | --- |
| APB | Make one APB agent that drives SPI and GPIO, and move SPI wire checks into a separate SPI slave agent | Medium |
| GPIO | Use spare pins as extra chip selects; in neumann, pins 31:30 choose flash boot | Small |
| UART | UART to SPI bridge: on `rx_valid_o`, write the byte to `TX`; on `done`, send `RX` back through `tx_data_i` | Medium |
| AHB | Add an AHB to APB bridge above the decoder to match neumann | Larger, `AHB_VIP` is empty |

```mermaid
sequenceDiagram
    participant Host
    participant UART as uart_top
    participant Ctl as bridge logic
    participant SPI as spi_top
    participant Dev as SPI slave
    Host->>UART: byte on uart_rx_i
    UART->>Ctl: rx_valid_o, rx_data_o
    Ctl->>SPI: APB write TX
    SPI->>Dev: mosi
    Dev->>SPI: miso
    SPI->>Ctl: irq (done)
    Ctl->>SPI: APB read RX
    Ctl->>UART: tx_valid_i, tx_data_i
    UART->>Host: byte on uart_tx_o
```

This bridge is a proposed exercise and is not written yet.

## 12. Next steps

1. Add `done` polling, the data compare and the monitor fix from section 9.
2. Write an SPI slave agent that drives `miso` and checks `mosi` in all four modes.
3. Add sequences for every mode, several dividers (including 0) and random data.
4. Add assertions: `sclk` equals `cpol` while idle, exactly 8 clock pulses per `cs_n` low, `mosi` stable at the sampling edge.
5. Test corner cases: `TX` write while busy, mode change while busy, reset during a transfer.
6. Review the RTL: `cs_n` rises on the same clock as the last `sclk` edge, which gives a real slave no hold time.
7. Consider `CS` hold and FIFOs to get closer to neumann.
8. Keep generated files (`work/`, `cov_html/`, `*.wlf`, `*.ucdb`) out of Git, or keep only a summary.

## 13. Glossary

| Term | Meaning |
| --- | --- |
| APB | Advanced Peripheral Bus, Arm's simple register bus |
| CPOL / CPHA | Clock polarity / clock phase |
| CS | Chip select |
| DUT | Design Under Test |
| FIFO | First In, First Out buffer |
| PLIC | Platform-Level Interrupt Controller |
| UVM | Universal Verification Methodology |
| VIP | Verification IP, reusable test components for an interface |
