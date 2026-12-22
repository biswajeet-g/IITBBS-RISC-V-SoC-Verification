`timescale 1ns/1ps
interface apb_if (input logic PCLK, input logic PRESETn);
  // 'logic' replaces both Verilog 'reg' and 'wire'
  logic [31:0] PADDR;
  logic        PSEL;
  logic        PENABLE;
  logic        PWRITE;
  logic [31:0] PWDATA;
  logic [3:0]  PSTRB;
  logic [31:0] PRDATA;
  logic        PREADY;
  logic        PSLVERR;

  // Driver Clocking Block: drives outputs after posedge, samples inputs before
  clocking drv_cb @(posedge PCLK);
    default input #1step output #1ns;
    output PADDR, PSEL, PENABLE, PWRITE, PWDATA, PSTRB ;
    input  PRDATA, PREADY, PSLVERR;
  endclocking

  // Monitor Clocking Block: strictly read-only observer
  clocking mon_cb @(posedge PCLK);
    default input #1step;
    input PADDR, PSEL, PENABLE, PWRITE, PWDATA, PRDATA, PREADY, PSTRB,PSLVERR;
  endclocking

  // --- Built-in Protocol Assertions (SVA) ---
  // Rule 1: SETUP (PSEL=1, PENABLE=0) must move to ACCESS (PSEL=1, PENABLE=1) next cycle
  property p_setup_to_access;
    @(posedge PCLK) disable iff (!PRESETn)
    (PSEL && !PENABLE) |=> (PSEL && PENABLE);
  endproperty
  assert property (p_setup_to_access)
    else $error("APB SVA FAIL: SETUP not followed by ACCESS!");

  // Rule 2: PADDR must stay frozen while waiting (PREADY == 0) in ACCESS
  property p_addr_stable;
    @(posedge PCLK) disable iff (!PRESETn)
    (PSEL && PENABLE && !PREADY) |=> $stable(PADDR);
  endproperty
  assert property (p_addr_stable)
    else $error("APB SVA FAIL: PADDR changed during wait state!");
endinterface