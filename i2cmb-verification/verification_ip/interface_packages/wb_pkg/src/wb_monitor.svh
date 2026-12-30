class wb_monitor extends ncsu_component#(.T(wb_transaction));
  
  virtual wb_if #(.ADDR_WIDTH(2), .DATA_WIDTH(8)) bus;
  wb_configuration cfg;
  ncsu_component#(wb_transaction) listener;
  
  function new(string name="", ncsu_component_base parent=null);
    super.new(name, parent);
  endfunction
  
  function void set_configuration(wb_configuration cfg);
    this.cfg = cfg;
  endfunction
  
  function void set_listener(ncsu_component#(wb_transaction) listener);
    this.listener = listener;
  endfunction
  
  virtual function void build();
    if (!ncsu_config_db#(virtual wb_if #(.ADDR_WIDTH(2), .DATA_WIDTH(8)))::get(get_full_name(), this.bus)) begin
      ncsu_fatal("wb_monitor", "Failed to get wb_if");
    end
  endfunction
  
  virtual task run();
    wb_transaction trans;
    forever begin
      @(posedge bus.clk_i);
      if (bus.cyc_o && bus.stb_o) begin
        trans = new("monitored");
        trans.addr = bus.adr_o;
        trans.write_read = !bus.we_o;
        @(posedge bus.ack_i);
        @(posedge bus.clk_i);
        if (trans.write_read == 0)
          trans.data = bus.dat_o;
        else
          trans.data = bus.dat_i;
        if (listener != null)
          listener.nb_put(trans);
      end
    end
  endtask
  
endclass
