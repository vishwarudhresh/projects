// Functional coverage, sampled from retired instructions (what the DUT
// actually executed). Branch outcome needs the *next* retirement's PC, so
// branches are sampled one instruction late.
class coverage;
    mailbox #(retire_txn) mon2cov;
    int sampled = 0;

    // fields decoded from the instruction being sampled
    bit [6:0] opcode;
    bit [2:0] funct3;
    bit       f7_5;
    bit [4:0] rd, rs1, rs2;
    int       alu_op;          // alu_e value
    int       imm_i, shamt;
    bit [19:0] imm_u;
    bit       taken, backward;
    bit       msb;             // sign bit of the loaded byte/half/word
    bit [1:0] lane;            // address bits [1:0] of a load/store
    bit [31:0] result;         // value written to rd
    bit       writes_rd;
    int       raw;             // read-after-write pattern with the previous instruction

    typedef enum {A_ADD, A_SUB, A_AND, A_OR, A_XOR, A_SLL, A_SRL, A_SRA, A_SLT, A_SLTU, A_PASS_B, A_NONE} alu_e;
    typedef enum {RAW_NONE, RAW_ALU_RS1, RAW_ALU_RS2, RAW_LOAD_RS1, RAW_LOAD_RS2} raw_e;

    covergroup cg_opcode;
        option.per_instance = 1;
        cp_opcode: coverpoint opcode {
            bins r = {OPC_R};  bins i = {OPC_I};  bins load = {OPC_LOAD};  bins store = {OPC_STORE};
            bins branch = {OPC_BRANCH};  bins lui = {OPC_LUI};  bins auipc = {OPC_AUIPC};
            bins jal = {OPC_JAL};  bins jalr = {OPC_JALR};  bins fence = {OPC_FENCE};  bins system = {OPC_SYSTEM};
        }
    endgroup

    // funct3 (and funct7[5] where it matters) per opcode
    covergroup cg_funct;
        option.per_instance = 1;
        cp_r: coverpoint {f7_5, funct3} iff (opcode == OPC_R) {
            bins add = {4'b0000}; bins sub = {4'b1000}; bins sll = {4'b0001}; bins slt = {4'b0010};
            bins sltu = {4'b0011}; bins xor_ = {4'b0100}; bins srl = {4'b0101}; bins sra = {4'b1101};
            bins or_ = {4'b0110}; bins and_ = {4'b0111};
        }
        cp_i: coverpoint funct3 iff (opcode == OPC_I) {
            bins addi = {0}; bins slli = {1}; bins slti = {2}; bins sltiu = {3}; bins xori = {4};
            bins srli_srai = {5}; bins ori = {6}; bins andi = {7};
        }
        cp_shift_i: coverpoint f7_5 iff (opcode == OPC_I && funct3 == 3'b101) { bins srli = {0}; bins srai = {1}; }
        cp_load:  coverpoint funct3 iff (opcode == OPC_LOAD)  { bins lb = {0}; bins lh = {1}; bins lw = {2}; bins lbu = {4}; bins lhu = {5}; }
        cp_store: coverpoint funct3 iff (opcode == OPC_STORE) { bins sb = {0}; bins sh = {1}; bins sw = {2}; }
        cp_branch: coverpoint funct3 iff (opcode == OPC_BRANCH) {
            bins beq = {0}; bins bne = {1}; bins blt = {4}; bins bge = {5}; bins bltu = {6}; bins bgeu = {7};
        }
    endgroup

    covergroup cg_alu;
        option.per_instance = 1;
        cp_alu: coverpoint alu_op {
            bins add = {A_ADD}; bins sub = {A_SUB}; bins and_ = {A_AND}; bins or_ = {A_OR}; bins xor_ = {A_XOR};
            bins sll = {A_SLL}; bins srl = {A_SRL}; bins sra = {A_SRA}; bins slt = {A_SLT}; bins sltu = {A_SLTU};
            bins pass_b = {A_PASS_B};
        }
        // set-less-than must produce both answers
        cp_slt_result: coverpoint {alu_op == A_SLTU, result[0]} iff (alu_op inside {A_SLT, A_SLTU} && opcode != OPC_LOAD) {
            bins slt_0 = {2'b00}; bins slt_1 = {2'b01}; bins sltu_0 = {2'b10}; bins sltu_1 = {2'b11};
        }
        // arithmetic right shift that keeps a negative sign
        cp_sra_negative: coverpoint result[31] iff (alu_op == A_SRA) { bins positive = {0}; bins negative = {1}; }
    endgroup

    // each immediate shift kind with amounts 0, 31 and in between
    covergroup cg_shift;
        option.per_instance = 1;
        cp_kind: coverpoint alu_op iff (opcode == OPC_I && funct3 inside {3'b001, 3'b101}) {
            bins slli = {A_SLL}; bins srli = {A_SRL}; bins srai = {A_SRA};
        }
        cp_amt: coverpoint shamt iff (opcode == OPC_I && funct3 inside {3'b001, 3'b101}) {
            bins zero = {0}; bins max = {31}; bins mid = {[1:30]};
        }
        x_kind_amt: cross cp_kind, cp_amt;
    endgroup

    covergroup cg_branch;          // sampled when the instruction after a branch retires
        option.per_instance = 1;
        cp_type: coverpoint funct3 { bins beq = {0}; bins bne = {1}; bins blt = {4}; bins bge = {5}; bins bltu = {6}; bins bgeu = {7}; }
        cp_taken: coverpoint taken;
        cp_dir: coverpoint backward iff (taken) { bins forward = {0}; bins backward = {1}; }
        x_type_taken: cross cp_type, cp_taken;
        x_type_dir:   cross cp_type, cp_dir;
    endgroup

    covergroup cg_regs;
        option.per_instance = 1;
        cp_rd:  coverpoint rd  iff (opcode inside {OPC_R, OPC_I, OPC_LOAD, OPC_LUI, OPC_AUIPC, OPC_JAL, OPC_JALR});
        cp_rs1: coverpoint rs1 iff (opcode inside {OPC_R, OPC_I, OPC_LOAD, OPC_STORE, OPC_BRANCH, OPC_JALR});
        cp_rs2: coverpoint rs2 iff (opcode inside {OPC_R, OPC_STORE, OPC_BRANCH});
    endgroup

    covergroup cg_imm;
        option.per_instance = 1;
        cp_imm_i: coverpoint imm_i iff (opcode == OPC_I && !(funct3 inside {3'b001, 3'b101})) {
            bins min = {-2048}; bins neg1 = {-1}; bins zero = {0}; bins max = {2047};
            bins neg = {[-2047:-2]}; bins pos = {[1:2046]};
        }
        cp_shamt: coverpoint shamt iff (opcode == OPC_I && funct3 inside {3'b001, 3'b101}) {
            bins zero = {0}; bins max = {31}; bins mid = {[1:30]};
        }
        cp_imm_u: coverpoint imm_u iff (opcode inside {OPC_LUI, OPC_AUIPC}) {
            bins zero = {0}; bins max = {20'hFFFFF}; bins msb_only = {20'h80000};
            bins low = {[1:20'h7FFFF]}; bins high = {[20'h80001:20'hFFFFE]};
        }
    endgroup

    covergroup cg_mem;
        option.per_instance = 1;
        cp_load: coverpoint funct3 iff (opcode == OPC_LOAD) { bins lb = {0}; bins lh = {1}; bins lw = {2}; bins lbu = {4}; bins lhu = {5}; }
        cp_msb:  coverpoint msb iff (opcode == OPC_LOAD);
        x_load_sign: cross cp_load, cp_msb;          // sign- vs zero-extension with the sign bit 0 and 1
        cp_store_size: coverpoint funct3 iff (opcode == OPC_STORE) { bins byte_ = {0}; bins half = {1}; bins word = {2}; }
        // every legal byte lane for each access size (little-endian lane selection)
        cp_lane: coverpoint lane iff (opcode inside {OPC_LOAD, OPC_STORE});
        x_load_lane: cross cp_load, cp_lane {
            ignore_bins misaligned = (binsof(cp_load) intersect {1, 5} && binsof(cp_lane) intersect {1, 3}) ||
                                     (binsof(cp_load) intersect {2}    && binsof(cp_lane) intersect {[1:3]});
        }
        x_store_lane: cross cp_store_size, cp_lane {
            ignore_bins misaligned = (binsof(cp_store_size) intersect {1} && binsof(cp_lane) intersect {1, 3}) ||
                                     (binsof(cp_store_size) intersect {2} && binsof(cp_lane) intersect {[1:3]});
        }
    endgroup

    // writes to x0 from every instruction class that has an rd
    covergroup cg_x0;
        option.per_instance = 1;
        cp_x0_write: coverpoint opcode iff (writes_rd && rd == 0) {
            bins r = {OPC_R}; bins i = {OPC_I}; bins load = {OPC_LOAD}; bins lui = {OPC_LUI};
            bins auipc = {OPC_AUIPC}; bins jal = {OPC_JAL}; bins jalr = {OPC_JALR};
        }
    endgroup

    // back-to-back register dependencies: harmless in the single-cycle core, but
    // exactly the forwarding/stall cases the pipelined core must handle
    covergroup cg_raw;
        option.per_instance = 1;
        cp_raw: coverpoint raw {
            bins alu_to_rs1 = {RAW_ALU_RS1}; bins alu_to_rs2 = {RAW_ALU_RS2};
            bins load_to_rs1 = {RAW_LOAD_RS1}; bins load_to_rs2 = {RAW_LOAD_RS2};
        }
    endgroup

    function new();
        cg_opcode = new(); cg_funct = new(); cg_alu = new(); cg_branch = new();
        cg_regs = new(); cg_imm = new(); cg_mem = new();
        cg_shift = new(); cg_x0 = new(); cg_raw = new();
    endfunction

    // The ALU operation an instruction implies (same mapping as the control unit's spec).
    local function int alu_of(retire_txn t);
        bit [2:0] f3 = t.instr[14:12];
        bit       b30 = t.instr[30];
        case (t.instr[6:0])
            OPC_R, OPC_I: case (f3)
                3'b000: return (t.instr[6:0] == OPC_R && b30) ? A_SUB : A_ADD;
                3'b001: return A_SLL;
                3'b010: return A_SLT;
                3'b011: return A_SLTU;
                3'b100: return A_XOR;
                3'b101: return b30 ? A_SRA : A_SRL;
                3'b110: return A_OR;
                3'b111: return A_AND;
            endcase
            OPC_LUI:                                 return A_PASS_B;
            OPC_LOAD, OPC_STORE, OPC_AUIPC, OPC_JALR: return A_ADD;
            default:                                 return A_NONE;
        endcase
    endfunction

    local function void decode(retire_txn t);
        opcode = t.instr[6:0];
        funct3 = t.instr[14:12];
        f7_5   = t.instr[30];
        rd     = t.instr[11:7];
        rs1    = t.instr[19:15];
        rs2    = t.instr[24:20];
        imm_i  = $signed(t.instr[31:20]);
        imm_u  = t.instr[31:12];
        shamt  = t.instr[24:20];
        alu_op = alu_of(t);
        lane   = t.mem_addr[1:0];
        result = t.rd_data;
        writes_rd = opcode inside {OPC_R, OPC_I, OPC_LOAD, OPC_LUI, OPC_AUIPC, OPC_JAL, OPC_JALR};
        case (funct3)
            3'b000, 3'b100: msb = t.rd_data[7];
            3'b001, 3'b101: msb = t.rd_data[15];
            default:        msb = t.rd_data[31];
        endcase
    endfunction

    // Does t read the register the previous instruction wrote?
    local function int raw_of(retire_txn prev, retire_txn t);
        bit [6:0] pop = prev.instr[6:0];
        bit [4:0] prd = prev.instr[11:7];
        bit       reads_rs1 = opcode inside {OPC_R, OPC_I, OPC_LOAD, OPC_STORE, OPC_BRANCH, OPC_JALR};
        bit       reads_rs2 = opcode inside {OPC_R, OPC_STORE, OPC_BRANCH};
        bit       from_load = (pop == OPC_LOAD);
        if (prev == null || prd == 0 || !(pop inside {OPC_R, OPC_I, OPC_LOAD, OPC_LUI, OPC_AUIPC}))
            return RAW_NONE;
        if (reads_rs1 && rs1 == prd) return from_load ? RAW_LOAD_RS1 : RAW_ALU_RS1;
        if (reads_rs2 && rs2 == prd) return from_load ? RAW_LOAD_RS2 : RAW_ALU_RS2;
        return RAW_NONE;
    endfunction

    task run();
        retire_txn t, prev, prev_branch;
        forever begin
            mon2cov.get(t);
            if (t.first) begin prev_branch = null; prev = null; end
            // finish the previous branch now that its outcome is known
            if (prev_branch != null) begin
                funct3   = prev_branch.instr[14:12];
                taken    = (t.pc != prev_branch.pc + 4);
                backward = (t.pc < prev_branch.pc);
                cg_branch.sample();
                prev_branch = null;
            end
            decode(t);
            raw = (prev == null) ? RAW_NONE : raw_of(prev, t);
            cg_opcode.sample(); cg_funct.sample(); cg_alu.sample();
            cg_regs.sample();   cg_imm.sample();   cg_mem.sample();
            cg_shift.sample();  cg_x0.sample();    cg_raw.sample();
            prev = t;
            // the final "beq x0, x0, 0" spin would fill beq-taken by itself, so skip it
            if (opcode == OPC_BRANCH && t.instr != SPIN_WORD) prev_branch = t;
            sampled++;
        end
    endtask

    function void report();
        $display("");
        $display("==================== COVERAGE ======================");
        $display("  retirements sampled: %0d", sampled);
        $display("  %-34s %6.2f%%", "opcode",                         cg_opcode.get_inst_coverage());
        $display("  %-34s %6.2f%%", "funct3/funct7 per opcode",       cg_funct.get_inst_coverage());
        $display("    %-32s %6.2f%%", "R-type ops",                   cg_funct.cp_r.get_inst_coverage());
        $display("    %-32s %6.2f%%", "I-type ops",                   cg_funct.cp_i.get_inst_coverage());
        $display("    %-32s %6.2f%%", "srli/srai",                    cg_funct.cp_shift_i.get_inst_coverage());
        $display("    %-32s %6.2f%%", "loads",                        cg_funct.cp_load.get_inst_coverage());
        $display("    %-32s %6.2f%%", "stores",                       cg_funct.cp_store.get_inst_coverage());
        $display("    %-32s %6.2f%%", "branches",                     cg_funct.cp_branch.get_inst_coverage());
        $display("  %-34s %6.2f%%", "ALU operations",                 cg_alu.get_inst_coverage());
        $display("    %-32s %6.2f%%", "each op",                      cg_alu.cp_alu.get_inst_coverage());
        $display("    %-32s %6.2f%%", "slt/sltu result 0 and 1",      cg_alu.cp_slt_result.get_inst_coverage());
        $display("    %-32s %6.2f%%", "sra keeps negative sign",      cg_alu.cp_sra_negative.get_inst_coverage());
        $display("  %-34s %6.2f%%", "shift-imm kind x amount",        cg_shift.x_kind_amt.get_inst_coverage());
        $display("  %-34s %6.2f%%", "branch type x taken",            cg_branch.x_type_taken.get_inst_coverage());
        $display("    %-32s %6.2f%%", "type x taken direction",       cg_branch.x_type_dir.get_inst_coverage());
        $display("  %-34s %6.2f%%", "register usage",                 cg_regs.get_inst_coverage());
        $display("    %-32s %6.2f%%", "rd",                           cg_regs.cp_rd.get_inst_coverage());
        $display("    %-32s %6.2f%%", "rs1",                          cg_regs.cp_rs1.get_inst_coverage());
        $display("    %-32s %6.2f%%", "rs2",                          cg_regs.cp_rs2.get_inst_coverage());
        $display("  %-34s %6.2f%%", "immediates",                     cg_imm.get_inst_coverage());
        $display("    %-32s %6.2f%%", "I imm (min/max/0/-1/+/-)",     cg_imm.cp_imm_i.get_inst_coverage());
        $display("    %-32s %6.2f%%", "shift amount (0/31/mid)",      cg_imm.cp_shamt.get_inst_coverage());
        $display("    %-32s %6.2f%%", "U imm (0/max/msb/low/high)",   cg_imm.cp_imm_u.get_inst_coverage());
        $display("  %-34s %6.2f%%", "load/store size and sign",       cg_mem.get_inst_coverage());
        $display("    %-32s %6.2f%%", "load type x sign bit",         cg_mem.x_load_sign.get_inst_coverage());
        $display("    %-32s %6.2f%%", "store size",                   cg_mem.cp_store_size.get_inst_coverage());
        $display("    %-32s %6.2f%%", "load size x byte lane",        cg_mem.x_load_lane.get_inst_coverage());
        $display("    %-32s %6.2f%%", "store size x byte lane",       cg_mem.x_store_lane.get_inst_coverage());
        $display("  %-34s %6.2f%%", "x0 write per class",             cg_x0.get_inst_coverage());
        $display("  %-34s %6.2f%%", "back-to-back RAW", cg_raw.get_inst_coverage());
        $display("  %-34s %6.2f%%", "TOTAL (all covergroups)",        $get_coverage());
        $display("====================================================");
    endfunction
endclass
