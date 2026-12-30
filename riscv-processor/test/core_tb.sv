// Directed program testbench.
//   +PROGRAM=<hex>   program to run (read by instr_mem)
//   +EXPECT=<exp>    expected values: "reg <n> <hex>" / "mem <addr> <hex>" lines
//   +NAME=<name>     test name for the result line
//   +MAX_CYCLES=<n>  timeout (default 100000)
// The core is chosen at compile time with +define+CORE=<module>, default riscv_core.
// Runs until the retiring PC stops changing (the final "beq x0, x0, 0" spin) and then
// checks the PASS signature (0x600D at 0x3FC) and every expected value.
`ifndef CORE
`define CORE riscv_core
`endif
module core_tb;
logic clk = 0, reset = 1;

`CORE dut(.clk(clk), .reset(reset),
               .dbg_valid(), .dbg_pc(), .dbg_instr(), .dbg_reg_write(), .dbg_rd(), .dbg_rd_data(),
               .dbg_mem_write(), .dbg_mem_addr(), .dbg_mem_wdata(), .dbg_mem_size());

always #5 clk = ~clk;

`ifdef PIPE_CHECKS
bind riscv_core_pipe pipe_checks u_checks(.*);
`endif

localparam SIG_ADDR = 10'h3FC;
localparam SIG_PASS = 32'h0000600D;

string program_file, expect_file, name;
int    max_cycles = 100000;
int    cycles, stable, checks, errors;
int    run_cycles, retired;        // up to and including the first spin instruction

function automatic logic [31:0] mem_word(input logic [9:0] a);
    return {dut.u_dmem.mem[a+3], dut.u_dmem.mem[a+2], dut.u_dmem.mem[a+1], dut.u_dmem.mem[a]};
endfunction

task automatic expect_eq(input string what, input logic [31:0] got, input logic [31:0] exp);
    checks++;
    if (got !== exp) begin
        $display("  MISMATCH %-12s got %h expected %h", what, got, exp);
        errors++;
    end
endtask

task automatic check_expect_file();
    int fd, idx;
    string line, kind;
    logic [31:0] value;
    if (expect_file == "") return;
    fd = $fopen(expect_file, "r");
    if (fd == 0) begin
        $display("  ERROR cannot open %s", expect_file);
        errors++;
        return;
    end
    // register numbers are decimal ("reg 10 ..."), memory addresses are hex ("mem 3fc ...")
    while ($fgets(line, fd)) begin
        if ($sscanf(line, "reg %d %h", idx, value) == 2)
            expect_eq($sformatf("x%0d", idx), (idx == 0) ? 32'h0 : dut.u_rf.register[idx], value);
        else if ($sscanf(line, "mem %h %h", idx, value) == 2)
            expect_eq($sformatf("mem[%03h]", idx), mem_word(idx[9:0]), value);
        else if (line != "\n") begin
            $display("  ERROR bad line in %s: %s", expect_file, line);
            errors++;
        end
    end
    $fclose(fd);
endtask

initial begin
    logic [31:0] prev_pc;
    if (!$value$plusargs("PROGRAM=%s", program_file)) program_file = "program.hex";
    if (!$value$plusargs("EXPECT=%s", expect_file))   expect_file  = "";
    if (!$value$plusargs("NAME=%s", name))            name         = program_file;
    void'($value$plusargs("MAX_CYCLES=%d", max_cycles));

    // Release reset on a falling edge so it can't race the PC's posedge block.
    repeat (2) @(posedge clk);
    @(negedge clk) reset = 0;
    #1;

    // Done when the same PC has retired 4 times in a row (self-branch) or on timeout.
    // Each pass looks at one cycle, then crosses the rising edge that ends it.
    prev_pc = 'x;
    while (cycles < max_cycles && stable < 3) begin
        cycles++;
        if (dut.dbg_valid) begin
            stable  = (dut.dbg_pc === prev_pc) ? stable + 1 : 0;
            prev_pc = dut.dbg_pc;
            if (stable == 0) begin run_cycles = cycles; retired++; end
        end
        @(negedge clk) #1;
    end

    if (stable < 3) begin
        $display("  TIMEOUT after %0d cycles, pc=%h", cycles, dut.dbg_pc);
        errors++;
    end
    expect_eq("signature", mem_word(SIG_ADDR), SIG_PASS);
    check_expect_file();

    if (errors == 0) $display("RESULT: PASS %-10s checks=%-3d instrs=%-4d cycles=%-4d CPI=%.2f", name, checks,
                              retired, run_cycles, real'(run_cycles) / retired);
    else             $display("RESULT: FAIL %-10s cycles=%0d %0d of %0d checks failed, final pc=%h",
                              name, cycles, errors, checks, dut.dbg_pc);
    $finish;
end
endmodule
