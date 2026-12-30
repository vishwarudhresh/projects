// Opcodes shared by the whole environment.
localparam bit [6:0] OPC_R      = 7'b0110011;
localparam bit [6:0] OPC_I      = 7'b0010011;
localparam bit [6:0] OPC_LOAD   = 7'b0000011;
localparam bit [6:0] OPC_STORE  = 7'b0100011;
localparam bit [6:0] OPC_BRANCH = 7'b1100011;
localparam bit [6:0] OPC_LUI    = 7'b0110111;
localparam bit [6:0] OPC_AUIPC  = 7'b0010111;
localparam bit [6:0] OPC_JAL    = 7'b1101111;
localparam bit [6:0] OPC_JALR   = 7'b1100111;
localparam bit [6:0] OPC_FENCE  = 7'b0001111;
localparam bit [6:0] OPC_SYSTEM = 7'b1110011;
localparam bit [31:0] NOP_WORD  = 32'h00000013;
localparam bit [31:0] SPIN_WORD = 32'h00000063;   // beq x0, x0, 0

// Human-readable form of one instruction word, for log messages.
function automatic string rv_disasm(logic [31:0] w);
    bit [6:0] op  = w[6:0];
    bit [4:0] rd  = w[11:7], rs1 = w[19:15], rs2 = w[24:20];
    bit [2:0] f3  = w[14:12];
    int iimm = $signed(w[31:20]);
    int simm = $signed({w[31:25], w[11:7]});
    int bimm = $signed({w[31], w[7], w[30:25], w[11:8], 1'b0});
    int jimm = $signed({w[31], w[19:12], w[20], w[30:21], 1'b0});
    string rn[8] = '{"add", "sll", "slt", "sltu", "xor", "srl", "or", "and"};
    string in[8] = '{"addi", "slli", "slti", "sltiu", "xori", "srli", "ori", "andi"};
    string ln[8] = '{"lb", "lh", "lw", "l?", "lbu", "lhu", "l?", "l?"};
    string sn[8] = '{"sb", "sh", "sw", "s?", "s?", "s?", "s?", "s?"};
    string bn[8] = '{"beq", "bne", "b?", "b?", "blt", "bge", "bltu", "bgeu"};
    if ($isunknown(w)) return "<x>";
    case (op)
        OPC_R:      return $sformatf("%s x%0d, x%0d, x%0d",
                        (w[30] && f3 == 0) ? "sub" : (w[30] && f3 == 5) ? "sra" : rn[f3], rd, rs1, rs2);
        OPC_I:      if (f3 == 1 || f3 == 5)
                        return $sformatf("%s x%0d, x%0d, %0d", (w[30] && f3 == 5) ? "srai" : in[f3], rd, rs1, rs2);
                    else
                        return $sformatf("%s x%0d, x%0d, %0d", in[f3], rd, rs1, iimm);
        OPC_LOAD:   return $sformatf("%s x%0d, %0d(x%0d)", ln[f3], rd, iimm, rs1);
        OPC_STORE:  return $sformatf("%s x%0d, %0d(x%0d)", sn[f3], rs2, simm, rs1);
        OPC_BRANCH: return $sformatf("%s x%0d, x%0d, %0d", bn[f3], rs1, rs2, bimm);
        OPC_LUI:    return $sformatf("lui x%0d, 0x%05h", rd, w[31:12]);
        OPC_AUIPC:  return $sformatf("auipc x%0d, 0x%05h", rd, w[31:12]);
        OPC_JAL:    return $sformatf("jal x%0d, %0d", rd, jimm);
        OPC_JALR:   return $sformatf("jalr x%0d, %0d(x%0d)", rd, iimm, rs1);
        OPC_FENCE:  return "fence";
        OPC_SYSTEM: return w[20] ? "ebreak" : "ecall";
        default:    return "unknown";
    endcase
endfunction

// One retired instruction: what the monitor saw on the core's observation
// port, or what the reference model predicts for the same instruction.
class retire_txn;
    logic [31:0] pc, instr;
    logic        reg_write;
    logic [4:0]  rd;
    logic [31:0] rd_data;
    logic        mem_write;
    logic [31:0] mem_addr, mem_wdata;
    logic [1:0]  mem_size;
    bit          first;       // monitor: first retirement after reset = start of a program
    logic [31:0] next_pc;     // reference model only

    function string convert2string();
        string s = $sformatf("pc=%08h %08h %-26s", pc, instr, rv_disasm(instr));
        if (reg_write)  s = {s, $sformatf(" x%0d <= %08h", rd, rd_data)};
        if (mem_write)  s = {s, $sformatf(" mem%0d[%08h] <= %08h", 8 << mem_size, mem_addr, mem_wdata)};
        return s;
    endfunction
endclass
