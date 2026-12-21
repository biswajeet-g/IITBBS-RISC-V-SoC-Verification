`uvm_analysis_imp_decl(_tx_in)
`uvm_analysis_imp_decl(_tx_out)
`uvm_analysis_imp_decl(_rx_in)
`uvm_analysis_imp_decl(_rx_out)

class uart_scoreboard extends uvm_scoreboard;
  `uvm_component_utils(uart_scoreboard)

  uvm_analysis_imp_tx_in  #(uart_seq_item, uart_scoreboard) tx_in_imp;
  uvm_analysis_imp_tx_out #(uart_seq_item, uart_scoreboard) tx_out_imp;
  uvm_analysis_imp_rx_in  #(uart_seq_item, uart_scoreboard) rx_in_imp;
  uvm_analysis_imp_rx_out #(uart_seq_item, uart_scoreboard) rx_out_imp;

  byte tx_exp_q[$];
  byte rx_exp_q[$];
  bit  rx_err_exp_q[$];

  int tx_pass, tx_fail;
  int rx_pass, rx_fail;

  function new(string name = "uart_scoreboard", uvm_component parent = null);
    super.new(name, parent);
    tx_in_imp  = new("tx_in_imp",  this);
    tx_out_imp = new("tx_out_imp", this);
    rx_in_imp  = new("rx_in_imp",  this);
    rx_out_imp = new("rx_out_imp", this);
  endfunction

  function void write_tx_in(uart_seq_item tr);
    tx_exp_q.push_back(tr.data);
  endfunction

  function void write_tx_out(uart_seq_item tr);
    byte exp;
    if (tx_exp_q.size() == 0) begin
      `uvm_error("SB_TX_UNEXP", $sformatf("Unexpected TX serial byte 0x%02h", tr.data))
      tx_fail++;
      return;
    end
    exp = tx_exp_q.pop_front();
    if (tr.data === exp && !tr.frame_err_obs) begin
      tx_pass++;
    end else begin
      `uvm_error("SB_TX_MISMATCH", $sformatf("TX mismatch: exp=0x%02h got=0x%02h ferr=%0b", exp, tr.data, tr.frame_err_obs))
      tx_fail++;
    end
  endfunction

  function void write_rx_in(uart_seq_item tr);
    rx_exp_q.push_back(tr.data);
    rx_err_exp_q.push_back(tr.inject_frame_err);
  endfunction

  function void write_rx_out(uart_seq_item tr);
    byte exp;
    bit  exp_err;
    if (rx_exp_q.size() == 0) begin
      `uvm_error("SB_RX_UNEXP", $sformatf("Unexpected RX parallel byte 0x%02h ferr=%0b", tr.data, tr.frame_err_obs))
      rx_fail++;
      return;
    end
    exp     = rx_exp_q.pop_front();
    exp_err = rx_err_exp_q.pop_front();
    if (exp_err && tr.frame_err_obs) begin
      rx_pass++;
    end else if (!exp_err && !tr.frame_err_obs && tr.data === exp) begin
      rx_pass++;
    end else begin
      `uvm_error("SB_RX_MISMATCH", $sformatf("RX mismatch: exp=0x%02h(err=%0b) got=0x%02h(err=%0b)", exp, exp_err, tr.data, tr.frame_err_obs))
      rx_fail++;
    end
  endfunction

  function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    `uvm_info("SB_SUMMARY", $sformatf(
      "\n  TX Pass: %0d  Fail: %0d\n  RX Pass: %0d  Fail: %0d\n  Pending TX: %0d  Pending RX: %0d",
      tx_pass, tx_fail, rx_pass, rx_fail, tx_exp_q.size(), rx_exp_q.size()), UVM_NONE)
  endfunction
endclass