`ifndef GPIO_DRIVER_SV
`define GPIO_DRIVER_SV

class gpio_driver extends uvm_driver #(gpio_seq_item);
  `uvm_component_utils(gpio_driver)

  virtual gpio_if.DRV vif;
  logic [31:0]        cur_gpio_i;

  function new(string name = "gpio_driver", uvm_component parent = null);
    super.new(name, parent);
    cur_gpio_i = 32'h0;
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(virtual gpio_if.DRV)::get(this, "", "vif", vif)) begin
      `uvm_fatal("NOVIF", "virtual gpio_if.DRV not found in config_db")
    end
  endfunction

  task run_phase(uvm_phase phase);
    gpio_seq_item req;

    // Wait for reset de-assertion
    vif.drv_cb.gpio_i <= 32'h0;
    @(posedge vif.rst_ni);
    @(vif.drv_cb);

    forever begin
      seq_item_port.get_next_item(req);
      drive_item(req);
      seq_item_port.item_done();
    end
  endtask

  task drive_item(gpio_seq_item req);
    // Apply mask so unselected pins retain their previous state
    cur_gpio_i = (cur_gpio_i & ~req.drive_mask) | (req.pin_in & req.drive_mask);
    vif.drv_cb.gpio_i <= cur_gpio_i;

    `uvm_info("GPIO_DRV", $sformatf("Driving gpio_i=0x%08h (mask=0x%08h) for %0d cycles",
              cur_gpio_i, req.drive_mask, req.hold_cycles), UVM_MEDIUM)

    repeat (req.hold_cycles) @(vif.drv_cb);
  endtask

endclass : gpio_driver

`endif