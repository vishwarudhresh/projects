class i2cmb_generator extends ncsu_component#(.T(wb_transaction));
  
  wb_agent wb_agt;
  i2c_agent i2c_agt;
  
  function new(string name="", ncsu_component_base parent=null);
    super.new(name, parent);
  endfunction
  
  function void set_wb_agent(wb_agent agt);
    this.wb_agt = agt;
  endfunction
  
  function void set_i2c_agent(i2c_agent agt);
    this.i2c_agt = agt;
  endfunction

  function wb_transaction create_wb_write(bit [1:0] addr, bit [7:0] data);
    wb_transaction t = new("wb_write");
    t.addr = addr; t.data = data; t.write_read = 0;
    return t;
  endfunction
  
  function wb_transaction create_wb_read(bit [1:0] addr);
    wb_transaction t = new("wb_read");
    t.addr = addr; t.write_read = 1;
    return t;
  endfunction

  task push_i2c_byte(bit [7:0] val);
    i2c_transaction i2c_trans;
    i2c_trans           = new("slave_resp");
    i2c_trans.operation = 1'b1;
    i2c_trans.data      = new[1];
    i2c_trans.data[0]   = val;
    i2c_agt.bl_put(i2c_trans);
  endtask

  // One transfer with n data bytes. Only slave 0x22 answers; for any other
  // address the transfer ends after the address byte is not acknowledged.
  task do_transfer(bit [6:0] addr, bit read, bit [7:0] bytes[]);
    bit present = (addr == 7'h22);
    if (read && present)
      foreach (bytes[i]) push_i2c_byte(bytes[i]);
    wb_agt.bl_put(create_wb_write(2'b10, 8'h04));            // START
    wb_agt.bl_put(create_wb_write(2'b01, {addr, read}));
    wb_agt.bl_put(create_wb_write(2'b10, 8'h01));            // address byte
    if (present)
      foreach (bytes[i])
        if (read) begin
          wb_agt.bl_put(create_wb_write(2'b10, (i == bytes.size() - 1) ? 8'h03 : 8'h02));
          wb_agt.bl_put(create_wb_read(2'b01));
        end else begin
          wb_agt.bl_put(create_wb_write(2'b01, bytes[i]));
          wb_agt.bl_put(create_wb_write(2'b10, 8'h01));
        end
    wb_agt.bl_put(create_wb_write(2'b10, 8'h05));            // STOP
  endtask

  // Seed-dependent address, direction, length and data.
  task random_transfers(int count);
    bit [6:0] addr;
    bit       read;
    int       len;
    bit [7:0] bytes[];
    repeat (count) begin
      if (!std::randomize(addr, read, len) with {
            addr dist { 7'h22 := 4, [7'h08:7'h21] :/ 1, [7'h23:7'h77] :/ 1 };
            len inside {[1:8]};
          })
        ncsu_fatal("i2cmb_generator", "randomize failed");
      bytes = new[len];
      foreach (bytes[i])
        if (!std::randomize(bytes[i]) with {
              bytes[i] dist { 8'h00 := 1, [8'h01:8'hFE] :/ 6, 8'hFF := 1 };
            })
          ncsu_fatal("i2cmb_generator", "randomize failed");
      do_transfer(addr, read, bytes);
    end
  endtask

  virtual task run();
    bit [7:0] corner[];

    // ==============================================================
    // STEP 0 — Read CSR before any write → cp_csr_reset
    // nb_put updates current_csr BEFORE sample(). A read does not
    // update current_csr, so current_csr stays 8'h00 → bin fires.
    // ==============================================================
    wb_agt.bl_put(create_wb_read(2'b00));

    // ==============================================================
    // STEP 1 — Initialization
    // ==============================================================
    wb_agt.bl_put(create_wb_write(2'b00, 8'hC0));   // EN=1,IE=1
    wb_agt.bl_put(create_wb_write(2'b01, 8'h00));   // DPR = bus 0
    wb_agt.bl_put(create_wb_write(2'b10, 8'h06));   // SET BUS → cp_cmd_set_bus

    // ==============================================================
    // EDGE CASE A — Invalid address → cp_invalid_addr
    // addr 2'b11 is not CMDR so no IRQ wait, no hang risk.
    // ==============================================================
    wb_agt.bl_put(create_wb_write(2'b11, 8'hAB));

    // ==============================================================
    // EDGE CASE B — IE only (EN=0, IE=1) → cp_csr_ie(int_enabled)
    //               with EN=0, cp_csr_enable(core_disabled)
    // ==============================================================
    wb_agt.bl_put(create_wb_write(2'b00, 8'h40));   // EN=0, IE=1
    wb_agt.bl_put(create_wb_read(2'b00));
    wb_agt.bl_put(create_wb_write(2'b00, 8'hC0));   // restore

    // ==============================================================
    // TEST 1 — Write 32 bytes (0–31) to slave 0x22
    // ==============================================================
    wb_agt.bl_put(create_wb_write(2'b10, 8'h04));   // START
    wb_agt.bl_put(create_wb_write(2'b01, 8'h44));   // 0x22<<1|W
    wb_agt.bl_put(create_wb_write(2'b10, 8'h01));   // WRITE
    for (int i = 0; i < 32; i++) begin
      wb_agt.bl_put(create_wb_write(2'b01, i[7:0]));
      wb_agt.bl_put(create_wb_write(2'b10, 8'h01));
    end
    wb_agt.bl_put(create_wb_write(2'b10, 8'h05));   // STOP

    // ==============================================================
    // TEST 2 — Read 32 bytes (100–131) from slave 0x22
    // ==============================================================
    for (int i = 0; i < 32; i++)
      push_i2c_byte(8'(100 + i));
    
    wb_agt.bl_put(create_wb_write(2'b10, 8'h04));   // START
    wb_agt.bl_put(create_wb_write(2'b01, 8'h45));   // 0x22<<1|R
    wb_agt.bl_put(create_wb_write(2'b10, 8'h01));   // WRITE (send addr)
    for (int i = 0; i < 32; i++) begin
      if (i == 31)
        wb_agt.bl_put(create_wb_write(2'b10, 8'h03)); // READ+NAK
      else
        wb_agt.bl_put(create_wb_write(2'b10, 8'h02)); // READ+ACK
      wb_agt.bl_put(create_wb_read(2'b01));
    end
    wb_agt.bl_put(create_wb_write(2'b10, 8'h05));   // STOP

    // ==============================================================
    // TEST 3 — 64 alternating write/read transfers
    // ==============================================================
    for (int i = 0; i < 64; i++) begin
      push_i2c_byte(8'(63 - i));
      
      wb_agt.bl_put(create_wb_write(2'b10, 8'h04));
      wb_agt.bl_put(create_wb_write(2'b01, 8'h44));
      wb_agt.bl_put(create_wb_write(2'b10, 8'h01));
      wb_agt.bl_put(create_wb_write(2'b01, 8'(64 + i)));
      wb_agt.bl_put(create_wb_write(2'b10, 8'h01));
      wb_agt.bl_put(create_wb_write(2'b10, 8'h05));

      wb_agt.bl_put(create_wb_write(2'b10, 8'h04));
      wb_agt.bl_put(create_wb_write(2'b01, 8'h45));
      wb_agt.bl_put(create_wb_write(2'b10, 8'h01));
      wb_agt.bl_put(create_wb_write(2'b10, 8'h03)); // READ+NAK
      wb_agt.bl_put(create_wb_read(2'b01));
      wb_agt.bl_put(create_wb_write(2'b10, 8'h05));
    end

    // ==============================================================
    // EDGE CASE C — Repeated Start → cp_repeated_start
    // --------------------------------------------------------------
    // The transition bin (8'h04 => 8'h04) tracks CONSECUTIVE CMDR
    // writes. Any WRITE (8'h01) between two STARTs resets the chain:
    //   START(8'h04) → WRITE(8'h01) → WRITE(8'h01) → START(8'h04)
    //   gives transition 8'h01→8'h04, NOT 8'h04→8'h04.
    //
    // Fix: issue two CMDR writes of 8'h04 back-to-back with no
    // other CMDR write between them. The iicmb core sees a repeated
    // start condition (START before STOP of previous transaction).
    // The STOP after cleans up the bus state.
    // ==============================================================
    $display("\n--- REPEATED START ---");
    wb_agt.bl_put(create_wb_write(2'b10, 8'h04));   // START #1 — first  8'h04 to CMDR
    wb_agt.bl_put(create_wb_write(2'b10, 8'h04));   // START #2 — second 8'h04 to CMDR
                                                     // → (8'h04 => 8'h04) transition fires
    wb_agt.bl_put(create_wb_write(2'b10, 8'h05));   // STOP — recover bus

    // ==============================================================
    // EDGE CASE D — NAK error → cp_nak_error
    // --------------------------------------------------------------
    // Address non-existent slave 0x7F (addr byte 8'hFE).
    // iicmb sends address, gets no ACK → sets NAK bit (CMDR[6]).
    //
    // If IRQ fires (normal NAK detection):
    //   The driver reads CMDR internally clearing NAK. The monitor
    //   captures that read with NAK=1 → cp_nak_error fires there.
    //
    // If IRQ never fires (bus stuck, timeout):
    //   The updated driver SKIPS the internal CMDR read on timeout.
    //   Our explicit create_wb_read(2'b10) below then sees CMDR
    //   with whatever status the DUT set → cp_nak_error may fire.
    //
    // CRITICAL: read CMDR BEFORE issuing STOP. The STOP command
    // triggers another bl_put cycle (IRQ wait + internal CMDR read)
    // which would clear all status bits before our read sees them.
    // ==============================================================
    $display("\n--- NAK ERROR ---");
    wb_agt.bl_put(create_wb_write(2'b10, 8'h04));   // START
    wb_agt.bl_put(create_wb_write(2'b01, 8'hFE));   // addr 0x7F + W (no slave)
    wb_agt.bl_put(create_wb_write(2'b10, 8'h01));   // WRITE → NAK → IRQ or timeout
    wb_agt.bl_put(create_wb_read(2'b10));            // read CMDR NOW (BEFORE STOP)
                                                     // → cp_nak_error if NAK bit set
    wb_agt.bl_put(create_wb_write(2'b10, 8'h05));   // STOP — clean up

    // ==============================================================
    // EDGE CASE E — ERR status → cp_err_status
    // Undefined opcode 8'h07 → iicmb sets ERR bit (CMDR[4]) + IRQ.
    // ==============================================================
    $display("\n--- ERR STATUS ---");
    wb_agt.bl_put(create_wb_write(2'b10, 8'h04));   // START
    wb_agt.bl_put(create_wb_write(2'b01, 8'h44));   // addr 0x22 + W
    wb_agt.bl_put(create_wb_write(2'b10, 8'h01));   // WRITE (send addr)
    wb_agt.bl_put(create_wb_write(2'b10, 8'h07));   // ILLEGAL → ERR + IRQ or timeout
    wb_agt.bl_put(create_wb_write(2'b10, 8'h05));   // STOP

    // ==============================================================
    // EDGE CASE G - WAIT command, SET BUS to a bus that does not exist,
    // and a READ command with no START before it
    // ==============================================================
    wb_agt.bl_put(create_wb_write(2'b01, 8'h00));   // 0 ms: shortest wait
    wb_agt.bl_put(create_wb_write(2'b10, 8'h00));   // WAIT
    wb_agt.bl_put(create_wb_write(2'b01, 8'h05));   // only bus 0 exists
    wb_agt.bl_put(create_wb_write(2'b10, 8'h06));   // SET BUS -> ERR
    wb_agt.bl_put(create_wb_write(2'b01, 8'h00));
    wb_agt.bl_put(create_wb_write(2'b10, 8'h06));   // back to bus 0
    wb_agt.bl_put(create_wb_write(2'b10, 8'h03));   // READ while idle -> ERR

    // ==============================================================
    // TEST 4 - Data corners in both directions, then random transfers
    // ==============================================================
    corner = '{8'h00}; do_transfer(7'h22, 0, corner); do_transfer(7'h22, 1, corner);
    corner = '{8'hFF}; do_transfer(7'h22, 0, corner); do_transfer(7'h22, 1, corner);
    corner = '{8'hA5}; do_transfer(7'h22, 0, corner); do_transfer(7'h22, 1, corner);
    do_transfer(7'h7F, 1, corner);                  // read, nobody answers
    random_transfers(40);

    // ==============================================================
    // EDGE CASE F — Disabled state → cg_cross EN=0 side
    // ==============================================================
    $display("\n--- DISABLED STATE ---");
    wb_agt.bl_put(create_wb_write(2'b00, 8'h00));   // EN=0, IE=0
    wb_agt.bl_put(create_wb_read(2'b00));
    wb_agt.bl_put(create_wb_write(2'b00, 8'hC0));   // restore

  endtask
endclass
