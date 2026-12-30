//----------------------------------------------------------------------------
// test_top
//
// build_phase: constructs the environment configuration and calls its
// initialize() with the environment path, the interface names (matching
// the IF_NAME of each BFM in hdl_top) and the activity of each agent, then
// places it in uvm_config_db for the environment and constructs the
// environment.
// run_phase: starts decode_in_random_sequence (50 instructions) on the
// decode_in sequencer, reached through the agent configuration's
// sequencer handle.
//----------------------------------------------------------------------------
class test_top extends uvm_test;

  decode_env_configuration  env_cfg;
  decode_environment        env;
  decode_in_random_sequence decode_in_seq;

  string                  interface_names[]    = '{"decode_in_if", "decode_out_if"};
  uvm_active_passive_enum interface_activity[] = '{UVM_ACTIVE,     UVM_PASSIVE};

  `uvm_component_utils(test_top)

  function new(string name = "test_top", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);

    env_cfg = decode_env_configuration::type_id::create("env_cfg");
    env_cfg.initialize({get_full_name(), ".env"}, interface_names, interface_activity);
    uvm_config_db#(decode_env_configuration)::set(this, "env", "cfg", env_cfg);

    // Enable transaction recording for transaction viewing in the wave window.
    uvm_config_db#(uvm_bitstream_t)::set(this, "*", "recording_detail", UVM_FULL);

    env = decode_environment::type_id::create("env", this);
  endfunction

  virtual function void end_of_elaboration_phase(uvm_phase phase);
    super.end_of_elaboration_phase(phase);
    `uvm_info("TEST_TOP", {"Environment configuration:\n  ", env_cfg.convert2string()}, UVM_LOW)
  endfunction

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this, "decode_in_random_sequence running");
    // Allow the last instruction to propagate through Decode to the scoreboard.
    phase.get_objection().set_drain_time(this, 50ns);
    decode_in_seq = decode_in_random_sequence::type_id::create("decode_in_seq");
    decode_in_seq.start(env_cfg.decode_in_config.sequencer);
    phase.drop_objection(this, "decode_in_random_sequence done");
  endtask

endclass : test_top
