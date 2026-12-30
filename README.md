# IITBBS RISC-V SoC Verification

Winter research internship at **IIT Bhubaneswar** on verifying the **neumann** RISC-V System-on-Chip (1TOPS project, target GF 28nm), spanning block-level UVM verification IPs, full SoC-level RTL regression in Synopsys VCS, and live FPGA hardware validation on a Digilent Basys 3 board with Vivado ILA.

| | |
| --- | --- |
| **Instructor** | Dr. Srinivas Boppu, Associate Professor, IIT Bhubaneswar |
| **Timeline** | 7th December 2026 to 30th December 2026 |
| **Intern** | [Biswajeet Ganthia](https://github.com/biswajeet-g), 4th Year, B.Tech ECE, Silicon University |
| **Target design** | [neumann RISC-V SoC](https://github.com/biswajeet-g/neumann) (`neumann_soc`, RV32IC + Zicsr) |
| **Last updated** | 30th December 2026 |

---

## Contents

1. [Project overview](#1-project-overview)
2. [Target architecture: neumann SoC](#2-target-architecture-neumann-soc)
3. [Internship progress & roadmap](#3-internship-progress--roadmap)
4. [Block-level verification IPs (UVM / QuestaSim)](#4-block-level-verification-ips-uvm--questasim)
5. [SoC-level RTL verification (Synopsys VCS)](#5-soc-level-rtl-verification-synopsys-vcs)
6. [FPGA hardware verification (Basys 3 & Vivado ILA)](#6-fpga-hardware-verification-basys-3--vivado-ila)
7. [Boot flow & debug protocol reference](#7-boot-flow--debug-protocol-reference)
8. [How a UVM testbench works](#8-how-a-uvm-testbench-works)
9. [How to run](#9-how-to-run)
10. [Tools & environment](#10-tools--environment)
11. [Repository layout](#11-repository-layout)
12. [Remaining items / next steps](#12-remaining-items--next-steps)
13. [Glossary](#13-glossary)

---

## 1. Project overview

A chip cannot be patched easily after fabrication, so every layer of the design is verified in simulation and on an FPGA before sign-off.

- **RTL** is the hardware written in Verilog / SystemVerilog.
- **SoC** (System-on-Chip) combines a processor core, memories, bus fabric, and peripherals on one chip.
- **RISC-V** is a free, open instruction set architecture (ISA).
- **VIP** (Verification IP) is a reusable UVM testbench built to verify a single interface or protocol (UART, SPI, GPIO, APB, AHB-Lite).
- **ILA** (Integrated Logic Analyzer) is an on-chip logic analyzer synthesized into the FPGA bitstream to capture live hardware waveforms over JTAG.

```mermaid
flowchart LR
    T[Testbench / Host PC] --> D[Design Under Test<br/>VIP / neumann SoC / Basys 3]
    D --> C[Checker / ILA]
    C --> R[PASS or FAIL]
```

---

## 2. Target architecture: neumann SoC

`neumann` is a low-area, low-power RISC-V microcontroller SoC developed for the **1TOPS project** (target process: GF 28nm). The fork used here is based on [pratyush21-ux/neumann](https://github.com/pratyush21-ux/neumann).

- **Top module:** `neumann_soc` (`rtl/top/neumann_soc.sv`, file list `neumann_soc.f`)
- **Core:** RV32IC + Zicsr, 2-stage pipeline, machine mode, vectored interrupts, hardware debug unit (halt/step/resume/GPR/CSR access)
- **Low power:** Latch-based clock gating (`CLK_GATING`) on the core clock and per-register write enables in the register file (set to `0` for FPGA builds)
- **Bus fabric:** 3-master AHB-Lite External Bus Unit (`ebu3`, fixed priority: `DBG > LSU > IFU`) with OBI→AHB bridges (`obi2ahb_i`, `obi2ahb_d`) and an AHB→APB bridge
- **Memories:** 4 KB Boot ROM, 16 KB Instruction RAM (IRAM), 8 KB Data RAM (DRAM)
- **Peripherals:** CLINT (timer + software interrupt), PLIC (external interrupt controller), 16550 UART, 32-bit GPIO with interrupts, two SPI masters (`SPI` and `SDC` boot flash on CS0)
- **Debug:** Always-on UART debug unit (`uart_debug_unit`, 8N1) supporting memory R/W (`0x40`/`0x41`) while the core runs, and register/CSR/PC control when halted

```mermaid
flowchart TB
    PC[Host PC] -->|UART 8N1| DBG[uart_debug_unit]
    CORE[RV32IC Core] -->|OBI Instr| EBU[ebu3 Bus Unit<br/>DBG > LSU > IFU]
    CORE -->|OBI Data| EBU
    DBG -->|Memory R/W| EBU
    DBG -->|Halt / Step / Regs| CORE
    EBU -->|AHB-Lite| MEM[Boot ROM 4KB<br/>IRAM 16KB / DRAM 8KB]
    EBU -->|AHB-Lite| BR[AHB-to-APB Bridge]
    BR -->|APB| P[CLINT, PLIC, UART 16550,<br/>GPIO 32-bit, SPI, SDC]
```

### Memory map (`config/config.vh`)

| Region | Base address | Size / Notes |
| --- | --- | --- |
| Boot ROM | `0x0000_1000` | 4 KB (`sw/boot/rom.hex`) |
| SDC (2nd SPI) | `0x0001_3000` | Word access; SPI boot flash on CS0 |
| CLINT | `0x0200_0000` | `msip` `+0`, `mtimecmp` `+0x4000`, `mtime` `+0xBFF8` |
| PLIC | `0x0C00_0000` | Sources: GPIO (3), SPI (6), SDC (9), UART (10) |
| UART (16550) | `0x1000_0000` | Byte access |
| SPI | `0x1004_0000` | Word access |
| GPIO | `0x1006_0000` | Word access; `gpio_i[31:30]` = boot-mode pins |
| IRAM | `0x8000_0000` | 64 KB window, 16 KB physical |
| DRAM (EXT slot) | `0x8001_0000` | 64 KB window, 8 KB physical |

---

## 3. Internship progress & roadmap

```mermaid
flowchart LR
    A[1. Study neumann RTL] --> B[2. Block-level UVM VIPs]
    B --> C[3. SoC-level VCS<br/>regression]
    C --> D[4. Basys 3 FPGA &<br/>Vivado ILA verification]
    style A fill:#d1fae5,stroke:#059669,color:#000
    style B fill:#d1fae5,stroke:#059669,color:#000
    style C fill:#d1fae5,stroke:#059669,color:#000
    style D fill:#d1fae5,stroke:#059669,color:#000
```

| Stage | Status (30 December 2026) | Summary of work completed |
| --- | --- | --- |
| **1. Study neumann RTL** | Completed | Analyzed core pipeline, OBI→AHB bridges, `ebu3`, uncore peripherals, memory map, and boot ROM (`rom.S`) |
| **2. Block-level UVM VIPs** | Completed | Built and ran all 5 standalone VIPs (AHB-Lite, APB, UART, GPIO, SPI) together in QuestaSim: **194 PASS, 0 FAIL** |
| **3. SoC-level VCS regression** | Completed | Full `neumann_soc` regression passed all **7 test suites** in Synopsys VCS under both `CLK_GATING=1` and `CLK_GATING=0` |
| **4. Basys 3 FPGA & ILA** | Completed | Synthesized and programmed `fpga_top.bit` + `fpga_top.ltx` in Vivado 2024.2; verified live UART boot (`COM9`), `gpio_oe = ff`, and switch-to-LED I/O via `hw_ila_1` |

---

## 4. Block-level verification IPs (UVM / QuestaSim)

All five standalone UVM VIPs run together inside [`SoC_Verification`](SoC_Verification). The [QuestaSim log](SoC_Verification/TestBenches/sim/transcript) (23 December 2026) reports **194 PASS, 0 FAIL**, 0 UVM errors, and 0 UVM fatals.

| Block | Role | Transactions observed | Functional coverage | Open improvement |
| --- | --- | --- | --- | --- |
| **AHB-Lite** | Memory slave on fast bus | 27 | 94.44% | Add wait-state & error-response scenarios |
| **APB** | Master + 4-register slave | 42 | 97.50% | Close remaining coverage bins |
| **UART** | 8N1 serial TX/RX | 82 (TX 20/20; RX 21/21) | 100.00% | Retain in regression |
| **GPIO** | 32-bit programmable I/O | 28 | 65.00% | Extend scoreboard beyond X/Z checks; drive APB interrupts |
| **SPI** | 8-bit serial master | 15 | 100.00% | Add end-to-end data comparison beyond `PSLVERR` |

> **Note:** Individual VIP percentages come from the per-VIP logs printed in the QuestaSim transcript. The [merged coverage report](SoC_Verification/Coverage/cvg_misses.txt) aggregates bins differently and shows lower combined totals.

### Protocols at a glance

| Protocol | Signals | Key behaviour |
| --- | --- | --- |
| **UART** | `TX`, `RX` | Asynchronous; shared baud rate (`idle 1 → start 0 → 8 data bits LSB first → stop 1`) |
| **SPI** | `SCLK`, `MOSI`, `MISO`, `CS` | Master drives clock; full-duplex transfer |
| **GPIO** | 1 per pin | Software controls direction (`gpio_oe`) and output value |
| **APB** | `PSEL`, `PENABLE`, `PADDR`, data | Two-phase: `SETUP` (`PSEL=1, PENABLE=0`) → `ACCESS` (`PENABLE=1`) |
| **AHB-Lite** | `HADDR`, `HTRANS`, data | Pipelined address and data phases |

---

## 5. SoC-level RTL verification (Synopsys VCS)

The complete `neumann_soc` RTL (`neumann_soc.f`) was compiled and simulated in **Synopsys VCS W-2024.09-SP2-8** (`-full64 -sverilog -debug_access+all -kdb`) across all **7 SoC-level test suites** under both `CLK_GATING=1` and `CLK_GATING=0`.

```mermaid
flowchart LR
    P[Test program / firmware.hex] -->|load| SOC[neumann_soc RTL]
    SOC -->|signature in DRAM| CMP{Matches<br/>golden?}
    REF[Reference answers] --> CMP
    CMP --> R[PASS / FAIL]
```

### Regression results

| Test suite | What it checks | `CLK_GATING=1` | `CLK_GATING=0` | Notes |
| --- | --- | --- | --- | --- |
| **`Test_hello`** | Minimal bring-up: add two numbers | **PASS** | **PASS** | 48 cycles, `SIG_STATUS=c0de0001`, golden match (`12`) |
| **`Test_arch`** | RISC-V RV32I/C/Zicsr compliance | **PASS (65/65, 1 skip)** | **PASS (58/58)** | Compared vs `.reference_output`; `C-cebreak-01` skipped (`EBREAK` enters debug mode) |
| **`Test_via_sdc`** | SPI flash boot + corrupted image checks | **PASS (4/4)** | **PASS (4/4)** | Header magic/length/checksum validation |
| **`Test_boot_programs`** | Full apps booted via flash (`BOOT=sdc`) | **PASS (6/6)** | **PASS (6/6)** | `crc32`, `gcd`, `mathx`, `rtos`, `sieve`, `sort` |
| **`Test_bus`** | 3-master arbitration, debug R/W, bus errors | **PASS (30/30, 0 err)** | **PASS (30/30, 0 err)** | Fixed VCS ternary-in-queue issue in `tb_bus.sv` |
| **`Test_periph_irq`** | CLINT, PLIC, GPIO, UART, SPI, FreeRTOS | **PASS (7/7)** | **PASS (7/7)** | Peripheral interrupt matrix |
| **`Test_random`** | 100 random programs vs Spike ISS | **PASS (100/100)** | **PASS (100/100)** | Randomized instruction stress |

### Key findings & simulator fixes applied
- **`Test_bus` (`tb_bus.sv`):** Extracted the ternary expression `(i == 5) ? 8'd0 : 8'd31` out of the SystemVerilog queue literal `{8'h11, ...}` into a local `logic [7:0] reg_idx` variable to prevent VCS from transmitting an `X` register index over UART during `WREG`/`RREG` debug commands.
- **`Test_boot_programs` (`BOOT=sdc`):** Because `spiflash.v` reads `firmware.hex` from the working directory, each test image (`flash_<prog>.hex`) is symlinked to `firmware.hex` before execution.
- **Debug waveforms:** Saved for `Test_hello` and `Test_bus` and inspected in **Synopsys Verdi** ([`verdiLog`](https://github.com/biswajeet-g/neumann/tree/main/verdiLog)).

---

## 6. FPGA hardware verification (Basys 3 & Vivado ILA)

The `neumann` SoC wrapper (`fpga_top`) was synthesized, implemented, and verified live on a **Digilent Basys 3** (`xc7a35tcpg236-1`) FPGA board in **Vivado 2024.2** with an on-chip **Integrated Logic Analyzer (`u_ila_0` / `hw_ila_1`)**.

### Hardware setup & build configuration
- **Target device:** Digilent Basys 3 (`xc7a35t_0`, `write_bitstream Complete`)
- **Host serial link:** USB-UART bridge on **`COM9`** at **115200 baud** (Windows PowerShell, `pyserial`)
- **Boot mode switches:** **`SW15` UP / `SW14` DOWN** → `sw_boot_IBUF[1:0] = 10` (UART debug boot mode)
- **ILA configuration:** `u_ila_0` clocked at **50 MHz (`clk50`)**, sample depth **1024** (`20.48 µs` capture window)
- **Probed signals:** `u_soc/u_rst_n_0`, `sw_boot_IBUF[1:0]`, `uart_rx_IBUF`, `uart_tx_OBUF`, `u_soc/u_uncore/gpio.gpio/gpio_oe[15:8]`, `sw_IBUF[7:0]`, `led_OBUF[7:0]`
- **Generated files:** `neumann_basys3_1.runs/impl_1/fpga_top.bit` and `fpga_top.ltx`

### Live hardware verification checkpoints

| Checkpoint | Trigger / Stimulus | Observed result | Status |
| --- | --- | --- | --- |
| **Reset & boot mode** | `u_soc/u_rst_n_0` falling edge (`F`) via `BTNC` | Clean reset assertion at sample `500` with `sw_boot_IBUF = 10` | **PASS** |
| **UART serial boot** | `uart_rx_IBUF` (`probe5[0]`) == `0` during `run_fpga.py --port COM9 --load build/leds` | Live serial start-bit trigger captured (`Updated at: 16:13:53`) | **PASS** |
| **GPIO output enable** | Execution of `build/leds` | `gpio_oe[15:8]` transitioned from `00` → **`ff`** (all outputs enabled) | **PASS** |
| **Live Switch-to-LED I/O** | Toggling `SW0–SW7` on Basys 3 | `led_OBUF[7:0]` mirrors `sw_IBUF[7:0]` in real time | **PASS** |

> **Capture window note:** Because `hw_ila_1` samples at 50 MHz with a 1024-sample depth (`20.48 µs`), reset assertion (`u_soc/u_rst_n_0`), UART serial traffic (`uart_rx_IBUF`), and post-boot GPIO activity (`gpio_oe = ff`) were verified as separate triggered captures rather than one continuous window.

---

## 7. Boot flow & debug protocol reference

### Boot modes (`sw/boot/rom.S`, sampled from `gpio_i[31:30]`)

| `gpio_i[31:30]` | Mode | Behaviour |
| --- | --- | --- |
| `00` | SDC flash boot | Reads header (`0x4D55454E`), streams IRAM/DRAM from SPI flash CS0, verifies checksum, jumps to `entry` |
| `01` | Direct boot | Jumps directly to `0x8000_0080` (for pre-loaded simulation images) |
| `1x` | Debug boot | Clears mailbox `0x8001_0004` and polls until host writes the entry address over UART |

### UART debug commands (`uart_debug_unit.v`, reply `0x90` = ACK)

| Opcode | Command |
| --- | --- |
| `01` / `02` / `03` / `04` | `HALT` / `RESUME` / `STEP` / `STATUS` |
| `10 n` / `11 n d4` | Read / write GPR `n` |
| `20 a2` / `21 a2 d4` | Read / write CSR |
| `30` | Read `NPC` + `PPC` |
| `40 a4` / `41 a4 d4` | Read / write memory word (works while core runs; `0x91` on bus error) |

---

## 8. How a UVM testbench works

```mermaid
flowchart LR
    SEQ[Sequence<br/>what to send] --> SQR[Sequencer]
    SQR --> DRV[Driver<br/>wiggles pins]
    DRV --> IF[Interface]
    IF <--> DUT[Design Under Test]
    IF --> MON[Monitor<br/>watches pins]
    MON --> SCB[Scoreboard<br/>checks results]
    MON --> COV[Coverage<br/>records features]
```

---

## 9. How to run

### Block-level UVM VIPs (QuestaSim)

```bash
cd SoC_Verification/TestBenches/sim
vsim -c -do run.do
```

Single UART VIP options (from `Verification_IP/UART_VIP/`):

```bash
make questa   # QuestaSim
make vcs      # Synopsys VCS
make lint     # SpyGlass lint
```

### neumann SoC regression (Synopsys VCS)

From the root of the [neumann repository](https://github.com/biswajeet-g/neumann):

```bash
python3 verification/soc_level/Test_arch/build.py

vcs -full64 -sverilog -timescale=1ns/1ps -f neumann_soc.f \
    verification/soc_level/Test_arch/tb/tb_arch.sv -top tb_arch \
    -Mdir=vcs_work/csrc_arch -o vcs_work/simv_arch

vcs -full64 -sverilog -timescale=1ns/1ps \
    +incdir+verification/soc_level/Test_arch/config_big -f neumann_soc.f \
    verification/soc_level/Test_arch/tb/tb_arch.sv -top tb_arch \
    -pvalue+tb_arch.IRAM_PHYS=2097151 \
    -Mdir=vcs_work/csrc_arch_big -o vcs_work/simv_arch_big

python3 verification/soc_level/Test_arch/run_vcs_arch.py
```

### Basys 3 FPGA loader (Windows PowerShell)

From `D:\TOPS\neumann\verification\soc_level\Test_fpga` (with `SW15` UP / `SW14` DOWN):

```powershell
python run_fpga.py --port COM9 link
python run_fpga.py --port COM9 --load build/leds
```

---

## 10. Tools & environment

| Tool | Used for |
| --- | --- |
| **QuestaSim** 2023.4_5 | UVM VIP simulation, waveforms, coverage reports |
| **Synopsys VCS** W-2024.09-SP2-8 | Full-SoC RTL simulation and regressions |
| **Synopsys Verdi** | Waveform debugging (`Test_hello`, `Test_bus`) |
| **Synopsys SpyGlass** | Static RTL linting |
| **Xilinx Vivado** 2024.2 | Basys 3 synthesis, implementation, bitstream, ILA debug (`hw_ila_1`) |
| **GTKWave** | Waveform viewing |
| **Python / pyserial** | Regression scripts and `COM9` FPGA UART loader |
| **VS Code, Git & GitHub** | Development and version control |

---

## 11. Repository layout

```text
IITBBS-RISC-V-SoC-Verification/
├── Documentation/     notes, reports, and sign-off docs
├── Papers/            reference papers
├── rtl/               design source code
├── Verification_IP/   standalone block-level UVM testbenches
├── SoC_Verification/  integrated 5-VIP testbench, scoreboard, coverage
├── tests/             test programs and cases
├── Linting/           lint scripts and reports
├── lintsrtl/          neumann submodule (8e31b5a)
├── synth/             synthesis files
├── FPGA_Testing/      Basys 3 FPGA testing & ILA captures
└── github_files/      supporting files
```

---

## 12. Remaining items / next steps

**SoC & VIP hardening**
- [x] Compile full `neumann_soc` in Synopsys VCS and pass all 7 suites (`CLK_GATING=1` & `0`)
- [x] Run all 5 standalone UVM VIPs together (`194 PASS, 0 FAIL`)
- [ ] Record the remaining 7 large `Test_arch` cases with `CLK_GATING=0` (if needed for complete parity)
- [ ] Collect RTL code coverage metrics for `neumann_soc`
- [ ] Strengthen SPI and GPIO scoreboards with full data comparison and raise GPIO coverage above 65%
- [ ] Reuse VIP monitors on internal SoC AHB/APB/peripheral interfaces

**FPGA sign-off & archival**
- [x] Disable clock gating (`CLK_GATING=0`) and add Basys 3 constraints
- [x] Synthesize, implement, and program `fpga_top.bit` + `fpga_top.ltx` in Vivado 2024.2
- [x] Load `build/leds` over `COM9` debug UART and verify `uart_rx_IBUF`, `u_soc/u_rst_n_0`, `gpio_oe = ff`, and live Switch-to-LED I/O
- [ ] Archive raw ILA capture (`uart_boot_capture.ila`) and screenshots inside `FPGA_Testing/`

---

## 13. Glossary

| Term | Meaning |
| --- | --- |
| DUT | Design Under Test |
| Lint | Static code analysis without simulation |
| ILA | Integrated Logic Analyzer (on-chip FPGA debug core) |
| Testbench | Simulation environment that drives and checks a DUT |
| Waveform | Time-domain view of digital signal transitions |
| Interrupt | Hardware signal requesting processor attention |
| FPGA | Reprogrammable chip used to validate RTL on real hardware |

---

## Acknowledgement

I thank **Dr. Srinivas Boppu**, Associate Professor, IIT Bhubaneswar, for his guidance and support throughout this winter internship.
