`timescale 1ns/1ps

module spi_top (
    input  wire        pclk,
    input  wire        presetn,

    // APB Slave Interface
    input  wire        psel,
    input  wire        penable,
    input  wire        pwrite,
    input  wire [31:0] paddr,
    input  wire [31:0] pwdata,
    output reg  [31:0] prdata,
    output wire        pready,
    output wire        pslverr,

    // SPI Master Interface
    output reg         sclk,
    output reg         cs_n,
    output reg         mosi,
    input  wire        miso,

    // Interrupt
    output wire        irq
);

    // Register Offsets (byte-aligned lower 4 bits)
    localparam [3:0] ADDR_CTRL = 4'h0;
    localparam [3:0] ADDR_DIV  = 4'h4;
    localparam [3:0] ADDR_TX   = 4'h8;
    localparam [3:0] ADDR_RX   = 4'hC;

    // Internal Registers
    reg        en;
    reg        cpol;
    reg        cpha;
    reg        ie;
    reg        done;
    reg [7:0]  clk_div;
    reg [7:0]  tx_reg;
    reg [7:0]  rx_reg;

    // SPI Shift Engine Signals
    reg        busy;
    reg [7:0]  shift_tx;
    reg [7:0]  shift_rx;
    reg [7:0]  div_cnt;
    reg [3:0]  bit_cnt;   // 0..7
    reg        phase;     // 0 = leading edge, 1 = trailing edge
    reg        start_tx;

    // APB always ready, no slave error
    assign pready  = 1'b1;
    assign pslverr = 1'b0;
    assign irq     = done & ie;

    wire apb_write = psel && penable &&  pwrite;
    wire apb_read  = psel && penable && !pwrite;

    // ---------------------------------------------------------
    // APB Write Logic
    // ---------------------------------------------------------
    always @(posedge pclk or negedge presetn) begin
        if (!presetn) begin
            en       <= 1'b0;
            cpol     <= 1'b0;
            cpha     <= 1'b0;
            ie       <= 1'b0;
            clk_div  <= 8'h04;
            tx_reg   <= 8'h00;
            start_tx <= 1'b0;
        end else begin
            start_tx <= 1'b0;

            if (apb_write) begin
                case (paddr[3:0])
                    ADDR_CTRL: begin
                        en   <= pwdata[0];
                        cpol <= pwdata[1];
                        cpha <= pwdata[2];
                        ie   <= pwdata[3];
                    end
                    ADDR_DIV: begin
                        clk_div <= pwdata[7:0];
                    end
                    ADDR_TX: begin
                        tx_reg <= pwdata[7:0];
                        if (en && !busy) begin
                            start_tx <= 1'b1;
                        end
                    end
                    default: ;
                endcase
            end
        end
    end

    // ---------------------------------------------------------
    // APB Read Logic
    // ---------------------------------------------------------
    always @(*) begin
        prdata = 32'h0000_0000;
        if (apb_read) begin
            case (paddr[3:0])
                ADDR_CTRL: prdata = {22'h0, done, busy, 4'h0, ie, cpha, cpol, en};
                ADDR_DIV:  prdata = {24'h0, clk_div};
                ADDR_TX:   prdata = {24'h0, tx_reg};
                ADDR_RX:   prdata = {24'h0, rx_reg};
                default:   prdata = 32'h0000_0000;
            endcase
        end
    end

    // ---------------------------------------------------------
    // SPI Master FSM / Shift Engine (All 4 CPOL/CPHA Modes)
    // ---------------------------------------------------------
    always @(posedge pclk or negedge presetn) begin
        if (!presetn) begin
            busy     <= 1'b0;
            done     <= 1'b0;
            sclk     <= 1'b0;
            cs_n     <= 1'b1;
            mosi     <= 1'b0;
            rx_reg   <= 8'h00;
            shift_tx <= 8'h00;
            shift_rx <= 8'h00;
            div_cnt  <= 8'h00;
            bit_cnt  <= 4'd0;
            phase    <= 1'b0;
        end else begin
            // Clear done on W1C to CTRL[9] or when starting a new transfer
            if (apb_write && (paddr[3:0] == ADDR_CTRL) && pwdata[9]) begin
                done <= 1'b0;
            end

            if (!busy) begin
                sclk <= cpol;
                cs_n <= 1'b1;

                if (start_tx) begin
                    busy     <= 1'b1;
                    done     <= 1'b0;
                    cs_n     <= 1'b0;
                    shift_tx <= tx_reg;
                    shift_rx <= 8'h00;
                    div_cnt  <= 8'h00;
                    bit_cnt  <= 4'd7;
                    phase    <= 1'b0;
                    // Mode 0/2 (CPHA=0): drive first bit before first clock edge
                    if (!cpha) begin
                        mosi <= tx_reg[7];
                    end
                end
            end else begin
                if (div_cnt == clk_div) begin
                    div_cnt <= 8'h00;
                    sclk    <= ~sclk;

                    if (phase == 1'b0) begin
                        // Leading edge
                        phase <= 1'b1;
                        if (!cpha) begin
                            // Sample MISO on leading edge
                            shift_rx <= {shift_rx[6:0], miso};
                        end else begin
                            // Drive MOSI on leading edge
                            mosi <= shift_tx[7];
                        end
                    end else begin
                        // Trailing edge
                        phase <= 1'b0;
                        if (!cpha) begin
                            // Shift & drive next MOSI bit on trailing edge
                            if (bit_cnt == 4'd0) begin
                                busy   <= 1'b0;
                                done   <= 1'b1;
                                cs_n   <= 1'b1;
                                sclk   <= cpol;
                                rx_reg <= shift_rx;
                            end else begin
                                bit_cnt  <= bit_cnt - 4'd1;
                                shift_tx <= {shift_tx[6:0], 1'b0};
                                mosi     <= shift_tx[6];
                            end
                        end else begin
                            // CPHA=1: Sample MISO on trailing edge
                            shift_rx <= {shift_rx[6:0], miso};
                            if (bit_cnt == 4'd0) begin
                                busy   <= 1'b0;
                                done   <= 1'b1;
                                cs_n   <= 1'b1;
                                sclk   <= cpol;
                                rx_reg <= {shift_rx[6:0], miso};
                            end else begin
                                bit_cnt  <= bit_cnt - 4'd1;
                                shift_tx <= {shift_tx[6:0], 1'b0};
                            end
                        end
                    end
                end else begin
                    div_cnt <= div_cnt + 8'h01;
                end
            end
        end
    end

endmodule