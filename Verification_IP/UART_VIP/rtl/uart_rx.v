//==============================================================================
// uart_rx.v  -  UART receiver, 8N1
//                (8 data bits, No parity, 1 stop bit, LSB first)
//
// What it does, in one sentence:
//   It watches the single wire rx_i, waits for a START bit (line falls 1 -> 0),
//   reads 8 data bits by looking at the MIDDLE of each bit, checks the STOP bit,
//   and then tells you "here is a byte" with a one-clock rx_valid_o pulse.
//
// Why sample in the middle of a bit?
//   Bit edges are where the signal is changing (and maybe noisy). The middle is
//   the safest place to look. This also gives the receiver room for small
//   differences between the sender's clock and ours.
//
//        start         bit0          bit1
//   ----+       +---------------+               +----
//       |_______|               |_______________|
//       ^   ^         ^                ^
//       |   |         |                |
//       |   |         +-- sample bit0 (1.5 bit times after the falling edge)
//       |   +-- re-check start bit at 0.5 bit time (rejects glitches)
//       +-- falling edge detected
//
// Outputs:
//   rx_valid_o      1-clock pulse, rx_data_o holds a good byte
//   rx_frame_err_o  1-clock pulse, stop bit was 0 instead of 1 (byte discarded)
//   NOTE: CLKS_PER_BIT must be >= 2 (real designs use 16 or more).
//==============================================================================
`timescale 1ns/1ps

module uart_rx #(
    parameter integer CLKS_PER_BIT = 868      // clock cycles per UART bit
) (
    input  wire       clk_i,           // system clock
    input  wire       rst_ni,          // active-low asynchronous reset
    input  wire       rx_i,            // serial input (asynchronous to clk_i!)
    output reg  [7:0] rx_data_o,       // received byte (valid when rx_valid_o=1)
    output reg        rx_valid_o,      // 1-clock pulse: new good byte
    output reg        rx_frame_err_o   // 1-clock pulse: bad stop bit
);

    // ------------------------------------------------------------------
    // Local constants
    // ------------------------------------------------------------------
    localparam integer     CNT_W    = (CLKS_PER_BIT > 1) ? $clog2(CLKS_PER_BIT) : 1;
    localparam [CNT_W-1:0] LAST_CNT = CLKS_PER_BIT - 1;          // one full bit
    localparam [CNT_W-1:0] HALF_CNT = (CLKS_PER_BIT - 1) / 2;    // about half a bit

    localparam [1:0] S_IDLE  = 2'd0,
                     S_START = 2'd1,
                     S_DATA  = 2'd2,
                     S_STOP  = 2'd3;

    // ------------------------------------------------------------------
    // Step 1: synchronise the asynchronous input  (2 flip-flops)
    //
    // rx_i comes from "outside" and can change at ANY moment, even right at
    // our clock edge. A flip-flop that catches a changing signal can go
    // "metastable" (neither 0 nor 1 for a while). Two flops in a row give the
    // first one time to settle. rx_sync_q is the safe version we use inside.
    // This is a tiny Clock-Domain-Crossing (CDC) fix - SpyGlass checks for it.
    // ------------------------------------------------------------------
    reg rx_meta_q;
    reg rx_sync_q;
    reg rx_prev_q;      // previous value of rx_sync_q, used to spot a falling edge

    always @(posedge clk_i or negedge rst_ni) begin
        if (!rst_ni) begin
            rx_meta_q <= 1'b1;
            rx_sync_q <= 1'b1;
            rx_prev_q <= 1'b1;
        end else begin
            rx_meta_q <= rx_i;
            rx_sync_q <= rx_meta_q;
            rx_prev_q <= rx_sync_q;
        end
    end

    wire start_edge = rx_prev_q & ~rx_sync_q;    // 1 -> 0 transition

    // ------------------------------------------------------------------
    // Step 2: the receive FSM
    // ------------------------------------------------------------------
    reg [1:0]       state_q;
    reg [CNT_W-1:0] clk_cnt_q;
    reg [2:0]       bit_idx_q;
    reg [7:0]       shreg_q;

    always @(posedge clk_i or negedge rst_ni) begin
        if (!rst_ni) begin
            state_q        <= S_IDLE;
            clk_cnt_q      <= {CNT_W{1'b0}};
            bit_idx_q      <= 3'd0;
            shreg_q        <= 8'h00;
            rx_data_o      <= 8'h00;
            rx_valid_o     <= 1'b0;
            rx_frame_err_o <= 1'b0;
        end else begin
            rx_valid_o     <= 1'b0;      // default: pulses last one clock only
            rx_frame_err_o <= 1'b0;

            case (state_q)
                // ----------------------------------------------------------
                S_IDLE: begin             // wait for the line to fall
                    clk_cnt_q <= {CNT_W{1'b0}};
                    bit_idx_q <= 3'd0;
                    if (start_edge) state_q <= S_START;
                end

                // ----------------------------------------------------------
                S_START: begin            // go to the middle of the start bit
                    if (clk_cnt_q == HALF_CNT) begin
                        clk_cnt_q <= {CNT_W{1'b0}};
                        if (!rx_sync_q) state_q <= S_DATA;   // still 0: real start bit
                        else            state_q <= S_IDLE;   // went back to 1: glitch, ignore
                    end else begin
                        clk_cnt_q <= clk_cnt_q + 1'b1;
                    end
                end

                // ----------------------------------------------------------
                S_DATA: begin             // one sample per bit, LSB first
                    if (clk_cnt_q == LAST_CNT) begin
                        clk_cnt_q <= {CNT_W{1'b0}};
                        shreg_q   <= {rx_sync_q, shreg_q[7:1]};  // new bit enters at the top
                        if (bit_idx_q == 3'd7) state_q   <= S_STOP;
                        else                   bit_idx_q <= bit_idx_q + 3'd1;
                    end else begin
                        clk_cnt_q <= clk_cnt_q + 1'b1;
                    end
                end

                // ----------------------------------------------------------
                S_STOP: begin             // look at the middle of the stop bit
                    if (clk_cnt_q == LAST_CNT) begin
                        clk_cnt_q <= {CNT_W{1'b0}};
                        state_q   <= S_IDLE;
                        if (rx_sync_q) begin             // stop bit is 1: frame is good
                            rx_data_o  <= shreg_q;
                            rx_valid_o <= 1'b1;
                        end else begin                   // stop bit is 0: framing error
                            rx_frame_err_o <= 1'b1;
                        end
                    end else begin
                        clk_cnt_q <= clk_cnt_q + 1'b1;
                    end
                end

                // ----------------------------------------------------------
                default: state_q <= S_IDLE;     // safety net
            endcase
        end
    end

endmodule
