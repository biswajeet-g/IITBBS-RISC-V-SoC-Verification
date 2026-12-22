# IITBBS RISC-V SoC Verification

Winter research internship at **IIT Bhubaneswar** on verifying a RISC-V System-on-Chip, from single blocks up to the FPGA board.

| | |
| --- | --- |
| **Instructor** | Dr. Srinivas Boppu, Associate Professor, IIT Bhubaneswar |
| **Timeline** | 7 December 2026 to 2 January 2027 |
| **Intern** | [biswajeet-g](https://github.com/biswajeet-g) |
| **Target design** | [neumann RISC-V SoC](https://github.com/biswajeet-g/neumann) |

## Contents

1. [The idea in simple words](#1-the-idea-in-simple-words)
2. [The target chip: neumann](#2-the-target-chip-neumann)
3. [Internship roadmap](#3-internship-roadmap)
4. [Verification IPs](#4-verification-ips)
5. [How a UVM testbench works](#5-how-a-uvm-testbench-works)
6. [How to run](#6-how-to-run)
7. [Tools used](#7-tools-used)
8. [Repository layout](#8-repository-layout)
9. [Next steps](#9-next-steps)
10. [Glossary](#10-glossary)

---

## 1. The idea in simple words

A chip cannot be patched easily after it is made, so we test the design on a computer first. This is **verification**.

- **RTL** is the hardware written as code (Verilog or SystemVerilog).
- **SoC** (System-on-Chip) is a processor, memory and peripherals on one chip.
- **RISC-V** is a free, open instruction set: the list of commands a processor understands.
- **VIP** (Verification IP) is a reusable test setup for one interface, such as UART or SPI.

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
| `0x8000_0000` | Instruction RAM |
| `0x8001_0000` | Data RAM |

## 3. Internship roadmap

```mermaid
flowchart LR
    A[1. Study neumann RTL] --> B[2. Block-level VIPs]
    B --> C[3. SoC integration<br/>and testing]
    C --> D[4. FPGA testing]
    style B fill:#ffe8a3,stroke:#b8860b,color:#000
    style C fill:#dbeafe,stroke:#2563eb,color:#000
```

The VIP testbenches are built. Some checks are still open (see below). SoC integration and FPGA testing come next.

## 4. Verification IPs

| Block | What it does | Testbench | Result so far | Still open |
| --- | --- | --- | --- | --- |
| AHB-Lite | Memory slave on the fast bus | UVM | 93.05% total coverage | Save a log showing pass/fail counts; test wait states and error responses |
| APB | Master, slave with 4 registers | Directed + UVM files | Directed test runs 6 transfers correctly in VCS; 63.45% coverage in the saved Questa report | Save a UVM run log |
| UART | 8N1 serial transmit and receive | Self-checking + UVM | Self-checking test passed; 67.9% coverage (UVM run) | Raise coverage |
| GPIO | 32 software-controlled pins | UVM | 0 UVM errors; scoreboard checks only for unknown (X/Z) values | Drive APB to test registers and interrupts |
| SPI | 8-bit serial master | UVM | 36.68% total coverage | Wait for `DONE` between bytes; compare data in the scoreboard |

**Coverage** shows how much of the code or feature list the tests exercised. It does not prove correctness, and the figures above come from different setups, so do not compare them directly.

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

## 5. How a UVM testbench works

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

## 6. How to run

Most VIP folders have a `run.do` script for QuestaSim. Run it from the folder that contains it:

```bash
vsim -c -do run.do
```

The UART VIP also has a Makefile (run from `UART_VIP/`):

```bash
make questa   # QuestaSim
make vcs      # Synopsys VCS
make lint     # SpyGlass lint
```

Each VIP folder has its own details. If a script fails, check the file paths inside it first.

## 7. Tools used

| Tool | Used for |
| --- | --- |
| **QuestaSim** 2023.4_5 | Simulation, waveforms, coverage reports |
| **Synopsys VCS** W-2024.09-SP2-8 | Simulation (APB) |
| **Synopsys Verdi** | Waveform debugging (APB) |
| **GTKWave** | Waveform viewing (APB) |
| **SpyGlass** | Lint: finding risky code without simulating |
| **UVM** | Testbench methodology |
| **VS Code** | Writing code |
| **Git and GitHub** | Version control |

**Planned:** Xilinx Vivado for FPGA testing.

## 8. Repository layout

```text
IITBBS-RISC-V-SoC-Verification/
├── Documentation/     notes and documents
├── Papers/            reference papers
├── rtl/               design source code
├── Verification_IP/   block-level testbenches
├── SoC_Verification/  full-chip tests
├── tests/             test programs and cases
├── Linting/           lint work
├── lintsrtl/          lint-related RTL
├── synth/             synthesis files
├── FPGA_Testing/      board testing
└── github_files/      supporting files
```

## 9. Next steps

**Close the VIP gaps** listed in section 4.

**SoC integration**

- [ ] Compile the full chip with `neumann_soc.f`
- [ ] Run a "hello" program in simulation
- [ ] Reuse VIP monitors to watch buses and pins inside the SoC
- [ ] Test boot modes, interrupts and bus errors

```mermaid
flowchart LR
    V[Block VIPs] -->|reuse monitors and checkers| S[SoC testbench]
    P[C or assembly program] --> S
    S --> F[FPGA board]
```

**FPGA testing**

- [ ] Set `CLK_GATING = 0` for FPGA builds
- [ ] Add clock and pin constraints
- [ ] Synthesise and program the board in Vivado
- [ ] Load programs over the debug UART

neumann already has its own [SoC test suites](https://github.com/biswajeet-g/neumann/tree/main/verification). They are a useful reference for the SoC stage.

## 10. Glossary

| Term | Meaning |
| --- | --- |
| DUT | Design Under Test |
| Lint | Code check without simulation |
| Testbench | Code that tests a design |
| Waveform | Picture of signals over time |
| Interrupt | A signal asking the processor for attention |
| FPGA | A reprogrammable chip used to try designs on real hardware |

## Acknowledgement

I thank **Dr. Srinivas Boppu**, Associate Professor, IIT Bhubaneswar, for his guidance during this internship.
