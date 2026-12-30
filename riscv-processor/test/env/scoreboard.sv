// For each retired instruction: step the reference model and compare PC,
// fetched instruction, register write and memory write. The first mismatch in
// a program is reported with recent history; the rest of that program is
// skipped because the two models have diverged.
class scoreboard;
    mailbox #(retire_txn)  mon2sb;
    mailbox #(program_txn) drv2sb;
    ref_model   rm = new();
    program_txn cur;

    bit trace = 0;                    // +TRACE: print every compared instruction
    int instr_checked = 0, instr_mismatch = 0, state_mismatch = 0;
    int prog_pass = 0, prog_fail = 0;
    int prog_expected = 0;            // set by env: a program that never retires anything must not go unnoticed
    bit cur_failed;
    int cur_retired;
    retire_txn history[$];            // last few expected instructions, for context

    task run();
        retire_txn act, exp;
        forever begin
            mon2sb.get(act);
            if (act.first) begin
                finish_program();
                drv2sb.get(cur);
                rm.load(cur);
                cur_failed  = 0;
                cur_retired = 0;
                history.delete();
            end
            if (cur == null) $fatal(1, "[SB] retirement before any program was loaded");
            cur_retired++;
            if (cur_failed) continue;
            exp = rm.step();
            if (trace) $display("[TRACE] %s #%0d %s", cur.name, cur_retired, act.convert2string());
            compare(exp, act);
            history.push_back(exp);
            if (history.size() > 4) void'(history.pop_front());
        end
    endtask

    local function logic [31:0] store_mask(logic [1:0] size);
        return (size == 2'b00) ? 32'h000000FF : (size == 2'b01) ? 32'h0000FFFF : 32'hFFFFFFFF;
    endfunction

    function void compare(retire_txn exp, retire_txn act);
        string why = "";
        instr_checked++;
        if (act.pc !== exp.pc)
            why = "PC";
        else if (act.instr !== exp.instr)
            why = "fetched instruction";
        else if (act.reg_write !== exp.reg_write)
            why = "reg_write";
        else if (exp.reg_write && act.rd !== exp.rd)
            why = "rd number";
        else if (exp.reg_write && exp.rd != 0 && act.rd_data !== exp.rd_data)
            why = $sformatf("x%0d value", exp.rd);
        else if (act.mem_write !== exp.mem_write)
            why = "mem_write";
        else if (exp.mem_write && (act.mem_addr !== exp.mem_addr || act.mem_size !== exp.mem_size ||
                 (act.mem_wdata & store_mask(exp.mem_size)) !== (exp.mem_wdata & store_mask(exp.mem_size))))
            why = "store address/data/size";
        if (why == "") return;

        instr_mismatch++;
        cur_failed = 1;
        $display("[SB] MISMATCH in %s (retired #%0d): %s differs", cur.name, cur_retired, why);
        foreach (history[i])
            $display("[SB]   previous: %s", history[i].convert2string());
        $display("[SB]   expected: %s", exp.convert2string());
        $display("[SB]   actual:   %s", act.convert2string());
    endfunction

    // End-of-program check: the retirement port shows what each instruction
    // *asked* for; this compares what the DUT actually holds afterwards.
    function void check_final_state();
        int diffs = 0;
        foreach (rm.x[i])
            if (rm.x[i] !== cur.final_regs[i]) begin
                if (diffs++ < 4)
                    $display("[SB] FINAL STATE in %s: x%0d = %08h, expected %08h", cur.name, i, cur.final_regs[i], rm.x[i]);
            end
        foreach (rm.dmem[a])
            if (rm.dmem[a] !== cur.final_dmem[a]) begin
                if (diffs++ < 4)
                    $display("[SB] FINAL STATE in %s: mem[%03h] = %02h, expected %02h", cur.name, a, cur.final_dmem[a], rm.dmem[a]);
            end
        if (diffs > 0) begin
            $display("[SB] FINAL STATE in %s: %0d differences", cur.name, diffs);
            state_mismatch++;
            cur_failed = 1;
        end
    endfunction

    // Close out the program that was running (called at each program boundary and at the end).
    function void finish_program();
        if (cur == null) return;
        if (cur.timed_out) begin
            $display("[SB] %s FAILED: timed out", cur.name);
            cur_failed = 1;
        end
        if (cur.reset_leaks > 0) begin
            $display("[SB] %s FAILED: %0d bytes/registers changed by a mid-run reset", cur.name, cur.reset_leaks);
            cur_failed = 1;
        end
        // an aborted run stops at an arbitrary cycle, so there is no final state to compare
        if (!cur_failed && !cur.aborted) begin
            if (cur.final_valid) check_final_state();
            else begin
                $display("[SB] %s FAILED: no final-state snapshot", cur.name);
                cur_failed = 1;
            end
        end
        if (cur_failed) prog_fail++;
        else            prog_pass++;
        cur = null;
    endfunction

    function void report();
        string verdict;
        $display("");
        $display("==================== SCOREBOARD ====================");
        $display("  programs:     %0d passed, %0d failed", prog_pass, prog_fail);
        if (prog_pass + prog_fail != prog_expected)
            $display("  MISSING:      %0d of %0d programs never retired an instruction",
                     prog_expected - prog_pass - prog_fail, prog_expected);
        $display("  instructions: %0d compared, %0d mismatches", instr_checked, instr_mismatch);
        $display("  final state:  %0d programs with register/memory differences", state_mismatch);
        $display("  ref model illegal instructions: %0d", rm.illegal_count);
        // string variable, not "a" ? "CLEAN" : "FAILED": two literals in ?: are sized as
        // bit vectors to the longer one, which pads "CLEAN" with a leading blank
        verdict = (prog_fail == 0 && instr_mismatch == 0 && state_mismatch == 0 &&
                   prog_pass > 0 && prog_pass == prog_expected) ? "CLEAN" : "FAILED";
        $display("  SCOREBOARD %s", verdict);
        $display("====================================================");
    endfunction
endclass
