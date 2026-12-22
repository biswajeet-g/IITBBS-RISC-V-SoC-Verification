`ifndef GPIO_BASE_SEQ_SV
`define GPIO_BASE_SEQ_SV

class gpio_base_seq extends uvm_sequence #(gpio_seq_item);
  `uvm_object_utils(gpio_base_seq)

  function new(string name = "gpio_base_seq");
    super.new(name);
  endfunction

  task body();
    gpio_seq_item req;

    // 1. Test all 4 neumann boot modes on gpio_i[31:30]
    foreach (logic [1:0] mode[4]) begin
      // Handled explicitly below for clean QuestaSim compatibility
    end
    for (int m = 0; m < 4; m++) begin
      req = gpio_seq_item::type_id::create("req");
      start_item(req);
      req.pin_in      = {m[1:0], 30'h0};
      req.drive_mask  = 32'hC000_0000;
      req.hold_cycles = 3;
      req.is_boot_cfg = 1'b1;
      finish_item(req);
    end

    // 2. Corner cases: all 0s and all 1s
    req = gpio_seq_item::type_id::create("req");
    start_item(req);
    req.pin_in = 32'h0000_0000; req.drive_mask = 32'hFFFF_FFFF; req.hold_cycles = 2;
    finish_item(req);

    req = gpio_seq_item::type_id::create("req");
    start_item(req);
    req.pin_in = 32'hFFFF_FFFF; req.drive_mask = 32'hFFFF_FFFF; req.hold_cycles = 2;
    finish_item(req);

    // 3. Walking-1s on bits [7:0]
    for (int i = 0; i < 8; i++) begin
      req = gpio_seq_item::type_id::create("req");
      start_item(req);
      req.pin_in      = (32'h1 << i);
      req.drive_mask  = 32'h0000_00FF;
      req.hold_cycles = 2;
      finish_item(req);
    end

    // 4. Random transactions
    repeat (15) begin
      req = gpio_seq_item::type_id::create("req");
      start_item(req);
      if (!req.randomize()) `uvm_error("SEQ", "Randomization failed")
      finish_item(req);
    end
  endtask

endclass : gpio_base_seq

`endif