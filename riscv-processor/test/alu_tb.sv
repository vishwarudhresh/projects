module alu_tb;
logic [31:0] a, b, result;
logic [3:0]  ctrl;
logic        zero;
int errors = 0;

alu dut(.operand_a(a), .operand_b(b), .alu_control(ctrl), .result(result), .zero(zero));

task check(input [3:0] c, input [31:0] x, input [31:0] y, input [31:0] exp);
    ctrl = c; a = x; b = y; #1;
    if (result !== exp || zero !== (exp == 0)) begin
        $error("ctrl=%b a=%h b=%h: got %h (zero=%b), expected %h", c, x, y, result, zero, exp);
        errors++;
    end
endtask

initial begin
    check(4'b0000, 32'd5,        32'd7,        32'd12);        // ADD
    check(4'b0000, 32'hFFFFFFFF, 32'd1,        32'd0);         // ADD wraps, zero=1
    check(4'b0001, 32'd5,        32'd7,        32'hFFFFFFFE);  // SUB
    check(4'b0010, 32'hF0F0F0F0, 32'hFF00FF00, 32'hF000F000);  // AND
    check(4'b0011, 32'hF0F0F0F0, 32'h0F0F0F0F, 32'hFFFFFFFF);  // OR
    check(4'b0100, 32'hFFFF0000, 32'hFF00FF00, 32'h00FFFF00);  // XOR
    check(4'b0101, 32'h1,        32'd31,       32'h80000000);  // SLL by 31
    check(4'b0101, 32'h1,        32'd32,       32'h1);         // SLL uses only b[4:0]
    check(4'b0110, 32'h80000000, 32'd31,       32'h1);         // SRL
    check(4'b0111, 32'h80000000, 32'd31,       32'hFFFFFFFF);  // SRA keeps sign
    check(4'b0111, 32'h80000000, 32'd0,        32'h80000000);  // SRA by 0
    check(4'b1000, 32'hFFFFFFFF, 32'd1,        32'd1);         // SLT: -1 < 1
    check(4'b1001, 32'hFFFFFFFF, 32'd1,        32'd0);         // SLTU: big > 1
    check(4'b1010, 32'h12345678, 32'hABCDE000, 32'hABCDE000);  // PASS_B
    check(4'b1111, 32'h12345678, 32'h1,        32'd0);         // undefined code -> 0
    if (errors == 0) $display("ALU_TB PASS");
    else             $display("ALU_TB FAIL (%0d errors)", errors);
    $finish;
end
endmodule
