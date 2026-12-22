`ifndef SOC_VSEQR_SV
`define SOC_VSEQR_SV

class soc_vseqr extends uvm_sequencer;
  `uvm_component_utils(soc_vseqr)

  // AHB and APB use parameterized uvm_sequencer directly
  uvm_sequencer #(ahb_seq_item) ahb_seqr;
  uvm_sequencer #(apb_seq_item) apb_seqr;

  // GPIO, SPI, and UART have their own sequencer classes
  gpio_sequencer gpio_seqr;
  spi_sequencer  spi_seqr;
  uart_sequencer uart_seqr;

  function new(string name = "soc_vseqr", uvm_component parent = null);
    super.new(name, parent);
  endfunction
endclass

`endif