// Single-cycle RV32I core. One instruction is fetched, decoded, executed and
// written back every clock. Assumes aligned loads/stores and a word-aligned PC.
module riscv_core(
    input clk,
    input reset,
    // observation port: what the instruction in this cycle retires at the next posedge
    output        dbg_valid,        // always 1 out of reset; 0 marks a bubble in the pipelined core
    output [31:0] dbg_pc,
    output [31:0] dbg_instr,
    output        dbg_reg_write,
    output [4:0]  dbg_rd,
    output [31:0] dbg_rd_data,
    output        dbg_mem_write,
    output [31:0] dbg_mem_addr,
    output [31:0] dbg_mem_wdata,
    output [1:0]  dbg_mem_size      // 00 byte, 01 half, 10 word (funct3[1:0])
);

// ---------------- Fetch ----------------
wire [31:0] pc_cur, pc_nxt, instr;

pc u_pc(.clk(clk), .reset(reset), .pc_nxt(pc_nxt), .pc(pc_cur));
instr_mem u_imem(.pc(pc_cur), .instr(instr));

// ---------------- Decode ----------------
wire [6:0] opcode = instr[6:0];
wire [4:0] rd     = instr[11:7];
wire [2:0] funct3 = instr[14:12];
wire [4:0] rs1    = instr[19:15];
wire [4:0] rs2    = instr[24:20];

wire reg_write, alu_src, alu_a_src, mem_read, mem_write, branch, jump, jalr;
wire [1:0] mem_to_reg;
wire [2:0] imm_type;
wire [3:0] alu_control;

control u_ctrl(.opcode(opcode), .funct3(funct3), .funct7_5(instr[30]),
               .reg_write(reg_write), .alu_src(alu_src), .alu_a_src(alu_a_src),
               .mem_read(mem_read), .mem_write(mem_write), .branch(branch), .jump(jump), .jalr(jalr),
               .mem_to_reg(mem_to_reg), .imm_type(imm_type), .alu_control(alu_control));

wire [31:0] rs1_data, rs2_data, rd_data, ext_imm;

reg_file u_rf(.clk(clk), .reset(reset), .read_addr1(rs1), .read_addr2(rs2), .write_addr(rd),
              .write_data(rd_data), .reg_write(reg_write),
              .read_data1(rs1_data), .read_data2(rs2_data));

imm_gen u_imm(.instr(instr), .format(imm_type), .ext_imm(ext_imm));

// ---------------- Execute ----------------
wire [31:0] alu_a = alu_a_src ? pc_cur  : rs1_data;
wire [31:0] alu_b = alu_src   ? ext_imm : rs2_data;
wire [31:0] alu_result;
wire        alu_zero;       // unused: branches use branch_unit
wire        taken;

alu u_alu(.operand_a(alu_a), .operand_b(alu_b), .alu_control(alu_control),
          .result(alu_result), .zero(alu_zero));

branch_unit u_br(.rs1(rs1_data), .rs2(rs2_data), .funct3(funct3), .taken(taken));

// ---------------- Memory ----------------
wire [31:0] read_data;
// No stores while reset is held: the PC sits at 0 during reset, and a store
// there would otherwise write memory on every reset cycle.
wire        dmem_we = mem_write & ~reset;

data_mem u_dmem(.clk(clk), .addr(alu_result), .write_data(rs2_data), .mem_write(dmem_we),
                .mem_read(mem_read), .funct3(funct3), .read_data(read_data));

// ---------------- Writeback ----------------
wire [31:0] pc_plus4 = pc_cur + 32'd4;

assign rd_data = (mem_to_reg == 2'b01) ? read_data :
                 (mem_to_reg == 2'b10) ? pc_plus4  :
                                         alu_result;

// ---------------- Next PC ----------------
// JALR target comes from the ALU (rs1 + imm) with bit 0 cleared; JAL and taken
// branches use a separate pc + imm adder so the ALU stays free for rs1 + imm.
wire [31:0] pc_target = pc_cur + ext_imm;

assign pc_nxt = jalr                          ? (alu_result & ~32'd1) :
                (jump || (branch && taken))   ? pc_target :
                                                pc_plus4;

// ---------------- Observation port ----------------
assign dbg_valid     = ~reset;
assign dbg_pc        = pc_cur;
assign dbg_instr     = instr;
assign dbg_reg_write = reg_write;
assign dbg_rd        = rd;
assign dbg_rd_data   = rd_data;
assign dbg_mem_write = dmem_we;
assign dbg_mem_addr  = alu_result;
assign dbg_mem_wdata = rs2_data;
assign dbg_mem_size  = funct3[1:0];

endmodule
