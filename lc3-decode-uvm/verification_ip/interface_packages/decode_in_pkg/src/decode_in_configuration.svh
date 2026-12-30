//----------------------------------------------------------------------------
// decode_in_configuration
//
// Agent configuration. initialize() is called by the environment
// configuration with the agent's path, the interface name and the agent's
// activity. It uses the interface name to retrieve the BFM handles that
// hdl_top placed in uvm_config_db, then places itself in uvm_config_db at
// the agent's path so the agent can retrieve it. The agent fills in the
// sequencer handle during build so tests can start sequences through the
// configuration.
//----------------------------------------------------------------------------
class decode_in_configuration extends uvm_object;

  string                  agent_path;
  string                  intf_name;
  uvm_active_passive_enum active = UVM_ACTIVE;
  bit                     has_coverage = 1;

  decode_in_driver_bfm_base  driver_bfm;
  decode_in_monitor_bfm_base monitor_bfm;
  decode_in_sequencer        sequencer;

  `uvm_object_utils(decode_in_configuration)

  function new(string name = "decode_in_configuration");
    super.new(name);
  endfunction

  virtual function void initialize(string agent_path, string intf_name,
                                   uvm_active_passive_enum activity);
    this.agent_path = agent_path;
    this.intf_name  = intf_name;
    this.active     = activity;

    if (!uvm_config_db#(decode_in_monitor_bfm_base)::get(null, "*", {intf_name, "_monitor_bfm"}, monitor_bfm))
      `uvm_fatal("DECODE_IN_CFG", {"Monitor BFM not found in uvm_config_db: ", intf_name, "_monitor_bfm"})

    if (active == UVM_ACTIVE)
      if (!uvm_config_db#(decode_in_driver_bfm_base)::get(null, "*", {intf_name, "_driver_bfm"}, driver_bfm))
        `uvm_fatal("DECODE_IN_CFG", {"Driver BFM not found in uvm_config_db: ", intf_name, "_driver_bfm"})

    uvm_config_db#(decode_in_configuration)::set(null, agent_path, "cfg", this);
  endfunction

  virtual function string convert2string();
    return $sformatf("agent_path=%s intf_name=%s active=%s has_coverage=%0b driver_bfm=%s monitor_bfm=%s sequencer=%s",
                     agent_path, intf_name, active.name(), has_coverage,
                     (driver_bfm  == null) ? "null" : "set",
                     (monitor_bfm == null) ? "null" : "set",
                     (sequencer   == null) ? "null" : sequencer.get_full_name());
  endfunction

endclass : decode_in_configuration
