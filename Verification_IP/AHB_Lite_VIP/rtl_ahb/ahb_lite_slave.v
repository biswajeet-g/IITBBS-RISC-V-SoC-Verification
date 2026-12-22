`timescale 1ns/1ps

module ahb_lite_slave #(
    parameter ADDR_WIDTH = 32,
    parameter DATA_WIDTH = 32,
    parameter MEM_WORDS  = 256
)(
    input  wire                  hclk,
    input  wire                  hresetn,
    input  wire                  hsel,
    input  wire [ADDR_WIDTH-1:0] haddr,
    input  wire [1:0]            htrans,
    input  wire                  hwrite,
    input  wire [2:0]            hsize,
    input  wire [2:0]            hburst,
    input  wire [DATA_WIDTH-1:0] hwdata,
    input  wire                  hready,
    output reg  [DATA_WIDTH-1:0] hrdata,
    output wire                  hreadyout,
    output wire                  hresp
);

    localparam [1:0] HTRANS_IDLE   = 2'b00;
    localparam [1:0] HTRANS_BUSY   = 2'b01;
    localparam [1:0] HTRANS_NONSEQ = 2'b10;
    localparam [1:0] HTRANS_SEQ    = 2'b11;

    reg [DATA_WIDTH-1:0] mem [0:MEM_WORDS-1];

    // Pipelined address-phase latch registers
    reg        valid_d;
    reg        write_d;
    reg [7:0]  word_addr_d;
    reg [2:0]  size_d;
    reg [1:0]  byte_off_d;

    wire active_req = hsel && hready && (htrans == HTRANS_NONSEQ || htrans == HTRANS_SEQ);

    assign hreadyout = 1'b1; // Baseline zero wait-state
    assign hresp     = 1'b0; // OKAY

    integer i;
    always @(posedge hclk or negedge hresetn) begin
        if (!hresetn) begin
            valid_d     <= 1'b0;
            write_d     <= 1'b0;
            word_addr_d <= 8'd0;
            size_d      <= 3'd0;
            byte_off_d  <= 2'd0;
            hrdata      <= 32'd0;
            for (i = 0; i < MEM_WORDS; i = i + 1) begin
                mem[i] <= 32'd0;
            end
        end else begin
            // Execute data phase for previously latched address
            if (valid_d && write_d) begin
                case (size_d)
                    3'b000: begin // Byte
                        case (byte_off_d)
                            2'b00: mem[word_addr_d][7:0]   <= hwdata[7:0];
                            2'b01: mem[word_addr_d][15:8]  <= hwdata[7:0];
                            2'b10: mem[word_addr_d][23:16] <= hwdata[7:0];
                            2'b11: mem[word_addr_d][31:24] <= hwdata[7:0];
                        endcase
                    end
                    3'b001: begin // Halfword
                        if (byte_off_d[1] == 1'b0)
                            mem[word_addr_d][15:0]  <= hwdata[15:0];
                        else
                            mem[word_addr_d][31:16] <= hwdata[15:0];
                    end
                    default: begin // Word (32-bit)
                        mem[word_addr_d] <= hwdata;
                    end
                endcase
            end

            // Latch next address phase
            if (active_req) begin
                valid_d     <= 1'b1;
                write_d     <= hwrite;
                word_addr_d <= haddr[9:2];
                size_d      <= hsize;
                byte_off_d  <= haddr[1:0];
                if (!hwrite) begin
                    hrdata <= mem[haddr[9:2]];
                end
            end else if (hready) begin
                valid_d <= 1'b0;
            end
        end
    end

endmodule