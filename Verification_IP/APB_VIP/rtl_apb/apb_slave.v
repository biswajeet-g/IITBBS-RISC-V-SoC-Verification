// APB slave: four 32-bit registers
module apb_slave (                              // start of the hardware block
    input  wire        PCLK,                    // bus clock
    input  wire        PRESETn,                 // reset, active when 0
    input  wire        PSEL,                    // 1 = this slave is chosen
    input  wire        PENABLE,                 // 1 = access phase
    input  wire        PWRITE,                  // 1 = write, 0 = read
    input  wire [7:0]  PADDR,                   // byte address inside the slave
    input  wire [31:0] PWDATA,                  // data from the master
    input  wire [3:0]  PSTRB,                   // one bit per byte to write
    output wire [31:0] PRDATA,                  // data back to the master
    output wire        PREADY,                  // 1 = transfer can finish
    output wire        PSLVERR                  // 1 = transfer failed
);
    reg [31:0] regs [0:3];                      // the four registers
    reg        waited;                          // remembers the one wait state

    wire       access  = PSEL & PENABLE;        // true in the access phase
    wire       bad     = (PADDR > 8'h0C);       // past the last register
    wire [1:0] index   = PADDR[3:2];            // address 0,4,8,C -> register 0..3
    wire       slow    = (index == 2'd3);       // register 3 is a "slow" one

    assign PREADY  = !slow || waited;           // slow register: not ready at first
    assign PSLVERR = access & PREADY & bad;     // error only in the last cycle
    assign PRDATA  = bad ? 32'h0 : regs[index]; // read the chosen register

    integer i;                                  // loop counter
    always @(posedge PCLK or negedge PRESETn) begin // on clock edge or reset
        if (!PRESETn) begin                     // while in reset
            waited <= 1'b0;                     // clear the wait flag
            for (i = 0; i < 4; i = i + 1)       // for every register
                regs[i] <= 32'h0;               // set it to zero
        end else begin                          // normal operation
            waited <= access & !PREADY;         // set after one stalled cycle
            if (access & PREADY & PWRITE & !bad) begin // a good write finishes
                if (PSTRB[0]) regs[index][7:0]   <= PWDATA[7:0];   // byte 0
                if (PSTRB[1]) regs[index][15:8]  <= PWDATA[15:8];  // byte 1
                if (PSTRB[2]) regs[index][23:16] <= PWDATA[23:16]; // byte 2
                if (PSTRB[3]) regs[index][31:24] <= PWDATA[31:24]; // byte 3
            end                                 // end of write
        end                                     // end of normal operation
    end                                         // end of clocked block
endmodule                                       // end of the slave