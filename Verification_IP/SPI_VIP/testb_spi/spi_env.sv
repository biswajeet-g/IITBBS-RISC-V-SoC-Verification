// --- spi_env.sv ---
`ifndef SPI_ENV_SV
`define SPI_ENV_SV

class spi_env extends uvm_env;
  `uvm_component_utils(spi_env)

  spi_agent      agt;
  spi_scoreboard scb;
  spi_coverage   cov;

  function new(string name = "spi_env", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    agt = spi_agent::type_id::create("agt", this);
    scb = spi_scoreboard::type_id::create("scb", this);
    cov = spi_coverage::type_id::create("cov", this);
  endfunction

  function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    agt.mon.ap.connect(scb.imp);
    agt.mon.ap.connect(cov.analysis_export);
  endfunction
endclass : spi_env

`endif