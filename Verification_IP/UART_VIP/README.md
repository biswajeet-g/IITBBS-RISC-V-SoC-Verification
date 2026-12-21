# UART - a beginner-friendly RTL + testbench

A complete, small, **8N1 UART** (transmitter + receiver) written in plain Verilog,
with a **self-checking SystemVerilog testbench**. It is meant to be your *first
Verification IP (VIP)* exercise: small enough to understand every line, but it
already contains the four ingredients of every real VIP - **driver, monitor,
scoreboard, assertions**.

> **UART in one sentence:** two devices talk by sending bytes, one bit at a time,
> over a single wire (one wire per direction) - with **no shared clock**.

---

## Table of contents

1. [What is a UART? (in simple words)](#1-what-is-a-uart-in-simple-words)
2. [The frame: what travels on the wire](#2-the-frame-what-travels-on-the-wire)
3. [Baud rate and `CLKS_PER_BIT`](#3-baud-rate-and-clks_per_bit)
4. [The big picture (block diagram)](#4-the-big-picture-block-diagram)
5. [Transmitter (`uart_tx.v`) explained](#5-transmitter-uart_txv-explained)
6. [Receiver (`uart_rx.v`) explained](#6-receiver-uart_rxv-explained)
7. [Ports](#7-ports)
8. [The testbench explained](#8-the-testbench-explained)
9. [Folder layout](#9-folder-layout)
10. [How to run](#10-how-to-run)
11. [How to read the waveforms](#11-how-to-read-the-waveforms)
12. [Lint with SpyGlass](#12-lint-with-spyglass)
13. [Common beginner mistakes](#13-common-beginner-mistakes)
14. [Exercises](#14-exercises)
15. [How this connects to the neumann SoC](#15-how-this-connects-to-the-neumann-soc)
16. [Glossary](#16-glossary)

---

## 1. What is a UART? (in simple words)

Imagine two people talking over a walkie-talkie, but **they have no clock on the wall to
agree on timing**. They agree beforehand: *"I will speak one letter every second."*
That agreement is the **baud rate**.

* The **transmitter (TX)** takes a byte (8 bits) from the chip and "speaks" it out,
  one bit after another, on one wire.
* The **receiver (RX)** listens on a wire, notices *"someone started talking"*, and
  collects the bits back into a byte.

UART = **U**niversal **A**synchronous **R**eceiver **T**ransmitter.
*Asynchronous* means: **no clock wire** between the two sides. Each side only has
its own clock and the promise "we both use the same speed".

Typical wiring between two devices (note the **crossover**):

```text
   Device A                         Device B
  +---------+                      +---------+
  |     TX  |--------------------->|  RX     |
  |         |                      |         |
  |     RX  |<---------------------|  TX     |
  |     GND |----------------------| GND     |
  +---------+                      +---------+
```

A's TX goes to B's RX, and B's TX goes to A's RX. Because there are two separate
wires, both can talk **at the same time** (this is called *full duplex*).

---

## 2. The frame: what travels on the wire

The wire is **HIGH (1) when nothing is happening** (idle). One byte is sent as a *frame*:

| Part       | Value             | Why                                                       |
| ---------- | ----------------- | --------------------------------------------------------- |
| Start bit  | always `0`        | the falling edge says "attention, a byte is coming!"      |
| 8 data bits| the byte, **LSB first** | least-significant bit is sent first                 |
| Stop bit   | always `1`        | puts the line back to idle, so the next start is visible  |

This is called **8N1** = **8** data bits, **N**o parity, **1** stop bit.
One byte costs **10 bits** on the wire (1 + 8 + 1).

Example: sending the letter **`A`** = `0x41` = `0100_0001` in binary.
LSB first means the receiver sees the bits in this order: `1 0 0 0 0 0 1 0`.

```text
 idle START   b0    b1    b2    b3    b4    b5    b6    b7   STOP  idle
  1     0     1     0     0     0     0     0     1     0     1     1
------|     |-----|                             |-----|     |-----------
      |-----|     |-----------------------------|     |-----|
```

Each slot above lasts exactly **one bit time**. Read it from left to right.

> **Easy mistake to avoid:** the *first* data bit on the wire is bit 0 (the LSB), not
> bit 7. The testbench sends `0x01` and `0x80` on purpose to catch a reversed bit order.

---

## 3. Baud rate and `CLKS_PER_BIT`

**Baud rate** = bits per second on the wire. Common value: **115200**.

Our hardware only knows its own clock (say 100 MHz). So to make one bit last the right
time, we simply **count clock cycles**:

```text
                clock frequency
CLKS_PER_BIT = ------------------
                  baud rate
```

| Clock    | Baud   | `CLKS_PER_BIT` | Real baud you get |
| -------- | ------ | -------------- | ----------------- |
| 100 MHz  | 115200 | **868**        | 115207 (0.006 % off) |
| 50 MHz   | 115200 | 434            | 115207            |
| 50 MHz   | 9600   | 5208           | 9600.6            |
| 100 MHz  | 921600 | 109            | 917431 (0.4 % off) |

`CLKS_PER_BIT` is a **parameter**, so you change the speed without touching the code.
At 115200 baud one byte (10 bits) takes about **86.8 us**, so you can send at most about
11,500 bytes per second.

The two sides do not have to be *exactly* equal. Because the receiver samples in the middle
of each bit, a mismatch of a few percent between the two clocks is still fine.

---

## 4. The big picture (block diagram)

```text
                           +-------------------- uart_top ---------------------+
                           |                                                   |
  "I have a byte"  ------->| tx_valid_i                                        |
  the byte         ------->| tx_data_i[7:0]     +-------------------+          |
  "I'm idle, go"   <-------| tx_ready_o         |                   |          |
  "frame finished" <-------| tx_done_o          |      uart_tx      |--------->|---> uart_tx_o
                           |                    |   (byte -> bits)  |          |     (wire to the
                           |                    +-------------------+          |      other device)
                           |                                                   |
                           |                    +-------------------+          |
  the byte         <-------| rx_data_o[7:0]     |                   |          |
  "new byte!"      <-------| rx_valid_o         |      uart_rx      |<---------|<--- uart_rx_i
  "bad stop bit"   <-------| rx_frame_err_o     |   (bits -> byte)  |          |     (wire from the
                           |                    +-------------------+          |      other device)
                           |                                                   |
                           |   clk_i, rst_ni go to both blocks                 |
                           +---------------------------------------------------+

   <-- parallel side (8 bits at once)                serial side (1 bit at a time) -->
```

* **Left side (parallel):** the rest of your chip talks to the UART with whole bytes.
* **Right side (serial):** the two physical wires.
* `uart_tx` is a **parallel-to-serial** converter. `uart_rx` is a **serial-to-parallel** converter.
* The two halves share nothing except the clock and reset. They never interfere.

---

## 5. Transmitter (`uart_tx.v`) explained

### What is inside

```text
                  +------------------------ uart_tx ------------------------+
 tx_valid_i ----->|                                                         |
 tx_data_i  ----->|--> [ shreg_q ]  8-bit shift register (holds your byte)  |
                  |         |                                               |
                  |         v  shifts right by 1 after every bit            |
                  |   +-----------+      +---------------+                  |
                  |   |  FSM      |----->| tx_o  (1 flop)|----------------->|--> tx_o
                  |   | state_q   |      +---------------+                  |
                  |   +-----------+                                         |
                  |     ^       ^                                           |
                  |     |       +-- bit_idx_q : "which of the 8 bits?"      |
                  |     +---------- clk_cnt_q : "how long have I held this  |
                  |                             bit?" counts 0..CLKS_PER_BIT-1
                  +---------------------------------------------------------+
```

Three small helpers and one controller:

| Piece        | Job                                                                      |
| ------------ | ------------------------------------------------------------------------ |
| `shreg_q`    | stores the byte; the bit to send is always `shreg_q[0]`, then it shifts   |
| `clk_cnt_q`  | counts clock cycles so each bit lasts `CLKS_PER_BIT` clocks               |
| `bit_idx_q`  | counts the 8 data bits                                                    |
| `state_q`    | the FSM (finite state machine) that decides what to do next              |

### The state machine

```mermaid
stateDiagram-v2
    [*] --> IDLE
    IDLE --> START : tx_valid_i = 1
    START --> DATA : one bit time is over
    DATA --> DATA : one bit time is over and bits are left
    DATA --> STOP : 8th bit is over
    STOP --> IDLE : one bit time is over
```

| State   | `tx_o` shows | Stays here for      | Then goes to           |
| ------- | ------------ | ------------------- | ---------------------- |
| `IDLE`  | `1`          | until `tx_valid_i`  | `START`                |
| `START` | `0`          | 1 bit time          | `DATA`                 |
| `DATA`  | the data bit | 8 bit times         | `STOP`                 |
| `STOP`  | `1`          | 1 bit time          | `IDLE` (+ `tx_done_o`) |

### Walk-through: sending `0x41` with `CLKS_PER_BIT = 16`

1. The rest of the chip puts `0x41` on `tx_data_i` and sets `tx_valid_i = 1`
   while `tx_ready_o = 1`. On the next clock edge the UART **accepts** the byte
   (the "handshake": *valid* meets *ready*).
2. `shreg_q` stores `0x41`. `tx_o` drops to `0` - the **start bit** has begun.
   `tx_ready_o` goes low ("busy").
3. After 16 clocks the start bit is over. `tx_o` becomes `shreg_q[0]` = `1` (bit 0).
   The register shifts right so bit 1 is now at `shreg_q[0]`.
4. Every 16 clocks the same thing happens for bits 1..7 (`bit_idx_q` counts them).
5. After bit 7, `tx_o` goes to `1` - the **stop bit**. After 16 more clocks the FSM
   returns to `IDLE`, `tx_done_o` pulses for one clock, and `tx_ready_o` is `1` again.

Total: `16 x 10 = 160` clock cycles for one byte.

> Between two back-to-back bytes there is one extra idle clock (the FSM passes
> through `IDLE` for one cycle). That is perfectly legal for a UART: a longer stop bit is allowed.

---

## 6. Receiver (`uart_rx.v`) explained

The receiver is harder than the transmitter: it does not know **when** a byte will start,
and its clock is **not synchronised** with the sender.

### What is inside

```text
                +--------------------------- uart_rx ----------------------------+
                |                                                                |
  rx_i -------->| [meta_q] -> [sync_q] -> [prev_q]     3 flip-flops in a row     |
 (async!)       |  (settle)    (safe)     (1 clk ago)                            |
                |                 |           |                                  |
                |                 +--> start_edge = prev_q & ~sync_q             |
                |                 |           (a 1 -> 0 change = start bit!)     |
                |                 v                                              |
                |      +------------------+     [shreg_q] 8-bit shift register   |
                |      |  FSM  state_q    |---> fills up, one bit per bit time   |
                |      |  clk_cnt_q       |                                      |
                |      |  bit_idx_q       |---> rx_data_o  (the byte)            |
                |      +------------------+---> rx_valid_o  (pulse: new byte)    |
                |                         +---> rx_frame_err_o (pulse: bad stop) |
                +----------------------------------------------------------------+
```

### Trick 1 - the 2-flop synchroniser (`meta_q`, `sync_q`)

`rx_i` comes from *outside* and can change at any moment - even exactly when our clock edge
arrives. A flip-flop that samples a changing signal can get stuck for a moment between 0 and 1
(**metastability**). Passing the signal through **two** flip-flops gives the first one time
to settle, so the second one (`sync_q`) is clean. Everything inside the receiver uses
`sync_q`, never `rx_i` directly. (This is the simplest **clock-domain crossing (CDC)** fix.
SpyGlass CDC checks look for exactly this.)

### Trick 2 - look at the middle of each bit

```text
  idle   START     b0      b1      b2      b3      b4      b5      b6      b7     STOP    idle
   1       0       1       0       0       0       0       0       1       0       1       1
--------|       |-------|                                       |-------|       |---------------
        |-------|       |---------------------------------------|       |-------|
            ^       ^       ^       ^       ^       ^       ^       ^       ^       ^
```

Each `^` is a moment where the receiver looks at the line.

* **START slot:** the receiver detects the falling edge, waits **half a bit**, and checks the
  line is *still 0*. If the line already went back to 1, it was only a **glitch (noise)**, so the
  receiver returns to idle and ignores it.
* **Data slots:** from the middle of the start bit it waits **one full bit time** - that
  lands in the **middle of bit 0**. It keeps sampling every bit time: bit 1, bit 2, ... bit 7.
  New bits enter the shift register from the top (`{rx_sync_q, shreg_q[7:1]}`), so after 8 shifts
  the first bit received (the LSB) sits in `shreg_q[0]`.
* **STOP slot:** the receiver looks at the middle of the stop bit.
  * It is `1` -> good frame -> `rx_data_o` gets the byte and `rx_valid_o` pulses.
  * It is `0` -> **framing error** -> `rx_frame_err_o` pulses and the byte is thrown away.

The receiver goes back to `IDLE` right at the *middle* of the stop bit, so it is ready in time
even if the next start bit follows immediately.

### The state machine

```mermaid
stateDiagram-v2
    [*] --> IDLE
    IDLE --> START : falling edge on rx
    START --> IDLE : line is 1 again at half a bit so it was a glitch
    START --> DATA : line still 0 at half a bit
    DATA --> DATA : sample one bit every bit time
    DATA --> STOP : 8 bits collected
    STOP --> IDLE : sample the stop bit
```

### Why a *falling edge* and not just "line is 0"?

If the line is held low for a long time (a "break" condition, or a broken cable) a plain
"line is 0" check would see a new start bit again and again. Detecting the **edge** means one
framing error is reported and then the receiver stays quiet until the line goes high and falls again.

---

## 7. Ports

Naming style: `_i` = input, `_o` = output, `_ni` = active-low input, `_q` = flip-flop output.
(The same style is used in the neumann SoC.)

### `uart_top`

| Port             | Dir | Width | Meaning                                                      |
| ---------------- | --- | ----- | ------------------------------------------------------------ |
| `clk_i`          | in  | 1     | system clock                                                 |
| `rst_ni`         | in  | 1     | **active-low** asynchronous reset                            |
| `tx_valid_i`     | in  | 1     | "I have a byte to send"                                      |
| `tx_data_i`      | in  | 8     | the byte to send                                             |
| `tx_ready_o`     | out | 1     | 1 = UART idle, a byte is accepted when `valid` and `ready` are both 1 |
| `tx_done_o`      | out | 1     | 1-clock pulse after the stop bit is finished                 |
| `rx_data_o`      | out | 8     | last received byte                                           |
| `rx_valid_o`     | out | 1     | 1-clock pulse: `rx_data_o` holds a new good byte             |
| `rx_frame_err_o` | out | 1     | 1-clock pulse: stop bit was 0                                |
| `uart_tx_o`      | out | 1     | serial wire out (idles high)                                 |
| `uart_rx_i`      | in  | 1     | serial wire in (any timing; synchronised inside)             |

Parameter: `CLKS_PER_BIT` (default `868`). Must be at least 2; real designs use 16 or more.

> `rx_valid_o` is only high for **one clock**. The user logic must grab `rx_data_o` in that
> clock (a FIFO or register is normally placed behind it).

---

## 8. The testbench explained

`tb/uart_tb.sv` is **self-checking**: you do not read waveforms to know if it works. It prints
`*** TEST PASSED ***` or `*** TEST FAILED ***`.

### Architecture

```text
 +---------------------------------------------------------------------------+
 |                                  uart_tb                                  |
 |                                                                           |
 |   STIMULUS                                                                |
 |   send_byte()  -------------------------+                                 |
 |    (parallel, valid/ready)              |                                 |
 |                                         v                                 |
 |   DRIVER (BFM)             +---------------------------+     MONITOR      |
 |   drive_frame() ---------->| uart_rx_i   DUT  uart_tx_o|---> tx_monitor   |
 |   fake "PC" that wiggles   |        uart_top           |     reads the TX |
 |   the RX wire              |                           |     WIRE and     |
 |         |                  | rx_data_o     tx_data_i   |     rebuilds the |
 |         |                  | rx_valid_o    tx_valid_i  |     bytes        |
 |         |                  +-------------|-------------+          |        |
 |         |                                |                        |        |
 |         v                                v                        v        |
 |    exp_rx_q  (expected) -------> RX CHECKER        exp_tx_q (expected)     |
 |                                  (scoreboard)      compared in the monitor |
 |                                                                           |
 |   + loopback mux   + SVA assertions   + watchdog timer   + VCD dump       |
 +---------------------------------------------------------------------------+
```

The four VIP ingredients:

| Ingredient            | In this testbench          | What it does                                              |
| --------------------- | -------------------------- | --------------------------------------------------------- |
| **Driver / BFM** (bus functional model) | `drive_frame()`, `rx_send()` | acts like the other device and wiggles the wire with exact timing |
| **Monitor**           | `tx_monitor` block         | only *watches* the TX wire and decodes bytes, like a logic analyser |
| **Scoreboard**        | `exp_tx_q`, `exp_rx_q` + checkers | "what I sent" vs "what came out" - any difference is an error |
| **Assertions**        | `a_...` properties (SVA)   | rules that must be true on every clock                    |

Why the monitor knows nothing about the DUT internals: a monitor that peeks inside the DUT can
repeat the DUT's own bug and agree with it. Watching only the **pins** is the safe way.

### The tests

| #  | Test                 | What it checks                                                     |
| -- | -------------------- | ------------------------------------------------------------------ |
| 1  | Reset values         | TX line idles high, ready = 1, no spurious valid/error flags       |
| 2  | TX directed          | `0x55`, `0xA5`, `0x00`, `0xFF`, `0x01`, `0x80` (bit order!)        |
| 3  | TX all 256 values    | every byte value, back to back                                     |
| 4  | RX directed          | same six bytes sent into the receiver                              |
| 5  | RX all 256, no gap   | receiver can take frames with zero idle time in between            |
| 6  | RX framing error     | stop bit = 0 gives `rx_frame_err_o`, no `rx_valid_o`, and the receiver recovers |
| 7  | RX glitch            | a short pulse (1/4 bit) is ignored                                 |
| 8  | Loopback             | DUT TX wire -> DUT RX wire, 20 random bytes                        |
| 9  | Full duplex + random | TX and RX running at the same time, random data, gaps and clock phase |

Plus four **assertions** (`tx_ready |-> uart_tx`, flags exclusive, accept makes busy,
done implies ready) and a **watchdog** that stops a hung simulation.

### What the end of a good run looks like

```text
------------------------------------------------------------
 TX bytes checked  : 312
 RX bytes checked  : 314
 Framing errors    : 1 (1 expected, injected on purpose)
 Errors            : 0
------------------------------------------------------------
*** TEST PASSED ***
```

---

## 9. Folder layout

```text
uart/
├── README.md            this file
├── Makefile             one-word commands: make questa / vcs / lint / clean
├── uart.f               RTL file list (-f uart.f)
├── rtl/
│   ├── uart_tx.v        transmitter
│   ├── uart_rx.v        receiver
│   └── uart_top.v       wrapper = tx + rx
├── tb/
│   └── uart_tb.sv       self-checking testbench
├── lint/
│   └── uart_lint.tcl    SpyGlass batch script
└── sim/                 logs and simulator output go here
```

---

## 10. How to run

Open a terminal **inside the `uart/` folder** (in VS Code: `Terminal -> New Terminal`).

The flow every simulator follows:

```mermaid
flowchart LR
    A[Compile RTL and TB] --> B[Elaborate]
    B --> C[Simulate]
    C --> D[Read PASS or FAIL]
    D --> E[Open waveforms if FAIL]
    E --> F[Fix RTL]
    F --> A
```

### QuestaSim

```bash
make questa                 # batch run, prints PASS/FAIL
make questa_gui             # opens the waveform window

# the same thing typed by hand:
vlib work
vlog -sv -f uart.f tb/uart_tb.sv
vsim -c uart_tb -do "run -all; quit -f"
```

### Synopsys VCS

```bash
make vcs

# by hand:
vcs -full64 -sverilog -debug_access+all -f uart.f tb/uart_tb.sv -o sim/simv
./sim/simv
```


### Waveforms

The testbench always writes `uart_tb.vcd` (a plain-text waveform file).

* **Questa:** `make questa_gui` shows the waves directly. (The window may ask "Are you sure you want to finish?" when the testbench calls `$finish` - answer *No* to keep looking at the waves.)
* **VCS:** open the VCD in Verdi (`verdi -sv -f uart.f tb/uart_tb.sv -ssf uart_tb.vcd`) or DVE.
* **Free option:** GTKWave (`gtkwave uart_tb.vcd`).

---
### Final Report

```
QuestaSim-64 vcover 2023.4_5 Coverage Utility 2025.06 Jun 12 2025
Start time: 16:46:53 on Dec 21,2026
vcover report -summary uart_uvm.ucdb 
Coverage Report Totals BY INSTANCES: Number of Instances 6

    Enabled Coverage              Bins      Hits    Misses    Weight  Coverage
    ----------------              ----      ----    ------    ------  --------
    Assertions                       3         3         0         1   100.00%
    Branches                       205        58       147         1    28.29%
    Conditions                      45        12        33         1    26.66%
    Covergroups                      1        na        na         1    77.14%
        Coverpoints/Crosses          5        na        na         1        na
            Covergroup Bins         28        16        12         1    57.14%
    Expressions                      5         4         1         1    80.00%
    Statements                     366       237       129         1    64.75%
    Toggles                        204       201         3         1    98.52%
Total coverage (filtered view): 67.91%

End time: 16:46:53 on Dec 21,2026, Elapsed time: 0:00:00
Errors: 0, Warnings: 0
```

## 11. How to read the waveforms

Add these signals to the wave window:

| Signal                       | Why                                         |
| ---------------------------- | ------------------------------------------- |
| `clk`, `rst_n`               | sanity                                      |
| `tx_valid`, `tx_ready`       | the handshake; the byte is taken when both are 1 |
| `dut.u_tx.state_q`           | IDLE -> START -> DATA -> STOP               |
| `dut.u_tx.clk_cnt_q`         | counts `0..15` inside every bit (with `CLKS_PER_BIT = 16`) |
| `uart_tx`                    | the serial wire - compare with the frame picture in section 2 |
| `drv_rx` / `uart_rx`         | what the fake PC drives                     |
| `dut.u_rx.rx_meta_q`, `rx_sync_q` | the 2-flop synchroniser: `sync` is `rx` delayed by 2 clocks |
| `dut.u_rx.state_q`           | IDLE -> START -> DATA -> STOP               |
| `rx_valid`, `rx_data`        | the received byte, valid for **one** clock  |

Set the bus format of `state_q` to *symbolic/decimal* (0 = IDLE, 1 = START, 2 = DATA, 3 = STOP).

**Exercise:** find the first `0x55` in test 2. On `uart_tx` you should see a perfectly
alternating line (`0 | 1 0 1 0 1 0 1 0 | 1`), each level exactly 16 clocks wide.

---

## 12. Lint with SpyGlass

**Lint** = a static check of the code (no simulation) that finds risky coding style *before*
it becomes a bug: unused signals, width mismatches, latches, missing reset, unsynchronised
inputs, and so on.

```bash
make lint
# or: spyglass -batch -tcl lint/uart_lint.tcl
```

* The path in `current_methodology` depends on how SpyGlass is installed on your machine/server.
  If it fails, compare with the working scripts in the `neumann` repo
  (`spyglass-1`, `spyglass-2`, `spyglass-3`, `sgdc_files`) and copy their style.
* Read the report from the top: **Errors first**, then Warnings. Do not blindly "fix" every
  message - understand it, then either fix the RTL or document why it is acceptable.
* Messages you may see on this design: width truncation on the `localparam` counters (the
  values do fit), and a CDC note for `rx_i` (it is an asynchronous input; the 2-flop
  synchroniser is the intended fix).

---

## 13. Common beginner mistakes

| Mistake | Symptom | Fix |
| ------- | ------- | --- |
| Sending the **MSB first** | `0x01` arrives as `0x80` | UART is **LSB first** |
| Sampling at the **edge** of the bit instead of the middle | random bit errors | sample at the middle |
| Forgetting the **synchroniser** | works in simulation, fails on real hardware | 2 flops on every asynchronous input |
| Using `CLKS_PER_BIT` wrong by one | slow drift, errors only at the end of long frames | `clk / baud`, rounded |
| Changing testbench inputs **exactly at** the clock edge | random "race" behaviour | drive inputs on the falling edge (or with `#1`) |
| Reading `rx_data_o` when `rx_valid_o` is 0 | old data | only use it in the cycle `rx_valid_o = 1` |
| Active-low reset used as active-high | design stuck in reset | `rst_ni = 0` means *reset* |
| Trusting a test that never fails | false confidence | *break the RTL on purpose* (e.g. send MSB first) and make sure the testbench FAILS |

---

## 14. Exercises

1. **Break it on purpose:** change `shreg_q[0]` to `shreg_q[7]` in `uart_tx.v` (and shift left).
   Which test fails first? Does the error message tell you why?
2. **Change the speed:** run with `DEFS="+define+REAL_BAUD"`. Compare simulation time.
3. **Add a parity bit** (8E1): extra state `PARITY` in TX and RX; add a `rx_parity_err_o`.
   Extend the testbench with a parity-error test.
4. **Add a TX FIFO** so the CPU can write several bytes without waiting for `tx_ready_o`.
5. **Baud tolerance test:** make the driver bit time 2 % longer/shorter (use `REAL_BAUD` so the
   numbers are fine-grained). How large can the error be before the receiver fails?
6. **Add functional coverage** (`covergroup`) for the byte value and for "back-to-back vs gap".
7. **Wrap it as a VIP:** move the driver and monitor into a SystemVerilog `interface` + `class`,
   then (later) into a UVM agent.

---

## 15. How this connects to the neumann SoC

The `neumann` SoC uses UARTs in two places:

* **Debug UART** (`rtl/debug/uart_debug_unit.v`, `uart_rx.v`, `uart_tx.v`): an 8N1 link with a
  `CLKS_PER_BIT` parameter (`DBG_CLKS_PER_BIT = 868` at the top = 115200 baud at 100 MHz).
  A host PC sends command bytes (for example `41 a4 d4` = "write memory word") and the SoC
  answers `0x90` (ACK). It is also one of the three **boot modes**.
* **Application UART**: a separate **16550-compatible** peripheral (with FIFOs, a baud divisor
  register and interrupts) behind the APB bus. That is a bigger design - a good *later* VIP.

**Suggested next step after this README:** open `neumann/rtl/debug/uart_rx.v` and `uart_tx.v` and
compare them with yours - port names, how they sample, what they do on a bad stop bit. Then write a
small testbench task that sends the bytes `41 80 00 00 80 97 02 00 00` into the debug UART and
checks that `90` comes back. That is a real, useful "debug-UART VIP".

---

## 16. Glossary

| Term | Meaning |
| ---- | ------- |
| **RTL** | Register Transfer Level - the synthesizable hardware description (the `.v` files) |
| **DUT** | Device Under Test - the module you are verifying (`uart_top`) |
| **Testbench** | Code that surrounds the DUT, drives its inputs and checks its outputs. Not synthesizable |
| **Stimulus** | The inputs you apply to the DUT |
| **Driver / BFM** | Testbench code that wiggles DUT inputs following a protocol |
| **Monitor** | Testbench code that only observes pins and decodes the protocol |
| **Scoreboard** | Compares *expected* results against *actual* results |
| **Assertion (SVA)** | A rule that must always hold; the simulator reports when it breaks |
| **Coverage** | A measure of *what the tests actually exercised* |
| **Regression** | Re-running all tests after every change |
| **VIP** | Verification IP - a reusable driver + monitor + checker for one protocol |
| **FSM** | Finite State Machine |
| **CDC** | Clock-Domain Crossing - a signal passing between two unrelated clocks |
| **Metastability** | A flip-flop output stuck between 0 and 1 after sampling a changing input |
| **Baud** | Symbols (here: bits) per second on the line |
| **LSB / MSB** | Least / most significant bit |
| **Lint** | Static code checking (SpyGlass) |
