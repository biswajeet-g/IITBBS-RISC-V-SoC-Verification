// APB master: turns one request into one APB transfer
module apb_master (                             // start of the hardware block
    input  wire        PCLK,                    // bus clock
    input  wire        PRESETn,                 // reset, active when 0
    input  wire        start,                   // 1 = please do a transfer
    input  wire        wr,                      // 1 = write, 0 = read
    input  wire [7:0]  addr,                    // where to go
    input  wire [31:0] wdata,                   // what to write
    input  wire [3:0]  strb,                    // which bytes to write
    output reg         done,                    // pulses when finished
    output reg  [31:0] rdata,                   // data that was read
    output reg         err,                     // error that was reported
    output reg         PSEL,                    // select the slave
    output reg         PENABLE,                 // access phase flag
    output reg         PWRITE,                  // direction on the bus
    output reg  [7:0]  PADDR,                   // address on the bus
    output reg  [31:0] PWDATA,                  // write data on the bus
    output reg  [3:0]  PSTRB,                   // byte strobes on the bus
    input  wire [31:0] PRDATA,                  // read data from slave
    input  wire        PREADY,                  // slave is ready
    input  wire        PSLVERR                  // slave reports error
);
    localparam IDLE = 2'd0, SETUP = 2'd1, ACCESS = 2'd2; // the three states
    reg [1:0] state;                            // current state

    always @(posedge PCLK or negedge PRESETn) begin // on clock edge or reset
        if (!PRESETn) begin                     // while in reset
            state <= IDLE; PSEL <= 0; PENABLE <= 0; done <= 0; // bus is quiet
            PWRITE <= 0; PADDR <= 0; PWDATA <= 0; PSTRB <= 0;  // clear bus
            rdata <= 0; err <= 0;               // clear results
        end 
        else begin                          // normal operation
            done <= 0;                          // done lasts one clock only
            case (state)                        // act according to the state
                IDLE: if (start) begin          // a request arrived
                    err <= 0;
                    done <= 0; 
                    PSEL   <= 1;                // choose the slave
                    PWRITE <= wr;               // put direction on the bus
                    PADDR  <= addr;             // put address on the bus
                    PWDATA <= wdata;            // put data on the bus
                    PSTRB  <= wr ? strb : 4'b0; // strobes must be 0 on reads
                    state  <= SETUP;            // setup phase comes next
                end                             // end of the block above
                SETUP: begin                    // setup lasts exactly one clock
                    PENABLE <= 1;               // raise enable
                    state   <= ACCESS;          // go to access phase
                end                             // end of the block above
                ACCESS: if (PREADY) begin       // wait here until slave is ready
                    if (!PWRITE)
                        rdata   <= PRDATA;          // capture read data
                    err     <= PSLVERR;         // capture error flag
                    done    <= 1;               // tell the user it is over
                    PSEL    <= 0;               // release the slave
                    PENABLE <= 0;               // drop enable
                    state   <= IDLE;            // back to idle
                end                             // end of the block above
                default: state <= IDLE;         // recover from an illegal state
            endcase                             // end of state choice
        end                                     // end of normal operation
    end                                         // end of clocked block
endmodule                                       // end of the master