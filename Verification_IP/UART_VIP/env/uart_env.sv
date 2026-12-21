class uart_env extends uvm_env;
  `uvm_component_utils(uart_env)

  uart_agent      agt;
  uart_scoreboard sb;
  uart_coverage   cov;

  function new(string name = "uart_env", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    agt = uart_agent::type_id::create("agt", this);
    sb  = uart_scoreboard::type_id::create("sb",  this);
    cov = uart_coverage::type_id::create("cov", this);
  endfunction

  function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    agt.mon.tx_in_ap.connect(sb.tx_in_imp);
    agt.mon.tx_out_ap.connect(sb.tx_out_imp);
    agt.mon.rx_in_ap.connect(sb.rx_in_imp);
    agt.mon.rx_out_ap.connect(sb.rx_out_imp);

    agt.mon.tx_out_ap.connect(cov.analysis_export);
    agt.mon.rx_out_ap.connect(cov.analysis_export);
  endfunction
endclass
