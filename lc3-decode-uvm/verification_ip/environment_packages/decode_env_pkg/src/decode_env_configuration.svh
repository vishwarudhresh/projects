//----------------------------------------------------------------------------
// decode_env_configuration
//
// Instantiates and constructs the configuration of every agent in the
// environment. initialize() is called from the test's build_phase with the
// environment path, the interface names and the activity of each agent;
// it calls each agent configuration's initialize() with that agent's path,
// interface name and activity. The agent configurations use the interface
// name to retrieve their BFM handles from uvm_config_db.
//
// Index order of interface_names[] / interface_activity[]:
//   0 : decode_in  agent
//   1 : decode_out agent
//----------------------------------------------------------------------------
class decode_env_configuration extends uvm_object;

  string environment_path;

  decode_in_configuration  decode_in_config;
  decode_out_configuration decode_out_config;

  `uvm_object_utils(decode_env_configuration)

  function new(string name = "decode_env_configuration");
    super.new(name);
    decode_in_config  = decode_in_configuration::type_id::create("decode_in_config");
    decode_out_config = decode_out_configuration::type_id::create("decode_out_config");
  endfunction

  virtual function void initialize(string                  environment_path,
                                   string                  interface_names[],
                                   uvm_active_passive_enum interface_activity[]);
    if (interface_names.size() != 2 || interface_activity.size() != 2)
      `uvm_fatal("DECODE_ENV_CFG", "initialize() expects 2 interface names and 2 activity settings")

    this.environment_path = environment_path;

    decode_in_config.initialize ({environment_path, ".decode_in_agt"},  interface_names[0], interface_activity[0]);
    decode_out_config.initialize({environment_path, ".decode_out_agt"}, interface_names[1], interface_activity[1]);
  endfunction

  virtual function string convert2string();
    return $sformatf("environment_path=%s\n  decode_in : %s\n  decode_out: %s",
                     environment_path,
                     decode_in_config.convert2string(),
                     decode_out_config.convert2string());
  endfunction

endclass : decode_env_configuration
