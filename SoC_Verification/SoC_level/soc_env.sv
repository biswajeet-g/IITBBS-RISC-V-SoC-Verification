`ifndef SOC_ENV_SV
`define SOC_ENV_SV

class soc_env extends uvm_env;
  `uvm_component_utils(soc_env)

  ahb_env   m_ahb_env;
  apb_env   m_apb_env;
  gpio_env  m_gpio_env;
  spi_env   m_spi_env;
  uart_env  m_uart_env;

  soc_vseqr m_vseqr;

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
  endfunction

  virtual function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    // Connect each VIP agent's sequencer to the virtual sequencer.
    // Note: if any VIP uses a different handle name (e.g. .ag.sqr instead of .agent.seqr),
    // update that single line to match the VIP's *_env.sv / *_agent.sv.
    m_vseqr.ahb_seqr  = m_ahb_env.agent.seqr;
    m_vseqr.apb_seqr  = m_apb_env.agent.seqr;
    m_vseqr.gpio_seqr = m_gpio_env.agent.seqr;
    m_vseqr.spi_seqr  = m_spi_env.agent.seqr;
    m_vseqr.uart_seqr = m_uart_env.agent.seqr;
  endfunction
endclass

`endif