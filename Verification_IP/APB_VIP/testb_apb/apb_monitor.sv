class apb_monitor extends uvm_monitor;
  `uvm_component_utils(apb_monitor)

  virtual apb_if vif;
  uvm_analysis_port #(apb_seq_item) ap; // Broadcast port

  function new(string name, uvm_component parent);
    super.new(name, parent);
    ap = new("ap", this);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(virtual apb_if)::get(this, "", "vif", vif))
      `uvm_fatal("NO_VIF", "Virtual interface not found for apb_monitor")
  endfunction

  task run_phase(uvm_phase phase);
    forever begin
      @(vif.mon_cb);
      if (vif.mon_cb.PSEL && vif.mon_cb.PENABLE && vif.mon_cb.PREADY) begin
        apb_seq_item tr = apb_seq_item::type_id::create("tr");
        tr.addr   = vif.mon_cb.PADDR;
        tr.write  = vif.mon_cb.PWRITE;
        tr.data   = vif.mon_cb.PWDATA;
        tr.rdata  = vif.mon_cb.PRDATA;
        tr.slverr = vif.mon_cb.PSLVERR;
        ap.write(tr); // Broadcast to scoreboard
      end
    end
  endtask
endclass