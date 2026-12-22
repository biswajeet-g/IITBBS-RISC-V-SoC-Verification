`timescale 1ns/1ps

interface ahb_if (input logic hclk, input logic hresetn);
    logic        hsel;
    logic [31:0] haddr;
    logic [1:0]  htrans;
    logic        hwrite;
    logic [2:0]  hsize;
    logic [2:0]  hburst;
    logic [31:0] hwdata;
    logic [31:0] hrdata;
    logic        hready;
    logic        hreadyout;
    logic        hresp;

    // Driver clocking block
    clocking drv_cb @(posedge hclk);
        default input #1step output #1;
        output hsel, haddr, htrans, hwrite, hsize, hburst, hwdata;
        input  hrdata, hready, hreadyout, hresp;
    endclocking

    // Monitor clocking block
    clocking mon_cb @(posedge hclk);
        default input #1step;
        input hsel, haddr, htrans, hwrite, hsize, hburst, hwdata, hrdata, hready, hreadyout, hresp;
    endclocking
endinterface