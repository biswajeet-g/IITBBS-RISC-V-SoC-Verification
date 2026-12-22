// --- spi_agent.sv ---
`ifndef SPI_AGENT_SV
`define SPI_AGENT_SV

class spi_agent extends uvm_agent;
  `uvm_component_utils(spi_agent)

  spi_driver    drv;
  spi_monitor   mon;
  spi_sequencer seqr;

  function new(string name = "spi_agent", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    mon  = spi_monitor::type_id::create("mon", this);
    drv  = spi_driver::type_id::create("drv", this);
    seqr = spi_sequencer::type_id::create("seqr", this);
  endfunction

  function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    drv.seq_item_port.connect(seqr.seq_item_export);
  endfunction
endclass : spi_agent

`endif