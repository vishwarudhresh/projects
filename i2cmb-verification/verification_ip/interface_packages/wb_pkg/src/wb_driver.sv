class wb_driver extends ncsu_component#(.T(wb_transaction));
  
  virtual wb_if #(.ADDR_WIDTH(2), .DATA_WIDTH(8)) bus;
  wb_configuration cfg;

  // Cycles to wait for IRQ before giving up.
  // 10000 >> any legitimate I2C transaction at the sim clock rate.
  parameter int IRQ_TIMEOUT_CYCLES = 10000;
  
  function new(string name="", ncsu_component_base parent=null);
    super.new(name, parent);
  endfunction
  
  function void set_configuration(wb_configuration cfg);
    this.cfg = cfg;
  endfunction
  
  virtual function void build();
    if (!ncsu_config_db#(virtual wb_if #(.ADDR_WIDTH(2), .DATA_WIDTH(8)))::get(get_full_name(), this.bus)) begin
      ncsu_fatal("wb_driver", "Failed to get wb_if");
    end
  endfunction

  // ----------------------------------------------------------------
  // wait_for_interrupt_safe
  // Polls bus.irq_i each rising clock edge. Returns when IRQ asserts
  // or after IRQ_TIMEOUT_CYCLES, whichever comes first.
  // ----------------------------------------------------------------
  virtual task wait_for_interrupt_safe(output bit timed_out);
    int count;
    timed_out = 0;
    count     = 0;
    while (!bus.irq_i) begin
      @(posedge bus.clk_i);
      count++;
      if (count >= IRQ_TIMEOUT_CYCLES) begin
        $display("[WB_DRIVER] WARNING: IRQ timeout after %0d cycles — bus stuck, skipping CMDR clear",
                 IRQ_TIMEOUT_CYCLES);
        timed_out = 1;
        return;
      end
    end
  endtask

  // ----------------------------------------------------------------
  // bl_put
  //
  // For CMDR writes (addr 2'b10):
  //   - Wait for IRQ (command done, success OR error like NAK/ERR)
  //   - If IRQ fired normally: read CMDR to clear DON and drop IRQ.
  //     The monitor sees this read → nb_put fires → cp_don_status hits.
  //   - If TIMEOUT: do NOT read CMDR. The DUT is mid-transaction and
  //     CMDR may hold NAK/ERR status bits. Leaving them unread lets
  //     the generator's next explicit create_wb_read(2'b10) capture
  //     them for cp_nak_error coverage.
  // ----------------------------------------------------------------
  virtual task bl_put(T trans);
    bit [7:0] dummy_status;
    bit       timed_out;
    
    if (trans.write_read == 0) begin
      bus.master_write(trans.addr, trans.data);
      
      if (trans.addr == 2'b10) begin
        wait_for_interrupt_safe(timed_out);
        
        if (!timed_out) begin
          // Normal completion: read CMDR to clear DON and drop IRQ.
          bus.master_read(2'b10, dummy_status);
        end
        // On timeout: leave CMDR status intact for generator to read.
      end
      
    end else begin
      bus.master_read(trans.addr, trans.data);
    end
  endtask
  
  virtual task run();
  endtask
  
endclass
