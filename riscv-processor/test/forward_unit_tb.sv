// Exhaustive over register numbers 0..3 (enough for every equal/unequal/zero
// combination) and both write enables. The expected value is found by walking
// the older instructions from youngest to oldest, not by copying the RTL's if-chain.
module forward_unit_tb;
logic [4:0] rs1_e, rs2_e, rd_m, rd_w;
logic       reg_write_m, reg_write_w;
logic [1:0] fwd_a, fwd_b;
int checks = 0, errors = 0;

forward_unit dut(.*);

function automatic logic [1:0] expected(input logic [4:0] rs);
    logic [4:0] rd [2];  logic we [2];  logic [1:0] code [2];
    rd = '{rd_m, rd_w};  we = '{reg_write_m, reg_write_w};  code = '{2'b10, 2'b01};
    if (rs == 0) return 2'b00;
    foreach (rd[i]) if (we[i] && rd[i] == rs) return code[i];
    return 2'b00;
endfunction

initial begin
    for (int v = 0; v < 1024; v++) begin
        {rs1_e, rs2_e, rd_m, rd_w} = {3'b0, v[1:0], 3'b0, v[3:2], 3'b0, v[5:4], 3'b0, v[7:6]};
        {reg_write_m, reg_write_w} = v[9:8];
        #1 checks++;
        if (fwd_a !== expected(rs1_e) || fwd_b !== expected(rs2_e)) begin
            errors++;
            $display("FAIL rs1=%0d rs2=%0d rd_m=%0d/%b rd_w=%0d/%b: a=%b b=%b", rs1_e, rs2_e, rd_m, reg_write_m,
                     rd_w, reg_write_w, fwd_a, fwd_b);
        end
    end
    // full 5-bit compare: a match in the low bits only must not forward
    rs1_e = 5'd17; rs2_e = 5'd1; rd_m = 5'd1; rd_w = 5'd17; reg_write_m = 1; reg_write_w = 1;
    #1 checks++;
    if (fwd_a !== 2'b01 || fwd_b !== 2'b10) begin errors++; $display("FAIL 5-bit compare"); end
    if (errors == 0) $display("FORWARD_UNIT_TB PASS (%0d checks)", checks);
    else             $display("FORWARD_UNIT_TB FAIL (%0d)", errors);
    $finish;
end
endmodule
