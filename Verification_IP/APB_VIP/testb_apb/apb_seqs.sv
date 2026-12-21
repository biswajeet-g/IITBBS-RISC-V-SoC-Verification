class apb_wr_rd_seq extends uvm_sequence #(apb_seq_item);
  `uvm_object_utils(apb_wr_rd_seq)

  function new(string name = "apb_wr_rd_seq");
    super.new(name);
  endfunction

  task body();
    apb_seq_item tr;
    // 1. Write 0xDEAD_BEEF to address 0x04
    tr = apb_seq_item::type_id::create("tr");
    start_item(tr);
    assert(tr.randomize() with { addr == 32'h04; write == 1'b1; data == 32'hDEAD_BEEF; });
    finish_item(tr);

    // 2. Read back from address 0x04
    tr = apb_seq_item::type_id::create("tr");
    start_item(tr);
    assert(tr.randomize() with { addr == 32'h04; write == 1'b0; });
    finish_item(tr);
  endtask
endclass

class apb_rand_seq extends uvm_sequence #(apb_seq_item);
  `uvm_object_utils(apb_rand_seq)
  int num_txns = 40;

  function new(string name = "apb_rand_seq");
    super.new(name);
  endfunction

  task body();
    repeat (num_txns) begin
      apb_seq_item tr = apb_seq_item::type_id::create("tr");
      start_item(tr);
      assert(tr.randomize());
      finish_item(tr);
    end
  endtask
endclass