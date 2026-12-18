class apb_scoreboard extends uvm_scoreboard;
  `uvm_component_utils(apb_scoreboard)

  uvm_analysis_imp #(apb_seq_item, apb_scoreboard) imp;
  bit [31:0] ref_mem [bit [31:0]]; // Associative array: addr -> expected data

  function new(string name, uvm_component parent);
    super.new(name, parent);
    imp = new("imp", this);
  endfunction

  function void write(apb_seq_item tr);
    if (tr.write) begin
      ref_mem[tr.addr] = tr.data;
      `uvm_info("SCB_WR", $sformatf("WR Addr=0x%0h Data=0x%0h", tr.addr, tr.data), UVM_LOW)
    end else begin
      bit [31:0] exp = ref_mem.exists(tr.addr) ? ref_mem[tr.addr] : 32'h0;
      if (tr.rdata !== exp)
        `uvm_error("SCB_FAIL", $sformatf("RD Addr=0x%0h | EXP=0x%0h GOT=0x%0h", tr.addr, exp, tr.rdata))
      else
        `uvm_info("SCB_PASS", $sformatf("RD MATCH Addr=0x%0h Data=0x%0h", tr.addr, tr.rdata), UVM_LOW)
    end
  endfunction
endclass