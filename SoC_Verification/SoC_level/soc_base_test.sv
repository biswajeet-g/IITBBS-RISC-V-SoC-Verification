`ifndef SOC_BASE_TEST_SV
`define SOC_BASE_TEST_SV

class soc_base_test extends uvm_test;
  `uvm_component_utils(soc_base_test)

  soc_env m_env;

  function new(string name = "soc_base_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    m_env = soc_env::type_id::create("m_env", this);
  endfunction

  virtual task run_phase(uvm_phase phase);
    soc_base_vseq vseq;
    phase.raise_objection(this);

    vseq = soc_base_vseq::type_id::create("vseq");
    vseq.start(m_env.m_vseqr);

    #100;
    phase.drop_objection(this);
  endtask
endclass

`endif