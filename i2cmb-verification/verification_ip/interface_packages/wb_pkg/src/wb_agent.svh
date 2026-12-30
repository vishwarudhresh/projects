class wb_agent extends ncsu_component#(.T(wb_transaction));
  
  wb_driver driver;
  wb_monitor monitor;
  wb_configuration cfg;
  
  function new(string name="", ncsu_component_base parent=null);
    super.new(name, parent);
  endfunction
  
  function void set_configuration(wb_configuration cfg);
    this.cfg = cfg;
  endfunction
  
  virtual function void build();
    if (cfg == null) begin
      cfg = new("wb_cfg");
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
  
  function wb_monitor get_monitor();
    return monitor;
  endfunction
  
endclass
