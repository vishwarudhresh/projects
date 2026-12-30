// Passive: turns every clock with reset low and valid high into one retire_txn and
// sends it to the scoreboard and coverage collector. Never drives anything.
// Bubbles are only counted, so the same checks work for a pipelined core.
class monitor;
    virtual riscv_if      vif;
    mailbox #(retire_txn) mon2sb;
    mailbox #(retire_txn) mon2cov;
    int count = 0;
    int cycles = 0;               // clocks with reset low, bubbles included

    task run();
        retire_txn t;
        bit in_reset = 1;
        forever begin
            @(vif.mon_cb);
            if (vif.mon_cb.reset !== 1'b0) begin
                in_reset = 1;
                continue;
            end
            cycles++;
            if (vif.mon_cb.valid !== 1'b1) continue;
            t = new();
            t.pc        = vif.mon_cb.pc;
            t.instr     = vif.mon_cb.instr;
            t.reg_write = vif.mon_cb.reg_write;
            t.rd        = vif.mon_cb.rd;
            t.rd_data   = vif.mon_cb.rd_data;
            t.mem_write = vif.mon_cb.mem_write;
            t.mem_addr  = vif.mon_cb.mem_addr;
            t.mem_wdata = vif.mon_cb.mem_wdata;
            t.mem_size  = vif.mon_cb.mem_size;
            t.first     = in_reset;
            in_reset    = 0;
            mon2sb.put(t);
            mon2cov.put(t);
            count++;
        end
    endtask
endclass
