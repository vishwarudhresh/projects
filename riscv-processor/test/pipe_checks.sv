// Pipeline-only assertions and coverage. core_tb and random_tb bind this into
// riscv_core_pipe when compiled with +define+PIPE_CHECKS, so the RTL
// stays free of testbench code. The scoreboard already checks results; these
// check the mechanism: that stalls hold, flushes squash, and every forwarding
// path was really used.
module pipe_checks(
    input clk, reset,
    input stall_f, stall_d, flush_d, flush_e, redirect_e,
    input [31:0] pc_f, target_e, instr_d, instr_e,
    input valid_d, valid_e, valid_m, valid_w,
    input uses_rs1_d, uses_rs2_d, byp_a_d, byp_b_d, mem_write_d, reg_write_d,
    input [6:0] opcode_d,
    input [4:0] rs1_d, rs2_d, rd_e, rs1_e, rs2_e, rd_m, rd_wb,
    input reg_write_e, mem_read_e, mem_write_e, branch_e, jump_e, jalr_e, taken_e,
    input reg_write_m, mem_read_m, mem_write_m, reg_write_w, mem_write_w,
    input [1:0] fwd_a, fwd_b
);
// ---------------- Assertions ----------------
default clocking cb @(posedge clk); endclocking
default disable iff (reset);

// Decoded here from the instruction itself, not taken from the core: a check that
// trusts the signal it is checking can't fail.
function automatic bit reads_rs1(input [31:0] i);
    return i[6:0] inside {7'b0110011, 7'b0010011, 7'b0000011, 7'b0100011, 7'b1100011, 7'b1100111};
endfunction
function automatic bit reads_rs2(input [31:0] i);
    return i[6:0] inside {7'b0110011, 7'b0100011, 7'b1100011};
endfunction
wire wait_a = valid_d && valid_e && instr_e[6:0] == 7'b0000011 && instr_e[11:7] != 0 && reads_rs1(instr_d) && instr_d[19:15] == instr_e[11:7];
wire wait_b = valid_d && valid_e && instr_e[6:0] == 7'b0000011 && instr_e[11:7] != 0 && reads_rs2(instr_d) && instr_d[24:20] == instr_e[11:7];
wire uses_rs1_e = reads_rs1(instr_e);
wire uses_rs2_e = reads_rs2(instr_e);

// Stall exactly when needed. Too few stalls give wrong answers; too many only cost
// time, so the scoreboard could never see them.
a_stall_exact:    assert property (stall_f == (wait_a || wait_b) && stall_d == stall_f);
a_stall_holds:    assert property (stall_f |=> $stable(pc_f) && $stable(instr_d) && $stable(valid_d));
a_stall_bubbles:  assert property (stall_f |=> !valid_e);
a_stall_is_short: assert property (stall_f |=> !stall_f);
a_flush_squashes: assert property (redirect_e |=> !valid_d && !valid_e && pc_f == $past(target_e));
a_no_stall_flush: assert property (!(stall_f && redirect_e));
a_bubble_e_inert: assert property (!valid_e |-> !(reg_write_e || mem_read_e || mem_write_e || branch_e || jump_e));
a_bubble_m_inert: assert property (!valid_m |-> !(reg_write_m || mem_read_m || mem_write_m));
a_bubble_w_inert: assert property (!valid_w |-> !(reg_write_w || mem_write_w));
// result_m holds an address, not data, while a load is in MEM
a_load_addr_not_fwd_a: assert property (valid_e && uses_rs1_e && fwd_a == 2'b10 |-> !mem_read_m);
a_load_addr_not_fwd_b: assert property (valid_e && uses_rs2_e && fwd_b == 2'b10 |-> !mem_read_m);
a_fetch_aligned:  assert property (pc_f[1:0] == 2'b00);

// ---------------- Coverage ----------------
wire use_a = valid_e && uses_rs1_e;
wire use_b = valid_e && uses_rs2_e;

covergroup cg_pipe @(posedge clk iff !reset);
    option.per_instance = 1;
    cp_fwd_a: coverpoint fwd_a iff (use_a) { bins regfile = {0}; bins from_mem = {2}; bins from_wb = {1}; }
    cp_fwd_b: coverpoint fwd_b iff (use_b) { bins regfile = {0}; bins from_mem = {2}; bins from_wb = {1}; }
    // both older instructions write the register: the younger must win
    cp_double_a: coverpoint (use_a && reg_write_m && reg_write_w && rd_m == rd_wb && rd_m == rs1_e && rd_m != 0) { bins hit = {1}; }
    cp_double_b: coverpoint (use_b && reg_write_m && reg_write_w && rd_m == rd_wb && rd_m == rs2_e && rd_m != 0) { bins hit = {1}; }
    cp_byp_a: coverpoint (valid_d && uses_rs1_d && byp_a_d) { bins hit = {1}; }
    cp_byp_b: coverpoint (valid_d && uses_rs2_d && byp_b_d) { bins hit = {1}; }
    // a write to x0 just ahead of a read of x0
    cp_x0: coverpoint (use_a && rs1_e == 0 && ((reg_write_m && rd_m == 0) || (reg_write_w && rd_wb == 0))) { bins hit = {1}; }
    // who waits for a load, and through which operand {opcode, rs1, rs2}
    cp_stall: coverpoint {opcode_d, wait_a, wait_b} iff (stall_f) {
        bins r_rs1 = {9'b0110011_10}; bins r_rs2 = {9'b0110011_01}; bins r_both = {9'b0110011_11};
        bins i = {9'b0010011_10}; bins load_base = {9'b0000011_10}; bins jalr_base = {9'b1100111_10};
        bins store_base = {9'b0100011_10}; bins store_data = {9'b0100011_01}; bins store_both = {9'b0100011_11};
        bins branch_rs1 = {9'b1100011_10}; bins branch_rs2 = {9'b1100011_01}; bins branch_both = {9'b1100011_11};
    }
    // a base register that was only just produced
    cp_base_fwd: coverpoint {mem_read_e || mem_write_e, jalr_e, fwd_a} iff (mem_read_e || mem_write_e || jalr_e) {
        bins mem_from_mem = {4'b1010}; bins mem_from_wb = {4'b1001}; bins jalr_from_mem = {4'b0110}; bins jalr_from_wb = {4'b0101};
    }
    cp_branch_fwd: coverpoint {fwd_a, fwd_b} iff (branch_e) {
        bins a_mem = {4'b1000, 4'b1001, 4'b1010}; bins a_wb = {4'b0100, 4'b0101, 4'b0110};
        bins b_mem = {4'b0010, 4'b0110, 4'b1010}; bins b_wb = {4'b0001, 4'b0101, 4'b1001};
    }
    cp_store_data: coverpoint fwd_b iff (mem_write_e) { bins regfile = {0}; bins from_mem = {2}; bins from_wb = {1}; }
    cp_redirect: coverpoint {branch_e, taken_e, jump_e, jalr_e} iff (branch_e || jump_e) {
        bins not_taken = {4'b1000}; bins taken = {4'b1100};
        wildcard bins jal = {4'b0?10}; wildcard bins jalr = {4'b0?11};
    }
    // a wrong-path instruction that would have changed state
    cp_squash: coverpoint {mem_write_d, reg_write_d} iff (redirect_e && valid_d) { bins store = {2'b10}; bins regwrite = {2'b01}; }
endgroup
cg_pipe cg = new();

// what was in flight when a reset arrived
reg reset_q = 1;
always @(posedge clk) reset_q <= reset;
covergroup cg_reset @(posedge clk iff (reset && !reset_q));
    option.per_instance = 1;
    cp_store_m: coverpoint mem_write_m { bins hit = {1}; }
    cp_store_e: coverpoint mem_write_e { bins hit = {1}; }
    cp_write_e: coverpoint reg_write_e { bins hit = {1}; }
    cp_write_m: coverpoint reg_write_m { bins hit = {1}; }
endgroup
cg_reset cgr = new();

int stalls = 0, redirects = 0;
always @(posedge clk) if (!reset) begin
    if (stall_f)    stalls++;
    if (redirect_e) redirects++;
end

function void report();
    $display("");
    $display("==================== PIPELINE ======================");
    $display("  load-use stalls %0d, taken branches/jumps %0d (2 cycles each)", stalls, redirects);
    $display("  %-34s %6.2f%%", "forwarding, operand a / b", (cg.cp_fwd_a.get_inst_coverage() + cg.cp_fwd_b.get_inst_coverage()) / 2);
    $display("  %-34s %6.2f%%", "double match, WB->ID bypass, x0", (cg.cp_double_a.get_inst_coverage() + cg.cp_double_b.get_inst_coverage()
              + cg.cp_byp_a.get_inst_coverage() + cg.cp_byp_b.get_inst_coverage() + cg.cp_x0.get_inst_coverage()) / 5);
    $display("  %-34s %6.2f%%", "load-use: class x operand", cg.cp_stall.get_inst_coverage());
    $display("  %-34s %6.2f%%", "forwarding into branch / store", (cg.cp_branch_fwd.get_inst_coverage() + cg.cp_store_data.get_inst_coverage()) / 2);
    $display("  %-34s %6.2f%%", "forwarding into an address", cg.cp_base_fwd.get_inst_coverage());
    $display("  %-34s %6.2f%%", "in flight at a mid-run reset", cgr.get_inst_coverage());
    $display("  %-34s %6.2f%%", "redirect kinds, squashed writes", (cg.cp_redirect.get_inst_coverage() + cg.cp_squash.get_inst_coverage()) / 2);
    $display("  %-34s %6.2f%%", "PIPELINE TOTAL", (cg.get_inst_coverage() + cgr.get_inst_coverage()) / 2);
    $display("====================================================");
endfunction
final report();
endmodule
