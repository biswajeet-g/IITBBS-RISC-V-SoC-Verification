//==============================================================================
// uart_tb.sv  -  Self-checking testbench for uart_top (uart_tx + uart_rx)
//
// "Self-checking" = you do NOT have to stare at waveforms to know if it works.
// The testbench itself says PASSED or FAILED at the end.
//
// The testbench is built from the same four parts that every real
// Verification IP (VIP) has. Learn these four names - you will meet them again
// in UVM and in the SoC-level tests:
//
//   +--------------------------------------------------------------------+
//   |                              uart_tb                               |
//   |                                                                    |
//   |  DRIVER (BFM)         DUT = uart_top             MONITOR           |
//   |  drive_frame()  -->  uart_rx_i   uart_tx_o  -->  tx_monitor        |
//   |  "fake PC" that         |           ^            decodes the TX    |
//   |  wiggles the RX         v           |            wire back to      |
//   |  wire like a PC     rx_data_o   tx_data_i        bytes             |
//   |         |           rx_valid_o  tx_valid_i            |            |
//   |         |                |           ^                |            |
//   |         v                v           |                v            |
//   |    exp_rx_q  ----> RX CHECKER    send_byte()     exp_tx_q          |
//   |   (expected)       (scoreboard)  (stimulus)     (expected)         |
//   |                                                                    |
//   |  + loopback mux (TX wire -> RX wire)  + assertions  + watchdog     |
//   +--------------------------------------------------------------------+
//
// Scoreboard idea:  whenever we SEND a byte we also push it into an
// "expected" queue.  Whenever the other side RECEIVES a byte we pop the queue
// and compare.  Any mismatch -> error counter goes up.
//
// Compile options (all optional):
//   +define+REAL_BAUD   use CLKS_PER_BIT = 868 (115200 baud @ 100 MHz). Slower.
//   +define+NO_SVA      switch the assertions off (for simulators without SVA)
//==============================================================================
`timescale 1ns/1ps

module uart_tb;

    // ------------------------------------------------------------------
    // Configuration
    // ------------------------------------------------------------------
`ifdef REAL_BAUD
    localparam integer CLKS_PER_BIT = 868;    // 115200 baud @ 100 MHz
`else
    localparam integer CLKS_PER_BIT = 16;     // small number = fast simulation
`endif
    localparam integer CLK_PERIOD = 10;                          // ns  -> 100 MHz
    localparam integer BIT_TIME   = CLKS_PER_BIT * CLK_PERIOD;   // ns per UART bit

    // ------------------------------------------------------------------
    // Signals
    // ------------------------------------------------------------------
    logic        clk;
    logic        rst_n;

    // DUT parallel side
    logic        tx_valid;
    logic [7:0]  tx_data;
    logic        tx_ready;
    logic        tx_done;
    logic [7:0]  rx_data;
    logic        rx_valid;
    logic        rx_frame_err;

    // DUT serial side
    logic        uart_tx;        // DUT output wire
    logic        uart_rx;        // DUT input wire

    // Testbench-only
    logic        drv_rx;         // what our "fake PC" drives
    logic        loopback_en;    // 1 = connect DUT TX wire to DUT RX wire

    assign uart_rx = loopback_en ? uart_tx : drv_rx;

    // ------------------------------------------------------------------
    // Bookkeeping (scoreboard queues and counters)
    // ------------------------------------------------------------------
    logic [7:0]  exp_tx_q [$];   // bytes we expect to see on the TX wire
    logic [7:0]  exp_rx_q [$];   // bytes we expect the DUT to receive

    int unsigned err_cnt       = 0;
    int unsigned tx_checked    = 0;
    int unsigned rx_checked    = 0;
    int unsigned rx_valid_cnt  = 0;
    int unsigned frame_err_cnt = 0;

    // ------------------------------------------------------------------
    // DUT
    // ------------------------------------------------------------------
    uart_top #(.CLKS_PER_BIT(CLKS_PER_BIT)) dut (
        .clk_i          (clk),
        .rst_ni         (rst_n),
        .tx_valid_i     (tx_valid),
        .tx_data_i      (tx_data),
        .tx_ready_o     (tx_ready),
        .tx_done_o      (tx_done),
        .rx_data_o      (rx_data),
        .rx_valid_o     (rx_valid),
        .rx_frame_err_o (rx_frame_err),
        .uart_tx_o      (uart_tx),
        .uart_rx_i      (uart_rx)
    );

    // ------------------------------------------------------------------
    // Clock, waveform dump, watchdog
    // ------------------------------------------------------------------
    initial clk = 1'b0;
    always #(CLK_PERIOD/2) clk = ~clk;

    initial begin
        $dumpfile("uart_tb.vcd");
        $dumpvars(0, uart_tb);
    end

    // If something hangs (e.g. a bug makes us wait forever) stop the sim.
    initial begin
        #(600_000_000);
        $error("[TB] TIMEOUT - simulation took too long");
        $display("*** TEST FAILED (timeout) ***");
        $finish;
    end

    // ------------------------------------------------------------------
    // Small helper: report an error
    // ------------------------------------------------------------------
    task automatic fail(input string msg);
        err_cnt++;
        $error("[%0t ns] %s", $time, msg);
    endtask

    // ------------------------------------------------------------------
    // STIMULUS TASKS
    // ------------------------------------------------------------------

    // Apply reset and put every input in a known state.
    task automatic apply_reset();
        rst_n       = 1'b0;
        tx_valid    = 1'b0;
        tx_data     = 8'h00;
        drv_rx      = 1'b1;          // serial lines idle HIGH
        loopback_en = 1'b0;
        repeat (5) @(posedge clk);
        @(negedge clk);
        rst_n = 1'b1;
        repeat (2) @(posedge clk);
    endtask

    // Give one byte to the DUT transmitter (valid/ready handshake).
    // We change inputs on the FALLING clock edge so they are stable when the
    // DUT looks at them on the RISING edge (avoids simulation races).
    task automatic send_byte(input logic [7:0] data);
        @(negedge clk);
        while (!tx_ready) @(negedge clk);       // wait until DUT is idle
        tx_data  = data;
        tx_valid = 1'b1;
        exp_tx_q.push_back(data);               // monitor must see this byte
        if (loopback_en) exp_rx_q.push_back(data);   // and so must the receiver
        @(negedge clk);                         // DUT took it on the rising edge in between
        tx_valid = 1'b0;
    endtask

    // Wait until the DUT transmitter is finished and the monitor has checked everything.
    task automatic wait_tx_idle();
        do begin
            @(posedge clk);
        end while (!tx_ready || exp_tx_q.size() != 0);
        repeat (4) @(posedge clk);
    endtask

    // DRIVER / BFM: wiggle the DUT's RX wire exactly like a PC would.
    //   idle(1) -> start(0) -> 8 data bits LSB first -> stop(1, or 0 to inject an error)
    task automatic drive_frame(input logic [7:0] data,
                               input logic       stop_level = 1'b1);
        drv_rx = 1'b0;                          // start bit
        #(BIT_TIME);
        for (int i = 0; i < 8; i++) begin
            drv_rx = data[i];                   // LSB first
            #(BIT_TIME);
        end
        drv_rx = stop_level;                    // stop bit
        #(BIT_TIME);
        drv_rx = 1'b1;                          // back to idle
    endtask

    // Send a good frame to the receiver AND tell the scoreboard to expect it.
    // gap_bits = number of idle bit-times afterwards (0 = back-to-back frames)
    task automatic rx_send(input logic [7:0] data, input int gap_bits = 1);
        exp_rx_q.push_back(data);
        drive_frame(data, 1'b1);
        if (gap_bits > 0) #(gap_bits * BIT_TIME);
    endtask

    // Let the DUT finish whatever it is doing.
    task automatic settle(input int n_clks = 8);
        repeat (n_clks) @(posedge clk);
    endtask

    // ------------------------------------------------------------------
    // MONITOR: decode the DUT's TX wire back into bytes and check them.
    // It knows nothing about the DUT internals - it only watches the wire,
    // exactly like a logic analyser would.
    // ------------------------------------------------------------------
    initial begin : tx_monitor
        logic [7:0] captured;
        logic [7:0] expected;
        wait (rst_n === 1'b1);
        forever begin
            @(negedge uart_tx);                         // start bit begins
            #(BIT_TIME/2);                              // middle of start bit
            if (uart_tx !== 1'b0) fail("TX monitor: start bit is not low");
            for (int i = 0; i < 8; i++) begin
                #(BIT_TIME);                            // middle of data bit i
                captured[i] = uart_tx;
            end
            #(BIT_TIME);                                // middle of stop bit
            if (uart_tx !== 1'b1) fail("TX monitor: stop bit is not high");

            if (exp_tx_q.size() == 0) begin
                fail("TX monitor: DUT sent a byte that nobody asked for");
            end else begin
                expected = exp_tx_q.pop_front();
                if (captured === expected) tx_checked++;
                else fail($sformatf("TX monitor: expected 0x%02h but wire carried 0x%02h",
                                    expected, captured));
            end
        end
    end

    // ------------------------------------------------------------------
    // RX CHECKER (scoreboard for the receive path)
    // ------------------------------------------------------------------
    logic [7:0] rx_expected;

    always @(posedge clk) begin
        if (rst_n === 1'b1) begin
            if (rx_valid) begin
                rx_valid_cnt++;
                if (exp_rx_q.size() == 0) begin
                    fail("RX checker: DUT produced a byte that nobody sent");
                end else begin
                    rx_expected = exp_rx_q.pop_front();
                    if (rx_data === rx_expected) rx_checked++;
                    else fail($sformatf("RX checker: expected 0x%02h but DUT received 0x%02h",
                                        rx_expected, rx_data));
                end
            end
            if (rx_frame_err) frame_err_cnt++;
        end
    end

    // ------------------------------------------------------------------
    // ASSERTIONS (SVA): rules that must be true on EVERY clock, always.
    // ------------------------------------------------------------------
`ifndef NO_SVA
    // When the transmitter says "ready" it must be idle, so the wire must be 1.
    a_tx_idle_high : assert property (@(posedge clk) disable iff (!rst_n)
                                      tx_ready |-> uart_tx)
        else begin $error("SVA: tx_ready=1 but uart_tx is low"); err_cnt++; end

    // A good byte and a framing error can never be reported together.
    a_rx_flags_exclusive : assert property (@(posedge clk) disable iff (!rst_n)
                                            !(rx_valid && rx_frame_err))
        else begin $error("SVA: rx_valid and rx_frame_err both high"); err_cnt++; end

    // After a byte is accepted the transmitter must become busy.
    a_accept_makes_busy : assert property (@(posedge clk) disable iff (!rst_n)
                                           (tx_valid && tx_ready) |=> !tx_ready)
        else begin $error("SVA: tx still ready after accepting a byte"); err_cnt++; end

    // tx_done is only seen when the transmitter is back to idle.
    a_done_means_ready : assert property (@(posedge clk) disable iff (!rst_n)
                                          tx_done |-> tx_ready)
        else begin $error("SVA: tx_done pulsed but tx_ready is low"); err_cnt++; end
`endif

    // ------------------------------------------------------------------
    // THE TEST SEQUENCE
    // ------------------------------------------------------------------
    initial begin : main_test
        int unsigned snap_fe;
        int unsigned snap_valid;
        int unsigned snap_sum;

        $display("============================================================");
        $display(" UART testbench   CLKS_PER_BIT = %0d   bit time = %0d ns",
                 CLKS_PER_BIT, BIT_TIME);
        $display("============================================================");

        apply_reset();

        // ----------------------------------------------------------
        $display("[TEST 1] Reset values");
        if (uart_tx  !== 1'b1) fail("uart_tx must idle HIGH after reset");
        if (tx_ready !== 1'b1) fail("tx_ready must be 1 after reset");
        if (rx_valid !== 1'b0) fail("rx_valid must be 0 after reset");
        if (rx_frame_err !== 1'b0) fail("rx_frame_err must be 0 after reset");

        // ----------------------------------------------------------
        $display("[TEST 2] TX: a few directed bytes");
        send_byte(8'h55);  wait_tx_idle();      // 01010101 - easy to read in waves
        send_byte(8'hA5);  wait_tx_idle();
        send_byte(8'h00);  wait_tx_idle();      // all zeros
        send_byte(8'hFF);  wait_tx_idle();      // all ones
        send_byte(8'h01);  wait_tx_idle();      // only LSB set (checks bit order)
        send_byte(8'h80);  wait_tx_idle();      // only MSB set (checks bit order)

        // ----------------------------------------------------------
        $display("[TEST 3] TX: all 256 byte values, back to back");
        for (int v = 0; v < 256; v++) send_byte(v[7:0]);
        wait_tx_idle();

        // ----------------------------------------------------------
        $display("[TEST 4] RX: a few directed frames");
        rx_send(8'h55);
        rx_send(8'hA5);
        rx_send(8'h00);
        rx_send(8'hFF);
        rx_send(8'h01);
        rx_send(8'h80);
        settle();

        // ----------------------------------------------------------
        $display("[TEST 5] RX: all 256 byte values, no gap between frames");
        for (int v = 0; v < 256; v++) rx_send(v[7:0], 0);
        settle();

        // ----------------------------------------------------------
        $display("[TEST 6] RX: framing error (stop bit = 0) and recovery");
        snap_fe    = frame_err_cnt;
        snap_valid = rx_valid_cnt;
        drive_frame(8'hA5, 1'b0);               // bad stop bit
        settle();
        if (frame_err_cnt != snap_fe + 1) fail("framing error was not reported exactly once");
        if (rx_valid_cnt  != snap_valid)  fail("a frame with a bad stop bit must NOT give rx_valid");
        #(2 * BIT_TIME);
        rx_send(8'h3C, 2);                      // a good frame must still work afterwards
        settle();

        // ----------------------------------------------------------
        $display("[TEST 7] RX: short glitch on the line must be ignored");
        snap_sum = rx_valid_cnt + frame_err_cnt;
        drv_rx = 1'b0;
        #(BIT_TIME / 4);                        // low for only a quarter of a bit
        drv_rx = 1'b1;
        #(3 * BIT_TIME);
        if (rx_valid_cnt + frame_err_cnt != snap_sum) fail("glitch was wrongly treated as a start bit");
        rx_send(8'h96, 2);                      // and a real frame still works
        settle();

        // ----------------------------------------------------------
        $display("[TEST 8] Loopback: DUT TX wire connected to DUT RX wire");
        wait_tx_idle();
        loopback_en = 1'b1;
        repeat (20) send_byte($urandom);
        wait_tx_idle();
        settle(CLKS_PER_BIT * 2);
        loopback_en = 1'b0;

        // ----------------------------------------------------------
        $display("[TEST 9] Full duplex: random TX and random RX at the same time");
        fork
            begin : tx_thread
                repeat (30) begin
                    send_byte($urandom);
                    repeat ($urandom_range(0, 30)) @(posedge clk);
                end
            end
            begin : rx_thread
                repeat (30) begin
                    #($urandom_range(0, CLK_PERIOD - 1));      // random phase vs. clock
                    rx_send($urandom, $urandom_range(0, 3));   // random gap
                end
            end
        join
        wait_tx_idle();
        settle(CLKS_PER_BIT * 2);

        // ----------------------------------------------------------
        // Final checks and report
        // ----------------------------------------------------------
        if (exp_tx_q.size() != 0) fail($sformatf("%0d expected TX byte(s) never appeared on the wire", exp_tx_q.size()));
        if (exp_rx_q.size() != 0) fail($sformatf("%0d expected RX byte(s) never received", exp_rx_q.size()));
        if (frame_err_cnt != 1)   fail($sformatf("expected exactly 1 framing error in total, saw %0d", frame_err_cnt));

        $display("------------------------------------------------------------");
        $display(" TX bytes checked  : %0d", tx_checked);
        $display(" RX bytes checked  : %0d", rx_checked);
        $display(" Framing errors    : %0d (1 expected, injected on purpose)", frame_err_cnt);
        $display(" Errors            : %0d", err_cnt);
        $display("------------------------------------------------------------");
        if (err_cnt == 0) $display("*** TEST PASSED ***");
        else              $display("*** TEST FAILED : %0d error(s) ***", err_cnt);
        $finish;
    end

endmodule
