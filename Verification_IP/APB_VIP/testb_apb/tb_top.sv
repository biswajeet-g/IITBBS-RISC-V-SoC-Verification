import uvm_pkg::*;
`include "uvm_macros.svh"
import apb_pkg::*;

module tb_top;
  logic PCLK;
  logic PRESETn;

  // 100 MHz clock (10 ns period)
  initial begin
    PCLK = 1'b0;
    forever #5 PCLK = ~PCLK;
  end

  // Active-LOW reset
  initial begin
    PRESETn = 1'b0;
    #20 PRESETn = 1'b1;
  end

  // Instantiate interface
  apb_if intf (.PCLK(PCLK), .PRESETn(PRESETn));

  // Instantiate your DUT (update module/port names to match your rtl_apb/)
  apb_slave dut (
    .PCLK    (intf.PCLK),
    .PRESETn (intf.PRESETn),
    .PADDR   (intf.PADDR),
    .PSEL    (intf.PSEL),
    .PENABLE (intf.PENABLE),
    .PWRITE  (intf.PWRITE),
    .PWDATA  (intf.PWDATA),
    .PRDATA  (intf.PRDATA),
    .PREADY  (intf.PREADY),
    .PSTRB   (intf.PSTRB),
    .PSLVERR (intf.PSLVERR)
  );

  // Share interface with UVM and launch test
  initial begin
    uvm_config_db#(virtual apb_if)::set(null, "*", "vif", intf);
    run_test("apb_base_test");
  end
endmodule