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

  // External serial loopbacks for SPI and UART
  assign u_spi_if.miso      = u_spi_if.mosi;
  // assign u_uart_if.uart_rx_i = u_uart_if.uart_tx_o;

  // -------------------------------------------------------------------
  // Standalone RTL DUTs (replace with neumann_soc_top when ready)
  // -------------------------------------------------------------------

  // 1. AHB-Lite Slave
  ahb_lite_slave u_ahb_dut (
    .hclk    (u_ahb_if.hclk),
    .hresetn (u_ahb_if.hresetn),
    .hsel    (u_ahb_if.hsel),
    .haddr   (u_ahb_if.haddr),
    .htrans  (u_ahb_if.htrans),
    .hwrite  (u_ahb_if.hwrite),
    .hsize   (u_ahb_if.hsize),
    .hburst  (u_ahb_if.hburst),
    .hwdata  (u_ahb_if.hwdata),
    .hready    (u_ahb_if.hready),
    .hreadyout (u_ahb_if.hready),
    .hrdata  (u_ahb_if.hrdata),
    .hresp   (u_ahb_if.hresp)
  );

  // 2. APB Slave
  apb_slave u_apb_dut (
    .PCLK    (u_apb_if.PCLK),
    .PRESETn (u_apb_if.PRESETn),
    .PSEL    (u_apb_if.PSEL),
    .PENABLE (u_apb_if.PENABLE),
    .PWRITE  (u_apb_if.PWRITE),
    .PADDR   (u_apb_if.PADDR[7:0]),
    .PWDATA  (u_apb_if.PWDATA),
    .PSTRB   (u_apb_if.PSTRB),
    .PRDATA  (u_apb_if.PRDATA),
    .PREADY  (u_apb_if.PREADY),
    .PSLVERR (u_apb_if.PSLVERR)
  );

  // 3. GPIO APB Peripheral
  gpio_apb u_gpio_dut (
    .clk_i      (u_gpio_if.clk_i),
    .rst_ni     (u_gpio_if.rst_ni),
    .psel_i     (1'b0),
    .penable_i  (1'b0),
    .pwrite_i   (1'b0),
    .paddr_i    (8'h00),
    .pwdata_i   (32'h0),
    .prdata_o   (),
    .pready_o   (),
    .gpio_i     (u_gpio_if.gpio_i),
    .gpio_o     (u_gpio_if.gpio_o),
    .gpio_oe_o  (u_gpio_if.gpio_oe_o),
    .gpio_irq_o (u_gpio_if.gpio_irq)
  );
  
  // 4. SPI APB Master Peripheral
  spi_top u_spi_dut (
    .pclk    (u_spi_if.pclk),
    .presetn (u_spi_if.presetn),
    .psel    (u_spi_if.psel),
    .penable (u_spi_if.penable),
    .pwrite  (u_spi_if.pwrite),
    .paddr   (u_spi_if.paddr),
    .pwdata  (u_spi_if.pwdata),
    .prdata  (u_spi_if.prdata),
    .pready  (u_spi_if.pready),
    .pslverr (),
    .irq     (),
    .sclk    (u_spi_if.sclk),
    .cs_n    (u_spi_if.cs_n),
    .mosi    (u_spi_if.mosi),
    .miso    (u_spi_if.miso)
  );

  // 5. UART Top (TX + RX) — match u_uart_cfg.clks_per_bit = 16
  uart_top #(.CLKS_PER_BIT(16)) u_uart_dut (
    .clk_i          (u_uart_if.clk_i),
    .rst_ni         (u_uart_if.rst_ni),
    .tx_valid_i     (u_uart_if.tx_valid_i),
    .tx_data_i      (u_uart_if.tx_data_i),
    .tx_ready_o     (u_uart_if.tx_ready_o),
    .tx_done_o      (u_uart_if.tx_done_o),
    .rx_data_o      (u_uart_if.rx_data_o),
    .rx_valid_o     (u_uart_if.rx_valid_o),
    .rx_frame_err_o (u_uart_if.rx_frame_err_o),
    .uart_tx_o      (u_uart_if.uart_tx_o),
    .uart_rx_i      (u_uart_if.uart_rx_i)
  );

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

  int boot_mode = 1; // default: 01 Direct Boot

  initial begin
    if ($value$plusargs("BOOT_MODE=%d", boot_mode)) begin
      `uvm_info("TB_TOP", $sformatf("Selected BOOT_MODE=%0d", boot_mode), UVM_LOW)
    end
    case (boot_mode)
      0: u_gpio_if.gpio_i[31:30] = 2'b00; // SDC Flash boot
      1: u_gpio_if.gpio_i[31:30] = 2'b01; // Direct boot (0x8000_0080)
      default: u_gpio_if.gpio_i[31:30] = 2'b10; // Debug UART boot
    endcase
  end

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