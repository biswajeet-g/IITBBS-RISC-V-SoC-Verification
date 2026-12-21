class apb_scoreboard extends uvm_scoreboard;
  `uvm_component_utils(apb_scoreboard)

  uvm_analysis_imp #(apb_seq_item, apb_scoreboard) imp;
  bit [31:0] ref_mem [bit [31:0]];

  // Fields sampled by the covergroup
  bit        cv_write;
  bit [31:0] cv_addr;
  bit        cv_err;

  covergroup apb_cg;
    cp_dir  : coverpoint cv_write { bins rd = {0}; bins wr = {1}; }
    cp_addr : coverpoint cv_addr  {
      bins reg0 = {32'h00};
      bins reg1 = {32'h04};
      bins reg2 = {32'h08};
      bins reg3 = {32'h0C};
      bins out_of_range = {[32'h10:32'hFF]};
    }
    cp_err  : coverpoint cv_err;
    x_dir_addr : cross cp_dir, cp_addr;
  endgroup

  function new(string name, uvm_component parent);
    super.new(name, parent);
    imp    = new("imp", this);
    apb_cg = new();
  endfunction

  function void write(apb_seq_item tr);
    // Sample functional coverage on every completed transfer
    cv_write = tr.write;
    cv_addr  = tr.addr;
    cv_err   = tr.slverr;
    apb_cg.sample();

    if (tr.write) begin
      if (tr.slverr) return; // Don't store writes rejected by the slave
      ref_mem[tr.addr] = tr.data;
      `uvm_info("SCB_WR", $sformatf("WR Addr=0x%0h Data=0x%0h", tr.addr, tr.data), UVM_LOW)
    end else begin
      bit [31:0] exp = tr.slverr ? 32'h0 : (ref_mem.exists(tr.addr) ? ref_mem[tr.addr] : 32'h0);
      if (tr.rdata !== exp)
        `uvm_error("SCB_FAIL", $sformatf("RD Addr=0x%0h | EXP=0x%0h GOT=0x%0h", tr.addr, exp, tr.rdata))
      else
        `uvm_info("SCB_PASS", $sformatf("RD MATCH Addr=0x%0h Data=0x%0h (ERR=%0b)", tr.addr, tr.rdata, tr.slverr), UVM_LOW)
    end
  endfunction

  function void report_phase(uvm_phase phase);
    `uvm_info("COV", $sformatf("Functional coverage = %0.1f%%", apb_cg.get_inst_coverage()), UVM_LOW)
  endfunction
endclass