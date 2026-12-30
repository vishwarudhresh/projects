class i2c_monitor extends ncsu_component#(.T(i2c_transaction));
  
  virtual i2c_if bus;
  i2c_configuration cfg;
  ncsu_component#(i2c_transaction) listener;
  
  function new(string name="", ncsu_component_base parent=null);
    super.new(name, parent);
  endfunction
  
  function void set_configuration(i2c_configuration cfg);
    this.cfg = cfg;
  endfunction
  
  function void set_listener(ncsu_component#(i2c_transaction) listener);
    this.listener = listener;
  endfunction
  
  virtual function void build();
    if (!ncsu_config_db#(virtual i2c_if)::get(get_full_name(), this.bus)) begin
      ncsu_fatal("i2c_monitor", "Failed to get i2c_if");
    end
  endfunction
  
  virtual task run();
    i2c_transaction trans;
    bit [6:0] addr;
    bit op;
    bit [7:0] data[];
    forever begin
      bus.monitor(addr, op, data);
      trans = new("monitored");
      trans.addr = addr;
      trans.operation = op;
      trans.data = new[data.size()];
      foreach(data[i]) trans.data[i] = data[i];
      if (listener != null)
        listener.nb_put(trans);
    end
  endtask
  
endclass
