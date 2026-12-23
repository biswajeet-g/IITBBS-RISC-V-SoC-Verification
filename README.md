# IITBBS RISC-V SoC Verification

Winter research internship at **IIT Bhubaneswar** on verifying a RISC-V System-on-Chip, from single blocks up to the FPGA board.

| | |
| --- | --- |
| **Instructor** | Dr. Srinivas Boppu, Associate Professor, IIT Bhubaneswar |
| **Timeline** | 7th December,2026 to 2nd January,2027 |
| **Intern** | [Biswajeet Ganthia](https://github.com/biswajeet-g), 4th Year, Silicon University |
| **Target design** | [1-TOPS](https://github.com/biswajeet-g/neumann), Silicon University |

## Contents

1. [The idea in simple words](#1-the-idea-in-simple-words)
2. [The target chip: neumann](#2-the-target-chip-neumann)
3. [Internship roadmap](#3-internship-roadmap)
4. [Verification IPs](#4-verification-ips)
5. [SoC-level integration status](#5-soc-level-integration-status)
6. [How a UVM testbench works](#6-how-a-uvm-testbench-works)
7. [How to run](#7-how-to-run)
8. [Tools used](#8-tools-used)
9. [Repository layout](#9-repository-layout)
10. [Next steps](#10-next-steps)
11. [Glossary](#11-glossary)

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
- **Peripherals:** UART, GPIO, two SPI masters (general + boot flash/SDC), timer (CLINT), interrupt controller (PLIC)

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
| `0x0200_0000` | CLINT (Timer / `msip`) |
| `0x0C00_0000` | PLIC (External IRQs) |
| `0x1000_0000` | UART |
| `0x1004_0000` | SPI |
| `0x1006_0000` | GPIO (`gpio_i[31:30]` = boot mode) |
| `0x8000_0000` | Instruction RAM |
| `0x8001_0000` | Data RAM (`+0x0C` = `BOOT_STATUS`, `0xB007_00AA` = OK) |

## 3. Internship roadmap

```mermaid
flowchart LR
    A[1. Study neumann RTL] --> B[2. Block-level VIPs]
    B --> C[3. SoC multi-VIP<br/>integration]
    C --> D[4. Full SoC RTL<br/>& FPGA testing]
    style A fill:#d1fae5,stroke:#059669,color:#000
    style B fill:#d1fae5,stroke:#059669,color:#000
    style C fill:#ffe8a3,stroke:#b8860b,color:#000
    style D fill:#dbeafe,stroke:#2563eb,color:#000
```

All **5 block-level UVM VIPs** are built and integrated into `SoC_Verification` with **0 errors, 0 UVM errors/fatals**, **194/194 PASS** in `SOC_SCB`, and a working coverage merge pipeline. Connecting the full 1-TOPS / `neumann` SoC RTL (`soc_rtl_mode = 1`) and FPGA testing are next.

## 4. Verification IPs

Results below are from the latest integrated QuestaSim 2023.4_5 regression (`SoC_Verification/TestBenches/sim/run.do`, 23 December 2026):

| Block | What it does | Testbench | Scoreboard Result | Functional Coverage | Status / Still Open |
| --- | --- | --- | --- | --- | --- |
| **UART** | 8N1 serial transmit and receive | Self-checking + UVM | TX 20/20, RX 21/21, FAIL = 0 | **100.00%** | Closed all corner bytes (`0x00`, `0xFF`, `0xAA`, `0x55`) |
| **SPI** | 8-bit serial master | UVM | PASS = 15, FAIL = 0 | **100.00%** | All 4 modes + `fast`/`med`/`slow` dividers captured in `spi_monitor` |
| **APB** | Master, slave with 4 registers | Directed + UVM | PASS = 14, FAIL = 0 | **97.50%** | Exercised `0x0C` wait state + `> 0x0C` `PSLVERR`; verify `assert__p_addr_stable` sampling |
| **AHB-Lite** | Memory slave on the fast bus | UVM | PASS = 27, FAIL = 0 | **94.44%** | `.hreadyout(u_ahb_if.hready)` wired and verified |
| **GPIO** | 32 software-controlled pins | UVM | PASS = 28, FAIL = 0 | **58.33%+** | Boot pins `gpio_i[31:30]` (`00`/`01`/`10`/`11`) covered; `cp_pin_oe` / `cp_irq` open until APB writes |

**Coverage** shows how much of the code or feature list the tests exercised. It does not prove correctness, and functional covergroup percentages reflect the bins defined per VIP.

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

## 5. SoC-level integration status

- **Multi-VIP Testbench (`tb_soc_top.sv`):** All 5 VIPs instantiated and connected cleanly with `uart_top #(.CLKS_PER_BIT(16))` matched to `u_uart_cfg.clks_per_bit = 16` and AHB `.hreadyout(u_ahb_if.hready)` wired.
- **SoC Scoreboard (`SOC_SCB`):** **194 PASS, 0 FAIL** (AHB: 27, APB: 42, GPIO: 28, SPI: 15, UART TX: 20, UART RX: 21).
- **Coverage Pipeline (`Coverage/merge_cov.do`):** Merges `soc_cov.ucdb` with all 5 VIP UCDBs into `merged_soc.ucdb` and generates HTML reports (`merged_cov_html/`).
- **Clean Git Tracking:** `.gitignore` configured to exclude large simulation artifacts (`*.wlf`, `work/`, `*.ucdb`, `*_html/`, `transcript`).

## 6. How a UVM testbench works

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

## 7. How to run

### SoC-level multi-VIP simulation

```bash
cd SoC_Verification/TestBenches/sim
vsim -c -do run.do
```

### Merge coverage and generate HTML report

```bash
cd ../../Coverage
vsim -c -do merge_cov.do
vcover report -summary merged_soc.ucdb
```

### Standalone VIPs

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

## 8. Tools used

| Tool | Used for |
| --- | --- |
| **QuestaSim** 2023.4_5 | Simulation, waveforms, UVM regressions, coverage merge & HTML reports |
| **Synopsys VCS** W-2024.09-SP2-8 | Simulation (APB) |
| **Synopsys Verdi** | Waveform debugging (APB) |
| **GTKWave** | Waveform viewing (APB) |
| **SpyGlass** | Lint: finding risky code without simulating |
| **UVM** (1.1d) | Testbench methodology |
| **VS Code** | Writing code |
| **Git and GitHub** | Version control |

**Planned:** Xilinx Vivado 2024.2 for FPGA testing.

## 9. Repository layout

```text
IITBBS-RISC-V-SoC-Verification/
├── Documentation/     notes and documents
├── Papers/            reference papers
├── rtl/               design source code
├── Verification_IP/   block-level UVM testbenches (AHB-Lite, APB, GPIO, SPI, UART)
├── SoC_Verification/  integrated multi-VIP testbench, SoC scoreboard, coverage merge scripts
├── tests/             test programs and cases
├── Linting/           lint work
├── lintsrtl/          lint-related RTL
├── synth/             synthesis files
├── FPGA_Testing/      board testing
└── github_files/      supporting files
```

## 10. Next steps

**Completed milestones**

- [x] Build and verify all 5 block-level VIPs (AHB-Lite, APB, GPIO, SPI, UART)
- [x] Integrate all 5 VIPs into `SoC_Verification` with `SOC_SCB` (194 PASS, 0 FAIL, 0 UVM errors)
- [x] Close UART (100.00%) and SPI (100.00%) functional coverage bins
- [x] Set up `merge_cov.do` UCDB/HTML coverage pipeline and clean `.gitignore`

**Full SoC RTL integration**

- [ ] Instantiate the full 1-TOPS / `neumann` SoC RTL in `tb_soc_top.sv`
- [ ] Switch `soc_rtl_mode = 1` in `soc_base_test.sv` (AHB & APB as `UVM_PASSIVE` monitors; GPIO/SPI/UART active)
- [ ] Verify boot modes (`gpio_i[31:30]`: `00` SDC flash, `01` direct, `1x` debug) and observe `BOOT_OK (0xB007_00AA)` at D-RAM `0x8001_000C`
- [ ] Close remaining GPIO coverage bins (`cp_pin_oe`, `cp_irq`, `cross_oe_irq`)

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

**Longer-term (per 1-TOPS datasheet)**

- [ ] Real SD-card boot in SPI mode (`CMD0`, `CMD8`, `ACMD41`, `CMD17`)
- [ ] Gate-level simulation (synthesized netlist + SDF)
- [ ] SDC board timing / 50 MHz check

neumann already has its own [SoC test suites](https://github.com/biswajeet-g/neumann/tree/main/verification). They are a useful reference for the SoC stage.

## 11. Glossary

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
