`ifndef SPI_BASE_TEST_SV
`define SPI_BASE_TEST_SV

class spi_base_test extends uvm_test;
  `uvm_component_utils(spi_base_test)

  spi_env env;

  function new(string name = "spi_base_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    env = spi_env::type_id::create("env", this);
  endfunction

  task run_phase(uvm_phase phase);
    spi_base_seq seq;
    phase.raise_objection(this);

    seq = spi_base_seq::type_id::create("seq");
    seq.start(env.agt.seqr);

    #200ns;
    phase.drop_objection(this);
  endtask
endclass : spi_base_test

`endif