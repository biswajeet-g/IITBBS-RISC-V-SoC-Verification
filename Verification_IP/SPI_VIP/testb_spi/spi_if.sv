`timescale 1ns/1ps

interface spi_if (input logic pclk, input logic presetn);
  // APB Interface
  logic        psel;
  logic        penable;
  logic        pwrite;
  logic [31:0] paddr;
  logic [31:0] pwdata;
  logic [31:0] prdata;
  logic        pready;
  logic        pslverr;

  // SPI Interface
  logic        sclk;
  logic        cs_n;
  logic        mosi;
  logic        miso;

  // Interrupt
  logic        irq;
endinterface : spi_if