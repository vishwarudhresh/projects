// Run with +PROGRAM=<file>; checks the first two words and that the rest read as NOP.
module instr_mem_tb;
logic [31:0] pc, instr;
int errors = 0;

instr_mem dut(.pc(pc), .instr(instr));

task check(input [31:0] p, input [31:0] exp);
    pc = p; #1;
    if (instr !== exp) begin
        $error("pc=%h: got %h expected %h", p, instr, exp);
        errors++;
    end
endtask

initial begin
    #1;
    check(32'h0,   32'h00500093);   // addi x1, x0, 5
    check(32'h4,   32'h00000063);   // beq x0, x0, 0
    check(32'h8,   32'h00000013);   // unused -> NOP
    check(32'h3FC, 32'h00000013);   // last word
    check(32'h400, 32'h00500093);   // pc[9:2] wraps to word 0
    if (errors == 0) $display("INSTR_MEM_TB PASS");
    else             $display("INSTR_MEM_TB FAIL (%0d errors)", errors);
    $finish;
end
endmodule
