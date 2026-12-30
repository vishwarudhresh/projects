class i2cmb_environment extends ncsu_component;
  
  wb_agent wb_agt;
  i2c_agent i2c_agt;
  i2cmb_generator gen;
  i2cmb_predictor pred;
  i2cmb_scoreboard sb;
  i2cmb_coverage cov;
  i2cmb_env_configuration cfg;
  
  function new(string name="", ncsu_component_base parent=null);
    super.new(name, parent);
  endfunction
  
  function void set_configuration(i2cmb_env_configuration cfg);
    this.cfg = cfg;
  endfunction
  
  virtual function void build();
    if (cfg == null) begin
      cfg = new("env_cfg");
    end
    
    wb_agt = new("wb_agent", this);
    wb_agt.set_configuration(cfg.wb_cfg);
    wb_agt.build();
    
    i2c_agt = new("i2c_agent", this);
    i2c_agt.set_configuration(cfg.i2c_cfg);
    i2c_agt.build();
    
    gen = new("generator", this);
    gen.set_wb_agent(wb_agt);
    gen.set_i2c_agent(i2c_agt);
    
    pred = new("predictor", this);
    sb = new("scoreboard", this);
    cov = new("coverage", this);
    pred.set_scoreboard(sb);
    // Tell Coverage to forward its data to the Predictor
    cov.set_next_comp(pred);             

    // Tell Wishbone Monitor to send data to Coverage
    wb_agt.monitor.set_listener(cov);    
    
    // I2C Monitor remains attached to Scoreboard
    i2c_agt.monitor.set_listener(sb);
  endfunction
  
  virtual task run();
    fork
      wb_agt.run();
      i2c_agt.run();
    join_none
    
    gen.run();
    sb.report();
  endtask
  
endclass
