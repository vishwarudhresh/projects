module branch_unit_tb;
logic [31:0] rs1, rs2;
logic [2:0]  funct3;
logic        taken;
int errors = 0, checks = 0;

branch_unit dut(.*);

task check(input [2:0] f3, input [31:0] a, input [31:0] b, input exp);
    funct3 = f3; rs1 = a; rs2 = b; #1;
    checks++;
    if (taken !== exp) begin
        $error("f3=%b rs1=%h rs2=%h: taken=%b expected %b", f3, a, b, taken, exp);
        errors++;
    end
endtask

initial begin
    check(3'b000, 32'd5, 32'd5, 1);                 // beq
    check(3'b000, 32'd5, 32'd6, 0);
    check(3'b001, 32'd5, 32'd6, 1);                 // bne
    check(3'b001, 32'd5, 32'd5, 0);
    check(3'b100, 32'hFFFFFFFF, 32'd1, 1);          // blt: -1 < 1
    check(3'b100, 32'd1, 32'hFFFFFFFF, 0);
    check(3'b100, 32'd3, 32'd3, 0);
    check(3'b101, 32'd1, 32'hFFFFFFFF, 1);          // bge: 1 >= -1
    check(3'b101, 32'd3, 32'd3, 1);                 //      equal counts as >=
    check(3'b101, 32'h80000000, 32'h7FFFFFFF, 0);   //      most negative < most positive
    check(3'b110, 32'd1, 32'hFFFFFFFF, 1);          // bltu: 1 < 0xFFFFFFFF
    check(3'b110, 32'hFFFFFFFF, 32'd1, 0);
    check(3'b111, 32'hFFFFFFFF, 32'd1, 1);          // bgeu
    check(3'b111, 32'd3, 32'd3, 1);
    check(3'b111, 32'd1, 32'hFFFFFFFF, 0);
    check(3'b010, 32'd5, 32'd5, 0);                 // not a branch funct3
    check(3'b011, 32'd5, 32'd5, 0);
    if (errors == 0) $display("BRANCH_UNIT_TB PASS (%0d checks)", checks);
    else             $display("BRANCH_UNIT_TB FAIL (%0d of %0d checks)", errors, checks);
    $finish;
end
endmodule
