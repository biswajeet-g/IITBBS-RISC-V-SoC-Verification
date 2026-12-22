`ifndef SOC_VSEQR_SV
`define SOC_VSEQR_SV

class soc_vseqr extends uvm_sequencer;
  `uvm_component_utils(soc_vseqr)

  // Handles to your existing VIP sequencers
  ahb_sequencer  ahb_seqr;
  apb_sequencer  apb_seqr;
  gpio_sequencer gpio_seqr;
  spi_sequencer  spi_seqr;
  uart_sequencer uart_seqr;

  function new(string name = "soc_vseqr", uvm_component parent = null);
    super.new(name, parent);
  endfunction
endclass

`endif