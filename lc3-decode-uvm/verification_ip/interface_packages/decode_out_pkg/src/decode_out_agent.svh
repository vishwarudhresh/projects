//----------------------------------------------------------------------------
// decode_out_agent
//
// Retrieves its configuration from uvm_config_db. Builds the monitor and
// coverage; decode_out has no stimulus, so there is no sequencer/driver
// even when the configuration requests UVM_ACTIVE. The monitor's
// monitored_ap is routed to the agent's own analysis port, and coverage
// subscribes to that agent port.
//----------------------------------------------------------------------------
class decode_out_agent extends uvm_agent;

  decode_out_configuration cfg;

  decode_out_monitor  monitor;
  decode_out_coverage coverage;

  uvm_analysis_port#(decode_out_transaction) monitored_ap;

  `uvm_component_utils(decode_out_agent)

  function new(string name = "decode_out_agent", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);

    if (!uvm_config_db#(decode_out_configuration)::get(this, "", "cfg", cfg))
      `uvm_fatal("DECODE_OUT_AGT", "decode_out_configuration not found in uvm_config_db")
    is_active = UVM_PASSIVE;

    monitored_ap = new("monitored_ap", this);

    monitor = decode_out_monitor::type_id::create("monitor", this);
    monitor.cfg = cfg;

    if (cfg.has_coverage)
      coverage = decode_out_coverage::type_id::create("coverage", this);

    `uvm_info("DECODE_OUT_AGT", cfg.convert2string(), UVM_MEDIUM)
  endfunction

  virtual function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    monitor.monitored_ap.connect(monitored_ap);
    if (cfg.has_coverage)
      monitored_ap.connect(coverage.analysis_export);
  endfunction

endclass : decode_out_agent
