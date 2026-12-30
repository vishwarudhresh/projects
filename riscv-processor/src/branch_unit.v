module branch_unit(input [31:0] rs1, input [31:0] rs2, input [2:0] funct3, output reg taken);
always @(*) begin
    case (funct3)
        3'b000:  taken = (rs1 == rs2);                     // BEQ
        3'b001:  taken = (rs1 != rs2);                     // BNE
        3'b100:  taken = ($signed(rs1) <  $signed(rs2));   // BLT
        3'b101:  taken = ($signed(rs1) >= $signed(rs2));   // BGE
        3'b110:  taken = (rs1 <  rs2);                     // BLTU
        3'b111:  taken = (rs1 >= rs2);                     // BGEU
        default: taken = 1'b0;                             // 010, 011 are not branches
    endcase
end
endmodule
