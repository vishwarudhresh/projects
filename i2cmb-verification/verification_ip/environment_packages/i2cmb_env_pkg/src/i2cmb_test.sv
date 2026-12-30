class i2cmb_test extends ncsu_component;
  
  i2cmb_environment env;
  i2cmb_env_configuration cfg;
  
  function new(string name="", ncsu_component_base parent=null);
    super.new(name, parent);
  endfunction
  
  virtual function void build();
    cfg = new("cfg");
    env = new("environment", this);
    env.set_configuration(cfg);
    env.build();
  endfunction
  
  virtual task run();
    env.run();
  endtask
  
endclass
