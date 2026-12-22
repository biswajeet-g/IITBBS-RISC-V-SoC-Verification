`timescale 1ns/1ps
`ifndef GPIO_IF_SV
`define GPIO_IF_SV

interface gpio_if #(
  parameter int GPIO_WIDTH = 32
) (
  input logic clk_i,
  input logic rst_ni
);

  // External GPIO pad signals (matching neumann_soc.sv)
  logic [GPIO_WIDTH-1:0] gpio_i;     // Inputs driven by testbench -> DUT
  logic [GPIO_WIDTH-1:0] gpio_o;     // Outputs driven by DUT -> testbench
  logic [GPIO_WIDTH-1:0] gpio_oe_o;  // Output enables (1 = output, 0 = input)

  // Interrupt line to PLIC (source 3 in neumann SoC)
  logic                  gpio_irq;

  // Optional shadow/APB snooping signals for scoreboard checks
  logic                  apb_wr_en;
  logic [31:0]           apb_addr;
  logic [31:0]           apb_wdata;

  clocking drv_cb @(posedge clk_i);
    default input #1step output #1ns;
    output gpio_i;
    input  gpio_o;
    input  gpio_oe_o;
    input  gpio_irq;
  endclocking

  clocking mon_cb @(posedge clk_i);
    default input #1step;
    input gpio_i;
    input gpio_o;
    input gpio_oe_o;
    input gpio_irq;
    input apb_wr_en;
    input apb_addr;
    input apb_wdata;
  endclocking

  modport DRV (clocking drv_cb, input clk_i, input rst_ni);
  modport MON (clocking mon_cb, input clk_i, input rst_ni);
  modport DUT (
    input  clk_i,
    input  rst_ni,
    input  gpio_i,
    output gpio_o,
    output gpio_oe_o,
    output gpio_irq
  );

endinterface : gpio_if

`endif