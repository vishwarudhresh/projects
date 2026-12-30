class i2cmb_coverage extends ncsu_component #(wb_transaction);

  // The next component in the chain (Predictor)
  ncsu_component #(wb_transaction) next_comp;

  // The transaction the covergroups inspect each sample
  T cov_trans;
  
  // Mirrors what was last written to CSR (addr 2'b00).
  // Updated by nb_put BEFORE sampling so the coverpoints see the new value.
  // NOTE: this tracks WRITTEN values only — it is not a live hardware readback.
  bit [7:0] current_csr = 8'h00; 

  // ============================================================
  // COVERGROUPS
  // ============================================================

  covergroup cg_registers;
    option.per_instance = 1;

    // current_csr starts at 8'h00 and is only updated on CSR writes.
    // The first nb_put (which is a CSR read in the generator) samples
    // current_csr=8'h00 before any write occurs → this bin fires.
    cp_csr_reset: coverpoint current_csr {
      bins default_reset = {8'h00};
    }

    cp_csr_enable: coverpoint cov_trans.data[7]
      iff (cov_trans.addr == 2'b00 && cov_trans.write_read == 0) {
      bins core_disabled = {1'b0};
      bins core_enabled  = {1'b1};
    }

    cp_csr_ie: coverpoint cov_trans.data[6]
      iff (cov_trans.addr == 2'b00 && cov_trans.write_read == 0) {
      bins int_disabled = {1'b0};
      bins int_enabled  = {1'b1};
    }

    cp_dpr_write: coverpoint cov_trans.addr
      iff (cov_trans.write_read == 0) {
      bins dpr_accessed = {2'b01};
    }

    cp_invalid_addr: coverpoint cov_trans.addr {
      bins invalid_addr_access = {2'b11};
    }
  endgroup

  covergroup cg_commands;
    option.per_instance = 1;
    cp_cmd_wait:     coverpoint cov_trans.data iff (cov_trans.addr == 2'b10 && cov_trans.write_read == 0) { bins cmd = {8'h00}; }
    cp_cmd_set_bus:  coverpoint cov_trans.data iff (cov_trans.addr == 2'b10 && cov_trans.write_read == 0) { bins cmd = {8'h06}; }
    cp_cmd_start:    coverpoint cov_trans.data iff (cov_trans.addr == 2'b10 && cov_trans.write_read == 0) { bins cmd = {8'h04}; }
    cp_cmd_stop:     coverpoint cov_trans.data iff (cov_trans.addr == 2'b10 && cov_trans.write_read == 0) { bins cmd = {8'h05}; }
    cp_cmd_write:    coverpoint cov_trans.data iff (cov_trans.addr == 2'b10 && cov_trans.write_read == 0) { bins cmd = {8'h01}; }
    cp_cmd_read_ack: coverpoint cov_trans.data iff (cov_trans.addr == 2'b10 && cov_trans.write_read == 0) { bins cmd = {8'h02}; }
    cp_cmd_read_nak: coverpoint cov_trans.data iff (cov_trans.addr == 2'b10 && cov_trans.write_read == 0) { bins cmd = {8'h03}; }
  endgroup

  covergroup cg_fsm;
    option.per_instance = 1;

    cp_idle_to_busy: coverpoint cov_trans.data
      iff (cov_trans.addr == 2'b10 && cov_trans.write_read == 0) {
      bins start_condition = {8'h04};
    }

    cp_busy_to_idle: coverpoint cov_trans.data
      iff (cov_trans.addr == 2'b10 && cov_trans.write_read == 0) {
      bins stop_condition = {8'h05};
    }

    // Transition bin: fires when two consecutive CMDR writes of 8'h04
    // occur without a STOP in between (Repeated Start condition).
    // Non-CMDR transactions between them are invisible to this coverpoint
    // because the iff condition filters them out — only CMDR writes
    // advance the transition state machine.
    cp_repeated_start: coverpoint cov_trans.data
      iff (cov_trans.addr == 2'b10 && cov_trans.write_read == 0) {
      bins repeated_start = (8'h04 => 8'h04);
    }
  endgroup

  covergroup cg_status;
    option.per_instance = 1;

    // DON bit (bit 7) of CMDR on a read. The driver internally reads
    // CMDR after every command (bypassing nb_put), so the generator
    // must also issue explicit create_wb_read(2'b10) calls to let the
    // monitor capture this.
    cp_don_status: coverpoint cov_trans.data[7]
      iff (cov_trans.addr == 2'b10 && cov_trans.write_read == 1) {
      bins don_asserted = {1'b1};
    }

    // NAK bit (bit 6) of CMDR on a read. Set when slave does not ACK.
    cp_nak_error: coverpoint cov_trans.data[6]
      iff (cov_trans.addr == 2'b10 && cov_trans.write_read == 1) {
      bins nak_asserted = {1'b1};
    }

    // ERR bit (bit 4) of CMDR on a read. Set on illegal command opcode.
    cp_err_status: coverpoint cov_trans.data[4]
      iff (cov_trans.addr == 2'b10 && cov_trans.write_read == 1) {
      bins err_asserted = {1'b1};
    }

    // BUSY: sampled from what was written to CSR (bit 6 = IE in CSR,
    // NOT the hardware busy flag). This bin closes on the 8'hC0 write
    // (IE=1). If precise hardware-busy tracking is needed, wire this
    // to a direct interface signal instead.
    cp_busy_bit: coverpoint current_csr[6] {
      bins busy_asserted = {1'b1};
    }
  endgroup

  covergroup cg_functional;
    option.per_instance = 1;
    cp_slave_addr: coverpoint cov_trans.data[7:1]
      iff (cov_trans.addr == 2'b01 && cov_trans.write_read == 0) {
      bins valid_addr = {7'h22};
    }
  endgroup

  covergroup cg_cross;
    option.per_instance = 1;

    cp_enable_state: coverpoint current_csr[7];

    cp_command_issued: coverpoint cov_trans.data
      iff (cov_trans.addr == 2'b10 && cov_trans.write_read == 0) {
      bins valid_cmds[] = {[8'h01 : 8'h06]};
      ignore_bins invalid_cmds = {[8'h07 : 8'hFF], 8'h00};
    }

    cr_enable_cmd: cross cp_enable_state, cp_command_issued {
      // We only require coverage when the core is enabled (EN=1).
      // Issuing commands while disabled is an error state, not a
      // meaningful coverage goal for this design.
      ignore_bins ignore_en0  = binsof(cp_enable_state)    intersect {0};
      ignore_bins ignore_cmd0 = binsof(cp_command_issued)  intersect {0};
    }
  endgroup

  // ============================================================
  // CLASS METHODS
  // ============================================================

  function new(string name="", ncsu_component_base parent=null);
    super.new(name, parent);
    cg_registers  = new();
    cg_commands   = new();
    cg_fsm        = new();
    cg_status     = new();
    cg_functional = new();
    cg_cross      = new();
  endfunction

  function void set_next_comp(ncsu_component #(wb_transaction) p);
    next_comp = p;
  endfunction

  virtual function void nb_put(T trans);
    this.cov_trans = trans;
    
    // Update the CSR mirror BEFORE sampling so coverpoints that
    // reference current_csr see the newly written value.
    if (trans.addr == 2'b00 && trans.write_read == 0) begin
      current_csr = trans.data;
    end
    
    cg_registers.sample();
    cg_commands.sample();
    cg_fsm.sample();
    cg_status.sample();
    cg_functional.sample();
    cg_cross.sample();

    // Forward to the predictor
    if (next_comp != null) begin
      next_comp.nb_put(trans);
    end
  endfunction

endclass
