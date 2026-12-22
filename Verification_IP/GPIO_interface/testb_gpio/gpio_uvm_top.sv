`timescale 1ns/1ps

import uvm_pkg::*;
import gpio_pkg::*;

module gpio_uvm_top;

  logic clk_i;
  logic rst_ni;

  // 100 MHz clock (10 ns period, matching neumann SoC)
  initial clk_i = 1'b0;
  always #5 clk_i = ~clk_i;

  // Active-low reset
  initial begin
    rst_ni = 1'b0;
    #30;
    rst_ni = 1'b1;
  end

  // Interface instance
  gpio_if #(.GPIO_WIDTH(32)) g_if (
    .clk_i  (clk_i),
    .rst_ni (rst_ni)
  );

  // DUT instance (APB pins tied off until APB_VIP is connected)
  gpio_apb #(.GPIO_WIDTH(32)) u_dut (
    .clk_i      (clk_i),
    .rst_ni     (rst_ni),
    .psel_i     (1'b0),
    .penable_i  (1'b0),
    .pwrite_i   (1'b0),
    .paddr_i    (8'h00),
    .pwdata_i   (32'h0),
    .prdata_o   (),
    .pready_o   (),
    .gpio_i     (g_if.gpio_i),
    .gpio_o     (g_if.gpio_o),
    .gpio_oe_o  (g_if.gpio_oe_o),
    .gpio_irq_o (g_if.gpio_irq)
  );

  initial begin
    uvm_config_db#(virtual gpio_if.DRV)::set(null, "*", "vif", g_if);
    uvm_config_db#(virtual gpio_if.MON)::set(null, "*", "vif", g_if);
    run_test("gpio_base_test");
  end

endmodule : gpio_uvm_top