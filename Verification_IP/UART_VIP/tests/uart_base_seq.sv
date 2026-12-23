class uart_base_seq extends uvm_sequence #(uart_seq_item);
  `uvm_object_utils(uart_base_seq)

  function new(string name = "uart_base_seq");
    super.new(name);
  endfunction

  task body();
    uart_seq_item req;
    bit [7:0] corner_bytes[4] = '{8'h00, 8'hFF, 8'hAA, 8'h55};

    // 1. 4 directed corner TX bytes + 16 random TX bytes (parallel -> serial)
    foreach (corner_bytes[i]) begin
      req = uart_seq_item::type_id::create("tx_corner_req");
      start_item(req);
      assert(req.randomize() with { dir == uart_seq_item::DIR_TX; data == corner_bytes[i]; });
      finish_item(req);
    end

    repeat (16) begin
      req = uart_seq_item::type_id::create("tx_req");
      start_item(req);
      assert(req.randomize() with { dir == uart_seq_item::DIR_TX; });
      finish_item(req);
    end

    // 2. 4 directed corner RX bytes + 16 random RX bytes (serial -> parallel)
    foreach (corner_bytes[i]) begin
      req = uart_seq_item::type_id::create("rx_corner_req");
      start_item(req);
      assert(req.randomize() with { dir == uart_seq_item::DIR_RX; data == corner_bytes[i]; inject_frame_err == 1'b0; });
      finish_item(req);
    end

    repeat (16) begin
      req = uart_seq_item::type_id::create("rx_req");
      start_item(req);
      assert(req.randomize() with { dir == uart_seq_item::DIR_RX; inject_frame_err == 1'b0; });
      finish_item(req);
    end

    // 3. 1 RX framing-error injection
    req = uart_seq_item::type_id::create("rx_ferr_req");
    start_item(req);
    assert(req.randomize() with { dir == uart_seq_item::DIR_RX; inject_frame_err == 1'b1; });
    finish_item(req);
  endtask
endclass