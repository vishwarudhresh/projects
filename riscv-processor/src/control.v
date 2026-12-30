module control(input [6:0]opcode,input [2:0]funct3,input funct7_5,
               output reg reg_write, alu_src, alu_a_src, mem_read, mem_write, branch, jump, jalr,
               output reg [1:0] mem_to_reg,output reg [2:0] imm_type,
               output reg [3:0] alu_control);

localparam OP_R      = 7'b0110011;
localparam OP_I      = 7'b0010011;
localparam OP_LOAD   = 7'b0000011;
localparam OP_STORE  = 7'b0100011;
localparam OP_BRANCH = 7'b1100011;
localparam OP_LUI    = 7'b0110111;
localparam OP_AUIPC  = 7'b0010111;
localparam OP_JAL    = 7'b1101111;
localparam OP_JALR   = 7'b1100111;
// FENCE (0001111) and SYSTEM (1110011: ECALL/EBREAK) fall into default: no side effects.

// imm_gen format codes
localparam IMM_I = 3'b000, IMM_S = 3'b001, IMM_B = 3'b010, IMM_U = 3'b011, IMM_J = 3'b100;

// ALU codes (must match alu.v)
localparam ALU_ADD = 4'b0000, ALU_SUB = 4'b0001, ALU_AND = 4'b0010, ALU_OR   = 4'b0011,
           ALU_XOR = 4'b0100, ALU_SLL = 4'b0101, ALU_SRL = 4'b0110, ALU_SRA  = 4'b0111,
           ALU_SLT = 4'b1000, ALU_SLTU = 4'b1001, ALU_PASS_B = 4'b1010;

// alu_op: what the main decoder tells the ALU decoder
localparam AOP_ADD = 2'b00, AOP_SUB = 2'b01, AOP_FUNCT = 2'b10, AOP_PASS_B = 2'b11;
reg [1:0] alu_op;

// ---------------- Main decoder ----------------
always @(*) begin
    reg_write  = 1'b0;
    alu_src    = 1'b0;
    alu_a_src  = 1'b0;
    mem_read   = 1'b0;
    mem_write  = 1'b0;
    branch     = 1'b0;
    jump       = 1'b0;
    jalr       = 1'b0;
    mem_to_reg = 2'b00;
    imm_type   = IMM_I;
    alu_op     = AOP_ADD;
    case (opcode)
        OP_R: begin
            reg_write = 1'b1;
            alu_op    = AOP_FUNCT;
        end
        OP_I: begin
            reg_write = 1'b1;
            alu_src   = 1'b1;
            alu_op    = AOP_FUNCT;
        end
        OP_LOAD: begin                  // rd = mem[rs1 + imm]
            reg_write  = 1'b1;
            alu_src    = 1'b1;
            mem_read   = 1'b1;
            mem_to_reg = 2'b01;
        end
        OP_STORE: begin                 // mem[rs1 + imm] = rs2
            alu_src   = 1'b1;
            mem_write = 1'b1;
            imm_type  = IMM_S;
        end
        OP_BRANCH: begin                // condition comes from branch_unit, target from pc + imm
            branch   = 1'b1;
            imm_type = IMM_B;
            alu_op   = AOP_SUB;
        end
        OP_LUI: begin                   // rd = imm << 12
            reg_write = 1'b1;
            alu_src   = 1'b1;
            imm_type  = IMM_U;
            alu_op    = AOP_PASS_B;
        end
        OP_AUIPC: begin                 // rd = pc + (imm << 12)
            reg_write = 1'b1;
            alu_src   = 1'b1;
            alu_a_src = 1'b1;
            imm_type  = IMM_U;
        end
        OP_JAL: begin                   // rd = pc + 4; pc = pc + imm
            reg_write  = 1'b1;
            jump       = 1'b1;
            mem_to_reg = 2'b10;
            imm_type   = IMM_J;
        end
        OP_JALR: begin                  // rd = pc + 4; pc = (rs1 + imm) & ~1
            reg_write  = 1'b1;
            jump       = 1'b1;
            jalr       = 1'b1;
            alu_src    = 1'b1;
            mem_to_reg = 2'b10;
        end
        default: ;                      // unknown, FENCE, ECALL, EBREAK: all outputs stay 0
    endcase
end

// ---------------- ALU decoder ----------------
// instr[30] (funct7_5) picks SUB over ADD only for R-type: in OP-IMM it is
// immediate bit 10, so "addi x1, x0, -1" must stay ADD. For funct3=101 it picks
// SRA over SRL in both R-type and shift-immediate (srai encodes it in imm[10]).
always @(*) begin
    case (alu_op)
        AOP_ADD:    alu_control = ALU_ADD;
        AOP_SUB:    alu_control = ALU_SUB;
        AOP_PASS_B: alu_control = ALU_PASS_B;
        default: begin
            case (funct3)
                3'b000:  alu_control = (opcode == OP_R && funct7_5) ? ALU_SUB : ALU_ADD;
                3'b001:  alu_control = ALU_SLL;
                3'b010:  alu_control = ALU_SLT;
                3'b011:  alu_control = ALU_SLTU;
                3'b100:  alu_control = ALU_XOR;
                3'b101:  alu_control = funct7_5 ? ALU_SRA : ALU_SRL;
                3'b110:  alu_control = ALU_OR;
                default: alu_control = ALU_AND;     // 3'b111
            endcase
        end
    endcase
end

endmodule
