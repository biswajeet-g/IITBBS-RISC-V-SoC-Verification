`ifndef GPIO_MONITOR_SV
`define GPIO_MONITOR_SV

class gpio_monitor extends uvm_monitor;
  `uvm_component_utils(gpio_monitor)

  virtual gpio_if.MON                  vif;
  uvm_analysis_port #(gpio_seq_item)   ap;

  function new(string name = "gpio_monitor", uvm_component parent = null);
    super.new(name, parent);
    ap = new("ap", this);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(virtual gpio_if.MON)::get(this, "", "vif", vif)) begin
      `uvm_fatal("NOVIF", "virtual gpio_if.MON not found in config_db")
    end
  endfunction

  task run_phase(uvm_phase phase);
    gpio_seq_item item;
    logic [31:0]  prev_in  = '0;
    logic [31:0]  prev_out = '0;
    logic [31:0]  prev_oe  = '0;
    logic         prev_irq = 1'b0;

    @(posedge vif.rst_ni);
    forever begin
      @(vif.mon_cb);
      if ((vif.mon_cb.gpio_i    !== prev_in)  ||
          (vif.mon_cb.gpio_o    !== prev_out) ||
          (vif.mon_cb.gpio_oe_o !== prev_oe)  ||
          (vif.mon_cb.gpio_irq  !== prev_irq)) begin

        item = gpio_seq_item::type_id::create("item");
        item.pin_in    = vif.mon_cb.gpio_i;
        item.pin_out   = vif.mon_cb.gpio_o;
        item.pin_oe    = vif.mon_cb.gpio_oe_o;
        item.irq_state = vif.mon_cb.gpio_irq;

        prev_in  = item.pin_in;
        prev_out = item.pin_out;
        prev_oe  = item.pin_oe;
        prev_irq = item.irq_state;

        ap.write(item);
      end
    end
  endtask

endclass : gpio_monitor

`endif