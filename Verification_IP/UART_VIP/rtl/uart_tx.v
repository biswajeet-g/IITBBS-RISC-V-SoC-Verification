//==============================================================================
// uart_tx.v  -  UART transmitter, 8N1
//                (8 data bits, No parity, 1 stop bit, LSB first)
//
// What it does, in one sentence:
//   You hand it one byte (tx_valid_i + tx_data_i); it sends that byte out on
//   the single wire tx_o, one bit at a time, each bit lasting CLKS_PER_BIT
//   clock cycles.
//
// Line (tx_o) while sending one byte:
//
//   idle  start  b0  b1  b2  b3  b4  b5  b6  b7  stop  idle
//   ----+       +---+   +...                       +--------
//       |_______|                                 
//        (0)      data bits (LSB first)           (1)
//
// Handshake:
//   - tx_ready_o = 1 means "I am idle, you may give me a byte".
//   - A byte is accepted on the clock edge where tx_valid_i=1 AND tx_ready_o=1.
//   - tx_done_o pulses for one clock when the stop bit has finished.
//
// Baud rate:   baud = clk_frequency / CLKS_PER_BIT
//   e.g. 100 MHz / 868 = 115207 baud  (~115200)
//   NOTE: CLKS_PER_BIT must be >= 2 (real designs use 16 or more).
//==============================================================================
`timescale 1ns/1ps

module uart_tx #(
    parameter integer CLKS_PER_BIT = 868      // clock cycles per UART bit
) (
    input  wire       clk_i,       // system clock
    input  wire       rst_ni,      // active-low asynchronous reset
    input  wire       tx_valid_i,  // "I have a byte for you"
    input  wire [7:0] tx_data_i,   // the byte
    output wire       tx_ready_o,  // "I am idle, send me a byte"
    output reg        tx_o,        // serial output line (idles HIGH)
    output reg        tx_done_o    // 1-clock pulse: frame fully sent
);

    // ------------------------------------------------------------------
    // Local constants
    // ------------------------------------------------------------------
    localparam integer     CNT_W    = (CLKS_PER_BIT > 1) ? $clog2(CLKS_PER_BIT) : 1;
    localparam [CNT_W-1:0] LAST_CNT = CLKS_PER_BIT - 1;   // counts 0 .. CLKS_PER_BIT-1

    // FSM states
    localparam [1:0] S_IDLE  = 2'd0,
                     S_START = 2'd1,
                     S_DATA  = 2'd2,
                     S_STOP  = 2'd3;

    // ------------------------------------------------------------------
    // Registers  (suffix _q  = "flip-flop output")
    // ------------------------------------------------------------------
    reg [1:0]       state_q;     // which step of the frame we are in
    reg [CNT_W-1:0] clk_cnt_q;   // counts clocks inside one bit
    reg [2:0]       bit_idx_q;   // which data bit (0..7) is on the wire now
    reg [7:0]       shreg_q;     // holds the byte, shifts right as we send

    assign tx_ready_o = (state_q == S_IDLE);

    // ------------------------------------------------------------------
    // Main FSM
    // ------------------------------------------------------------------
    always @(posedge clk_i or negedge rst_ni) begin
        if (!rst_ni) begin
            state_q   <= S_IDLE;
            clk_cnt_q <= {CNT_W{1'b0}};
            bit_idx_q <= 3'd0;
            shreg_q   <= 8'h00;
            tx_o      <= 1'b1;          // line idles HIGH
            tx_done_o <= 1'b0;
        end else begin
            tx_done_o <= 1'b0;          // default: pulse lasts one clock only

            case (state_q)
                // ----------------------------------------------------------
                S_IDLE: begin
                    clk_cnt_q <= {CNT_W{1'b0}};
                    bit_idx_q <= 3'd0;
                    if (tx_valid_i) begin
                        shreg_q <= tx_data_i;   // grab the byte
                        tx_o    <= 1'b0;        // START bit begins right now
                        state_q <= S_START;
                    end else begin
                        tx_o    <= 1'b1;
                    end
                end

                // ----------------------------------------------------------
                S_START: begin                  // hold 0 for one bit time
                    if (clk_cnt_q == LAST_CNT) begin
                        clk_cnt_q <= {CNT_W{1'b0}};
                        tx_o      <= shreg_q[0];                 // data bit 0
                        shreg_q   <= {1'b0, shreg_q[7:1]};       // shift right
                        bit_idx_q <= 3'd0;
                        state_q   <= S_DATA;
                    end else begin
                        clk_cnt_q <= clk_cnt_q + 1'b1;
                    end
                end

                // ----------------------------------------------------------
                S_DATA: begin                   // 8 bits, LSB first
                    if (clk_cnt_q == LAST_CNT) begin
                        clk_cnt_q <= {CNT_W{1'b0}};
                        if (bit_idx_q == 3'd7) begin
                            tx_o    <= 1'b1;                     // STOP bit
                            state_q <= S_STOP;
                        end else begin
                            tx_o      <= shreg_q[0];             // next bit
                            shreg_q   <= {1'b0, shreg_q[7:1]};
                            bit_idx_q <= bit_idx_q + 3'd1;
                        end
                    end else begin
                        clk_cnt_q <= clk_cnt_q + 1'b1;
                    end
                end

                // ----------------------------------------------------------
                S_STOP: begin                   // hold 1 for one bit time
                    if (clk_cnt_q == LAST_CNT) begin
                        clk_cnt_q <= {CNT_W{1'b0}};
                        tx_done_o <= 1'b1;
                        state_q   <= S_IDLE;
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
