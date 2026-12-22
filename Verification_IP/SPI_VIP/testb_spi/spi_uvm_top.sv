`timescale 1ns/1ps

module spi_uvm_top;
  import uvm_pkg::*;
  import spi_pkg::*;

  logic pclk;
  logic presetn;

  // 100 MHz clock
  initial begin
    pclk = 1'b0;
    forever #5 pclk = ~pclk;
  end

  // Reset
  initial begin
    presetn = 1'b0;
    repeat (5) @(posedge pclk);
    presetn = 1'b1;
  end

  // Interface
  spi_if vif (.pclk(pclk), .presetn(presetn));

  // Simple full-duplex loopback stub (swap later for slave/flash BFM)
  assign vif.miso = vif.mosi;

  // DUT instantiation (match ports to your neumann / IITBBS SPI RTL)
  /*
  spi_top dut (
    .pclk    (pclk),
    .presetn (presetn),
    .psel    (vif.psel),
    .penable (vif.penable),
    .pwrite  (vif.pwrite),
    .paddr   (vif.paddr),
    .pwdata  (vif.pwdata),
    .prdata  (vif.prdata),
    .pready  (vif.pready),
    .pslverr (vif.pslverr),
    .sclk    (vif.sclk),
    .cs_n    (vif.cs_n),
    .mosi    (vif.mosi),
    .miso    (vif.miso),
    .irq     (vif.irq)
  );
  */

  initial begin
    uvm_config_db#(virtual spi_if)::set(null, "*", "vif", vif);
    run_test("spi_base_test");
  end
endmodule : spi_uvm_top