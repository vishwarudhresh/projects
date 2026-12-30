class i2c_agent extends ncsu_component#(.T(i2c_transaction));
  
  i2c_driver driver;
  i2c_monitor monitor;
  i2c_configuration cfg;
  
  function new(string name="", ncsu_component_base parent=null);
    super.new(name, parent);
  endfunction
  
  function void set_configuration(i2c_configuration cfg);
    this.cfg = cfg;
  endfunction
  
  virtual function void build();
    if (cfg == null) begin
      cfg = new("i2c_cfg");
    end
    driver = new("driver", this);
    driver.set_configuration(cfg);
    driver.build();
    monitor = new("monitor", this);
    monitor.set_configuration(cfg);
    monitor.build();
  endfunction
  
  virtual task run();
    fork
      driver.run();
      monitor.run();
    join_none
  endtask
  
  virtual task bl_put(T trans);
    driver.bl_put(trans);
  endtask
  
  function i2c_monitor get_monitor();
    return monitor;
  endfunction
  
endclass
