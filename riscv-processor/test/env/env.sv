// Top-level environment. Phases follow UVM's order so this can be ported later:
//   build   - create components and mailboxes
//   connect - hand each component its interface and mailboxes
//   run     - start the passive components, drive every program, drain
//   report  - scoreboard and coverage summaries
//
//   generator --gen2drv--> driver --(backdoor load, reset)--> DUT
//                            |                                 |
//                            +--drv2sb--+          riscv_if <--+
//                                       v             |
//                 scoreboard(ref_model) <--mon2sb-- monitor --mon2cov--> coverage
class env;
    virtual riscv_if vif;
    mem_backdoor     bd;

    generator  gen;
    driver     drv;
    monitor    mon;
    scoreboard sb;
    coverage   cov;

    mailbox #(program_txn) gen2drv, drv2sb;
    mailbox #(retire_txn)  mon2sb, mon2cov;

    // configuration (set before build)
    string directed_files[$];
    int    num_random = 500;
    int    seed       = 1;
    bit    trace      = 0;

    function new(virtual riscv_if vif, mem_backdoor bd);
        this.vif = vif;
        this.bd  = bd;
    endfunction

    function void build();
        gen2drv = new(1);          // bounded: generator stays one program ahead
        drv2sb  = new();
        mon2sb  = new();
        mon2cov = new();
        gen = new();
        drv = new();
        mon = new();
        sb  = new();
        cov = new();
        sb.trace = trace;
        gen.directed_files = directed_files;
        gen.num_random     = num_random;
        gen.seed           = seed;
    endfunction

    function void connect();
        gen.gen2drv = gen2drv;
        drv.vif = vif;   drv.bd = bd;   drv.gen2drv = gen2drv;   drv.drv2sb = drv2sb;
        mon.vif = vif;   mon.mon2sb = mon2sb;   mon.mon2cov = mon2cov;
        sb.mon2sb = mon2sb;   sb.drv2sb = drv2sb;
        cov.mon2cov = mon2cov;
    endfunction

    task run();
        $display("[ENV] seed=%0d, %0d directed + %0d random programs",
                 seed, directed_files.size(), num_random);
        fork
            gen.run();
            mon.run();
            sb.run();
            cov.run();
        join_none
        drv.run(gen.total());
        // let the scoreboard and coverage consume the last retirements
        repeat (2) @(negedge vif.clk);
        wait (mon2sb.num() == 0 && mon2cov.num() == 0);
        sb.finish_program();
        sb.prog_expected = gen.total() + drv.aborts;
    endtask

    function void report();
        $display("[ENV] %0d instructions retired in %0d cycles (CPI %.2f), %0d driver timeouts, %0d mid-run resets",
                 mon.count, mon.cycles, real'(mon.cycles) / mon.count, drv.timeouts, drv.aborts);
        sb.report();
        cov.report();
    endfunction
endclass
