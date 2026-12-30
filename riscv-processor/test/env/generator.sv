// Produces programs for the driver: the directed .hex programs first, then
// num_random constrained-random programs. Seeded so a run can be reproduced.
class generator;
    mailbox #(program_txn) gen2drv;
    string directed_files[$];
    int    num_random   = 500;
    int    seed         = 1;
    int    body_len_min = 20;
    int    body_len_max = 150;     // 61-word prologue + body + spin must fit in 256 words

    function int total();
        return directed_files.size() + num_random;
    endfunction

    task run();
        program_txn p;
        process::self().srandom(seed);     // every txn created below inherits this RNG stream
        foreach (directed_files[i]) begin
            p = new();
            p.load_hex(directed_files[i]);
            gen2drv.put(p);
        end
        for (int i = 0; i < num_random; i++) begin
            p = new();
            p.build_random($sformatf("rand_%0d", i), $urandom_range(body_len_min, body_len_max));
            gen2drv.put(p);
        end
    endtask
endclass
