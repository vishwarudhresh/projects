//----------------------------------------------------------------------------
// decode_environment
//
// Instantiates and constructs both agents, the predictor and the
// scoreboard, and connects:
//   decode_in_agt.monitored_ap  -> predictor.analysis_export
//   predictor.analysis_port     -> scoreboard.expected_export
//   decode_out_agt.monitored_ap -> scoreboard.actual_export
//----------------------------------------------------------------------------
class decode_environment extends uvm_env;

  decode_env_configuration cfg;

  decode_in_agent   decode_in_agt;
  decode_out_agent  decode_out_agt;
  decode_predictor  predictor;
  decode_scoreboard scoreboard;

  `uvm_component_utils(decode_environment)

  function new(string name = "decode_environment", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);

    if (!uvm_config_db#(decode_env_configuration)::get(this, "", "cfg", cfg))
      `uvm_fatal("DECODE_ENV", "decode_env_configuration not found in uvm_config_db")

    decode_in_agt  = decode_in_agent  ::type_id::create("decode_in_agt",  this);
    decode_out_agt = decode_out_agent ::type_id::create("decode_out_agt", this);
    predictor      = decode_predictor ::type_id::create("predictor",      this);
    scoreboard     = decode_scoreboard::type_id::create("scoreboard",     this);
  endfunction

  virtual function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    decode_in_agt.monitored_ap.connect(predictor.analysis_export);
    predictor.analysis_port.connect(scoreboard.expected_export);
    decode_out_agt.monitored_ap.connect(scoreboard.actual_export);
  endfunction

endclass : decode_environment
