// Five-stage pipelined RV32I core: IF, ID, EX, MEM, WB.
// Same ISA subset, memories and port list as the single-cycle riscv_core, and it
// reuses the same pc, instr_mem, control, reg_file, imm_gen, alu, branch_unit and
// data_mem modules. Signals carry a stage suffix: _f _d _e _m _w.
//
//   data hazards     forwarding EX/MEM->EX and WB->EX, plus a WB->ID bypass
//   load-use         one stall cycle
//   branches, jumps  predict not taken, resolve in EX, two-cycle penalty when taken
//
// Each stage has a valid bit. A bubble is valid = 0 with every write enable 0.
module riscv_core_pipe(
    input clk,
    input reset,
    // observation port: the instruction in WB, which retires at the next posedge
    output        dbg_valid,        // 0 for a bubble
    output [31:0] dbg_pc,
    output [31:0] dbg_instr,
    output        dbg_reg_write,
    output [4:0]  dbg_rd,
    output [31:0] dbg_rd_data,
    output        dbg_mem_write,
    output [31:0] dbg_mem_addr,
    output [31:0] dbg_mem_wdata,
    output [1:0]  dbg_mem_size
);
localparam NOP = 32'h00000013;

wire stall_f, stall_d, flush_d, flush_e;
wire        redirect_e;
wire [31:0] target_e;

// writeback signals, used by ID (bypass) and EX (forwarding)
wire        reg_write_wb;
wire [4:0]  rd_wb;
wire [31:0] result_wb;

// ================ IF ================
wire [31:0] pc_f, instr_f;
wire [31:0] pc_nxt = redirect_e ? target_e :
                     stall_f    ? pc_f     :
                                  pc_f + 32'd4;

pc u_pc(.clk(clk), .reset(reset), .pc_nxt(pc_nxt), .pc(pc_f));
instr_mem u_imem(.pc(pc_f), .instr(instr_f));

// ---------------- IF/ID ----------------
reg        valid_d;
reg [31:0] pc_d, instr_d;
always @(posedge clk) begin
    if (reset || flush_d) begin
        valid_d <= 1'b0;
        pc_d    <= 32'b0;
        instr_d <= NOP;
    end else if (!stall_d) begin
        valid_d <= 1'b1;
        pc_d    <= pc_f;
        instr_d <= instr_f;
    end
end

// ================ ID ================
wire [6:0] opcode_d = instr_d[6:0];
wire [4:0] rd_d     = instr_d[11:7];
wire [2:0] funct3_d = instr_d[14:12];
wire [4:0] rs1_d    = instr_d[19:15];
wire [4:0] rs2_d    = instr_d[24:20];

wire reg_write_d, alu_src_d, alu_a_src_d, mem_read_d, mem_write_d, branch_d, jump_d, jalr_d;
wire [1:0] mem_to_reg_d;
wire [2:0] imm_type_d;
wire [3:0] alu_control_d;

control u_ctrl(.opcode(opcode_d), .funct3(funct3_d), .funct7_5(instr_d[30]),
               .reg_write(reg_write_d), .alu_src(alu_src_d), .alu_a_src(alu_a_src_d),
               .mem_read(mem_read_d), .mem_write(mem_write_d), .branch(branch_d), .jump(jump_d), .jalr(jalr_d),
               .mem_to_reg(mem_to_reg_d), .imm_type(imm_type_d), .alu_control(alu_control_d));

// Which source fields are real registers. R-type is the only class that writes
// a register with alu_src = 0 and is not JAL; stores and branches also read rs2.
wire is_rtype_d  = reg_write_d && !alu_src_d && !jump_d;
wire uses_rs2_d  = is_rtype_d || mem_write_d || branch_d;
wire is_lui_d    = (opcode_d == 7'b0110111);
wire uses_rs1_d  = uses_rs2_d || (alu_src_d && !alu_a_src_d && !is_lui_d);

wire [31:0] rf_rs1, rf_rs2, ext_imm_d;
reg_file u_rf(.clk(clk), .reset(reset), .read_addr1(rs1_d), .read_addr2(rs2_d), .write_addr(rd_wb),
              .write_data(result_wb), .reg_write(reg_write_wb),
              .read_data1(rf_rs1), .read_data2(rf_rs2));
imm_gen u_imm(.instr(instr_d), .format(imm_type_d), .ext_imm(ext_imm_d));

// The register file writes at the clock edge, so a read in the same cycle still
// sees the old value. Take the value from WB directly in that case.
wire byp_a_d = reg_write_wb && rd_wb != 5'd0 && rd_wb == rs1_d;
wire byp_b_d = reg_write_wb && rd_wb != 5'd0 && rd_wb == rs2_d;
wire [31:0] rs1_data_d = byp_a_d ? result_wb : rf_rs1;
wire [31:0] rs2_data_d = byp_b_d ? result_wb : rf_rs2;

// ---------------- ID/EX ----------------
reg        valid_e, reg_write_e, alu_src_e, alu_a_src_e, mem_read_e, mem_write_e, branch_e, jump_e, jalr_e;
reg [3:0]  alu_control_e;
reg [2:0]  funct3_e;
reg [4:0]  rd_e, rs1_e, rs2_e;
reg [31:0] pc_e, instr_e, rs1_data_e, rs2_data_e, ext_imm_e;
always @(posedge clk) begin
    if (reset || flush_e) begin
        valid_e     <= 1'b0;
        reg_write_e <= 1'b0;
        mem_read_e  <= 1'b0;
        mem_write_e <= 1'b0;
        branch_e    <= 1'b0;
        jump_e      <= 1'b0;
        jalr_e      <= 1'b0;
    end else begin
        valid_e     <= valid_d;
        reg_write_e <= reg_write_d & valid_d;
        mem_read_e  <= mem_read_d  & valid_d;
        mem_write_e <= mem_write_d & valid_d;
        branch_e    <= branch_d    & valid_d;
        jump_e      <= jump_d      & valid_d;
        jalr_e      <= jalr_d      & valid_d;
    end
    // datapath fields need no reset: nothing uses them while the enables are 0
    alu_src_e     <= alu_src_d;
    alu_a_src_e   <= alu_a_src_d;
    alu_control_e <= alu_control_d;
    funct3_e      <= funct3_d;
    rd_e          <= rd_d;
    rs1_e         <= rs1_d;
    rs2_e         <= rs2_d;
    pc_e          <= pc_d;
    instr_e       <= instr_d;
    rs1_data_e    <= rs1_data_d;
    rs2_data_e    <= rs2_data_d;
    ext_imm_e     <= ext_imm_d;
end

// ================ EX ================
reg        valid_m, reg_write_m, mem_read_m, mem_write_m;
reg [2:0]  funct3_m;
reg [4:0]  rd_m;
reg [31:0] pc_m, instr_m, result_m, store_data_m;

wire [1:0] fwd_a, fwd_b;
forward_unit u_fwd(.rs1_e(rs1_e), .rs2_e(rs2_e), .rd_m(rd_m), .reg_write_m(reg_write_m),
                   .rd_w(rd_wb), .reg_write_w(reg_write_wb), .fwd_a(fwd_a), .fwd_b(fwd_b));

// A load in MEM is never selected through result_m (that would be its address):
// the load-use stall guarantees its consumer is not in EX yet.
wire [31:0] rs1_fwd_e = (fwd_a == 2'b10) ? result_m : (fwd_a == 2'b01) ? result_wb : rs1_data_e;
wire [31:0] rs2_fwd_e = (fwd_b == 2'b10) ? result_m : (fwd_b == 2'b01) ? result_wb : rs2_data_e;

wire [31:0] alu_a = alu_a_src_e ? pc_e      : rs1_fwd_e;
wire [31:0] alu_b = alu_src_e   ? ext_imm_e : rs2_fwd_e;
wire [31:0] alu_result_e;
wire        alu_zero;       // unused: branches use branch_unit
wire        taken_e;
alu u_alu(.operand_a(alu_a), .operand_b(alu_b), .alu_control(alu_control_e),
          .result(alu_result_e), .zero(alu_zero));
branch_unit u_br(.rs1(rs1_fwd_e), .rs2(rs2_fwd_e), .funct3(funct3_e), .taken(taken_e));

assign redirect_e = jump_e || (branch_e && taken_e);
assign target_e   = jalr_e ? (alu_result_e & ~32'd1) : (pc_e + ext_imm_e);

// Pick the link value here, so MEM and WB carry one result.
wire [31:0] result_e = jump_e ? (pc_e + 32'd4) : alu_result_e;

hazard_unit u_haz(.rs1_d(rs1_d), .rs2_d(rs2_d), .uses_rs1_d(uses_rs1_d), .uses_rs2_d(uses_rs2_d),
                  .rd_e(rd_e), .mem_read_e(mem_read_e), .redirect_e(redirect_e),
                  .stall_f(stall_f), .stall_d(stall_d), .flush_d(flush_d), .flush_e(flush_e));

// ---------------- EX/MEM ----------------
always @(posedge clk) begin
    if (reset) begin
        valid_m     <= 1'b0;
        reg_write_m <= 1'b0;
        mem_read_m  <= 1'b0;
        mem_write_m <= 1'b0;
    end else begin
        valid_m     <= valid_e;
        reg_write_m <= reg_write_e;
        mem_read_m  <= mem_read_e;
        mem_write_m <= mem_write_e;
    end
    funct3_m     <= funct3_e;
    rd_m         <= rd_e;
    pc_m         <= pc_e;
    instr_m      <= instr_e;
    result_m     <= result_e;
    store_data_m <= rs2_fwd_e;      // forwarded value, not the raw register read
end

// ================ MEM ================
wire [31:0] read_data_m;
data_mem u_dmem(.clk(clk), .addr(result_m), .write_data(store_data_m), .mem_write(mem_write_m & ~reset),
                .mem_read(mem_read_m), .funct3(funct3_m), .read_data(read_data_m));

// ---------------- MEM/WB ----------------
reg        valid_w, reg_write_w, mem_read_w, mem_write_w;
reg [2:0]  funct3_w;
reg [4:0]  rd_w;
reg [31:0] pc_w, instr_w, result_w, read_data_w, store_data_w;
always @(posedge clk) begin
    if (reset) begin
        valid_w     <= 1'b0;
        reg_write_w <= 1'b0;
        mem_read_w  <= 1'b0;
        mem_write_w <= 1'b0;
    end else begin
        valid_w     <= valid_m;
        reg_write_w <= reg_write_m;
        mem_read_w  <= mem_read_m;
        mem_write_w <= mem_write_m;
    end
    funct3_w     <= funct3_m;
    rd_w         <= rd_m;
    pc_w         <= pc_m;
    instr_w      <= instr_m;
    result_w     <= result_m;
    read_data_w  <= read_data_m;
    store_data_w <= store_data_m;   // the store already happened; kept for the observation port
end

// ================ WB ================
assign reg_write_wb = reg_write_w;
assign rd_wb        = rd_w;
assign result_wb    = mem_read_w ? read_data_w : result_w;

assign dbg_valid     = valid_w & ~reset;
assign dbg_pc        = pc_w;
assign dbg_instr     = instr_w;
assign dbg_reg_write = reg_write_w;
assign dbg_rd        = rd_w;
assign dbg_rd_data   = result_wb;
assign dbg_mem_write = mem_write_w;
assign dbg_mem_addr  = result_w;
assign dbg_mem_wdata = store_data_w;
assign dbg_mem_size  = funct3_w[1:0];
endmodule
