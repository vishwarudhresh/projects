// Backdoor access to the DUT memories. Classes in a package cannot use
// hierarchical paths into the design, so the top module extends this class
// (where dut.u_imem.mem is visible) and hands the handle to the driver.
virtual class mem_backdoor;
    pure virtual function void       write_imem(int word_idx, bit [31:0] data);
    pure virtual function void       write_dmem(int byte_addr, bit [7:0] data);
    pure virtual function logic [7:0]  read_dmem(int byte_addr);
    pure virtual function logic [31:0] read_reg(int idx);
endclass

// Loads each program through the backdoor, resets the core, and lets it run
// until the retiring PC stops changing (the final spin) or max_cycles runs out.
class driver;
    virtual riscv_if       vif;
    mem_backdoor           bd;
    mailbox #(program_txn) gen2drv;
    mailbox #(program_txn) drv2sb;     // tells the scoreboard which program is starting
    int max_cycles = 5000;
    int timeouts   = 0;

    int aborts     = 0;     // programs cut short by a reset, then run again from the start

    task run(int num_programs);
        program_txn p;
        repeat (num_programs) begin
            gen2drv.get(p);
            if (p.abort_after >= 0) begin
                abort_program(p);
                if (p.abort_hold > 0) repeat (p.abort_hold) @(negedge vif.clk);
            end
            drive_program(p);
        end
        @(negedge vif.clk) vif.reset = 1'b1;
    endtask

    // Load memories and release reset. Called on a falling edge with reset high.
    task start_program(program_txn p);
        for (int i = 0; i < 256; i++)
            bd.write_imem(i, (i < p.words.size()) ? p.words[i] : NOP_WORD);
        foreach (p.data_init[a])
            bd.write_dmem(a, p.data_init[a]);
        drv2sb.put(p);
        vif.reset = 1'b0;
    endtask

    // Make sure at least one rising edge has seen reset high.
    task enter_reset();
        if (vif.reset !== 1'b1) begin
            @(negedge vif.clk) vif.reset = 1'b1;
        end
        @(negedge vif.clk);
    endtask

    // Run p for a while, then reset the core with instructions in flight. The
    // reset must not let any of them write memory and must clear the registers.
    // It returns after a single reset edge, so state that needs two edges to
    // clear would leak into the next run.
    task abort_program(program_txn p);
        program_txn     q = new p;             // same program, its own result fields
        logic [7:0]     mem_was[1024];
        int             waited = 0;
        q.name    = {p.name, "_reset"};
        q.aborted = 1;
        aborts++;
        enter_reset();
        start_program(q);
        do begin @(negedge vif.clk); waited++; end while (vif.valid !== 1'b1 && waited < max_cycles);
        repeat (1 + p.abort_after) @(negedge vif.clk);
        vif.reset = 1'b1;
        foreach (mem_was[a]) mem_was[a] = bd.read_dmem(a);
        @(negedge vif.clk);
        foreach (mem_was[a]) if (bd.read_dmem(a) !== mem_was[a]) q.reset_leaks++;
        for (int r = 1; r < 32; r++) if (bd.read_reg(r) !== 32'h0) q.reset_leaks++;
    endtask

    task drive_program(program_txn p);
        int cycles = 0, stable = 0;
        logic [31:0] prev_pc;

        if (p.abort_after < 0) enter_reset();      // otherwise abort_program left the core in reset
        start_program(p);

        prev_pc = 'x;
        while (stable < 3 && cycles < max_cycles) begin
            @(negedge vif.clk);
            cycles++;
            if (vif.valid !== 1'b1) continue;        // bubble
            stable  = (vif.pc === prev_pc) ? stable + 1 : 0;
            prev_pc = vif.pc;
        end
        if (stable < 3) begin
            p.timed_out = 1;
            timeouts++;
            $display("[DRIVER] %s timed out after %0d cycles at pc=%08h", p.name, cycles, vif.pc);
        end
        // Snapshot final architectural state for the scoreboard's end-of-program check.
        foreach (p.final_dmem[a]) p.final_dmem[a] = bd.read_dmem(a);
        foreach (p.final_regs[i]) p.final_regs[i] = (i == 0) ? 0 : bd.read_reg(i);
        p.final_valid = 1;
    endtask
endclass
