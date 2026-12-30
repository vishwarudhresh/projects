// The two cases forwarding cannot fix.
//   Load-use: a load in EX has no data until the end of MEM, so an instruction
//     in ID that reads its rd waits one cycle (hold PC and IF/ID, bubble ID/EX).
//   Control: a taken branch or a jump is resolved in EX, so the two younger
//     instructions in IF and ID are on the wrong path and are squashed.
// The two never happen together: EX holds either a load or a branch/jump.
module hazard_unit(
    input [4:0] rs1_d, rs2_d,
    input       uses_rs1_d, uses_rs2_d,   // LUI, JAL etc. have no rs1: don't stall on stray bits
    input [4:0] rd_e,
    input       mem_read_e,
    input       redirect_e,               // taken branch or jump in EX
    output      stall_f, stall_d,         // hold PC, hold IF/ID
    output      flush_d, flush_e          // clear IF/ID, clear ID/EX
);
wire load_use = mem_read_e && rd_e != 5'd0 &&
                ((uses_rs1_d && rs1_d == rd_e) || (uses_rs2_d && rs2_d == rd_e));

assign stall_f = load_use;
assign stall_d = load_use;
assign flush_d = redirect_e;
assign flush_e = redirect_e | load_use;
endmodule
