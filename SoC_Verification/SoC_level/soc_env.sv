`ifndef SOC_ENV_SV
`define SOC_ENV_SV

class soc_env extends uvm_env;
  `uvm_component_utils(soc_env)

  ahb_env        m_ahb_env;
  apb_env        m_apb_env;
  gpio_env       m_gpio_env;
  spi_env        m_spi_env;
  uart_env       m_uart_env;

  soc_vseqr      m_vseqr;
  soc_scoreboard m_scb;

  function new(string name = "soc_env", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    m_ahb_env  = ahb_env::type_id::create("m_ahb_env", this);
    m_apb_env  = apb_env::type_id::create("m_apb_env", this);
    m_gpio_env = gpio_env::type_id::create("m_gpio_env", this);
    m_spi_env  = spi_env::type_id::create("m_spi_env", this);
    m_uart_env = uart_env::type_id::create("m_uart_env", this);

    m_vseqr    = soc_vseqr::type_id::create("m_vseqr", this);
    m_scb      = soc_scoreboard::type_id::create("m_scb", this);
  endfunction

  virtual function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    // Connect VIP sequencers to virtual sequencer
    m_vseqr.ahb_seqr  = m_ahb_env.sqr;
    m_vseqr.apb_seqr  = m_apb_env.agt.sqr;
    m_vseqr.gpio_seqr = m_gpio_env.agt.sqr;
    m_vseqr.spi_seqr  = m_spi_env.agt.seqr;
    m_vseqr.uart_seqr = m_uart_env.agt.sqr;

    // Connect VIP monitors to SoC scoreboard
    m_ahb_env.mon.ap.connect(m_scb.ahb_imp);
    m_apb_env.agt.mon.ap.connect(m_scb.apb_imp);
    m_gpio_env.agt.mon.ap.connect(m_scb.gpio_imp);
    m_spi_env.agt.mon.ap.connect(m_scb.spi_imp);

    // Connect all 4 UART monitor analysis ports
    m_uart_env.agt.mon.tx_in_ap.connect(m_scb.uart_tx_in_imp);
    m_uart_env.agt.mon.tx_out_ap.connect(m_scb.uart_tx_out_imp);
    m_uart_env.agt.mon.rx_in_ap.connect(m_scb.uart_rx_in_imp);
    m_uart_env.agt.mon.rx_out_ap.connect(m_scb.uart_rx_out_imp);
  endfunction
endclass

`endif