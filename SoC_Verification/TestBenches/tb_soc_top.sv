`timescale 1ns/1ps

module tb_soc_top;
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  import ahb_pkg::*;
  import apb_pkg::*;
  import gpio_pkg::*;
  import spi_pkg::*;
  import uart_pkg::*;
  import soc_pkg::*;

  logic clk;
  logic rst_n;

  // 100 MHz System Clock
  initial clk = 1'b0;
  always #5 clk = ~clk;

  // Active-low Reset
  initial begin
    rst_n = 1'b0;
    #50;
    rst_n = 1'b1;
  end

  // Instantiate all 5 VIP interfaces
  ahb_if  u_ahb_if  (.hclk(clk), .hresetn(rst_n));
  apb_if  u_apb_if  (.PCLK(clk), .PRESETn(rst_n));
  gpio_if u_gpio_if (.clk_i(clk), .rst_ni(rst_n));
  spi_if  u_spi_if  (.pclk(clk), .presetn(rst_n));
  uart_if u_uart_if (.clk_i(clk), .rst_ni(rst_n));


  // Optional loopback stubs for pre-DUT bring-up
  assign u_spi_if.miso = u_spi_if.mosi;
  assign u_uart_if.uart_rx_i = u_uart_if.uart_tx_o;

  // -------------------------------------------------------------------
  // Instantiate your neumann RISC-V SoC DUT here when ready:
  // neumann_soc_top u_dut (
  //   .clk_i     (clk),
  //   .rst_ni    (rst_n),
  //   .uart_tx_o (u_uart_if.uart_tx_o),
  //   .uart_rx_i (u_uart_if.uart_rx_i),
  //   .gpio_io   (u_gpio_if.gpio_pins),
  //   .spi_sclk  (u_spi_if.sclk),
  //   .spi_mosi  (u_spi_if.mosi),
  //   .spi_miso  (u_spi_if.miso),
  //   .spi_cs_n  (u_spi_if.cs_n)
  // );
  // -------------------------------------------------------------------

  initial begin
    uart_cfg u_uart_cfg;

    // Pass virtual interfaces to all 5 VIPs
    uvm_config_db#(virtual ahb_if)::set(null, "*", "vif", u_ahb_if);
    uvm_config_db#(virtual apb_if)::set(null, "*", "vif", u_apb_if);
    uvm_config_db#(virtual gpio_if.DRV)::set(null, "*", "vif", u_gpio_if.DRV);
    uvm_config_db#(virtual gpio_if.MON)::set(null, "*", "vif", u_gpio_if.MON);
    uvm_config_db#(virtual spi_if)::set(null, "*", "vif", u_spi_if);
    uvm_config_db#(virtual uart_if)::set(null, "*", "vif", u_uart_if);

    // Create and pass UART configuration object required by uart_driver & uart_monitor
    u_uart_cfg = uart_cfg::type_id::create("u_uart_cfg");
    uvm_config_db#(uart_cfg)::set(null, "*", "cfg", u_uart_cfg);

    run_test("soc_base_test");
  end

endmodule