`timescale 1ns/1ps

module ahb_uvm_top;
    import uvm_pkg::*;
    import ahb_pkg::*;

    logic hclk;
    logic hresetn;

    // 100 MHz clock
    initial begin
        hclk = 1'b0;
        forever #5 hclk = ~hclk;
    end

    // Active-low reset
    initial begin
        hresetn = 1'b0;
        #25;
        hresetn = 1'b1;
    end

    ahb_if vif (
        .hclk    (hclk),
        .hresetn (hresetn)
    );

    assign vif.hready = vif.hreadyout;

    ahb_lite_slave dut (
        .hclk      (hclk),
        .hresetn   (hresetn),
        .hsel      (vif.hsel),
        .haddr     (vif.haddr),
        .htrans    (vif.htrans),
        .hwrite    (vif.hwrite),
        .hsize     (vif.hsize),
        .hburst    (vif.hburst),
        .hwdata    (vif.hwdata),
        .hready    (vif.hready),
        .hrdata    (vif.hrdata),
        .hreadyout (vif.hreadyout),
        .hresp     (vif.hresp)
    );

    initial begin
        uvm_config_db#(virtual ahb_if)::set(null, "*", "vif", vif);
        run_test("ahb_base_test");
    end
endmodule