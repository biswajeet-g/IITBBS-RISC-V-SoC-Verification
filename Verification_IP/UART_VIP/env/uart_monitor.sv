class uart_monitor extends uvm_monitor;
  `uvm_component_utils(uart_monitor)

  virtual uart_if                    vif;
  uart_cfg                           cfg;
  uvm_analysis_port #(uart_seq_item) tx_in_ap;  // Observed parallel TX input
  uvm_analysis_port #(uart_seq_item) tx_out_ap; // Observed serial uart_tx_o
  uvm_analysis_port #(uart_seq_item) rx_in_ap;  // Observed serial uart_rx_i
  uvm_analysis_port #(uart_seq_item) rx_out_ap; // Observed parallel RX output

  function new(string name = "uart_monitor", uvm_component parent = null);
    super.new(name, parent);
    tx_in_ap  = new("tx_in_ap",  this);
    tx_out_ap = new("tx_out_ap", this);
    rx_in_ap  = new("rx_in_ap",  this);
    rx_out_ap = new("rx_out_ap", this);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(virtual uart_if)::get(this, "", "vif", vif))
      `uvm_fatal("NO_VIF", "Virtual interface not found for uart_monitor")
    if (!uvm_config_db#(uart_cfg)::get(this, "", "cfg", cfg))
      `uvm_fatal("NO_CFG", "uart_cfg not found for uart_monitor")
  endfunction

  task run_phase(uvm_phase phase);
    @(posedge vif.rst_ni);
    fork
      mon_tx_parallel_in();
      mon_tx_serial_out();
      mon_rx_serial_in();
      mon_rx_parallel_out();
    join
  endtask

  task mon_tx_parallel_in();
    forever begin
      @(posedge vif.clk_i);
      if (vif.tx_valid_i && vif.tx_ready_o) begin
        uart_seq_item tr = uart_seq_item::type_id::create("tx_in_tr");
        tr.dir  = uart_seq_item::DIR_TX;
        tr.data = vif.tx_data_i;
        tx_in_ap.write(tr);
      end
    end
  endtask

  task mon_tx_serial_out();
    forever begin
      uart_seq_item tr;
      @(negedge vif.uart_tx_o);
      repeat (cfg.clks_per_bit / 2) @(posedge vif.clk_i);
      if (vif.uart_tx_o === 1'b0) begin
        tr = uart_seq_item::type_id::create("tx_out_tr");
        tr.dir = uart_seq_item::DIR_TX;
        for (int i = 0; i < 8; i++) begin
          repeat (cfg.clks_per_bit) @(posedge vif.clk_i);
          tr.data[i] = vif.uart_tx_o;
        end
        repeat (cfg.clks_per_bit) @(posedge vif.clk_i);
        tr.frame_err_obs = (vif.uart_tx_o !== 1'b1);
        tx_out_ap.write(tr);
      end
    end
  endtask

  task mon_rx_serial_in();
    forever begin
      uart_seq_item tr;
      @(negedge vif.uart_rx_i);
      repeat (cfg.clks_per_bit / 2) @(posedge vif.clk_i);
      if (vif.uart_rx_i === 1'b0) begin
        tr = uart_seq_item::type_id::create("rx_in_tr");
        tr.dir = uart_seq_item::DIR_RX;
        for (int i = 0; i < 8; i++) begin
          repeat (cfg.clks_per_bit) @(posedge vif.clk_i);
          tr.data[i] = vif.uart_rx_i;
        end
        repeat (cfg.clks_per_bit) @(posedge vif.clk_i);
        tr.inject_frame_err = (vif.uart_rx_i !== 1'b1);
        rx_in_ap.write(tr);
      end
    end
  endtask

  task mon_rx_parallel_out();
    forever begin
      @(posedge vif.clk_i);
      if (vif.rx_valid_o || vif.rx_frame_err_o) begin
        uart_seq_item tr = uart_seq_item::type_id::create("rx_out_tr");
        tr.dir           = uart_seq_item::DIR_RX;
        tr.data          = vif.rx_data_o;
        tr.frame_err_obs = vif.rx_frame_err_o;
        rx_out_ap.write(tr);
      end
    end
  endtask
endclassclass uart_monitor extends uvm_monitor;
  `uvm_component_utils(uart_monitor)

  virtual uart_if                    vif;
  uart_cfg                           cfg;
  uvm_analysis_port #(uart_seq_item) tx_in_ap;  // Observed parallel TX input
  uvm_analysis_port #(uart_seq_item) tx_out_ap; // Observed serial uart_tx_o
  uvm_analysis_port #(uart_seq_item) rx_in_ap;  // Observed serial uart_rx_i
  uvm_analysis_port #(uart_seq_item) rx_out_ap; // Observed parallel RX output

  function new(string name = "uart_monitor", uvm_component parent = null);
    super.new(name, parent);
    tx_in_ap  = new("tx_in_ap",  this);
    tx_out_ap = new("tx_out_ap", this);
    rx_in_ap  = new("rx_in_ap",  this);
    rx_out_ap = new("rx_out_ap", this);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(virtual uart_if)::get(this, "", "vif", vif))
      `uvm_fatal("NO_VIF", "Virtual interface not found for uart_monitor")
    if (!uvm_config_db#(uart_cfg)::get(this, "", "cfg", cfg))
      `uvm_fatal("NO_CFG", "uart_cfg not found for uart_monitor")
  endfunction

  task run_phase(uvm_phase phase);
    @(posedge vif.rst_ni);
    fork
      mon_tx_parallel_in();
      mon_tx_serial_out();
      mon_rx_serial_in();
      mon_rx_parallel_out();
    join
  endtask

  task mon_tx_parallel_in();
    forever begin
      @(posedge vif.clk_i);
      if (vif.tx_valid_i && vif.tx_ready_o) begin
        uart_seq_item tr = uart_seq_item::type_id::create("tx_in_tr");
        tr.dir  = uart_seq_item::DIR_TX;
        tr.data = vif.tx_data_i;
        tx_in_ap.write(tr);
      end
    end
  endtask

  task mon_tx_serial_out();
    forever begin
      uart_seq_item tr;
      @(negedge vif.uart_tx_o);
      repeat (cfg.clks_per_bit / 2) @(posedge vif.clk_i);
      if (vif.uart_tx_o === 1'b0) begin
        tr = uart_seq_item::type_id::create("tx_out_tr");
        tr.dir = uart_seq_item::DIR_TX;
        for (int i = 0; i < 8; i++) begin
          repeat (cfg.clks_per_bit) @(posedge vif.clk_i);
          tr.data[i] = vif.uart_tx_o;
        end
        repeat (cfg.clks_per_bit) @(posedge vif.clk_i);
        tr.frame_err_obs = (vif.uart_tx_o !== 1'b1);
        tx_out_ap.write(tr);
      end
    end
  endtask

  task mon_rx_serial_in();
    forever begin
      uart_seq_item tr;
      @(negedge vif.uart_rx_i);
      repeat (cfg.clks_per_bit / 2) @(posedge vif.clk_i);
      if (vif.uart_rx_i === 1'b0) begin
        tr = uart_seq_item::type_id::create("rx_in_tr");
        tr.dir = uart_seq_item::DIR_RX;
        for (int i = 0; i < 8; i++) begin
          repeat (cfg.clks_per_bit) @(posedge vif.clk_i);
          tr.data[i] = vif.uart_rx_i;
        end
        repeat (cfg.clks_per_bit) @(posedge vif.clk_i);
        tr.inject_frame_err = (vif.uart_rx_i !== 1'b1);
        rx_in_ap.write(tr);
      end
    end
  endtask

  task mon_rx_parallel_out();
    forever begin
      @(posedge vif.clk_i);
      if (vif.rx_valid_o || vif.rx_frame_err_o) begin
        uart_seq_item tr = uart_seq_item::type_id::create("rx_out_tr");
        tr.dir           = uart_seq_item::DIR_RX;
        tr.data          = vif.rx_data_o;
        tr.frame_err_obs = vif.rx_frame_err_o;
        rx_out_ap.write(tr);
      end
    end
  endtask
endclass