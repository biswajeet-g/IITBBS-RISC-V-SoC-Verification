class apb_driver extends uvm_driver #(apb_seq_item);
  `uvm_component_utils(apb_driver)

  virtual apb_if vif; // Pointer to the real hardware interface

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    // Retrieve the interface handle stored by tb_top
    if (!uvm_config_db#(virtual apb_if)::get(this, "", "vif", vif))
      `uvm_fatal("NO_VIF", "Virtual interface not found for apb_driver")
  endfunction

  task run_phase(uvm_phase phase);
    // Safe IDLE values
    vif.drv_cb.PSEL    <= 1'b0;
    vif.drv_cb.PENABLE <= 1'b0;
    vif.drv_cb.PWRITE  <= 1'b0;
    vif.drv_cb.PADDR   <= '0;
    vif.drv_cb.PWDATA  <= '0;
    vif.drv_cb.PSTRB <= 4'h0;

    // Wait until active-LOW reset is released
    @(posedge vif.PRESETn);

    forever begin
      apb_seq_item req;
      seq_item_port.get_next_item(req); // 1. Get packet from sequencer
      drive_transfer(req);              // 2. Drive pins on apb_if
      seq_item_port.item_done();        // 3. Notify sequencer we're done
    end
  endtask

  task drive_transfer(apb_seq_item tr);
    // SETUP phase (1 clock cycle: PSEL=1, PENABLE=0)
    @(vif.drv_cb);
    vif.drv_cb.PSEL    <= 1'b1;
    vif.drv_cb.PENABLE <= 1'b0;
    vif.drv_cb.PWRITE  <= tr.write;
    vif.drv_cb.PADDR   <= tr.addr;
    if (tr.write) begin 
      vif.drv_cb.PWDATA <= tr.data;
      vif.drv_cb.PSTRB <= 4'hF;
    end 
    else begin
      vif.drv_cb.PSTRB  <= 4'h0;
    end

    // ACCESS phase (PSEL=1, PENABLE=1)
    @(vif.drv_cb);
    vif.drv_cb.PENABLE <= 1'b1;

    // Wait-state loop: stay here as long as PREADY == 0
    do begin
      @(vif.drv_cb);
    end while (vif.drv_cb.PREADY == 1'b0);

    // Capture response on the final cycle
    if (!tr.write)
      tr.rdata = vif.drv_cb.PRDATA;
    tr.slverr = vif.drv_cb.PSLVERR;

    // Return to IDLE
    vif.drv_cb.PSEL    <= 1'b0;
    vif.drv_cb.PENABLE <= 1'b0;
  endtask
endclass