`timescale 1ns/1ns                              // time unit / precision
module tb_apb;                                  // testbench: has no ports
    reg PCLK = 0, PRESETn = 0, start = 0, wr = 0; // signals we drive
    reg [7:0]  addr = 0;                        // request address
    reg [31:0] wdata = 0;                       // request write data
    reg [3:0]  strb = 0;                        // request byte strobes
    wire done, err, PSEL, PENABLE, PWRITE, PREADY, PSLVERR; // 1-bit wires
    wire [7:0]  PADDR;                          // address wire
    wire [31:0] rdata, PWDATA, PRDATA;          // data wires
    wire [3:0]  PSTRB;                          // strobe wires

    always #5 PCLK = ~PCLK;                     // flip every 5 ns: 10 ns clock

    apb_master m (.PCLK(PCLK), .PRESETn(PRESETn), .start(start), .wr(wr),// place one master; .name(wire) joins a port
        .addr(addr), .wdata(wdata), .strb(strb), .done(done), .rdata(rdata),// request inputs and results
        .err(err), .PSEL(PSEL), .PENABLE(PENABLE), .PWRITE(PWRITE),// APB control outputs
        .PADDR(PADDR), .PWDATA(PWDATA), .PSTRB(PSTRB), .PRDATA(PRDATA),// address and data buses
        .PREADY(PREADY), .PSLVERR(PSLVERR));    // replies from the slave

    apb_slave s (.PCLK(PCLK), .PRESETn(PRESETn), .PSEL(PSEL),// place one slave
        .PENABLE(PENABLE), .PWRITE(PWRITE), .PADDR(PADDR), .PWDATA(PWDATA),// control, address, write data
        .PSTRB(PSTRB), .PRDATA(PRDATA), .PREADY(PREADY),// strobes and replies
        .PSLVERR(PSLVERR));                     // error reply; end of connections

    always @(posedge PCLK) if (PSEL)            // print each active bus cycle
        $display("  %-6s W=%b addr=%h wdata=%h strb=%b ready=%b err=%b",// text format of one line
            PENABLE ? "ACCESS" : "SETUP", PWRITE, PADDR, PWDATA, PSTRB,// phase name and bus values
            PREADY, PSLVERR);                   // ready and error values

    task transfer(input w, input [7:0] a, input [31:0] d, input [3:0] s_); // reusable request
        begin                                   // reusable "do one transfer"
            @(negedge PCLK);                    // change inputs away from the edge
            start = 1; wr = w; addr = a; wdata = d; strb = s_; // load request
            @(negedge PCLK) start = 0;          // request lasts one clock
            wait (done);                        // wait for the master
            if (!w) $display("  read data = %h, error = %b", rdata, err); // show reads
        end                                     // end of the block above
    endtask                                     // end of the reusable block

    initial begin                               // runs once, top to bottom
        $dumpfile("apb.vcd"); $dumpvars(0, tb_apb); // save waveforms
        repeat (2) @(negedge PCLK);             // hold reset for 2 clocks
        PRESETn = 1;                            // release reset
        $display("1) write");          transfer(1, 8'h00, 32'h11223344, 4'b1111); // all 4 bytes
        $display("2) read back");      transfer(0, 8'h00, 0, 0);                  // expect 11223344
        $display("3) write byte 1");   transfer(1, 8'h00, 32'h0000AA00, 4'b0010); // one byte only
        $display("4) read back");      transfer(0, 8'h00, 0, 0);                  // expect 1122aa44
        $display("5) slow register");  transfer(1, 8'h0C, 32'hCAFEF00D, 4'b1111); // one wait state
        $display("6) bad address");    transfer(0, 8'h40, 0, 0);                  // expect error
        #20 $finish;                            // stop the simulation
    end                                         // end of the block above
endmodule                                       // end of the testbench