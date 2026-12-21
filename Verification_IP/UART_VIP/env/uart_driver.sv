class uart_driver extends uvm_driver #(uart_seq_item);
  `uvm_component_utils(uart_driver)

  virtual uart_if vif;
  uart_cfg        cfg;

  function new(string name = "uart_driver", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(virtual uart_if)::get(this, "", "vif", vif))
      `uvm_fatal("NO_VIF", "Virtual interface not found for uart_driver")
    if (!uvm_config_db#(uart_cfg)::get(this, "", "cfg", cfg))
      `uvm_fatal("NO_CFG", "uart_cfg not found for uart_driver")
  endfunction

  task run_phase(uvm_phase phase);
    uart_seq_item req;

    vif.tx_valid_i <= 1'b0;
    vif.tx_data_i  <= 8'h00;
    vif.uart_rx_i  <= 1'b1; // Idle high

    @(posedge vif.rst_ni);
    repeat (2) @(posedge vif.clk_i);

    forever begin
      seq_item_port.get_next_item(req);
      if (req.dir == uart_seq_item::DIR_TX)
        drive_tx(req);
      else
        drive_rx_serial(req);
      seq_item_port.item_done();
    end
  endtask

  // Drives parallel TX interface into uart_top
  task drive_tx(uart_seq_item item);
    wait (vif.tx_ready_o === 1'b1);
    @(posedge vif.clk_i);
    vif.tx_data_i  <= item.data;
    vif.tx_valid_i <= 1'b1;
    @(posedge vif.clk_i);
    vif.tx_valid_i <= 1'b0;
    @(posedge vif.tx_done_o);
    @(posedge vif.clk_i);
  endtask

  // Drives serial frame onto uart_rx_i of uart_top
  task drive_rx_serial(uart_seq_item item);
    // Start bit (0)
    vif.uart_rx_i <= 1'b0;
    repeat (cfg.clks_per_bit) @(posedge vif.clk_i);

    // 8 data bits LSB first
    for (int i = 0; i < 8; i++) begin
      vif.uart_rx_i <= item.data[i];
      repeat (cfg.clks_per_bit) @(posedge vif.clk_i);
    end

    // Stop bit (1 normally, 0 if injecting framing error)
    vif.uart_rx_i <= item.inject_frame_err ? 1'b0 : 1'b1;
    repeat (cfg.clks_per_bit) @(posedge vif.clk_i);

    // Return line to idle high
    vif.uart_rx_i <= 1'b1;
    repeat (cfg.clks_per_bit) @(posedge vif.clk_i);
  endtask
endclass