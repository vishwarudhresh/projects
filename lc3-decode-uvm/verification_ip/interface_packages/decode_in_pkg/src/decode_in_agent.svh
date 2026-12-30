//----------------------------------------------------------------------------
// decode_in_agent
//
// Retrieves its configuration from uvm_config_db. Always builds the
// monitor and coverage; builds the sequencer and driver, and connects
// them, only when the configuration is UVM_ACTIVE. The monitor's
// monitored_ap is routed to the agent's own analysis port, and coverage
// subscribes to that agent port.
//----------------------------------------------------------------------------
class decode_in_agent extends uvm_agent;

  decode_in_configuration cfg;

  decode_in_sequencer sequencer;
  decode_in_driver    driver;
  decode_in_monitor   monitor;
  decode_in_coverage  coverage;

  uvm_analysis_port#(decode_in_transaction) monitored_ap;

  `uvm_component_utils(decode_in_agent)

  function new(string name = "decode_in_agent", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);

    if (!uvm_config_db#(decode_in_configuration)::get(this, "", "cfg", cfg))
      `uvm_fatal("DECODE_IN_AGT", "decode_in_configuration not found in uvm_config_db")
    is_active = cfg.active;

    monitored_ap = new("monitored_ap", this);

    monitor = decode_in_monitor::type_id::create("monitor", this);
    monitor.cfg = cfg;

    if (cfg.has_coverage)
      coverage = decode_in_coverage::type_id::create("coverage", this);

    if (cfg.active == UVM_ACTIVE) begin
      sequencer = decode_in_sequencer::type_id::create("sequencer", this);
      driver    = decode_in_driver::type_id::create("driver", this);
      driver.cfg    = cfg;
      cfg.sequencer = sequencer;
    end

    `uvm_info("DECODE_IN_AGT", cfg.convert2string(), UVM_MEDIUM)
  endfunction

  virtual function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    monitor.monitored_ap.connect(monitored_ap);
    if (cfg.has_coverage)
      monitored_ap.connect(coverage.analysis_export);
    if (cfg.active == UVM_ACTIVE)
      driver.seq_item_port.connect(sequencer.seq_item_export);
  endfunction

endclass : decode_in_agent
