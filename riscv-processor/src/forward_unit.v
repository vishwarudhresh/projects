// Picks where each EX-stage operand comes from.
//   00  ID/EX register   (value read from the register file in ID)
//   10  EX/MEM register  (result of the instruction one ahead)
//   01  WB stage         (result of the instruction two ahead)
// EX/MEM is checked first: when both older instructions write the same
// register, the younger of the two holds the value the program expects.
// x0 is never forwarded, because a write to x0 has no effect.
module forward_unit(
    input [4:0] rs1_e, rs2_e,
    input [4:0] rd_m,
    input       reg_write_m,
    input [4:0] rd_w,
    input       reg_write_w,
    output reg [1:0] fwd_a, fwd_b
);
always @(*) begin
    if      (reg_write_m && rd_m != 5'd0 && rd_m == rs1_e) fwd_a = 2'b10;
    else if (reg_write_w && rd_w != 5'd0 && rd_w == rs1_e) fwd_a = 2'b01;
    else                                                   fwd_a = 2'b00;

    if      (reg_write_m && rd_m != 5'd0 && rd_m == rs2_e) fwd_b = 2'b10;
    else if (reg_write_w && rd_w != 5'd0 && rd_w == rs2_e) fwd_b = 2'b01;
    else                                                   fwd_b = 2'b00;
end
endmodule
