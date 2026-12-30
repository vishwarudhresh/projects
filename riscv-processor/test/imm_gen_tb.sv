module imm_gen_tb;
logic [31:0] instr, ext_imm;
logic [2:0]  format;
int errors = 0;

imm_gen dut(.instr(instr), .format(format), .ext_imm(ext_imm));

task check(input string name, input [2:0] f, input [31:0] word, input [31:0] exp);
    format = f; instr = word; #1;
    if (ext_imm !== exp) begin
        $error("%s: instr=%h got %h expected %h", name, word, ext_imm, exp);
        errors++;
    end
endtask

initial begin
    check("I addi x1,x0,-1",   3'b000, 32'hFFF00093, 32'hFFFFFFFF);
    check("I addi x1,x0,2047", 3'b000, 32'h7FF00093, 32'h000007FF);
    check("S sw x2,-4(x1)",    3'b001, 32'hFE20AE23, 32'hFFFFFFFC);
    check("B beq x0,x0,-8",    3'b010, 32'hFE000CE3, 32'hFFFFFFF8);
    check("U lui x1,0xABCDE",  3'b011, 32'hABCDE0B7, 32'hABCDE000);
    check("J jal x0,-4",       3'b100, 32'hFFDFF06F, 32'hFFFFFFFC);
    check("J jal x1,2048",     3'b100, 32'h001000EF, 32'h00000800);
    if (errors == 0) $display("IMM_GEN_TB PASS");
    else             $display("IMM_GEN_TB FAIL (%0d errors)", errors);
    $finish;
end
endmodule
