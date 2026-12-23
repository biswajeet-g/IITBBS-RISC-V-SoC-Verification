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

  // 0 = standalone peripheral RTL mode (all VIPs active)
  // 1 = full SoC RTL mode (AHB & APB passive monitors, external VIPs active)
  bit soc_rtl_mode = 0;

  function new(string name = "soc_env", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    void'(uvm_config_db#(bit)::get(this, "", "soc_rtl_mode", soc_rtl_mode));

    if (soc_rtl_mode) begin
      uvm_config_db#(uvm_active_passive_enum)::set(this, "m_ahb_env*", "is_active", UVM_PASSIVE);
      uvm_config_db#(uvm_active_passive_enum)::set(this, "m_apb_env*", "is_active", UVM_PASSIVE);
    end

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

    if (!soc_rtl_mode) begin
      m_vseqr.ahb_seqr = m_ahb_env.sqr;
      m_vseqr.apb_seqr = m_apb_env.agt.sqr;
    end
    m_vseqr.gpio_seqr = m_gpio_env.agt.sqr;
    m_vseqr.spi_seqr  = m_spi_env.agt.seqr;
    m_vseqr.uart_seqr = m_uart_env.agt.sqr;

    // Connect all 5 VIP monitors to SoC scoreboard
    m_ahb_env.mon.ap.connect(m_scb.ahb_imp);
    m_apb_env.agt.mon.ap.connect(m_scb.apb_imp);
    m_gpio_env.agt.mon.ap.connect(m_scb.gpio_imp);
    m_spi_env.agt.mon.ap.connect(m_scb.spi_imp);
    m_uart_env.agt.mon.tx_in_ap.connect(m_scb.uart_tx_in_imp);
    m_uart_env.agt.mon.tx_out_ap.connect(m_scb.uart_tx_out_imp);
    m_uart_env.agt.mon.rx_in_ap.connect(m_scb.uart_rx_in_imp);
    m_uart_env.agt.mon.rx_out_ap.connect(m_scb.uart_rx_out_imp);
  endfunction
endclass

`endif