//----------------------------------------------------------------------------
// decode_out_configuration
//
// Agent configuration. initialize() is called by the environment
// configuration with the agent's path, the interface name and the agent's
// activity; it retrieves the monitor BFM handle by interface name and
// places itself in uvm_config_db at the agent's path. decode_out only
// observes DUT outputs, so the agent is always used passively and the
// sequencer handle stays null.
//----------------------------------------------------------------------------
class decode_out_configuration extends uvm_object;

  string                  agent_path;
  string                  intf_name;
  uvm_active_passive_enum active = UVM_PASSIVE;
  bit                     has_coverage = 1;

  decode_out_monitor_bfm_base           monitor_bfm;
  uvm_sequencer#(decode_out_transaction) sequencer;

  `uvm_object_utils(decode_out_configuration)

  function new(string name = "decode_out_configuration");
    super.new(name);
  endfunction

  virtual function void initialize(string agent_path, string intf_name,
                                   uvm_active_passive_enum activity);
    this.agent_path = agent_path;
    this.intf_name  = intf_name;
    this.active     = activity;

    if (active == UVM_ACTIVE)
      `uvm_warning("DECODE_OUT_CFG", "decode_out observes DUT outputs only; agent will run passive")

    if (!uvm_config_db#(decode_out_monitor_bfm_base)::get(null, "*", {intf_name, "_monitor_bfm"}, monitor_bfm))
      `uvm_fatal("DECODE_OUT_CFG", {"Monitor BFM not found in uvm_config_db: ", intf_name, "_monitor_bfm"})

    uvm_config_db#(decode_out_configuration)::set(null, agent_path, "cfg", this);
  endfunction

  virtual function string convert2string();
    return $sformatf("agent_path=%s intf_name=%s active=%s has_coverage=%0b monitor_bfm=%s",
                     agent_path, intf_name, active.name(), has_coverage,
                     (monitor_bfm == null) ? "null" : "set");
  endfunction

endclass : decode_out_configuration
