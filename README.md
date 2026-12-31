# IITBBS RISC-V SoC Verification

Winter research internship at **IIT Bhubaneswar** on verifying a RISC-V System-on-Chip, from single blocks up to the FPGA board.

| | |
| --- | --- |
| **Instructor** | Dr. Srinivas Boppu, Associate Professor, IIT Bhubaneswar |
| **Timeline** | 7th December 2026 to 2nd January 2027 |
| **Intern** | [Biswajeet Ganthia](https://github.com/biswajeet-g), 4th Year, B.Tech ECE, Silicon University |
| **Target design** | [neumann RISC-V SoC](https://github.com/biswajeet-g/neumann) (`neumann_soc`, RV32IC + Zicsr) |
| **Last updated** | 31st December 2026 |

---
## Contents

1. [The idea in simple words](#1-the-idea-in-simple-words)
2. [The target chip: neumann](#2-the-target-chip-neumann)
3. [Internship roadmap](#3-internship-roadmap)
4. [Verification IPs](#4-verification-ips)
5. [SoC-level verification](#5-soc-level-verification)
6. [FPGA bring-up & bootflow testing (Basys 3)](#6-fpga-bring-up--bootflow-testing-basys-3)
7. [How a UVM testbench works](#7-how-a-uvm-testbench-works)
8. [How to run](#8-how-to-run)
9. [Tools used](#9-tools-used)
10. [Repository layout](#10-repository-layout)
11. [Next steps](#11-next-steps)
12. [Glossary](#12-glossary)

---

## 1. The idea in simple words

A chip cannot be patched easily after it is made, so we test the design on a computer first. This is **verification**.

- **RTL** is the hardware written as code (Verilog or SystemVerilog).
- **SoC** (System-on-Chip) is a processor, memory and peripherals on one chip.
- **RISC-V** is a free, open instruction set: the list of commands a processor understands.
- **VIP** (Verification IP) is a reusable test setup for one interface, such as UART or SPI.
- **Bootflow** is the wake-up sequence the chip follows after reset (`BTNC`) to load a program into memory, verify it (if booting from flash), and start executing it.

```mermaid
flowchart LR
    T[Testbench<br/>sends inputs] --> D[Design under test]
    D --> C[Checker<br/>compares with expected]
    C --> R[PASS or FAIL]

```

## 2. The target chip: neumann

neumann is a small, low-power RISC-V microcontroller. The repository linked above is a fork of [pratyush21-ux/neumann](https://github.com/pratyush21-ux/neumann).

- **Core:** RV32IC + Zicsr, 2-stage pipeline
- **Memory:** 4 KB boot ROM, 16 KB instruction RAM, 8 KB data RAM
- **Buses:** AHB-Lite (fast) and APB (slow, simple)
- **Peripherals:** UART, GPIO, two SPI masters, timer (CLINT), interrupt controller (PLIC)

```mermaid
flowchart TB
    PC[Host PC] -->|UART| DBG[UART debug unit]
    CORE[RISC-V core] --> EBU[Bus unit]
    DBG --> EBU
    DBG --> CORE
    EBU -->|AHB-Lite| MEM[ROM and RAMs]
    EBU -->|AHB-Lite| BR[AHB to APB bridge]
    BR -->|APB| P[UART, GPIO, SPI, SDC, CLINT, PLIC]
```

**AHB vs APB:** AHB-Lite is like a highway (pipelined, for the processor and memory). APB is like a side street (two or more clocks per transfer, for peripherals). The bridge connects them.

| Address | Block |
| --- | --- |
| `0x0000_1000` | Boot ROM |
| `0x1000_0000` | UART |
| `0x1004_0000` | SPI |
| `0x1006_0000` | GPIO |
| `0x8000_0000` | Instruction RAM (`0x8000_0080+` user code) |
| `0x8001_0000` | Data RAM (`0x8001_0004` Boot Mailbox, `0x8001_000C` Boot Status, `0x8001_0040+` user data) |

## 3. Internship roadmap

```mermaid
flowchart LR
    A[1. Study neumann RTL] --> B[2. Block-level VIPs]
    B --> C[3. SoC integration<br/>and testing]
    C --> D[4. FPGA testing<br/>Basys 3]
    style A fill:#d1fae5,stroke:#059669,color:#000
    style B fill:#d1fae5,stroke:#059669,color:#000
    style C fill:#ffe8a3,stroke:#b8860b,color:#000
    style D fill:#d1fae5,stroke:#059669,color:#000
```

| Stage | Status on 31 December 2026 |
| --- | --- |
| Block-level VIPs | Built and run together in one UVM testbench (194 PASS, 0 FAIL); some checkers still need to be stronger |
| SoC-level testing | Full neumann RTL simulated in VCS; instruction and random tests pass; results of the other suites still to be recorded |
| FPGA testing (Basys 3) | **Synthesised & programmed in Vivado 2024.2**; UART debug bootflow verified live over `COM9` (`build/leds`, `5+7`, `LCM`, `GCD`); Vivado ILA waveforms saved; onboard QSPI flash (`STARTUPE2`) prepared |

## 4. Verification IPs

All five VIPs run together in [`SoC_Verification`](SoC_Verification). This testbench drives the **standalone block designs** in `Verification_IP`, not the neumann chip. Its [QuestaSim log](SoC_Verification/TestBenches/sim/transcript) (23 December 2026) shows **194 PASS, 0 FAIL**, 0 UVM errors and 0 UVM fatals.

| Block | What it does | Transactions observed | Functional coverage | Still open |
| --- | --- | --- | --- | --- |
| AHB-Lite | Memory slave on the fast bus | 27 | 94.44% | Test wait states and error responses |
| APB | Master, slave with 4 registers | 42 | 97.50% | Close the remaining bins |
| UART | 8N1 serial transmit and receive | 82 (TX 20 in, 20 out; RX 21 in, 21 out) | 100.00% | Keep in regression |
| GPIO | 32 software-controlled pins | 28 | 65.00% | Scoreboard checks only for unknown (X/Z) values; drive APB to test registers and interrupts |
| SPI | 8-bit serial master | 15 | 100.00% | Scoreboard checks only `PSLVERR`; compare the data |

**Coverage** shows how much of a feature list the tests exercised. It does not prove correctness. The figures are those printed by each VIP in the log above; the [merged coverage report](SoC_Verification/Coverage/cvg_misses.txt) counts differently and shows lower values.

### Protocols at a glance

| Protocol | Wires | Key idea |
| --- | --- | --- |
| **UART** | TX, RX | No shared clock; both sides agree on a speed (baud rate) |
| **SPI** | SCLK, MOSI, MISO, CS | Master gives the clock; data moves both ways together |
| **GPIO** | 1 per pin | Software sets or reads each pin |
| **APB** | PSEL, PENABLE, PADDR, data | SETUP step, then ACCESS step |
| **AHB-Lite** | HADDR, HTRANS, data | Next address is sent while current data moves |

```mermaid
sequenceDiagram
    participant M as APB master
    participant S as APB slave
    M->>S: SETUP: PSEL=1, address, PENABLE=0
    M->>S: ACCESS: PENABLE=1
    S-->>M: PREADY=1, transfer done
```

A UART frame: `idle (1) → start bit (0) → 8 data bits, lowest first → stop bit (1)`

## 5. SoC-level verification

Here the complete neumann RTL (`neumann_soc.f`) is simulated in **Synopsys VCS**. A program runs on the RISC-V core, and the testbench compares what it writes to memory with a known answer. The testbenches, programs and answers come from neumann's [`verification/soc_level`](https://github.com/biswajeet-g/neumann/tree/main/verification/soc_level).

```mermaid
flowchart LR
    P[Test program] -->|load| SOC[neumann SoC RTL]
    SOC -->|result in data RAM| CMP{Same as<br/>expected?}
    REF[Reference answers] --> CMP
    CMP --> R[PASS or FAIL]
```

### Results

Checked by comparing the signature files in [`vcs_work`](https://github.com/biswajeet-g/neumann/tree/main/vcs_work) with the reference answers (28 December 2026).

| Suite | What it checks | Clock gating on | Clock gating off |
| --- | --- | --- | --- |
| `Test_arch` | Official RISC-V architecture tests | **65 / 65 pass** | **58 / 58 pass** (7 large tests not recorded) |
| `Test_random` | 100 random programs against the Spike simulator | **100 / 100 pass** | **100 / 100 pass** |

`C-cebreak-01` is skipped by the suite, because on this core `EBREAK` enters debug mode.

These suites also have VCS simulators built in `vcs_work`, but their pass/fail logs are not committed yet:

| Suite | What it checks |
| --- | --- |
| `Test_hello` | Smallest program: add two numbers |
| `Test_bus` | Bus errors, misaligned accesses, three bus masters, debug commands |
| `Test_periph_irq` | Interrupts, UART, SPI, GPIO, registers, memories, FreeRTOS |
| `Test_via_sdc` | Boot from SPI flash, including bad images (`magic = 0x4D55454E`) |
| `Test_boot_programs` | Six programs booted from flash and over the debug UART |

Waveforms were saved for `Test_hello` and `Test_bus`, and the bus test was opened in Verdi ([`verdiLog`](https://github.com/biswajeet-g/neumann/tree/main/verdiLog)).

## 6. FPGA bring-up & bootflow testing (Basys 3)

The `neumann` SoC was synthesised, implemented, and programmed onto a **Digilent Basys 3 (Artix-7 `xc7a35t`)** board using **Xilinx Vivado 2024.2** (`neumann_basys3_1.xpr`).

### Bootflow Modes

Right after reset (`BTNC`), the Boot ROM reads `gpio_i[31:30]` (mapped to switches `SW15` and `SW14`) to select the bootflow:

| Mode | `SW15`, `SW14` | Description | Status on Basys 3 |
| --- | --- | --- | --- |
| **UART Debug Boot** | `10` (`SW15` UP, `SW14` DOWN) | Host PC loads programs over `COM9` (`115200` baud) using `pyserial` / `run_fpga.py` | **Verified live on hardware** |
| **SPI Flash Boot** | `00` (both DOWN) | Autonomous cold boot from onboard QSPI flash; validates 8-word header (`magic = 0x4D55454E`) and writes `0xb00700aa` to `BOOT_STATUS` (`0x8001000C`) | `STARTUPE2` & `.xdc` constraints prepared |

### UART Debug Protocol (`COM9`, 115200 baud)

| Command | Action | Response |
| --- | --- | --- |
| `0x41` | Write 32-bit word (`<BII`) | `'90'` (ACK) or `'91'` (AHB bus error NACK) |
| `0x40` | Read 32-bit word (`<BI`) | 4-byte little-endian data |
| `0x01` / `0x02` / `0x04` | Core `HALT` / `RESUME` / `STATUS` | Status / ACK |

### Verified Programs on Basys 3 (via UART Debug Boot)

All raw RV32I machine-code programs were loaded into IRAM (`0x80000080+`), executed using pure RV32I instructions (using hardwired register `x0 = 0`, no hardware multiply/divide), and read back from the **Boot Mailbox** (`0x80010004`). Pressing `BTNC` returns the Boot ROM to its UART polling loop between runs.

| Program | Algorithm (Pure RV32I) | Mailbox (`0x80010004`) | Result |
| --- | --- | --- | --- |
| `build/leds` | Compiled C program toggling LEDs from `SW0–SW7` | — | Verified live on board |
| **Addition** (`5 + 7`) | Single `add` instruction | `0xc` | **12 (PASS)** |
| **LCM** (`12, 18`) | Repeated addition (increment smaller running multiple) | `0x24` | **36 (PASS)** |
| **GCD** (`48, 18`) | Subtraction-based Euclidean algorithm | `0x6` | **6 (PASS)** |

### Live Hardware Debug (Vivado ILA `hw_ila_1`)

- Connected to `hw_ila_1` (`u_ila_0`) in Vivado 2024.2 Hardware Manager alongside Python on `COM9`.
- Confirmed `uart_rx_IBUF` and `uart_tx_OBUF` idle high (`1`) and listed all available probes (`led_OBUF`, `sw_IBUF`, `sw_boot_IBUF`, `u_soc/u_rst_n_0`, `gpio_oe`, `uart_rx_IBUF`, `uart_tx_OBUF`).
- Exported captured hardware waveforms to `D:/TOPS/neumann/verification/soc_level/Test_fpga/uart_boot_capture.ila` and `uart_boot_capture.csv`.

## 7. How a UVM testbench works

**UVM** (Universal Verification Methodology) is a standard way to organise a testbench into parts with one job each.

```mermaid
flowchart LR
    SEQ[Sequence<br/>what to send] --> SQR[Sequencer]
    SQR --> DRV[Driver<br/>wiggles pins]
    DRV --> IF[Interface]
    IF <--> DUT[Design under test]
    IF --> MON[Monitor<br/>watches pins]
    MON --> SCB[Scoreboard<br/>checks results]
    MON --> COV[Coverage<br/>records what was tested]
```

## 8. How to run

### All five VIPs together (QuestaSim)

```bash
cd SoC_Verification/TestBenches/sim
vsim -c -do run.do
```

### One VIP

Most VIP folders have a `run.do` script. Run it from the folder that contains it:

```bash
vsim -c -do run.do
```

The UART VIP also has a Makefile (run from `Verification_IP/UART_VIP/`):

```bash
make questa   # QuestaSim
make vcs      # Synopsys VCS
make lint     # SpyGlass lint
```

### neumann SoC architecture tests (VCS)

Run from the root of the [neumann repository](https://github.com/biswajeet-g/neumann):

```bash
# 1. make the program images
python3 verification/soc_level/Test_arch/build.py

# 2. compile the simulator for the chip's normal memory map
vcs -full64 -sverilog -timescale=1ns/1ps -f neumann_soc.f \
    verification/soc_level/Test_arch/tb/tb_arch.sv -top tb_arch \
    -Mdir=vcs_work/csrc_arch -o vcs_work/simv_arch

# 3. compile a second one, with more instruction RAM, for the large tests
vcs -full64 -sverilog -timescale=1ns/1ps \
    +incdir+verification/soc_level/Test_arch/config_big -f neumann_soc.f \
    verification/soc_level/Test_arch/tb/tb_arch.sv -top tb_arch \
    -pvalue+tb_arch.IRAM_PHYS=2097151 \
    -Mdir=vcs_work/csrc_arch_big -o vcs_work/simv_arch_big

# 4. run all tests and compare the results
python3 verification/soc_level/Test_arch/run_vcs_arch.py
```

### FPGA UART debug boot (Basys 3, `COM9`)

```bash
cd verification/soc_level/Test_fpga
python run_fpga.py --port COM9 --load build/leds
```

Or interactively in Python (`pyserial`):

```python
import serial, struct
s = serial.Serial("COM9", 115200, timeout=2)
def wr(addr, data): s.write(struct.pack("<BII", 0x41, addr, data)); return s.read(1).hex()
def rd(addr): s.write(struct.pack("<BI", 0x40, addr)); return hex(int.from_bytes(s.read(4), "little"))

wr(0x80010040, 0)   # returns '90' (ACK)
rd(0x80010004)      # read Boot Mailbox result

### Autonomous QSPI Flash Cold Boot (`SW15=0, SW14=0`) — Verified

The `neumann` RV32IC SoC autonomously boots from the Digilent Basys 3 onboard QSPI flash (**Spansion `s25fl032p-spi-x1_x2_x4`**) with zero manual UART loading.

- **Hardware Integration (`fpga_top.sv` & `basys3.xdc`):**
  - Instantiated Xilinx `STARTUPE2` primitive inside `fpga_top.sv` to route `sdc_sck` internally to the dedicated flash clock (`CCLK`) via `.USRCCLKO`.
  - Mapped `sdc_cs_n`, `sdc_mosi`, and `sdc_miso` to Basys 3 pins `K19`, `D18`, and `D19` (`LVCMOS33`).
  - Rebuilt bitstream cleanly in Vivado 2024.2 (`write_bitstream Complete`, **WNS = +1.808 ns**, **WHS = +0.036 ns**, **WPWS = +4.500 ns**, 0 failing endpoints).

- **Flash Image Preparation:**
  - Converted byte-wide `Test_via_sdc/prebuilt/flash_gcd.hex` to raw binary `flash_gcd.bin` (**756 bytes**).
  - Verified Boot ROM magic header: `0x4d55454e` (`b'NEUM'`).
  - Programmed `flash_gcd.bin` into the onboard `s25fl032p` QSPI flash using Vivado Hardware Manager (`Program/Verify Operation successful`).

- **Live Hardware Verification (`COM9`, 115200 baud):**
  With `SW15 = DOWN`, `SW14 = DOWN` (`gpio_i[31:30] = 00`) and pressing `BTNC`:
  | Address | Expected | Observed | Meaning |
  |---|---|---|---|
  | `0x8001000C` | `0xb00700aa` | `0xb00700aa` | `BOOT_STATUS = PASS` (Boot ROM validated header/length/checksum and loaded image) |
  | `0x80010000` | `0xc0de0001` | `0xc0de0001` | `gcd.c` execution completed cleanly |
  | `0x80011000` | `Test_via_sdc/golden/gcd.golden` | **32/32 exact match (`True`)** | All 32 RV32I Stein GCD results verified bit-for-bit on silicon |

## 9. Tools used

| Tool | Used for |
| --- | --- |
| **QuestaSim** 2023.4_5 | Simulation, waveforms, coverage reports |
| **Synopsys VCS** W-2024.09-SP2-8 | Simulation (APB, neumann SoC) |
| **Synopsys Verdi** | Waveform debugging (APB, neumann SoC) |
| **Xilinx Vivado** 2024.2 | Basys 3 synthesis, implementation, bitstream, ILA (`hw_ila_1`) |
| **Python 3.13 + `pyserial`** | Host UART debug loader (`COM9`, `run_fpga.py`) |
| **GTKWave** | Waveform viewing (APB) |
| **SpyGlass** | Lint: finding risky code without simulating |
| **UVM** | Testbench methodology |
| **VS Code** | Writing code & serial terminal |
| **Git and GitHub** | Version control |

## 10. Repository layout

```text
IITBBS-RISC-V-SoC-Verification/
├── Documentation/     notes and documents
├── Papers/            reference papers
├── rtl/               design source code
├── Verification_IP/   block-level testbenches
├── SoC_Verification/  all five VIPs together, scoreboard, coverage
├── tests/             test programs and cases
├── Linting/           lint work
├── lintsrtl/          lint-related RTL
├── synth/             synthesis files
├── FPGA_Testing/      board testing
└── github_files/      supporting files
```

## 11. Next steps

**Finish SoC-level testing**

- [x] Compile the full chip with `neumann_soc.f` in VCS
- [x] Pass the architecture tests (clock gating on)
- [x] Pass the 100 random programs (clock gating on and off)
- [ ] Record the 7 large architecture tests with clock gating off
- [ ] Save pass/fail logs for the hello, bus, peripheral and boot suites
- [ ] Collect code coverage on the neumann RTL
- [ ] Reuse VIP monitors to watch buses and pins inside the SoC

**Strengthen the VIPs**

- [x] Run all five VIPs together (194 PASS, 0 FAIL)
- [ ] Compare data in the SPI and GPIO scoreboards
- [ ] Raise GPIO coverage

```mermaid
flowchart LR
    V[Block VIPs] -->|reuse monitors and checkers| S[SoC testbench]
    P[C or assembly program] --> S
    S --> F[FPGA board]
```

**FPGA testing (Basys 3)**

- [x] Synthesise and program the board in Vivado 2024.2
- [x] Load and run programs over the debug UART (`COM9`: `build/leds`, `5+7`, `LCM`, `GCD`)
- [x] Capture and export Vivado ILA waveforms (`uart_boot_capture.ila` & `.csv`)
- [ ] Wire `STARTUPE2` in `fpga_top.sv` and add onboard QSPI `.xdc` constraints (`K19`, `D18`, `D19`)
- [ ] Flash `flash_gcd.hex` (`.bin`) to onboard QSPI flash and verify autonomous cold boot (`BOOT_STATUS == 0xb00700aa`)

## 12. Glossary

| Term | Meaning |
| --- | --- |
| DUT | Design Under Test |
| Lint | Code check without simulation |
| Testbench | Code that tests a design |
| Waveform | Picture of signals over time |
| Interrupt | A signal asking the processor for attention |
| FPGA | A reprogrammable chip used to try designs on real hardware |
| Bootflow | Sequence after reset to load, check, and start running a program |
| ILA | Integrated Logic Analyzer — live signal capture inside the FPGA |

## Acknowledgement
I thank **Dr. Srinivas Boppu**, Associate Professor, IIT Bhubaneswar, for his guidance and support throughout this winter internship.
