class i2c_driver extends ncsu_component#(.T(i2c_transaction));
  
  virtual i2c_if bus;
  i2c_configuration cfg;
  bit [7:0] read_data[$];
  
  function new(string name="", ncsu_component_base parent=null);
    super.new(name, parent);
  endfunction
  
  function void set_configuration(i2c_configuration cfg);
    this.cfg = cfg;
  endfunction
  
  virtual function void build();
    if (!ncsu_config_db#(virtual i2c_if)::get(get_full_name(), this.bus)) begin
      ncsu_fatal("i2c_driver", "Failed to get i2c_if");
    end
  endfunction
  
  virtual task bl_put(T trans);
    if (trans.operation == 1'b1) begin
      foreach(trans.data[i])
        read_data.push_back(trans.data[i]);
    end
  endtask
  
  virtual task run();
    bit op;
    bit [7:0] write_data[];
    bit transfer_complete;
    forever begin
      bus.wait_for_i2c_transfer(op, write_data);
      if (op == 1'b1 && read_data.size() > 0) begin
        bit [7:0] temp_data[];
        temp_data = new[read_data.size()];
        foreach(read_data[i]) temp_data[i] = read_data[i];
        bus.provide_read_data(temp_data, transfer_complete);
        read_data.delete();
      end
    end
  endtask
  
endclass
