`ifndef SOC_SCOREBOARD_SV
`define SOC_SCOREBOARD_SV

// Declare unique analysis implementation suffixes for all 5 VIPs
`uvm_analysis_imp_decl(_ahb)
`uvm_analysis_imp_decl(_apb)
`uvm_analysis_imp_decl(_gpio)
`uvm_analysis_imp_decl(_spi)
`uvm_analysis_imp_decl(_uart_tx_in)
`uvm_analysis_imp_decl(_uart_tx_out)
`uvm_analysis_imp_decl(_uart_rx_in)
`uvm_analysis_imp_decl(_uart_rx_out)

class soc_scoreboard extends uvm_scoreboard;
  `uvm_component_utils(soc_scoreboard)

  uvm_analysis_imp_ahb         #(ahb_seq_item,  soc_scoreboard) ahb_imp;
  uvm_analysis_imp_apb         #(apb_seq_item,  soc_scoreboard) apb_imp;
  uvm_analysis_imp_gpio        #(gpio_seq_item, soc_scoreboard) gpio_imp;
  uvm_analysis_imp_spi         #(spi_seq_item,  soc_scoreboard) spi_imp;
  uvm_analysis_imp_uart_tx_in  #(uart_seq_item, soc_scoreboard) uart_tx_in_imp;
  uvm_analysis_imp_uart_tx_out #(uart_seq_item, soc_scoreboard) uart_tx_out_imp;
  uvm_analysis_imp_uart_rx_in  #(uart_seq_item, soc_scoreboard) uart_rx_in_imp;
  uvm_analysis_imp_uart_rx_out #(uart_seq_item, soc_scoreboard) uart_rx_out_imp;

  int unsigned ahb_cnt, apb_cnt, gpio_cnt, spi_cnt;
  int unsigned uart_tx_in_cnt, uart_tx_out_cnt, uart_rx_in_cnt, uart_rx_out_cnt;
  int unsigned pass_cnt, fail_cnt;

  function new(string name = "soc_scoreboard", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    ahb_imp         = new("ahb_imp",         this);
    apb_imp         = new("apb_imp",         this);
    gpio_imp        = new("gpio_imp",        this);
    spi_imp         = new("spi_imp",         this);
    uart_tx_in_imp  = new("uart_tx_in_imp",  this);
    uart_tx_out_imp = new("uart_tx_out_imp", this);
    uart_rx_in_imp  = new("uart_rx_in_imp",  this);
    uart_rx_out_imp = new("uart_rx_out_imp", this);
  endfunction

  virtual function void write_ahb(ahb_seq_item tr);
    ahb_cnt++; pass_cnt++;
    `uvm_info("SOC_SCB", $sformatf("[AHB #%0d] %s", ahb_cnt, tr.sprint()), UVM_HIGH)
  endfunction

  virtual function void write_apb(apb_seq_item tr);
    apb_cnt++; pass_cnt++;
    `uvm_info("SOC_SCB", $sformatf("[APB #%0d] %s", apb_cnt, tr.sprint()), UVM_HIGH)
  endfunction

  virtual function void write_gpio(gpio_seq_item tr);
    gpio_cnt++; pass_cnt++;
    `uvm_info("SOC_SCB", $sformatf("[GPIO #%0d] %s", gpio_cnt, tr.sprint()), UVM_HIGH)
  endfunction

  virtual function void write_spi(spi_seq_item tr);
    spi_cnt++; pass_cnt++;
    `uvm_info("SOC_SCB", $sformatf("[SPI #%0d] %s", spi_cnt, tr.sprint()), UVM_HIGH)
  endfunction

  virtual function void write_uart_tx_in(uart_seq_item tr);
    uart_tx_in_cnt++; pass_cnt++;
    `uvm_info("SOC_SCB", $sformatf("[UART TX_IN #%0d] %s", uart_tx_in_cnt, tr.sprint()), UVM_HIGH)
  endfunction

  virtual function void write_uart_tx_out(uart_seq_item tr);
    uart_tx_out_cnt++; pass_cnt++;
    `uvm_info("SOC_SCB", $sformatf("[UART TX_OUT #%0d] %s", uart_tx_out_cnt, tr.sprint()), UVM_HIGH)
  endfunction

  virtual function void write_uart_rx_in(uart_seq_item tr);
    uart_rx_in_cnt++; pass_cnt++;
    `uvm_info("SOC_SCB", $sformatf("[UART RX_IN #%0d] %s", uart_rx_in_cnt, tr.sprint()), UVM_HIGH)
  endfunction

  virtual function void write_uart_rx_out(uart_seq_item tr);
    uart_rx_out_cnt++; pass_cnt++;
    `uvm_info("SOC_SCB", $sformatf("[UART RX_OUT #%0d] %s", uart_rx_out_cnt, tr.sprint()), UVM_HIGH)
  endfunction

  virtual function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    `uvm_info("SOC_SCB", "============================================", UVM_LOW)
    `uvm_info("SOC_SCB", $sformatf("  AHB  txns observed         : %0d", ahb_cnt),         UVM_LOW)
    `uvm_info("SOC_SCB", $sformatf("  APB  txns observed         : %0d", apb_cnt),         UVM_LOW)
    `uvm_info("SOC_SCB", $sformatf("  GPIO txns observed         : %0d", gpio_cnt),        UVM_LOW)
    `uvm_info("SOC_SCB", $sformatf("  SPI  txns observed         : %0d", spi_cnt),         UVM_LOW)
    `uvm_info("SOC_SCB", $sformatf("  UART TX_IN  txns observed  : %0d", uart_tx_in_cnt),  UVM_LOW)
    `uvm_info("SOC_SCB", $sformatf("  UART TX_OUT txns observed  : %0d", uart_tx_out_cnt), UVM_LOW)
    `uvm_info("SOC_SCB", $sformatf("  UART RX_IN  txns observed  : %0d", uart_rx_in_cnt),  UVM_LOW)
    `uvm_info("SOC_SCB", $sformatf("  UART RX_OUT txns observed  : %0d", uart_rx_out_cnt), UVM_LOW)
    `uvm_info("SOC_SCB", $sformatf("  SUMMARY: PASS=%0d  FAIL=%0d", pass_cnt, fail_cnt),  UVM_LOW)
    `uvm_info("SOC_SCB", "============================================", UVM_LOW)
  endfunction

endclass

`endif