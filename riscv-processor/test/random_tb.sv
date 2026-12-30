// Layered testbench top: directed programs, then constrained-random programs,
// all checked against the reference model.
//   +SEED=<n>        random seed (default 1)
//   +NUM_RANDOM=<n>  number of random programs (default 500)
//   +NO_DIRECTED     skip the directed programs
//   +TRACE           print every retired instruction
// The core under test is chosen at compile time: +define+CORE=riscv_core_pipe
// (default riscv_core). Both cores have the same ports and memory names.
`ifndef CORE
`define CORE riscv_core
`endif
module random_tb;
import riscv_env_pkg::*;

logic clk = 0;
always #5 clk = ~clk;

riscv_if rif(clk);

`CORE dut(.clk(clk), .reset(rif.reset),
               .dbg_valid(rif.valid), .dbg_pc(rif.pc), .dbg_instr(rif.instr), .dbg_reg_write(rif.reg_write),
               .dbg_rd(rif.rd), .dbg_rd_data(rif.rd_data), .dbg_mem_write(rif.mem_write),
               .dbg_mem_addr(rif.mem_addr), .dbg_mem_wdata(rif.mem_wdata), .dbg_mem_size(rif.mem_size));

`ifdef PIPE_CHECKS
bind riscv_core_pipe pipe_checks u_checks(.*);
`endif

// Concrete backdoor: lives in the module so it can reach the DUT memories.
class tb_backdoor extends mem_backdoor;
    virtual function void write_imem(int word_idx, bit [31:0] data);
        dut.u_imem.mem[word_idx] = data;
    endfunction
    virtual function void write_dmem(int byte_addr, bit [7:0] data);
        dut.u_dmem.mem[byte_addr] = data;
    endfunction
    virtual function logic [7:0] read_dmem(int byte_addr);
        return dut.u_dmem.mem[byte_addr];
    endfunction
    virtual function logic [31:0] read_reg(int idx);
        return dut.u_rf.register[idx];
    endfunction
endclass

initial begin
    tb_backdoor bd;
    env         e;
    int         seed, num_random;

    bd = new();
    e  = new(rif, bd);
    seed = 1;
    num_random = 500;
    void'($value$plusargs("SEED=%d", seed));
    void'($value$plusargs("NUM_RANDOM=%d", num_random));
    if (!$test$plusargs("NO_DIRECTED"))
        e.directed_files = '{"tests/t_alu.hex", "tests/t_ldst.hex", "tests/t_branch.hex", "tests/t_jump.hex",
                             "tests/t_fib.hex", "tests/t_fact.hex", "tests/t_sum.hex", "tests/t_bubble.hex",
                             "tests/t_hazard.hex"};
    e.trace      = $test$plusargs("TRACE");
    e.seed       = seed;
    e.num_random = num_random;

    e.build();
    e.connect();
    e.run();
    e.report();
    $finish;
end
endmodule
