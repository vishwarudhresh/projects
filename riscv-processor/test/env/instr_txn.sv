// instr_txn: one constrained-random RV32I instruction.
// program_txn: a whole program (prologue + random body + final spin), or a
// directed program loaded from a .hex file.

typedef enum {K_R, K_I, K_SHIFT, K_LOAD, K_STORE, K_BRANCH, K_LUI, K_AUIPC,
              K_JAL, K_JALR, K_FENCE, K_SYSTEM} kind_e;

// x31 holds DATA_BASE for the whole program and is never a random rd, so every
// load/store address is DATA_BASE + imm and stays inside the 1 KB data memory.
localparam int BASE_REG  = 31;
localparam int DATA_BASE = 'h200;

class instr_txn;
    rand kind_e    kind;
    rand bit [6:0] opcode;
    rand bit [4:0] rd, rs1, rs2;
    rand bit [2:0] funct3;
    rand bit [6:0] funct7;
    rand int       imm;           // byte offset for branches/jumps; raw value otherwise
    bit [31:0]     word;

    // Position of this instruction and length of the whole program (in words).
    // Set by program_txn before randomize(); last word (len-1) is the final spin.
    int idx = 0;
    int len = 256;
    bit fixed_target;           // jalr whose base was loaded, not set by the auipc just before it
    int lock_reg = -1;          // counter of the enclosing loop: the body must not write it
    bit [4:0] recent[2];        // rd of the last two instructions, to provoke data hazards

    constraint c_kind {
        kind dist {K_R := 20, K_I := 18, K_SHIFT := 8, K_LOAD := 12, K_STORE := 10, K_BRANCH := 12,
                   K_LUI := 4, K_AUIPC := 3, K_JAL := 4, K_JALR := 4, K_FENCE := 1, K_SYSTEM := 1};
        kind == K_JALR -> idx + 2 <= len - 1;      // needs room for auipc + jalr before the spin
    }

    constraint c_opcode {
        kind == K_R                      -> opcode == OPC_R;
        kind inside {K_I, K_SHIFT}       -> opcode == OPC_I;
        kind == K_LOAD                   -> opcode == OPC_LOAD;
        kind == K_STORE                  -> opcode == OPC_STORE;
        kind == K_BRANCH                 -> opcode == OPC_BRANCH;
        kind == K_LUI                    -> opcode == OPC_LUI;
        kind == K_AUIPC                  -> opcode == OPC_AUIPC;
        kind == K_JAL                    -> opcode == OPC_JAL;
        kind == K_JALR                   -> opcode == OPC_JALR;
        kind == K_FENCE                  -> opcode == OPC_FENCE;
        kind == K_SYSTEM                 -> opcode == OPC_SYSTEM;
    }

    constraint c_rd { rd != BASE_REG; rd != lock_reg; }

    // Uniform sources would hit a recent rd only ~3% of the time
    constraint c_hazard {
        if (kind inside {K_R, K_I, K_SHIFT, K_BRANCH})
            rs1 dist {[0:31] :/ 55, recent[0] :/ 30, recent[1] :/ 15};
        if (kind inside {K_R, K_STORE, K_BRANCH})
            rs2 dist {[0:31] :/ 55, recent[0] :/ 30, recent[1] :/ 15};
    }

    constraint c_r {
        kind == K_R -> funct7 inside {7'h00, 7'h20};
        (kind == K_R && funct7 == 7'h20) -> funct3 inside {3'b000, 3'b101};   // only sub, sra
    }

    constraint c_i {
        kind == K_I -> funct3 inside {3'b000, 3'b010, 3'b011, 3'b100, 3'b110, 3'b111} &&
                       imm inside {[-2048:2047]};
        if (kind == K_I)
            imm dist {-2048 := 4, -1 := 4, 0 := 4, 2047 := 4, [-2047:-2] :/ 42, [1:2046] :/ 42};
    }

    constraint c_shift {
        kind == K_SHIFT -> funct3 inside {3'b001, 3'b101} && imm inside {[0:31]} &&
                           funct7 inside {7'h00, 7'h20} && (funct3 == 3'b001 -> funct7 == 7'h00);
        if (kind == K_SHIFT) imm dist {0 := 15, 31 := 15, [1:30] :/ 70};
    }

    // Aligned accesses inside the data memory: 0x200 + [-512, 508] = 0x000..0x3FC
    constraint c_mem {
        kind == K_LOAD  -> funct3 inside {3'b000, 3'b001, 3'b010, 3'b100, 3'b101};
        kind == K_STORE -> funct3 inside {3'b000, 3'b001, 3'b010};
        // half the accesses go to a 64-byte window so loads often read back earlier stores
        if (kind inside {K_LOAD, K_STORE}) imm dist {[-32:28] :/ 50, [-512:-33] :/ 25, [29:508] :/ 25};
        kind inside {K_LOAD, K_STORE} -> rs1 == BASE_REG && imm inside {[-512:508]} &&
                                         (funct3[1:0] == 2'b01 -> imm[0]   == 1'b0) &&
                                         (funct3[1:0] == 2'b10 -> imm[1:0] == 2'b00);
    }

    // Forward targets only, landing at most on the final spin: no infinite loops
    constraint c_branch {
        kind == K_BRANCH -> funct3 inside {3'b000, 3'b001, 3'b100, 3'b101, 3'b110, 3'b111};
        kind inside {K_BRANCH, K_JAL} -> imm >= 4 && imm <= (len - 1 - idx) * 4 && imm[1:0] == 2'b00;
        if (kind == K_BRANCH) (rs1 == rs2) dist {1 := 15, 0 := 85};   // so beq/bge/bgeu get taken
        // mostly short skips: uniform offsets would jump over most of the body
        if (kind inside {K_BRANCH, K_JAL}) imm dist {[4:16] :/ 75, [17:1020] :/ 25};
    }

    constraint c_upper {
        if (kind inside {K_LUI, K_AUIPC})
            imm dist {0 := 5, 'hFFFFF := 5, 'h80000 := 5, [1:'h7FFFF] :/ 40, ['h80001:'hFFFFE] :/ 40};
    }

    // JALR is emitted as "auipc rs1, 0 ; jalr rd, imm(rs1)" with the auipc at idx,
    // so the target is pc(idx) + imm. imm[0] may be 1 to check that bit 0 is cleared.
    constraint c_jalr {
        kind == K_JALR -> funct3 == 3'b000 && rs1 != 0 && rs1 != BASE_REG && rs1 != lock_reg &&
                          imm >= 8 && imm <= (len - 1 - idx) * 4 && imm[1] == 1'b0;
        if (kind == K_JALR) imm dist {[8:21] :/ 75, [22:1020] :/ 25};
    }

    constraint c_misc {
        kind == K_FENCE  -> rd == 0 && rs1 == 0 && funct3 == 3'b000 && imm == 'h0FF;   // fence iorw, iorw
        kind == K_SYSTEM -> rd == 0 && rs1 == 0 && funct3 == 3'b000 && imm inside {0, 1}; // ecall / ebreak
    }

    function void post_randomize();
        void'(encode());
    endfunction

    function bit [31:0] encode();
        bit [31:0] u = imm;
        case (kind)
            K_R:                                   word = {funct7, rs2, rs1, funct3, rd, opcode};
            K_I, K_LOAD, K_JALR, K_FENCE, K_SYSTEM: word = {u[11:0], rs1, funct3, rd, opcode};
            K_SHIFT:                               word = {funct7, u[4:0], rs1, funct3, rd, opcode};
            K_STORE:                               word = {u[11:5], rs2, rs1, funct3, u[4:0], opcode};
            K_BRANCH:                              word = {u[12], u[10:5], rs2, rs1, funct3, u[4:1], u[11], opcode};
            K_LUI, K_AUIPC:                        word = {u[19:0], rd, opcode};
            K_JAL:                                 word = {u[20], u[10:1], u[11], u[19:12], rd, opcode};
        endcase
        return word;
    endfunction

    // Build a fixed (non-random) instruction: any kind except R-type and shifts.
    function void set_fixed(kind_e k, bit [4:0] rd_, bit [4:0] rs1_, int imm_,
                            bit [4:0] rs2_ = 0, bit [2:0] f3 = 0);
        kind = k; rd = rd_; rs1 = rs1_; rs2 = rs2_; imm = imm_; funct3 = f3; funct7 = 0;
        case (k)
            K_I:      opcode = OPC_I;
            K_LUI:    opcode = OPC_LUI;
            K_AUIPC:  opcode = OPC_AUIPC;
            K_BRANCH: opcode = OPC_BRANCH;
            K_JAL:    opcode = OPC_JAL;
            K_JALR:   opcode = OPC_JALR;
            K_LOAD:   opcode = OPC_LOAD;
            K_STORE:  opcode = OPC_STORE;
            default:  $fatal(1, "set_fixed: unsupported kind %s", k.name());
        endcase
        void'(encode());
    endfunction

    function string convert2string();
        return $sformatf("%08h  %s", word, rv_disasm(word));
    endfunction
endclass


class program_txn;
    string       name;
    instr_txn    instrs[$];        // random programs only
    bit [31:0]   words[$];         // what gets loaded into instruction memory
    bit [7:0]    data_init[1024];  // initial data memory contents
    bit          timed_out;        // set by the driver
    logic [7:0]  final_dmem[1024]; // 4-state so an x can't pass as 0. DUT state when the program finished (driver snapshot)
    logic [31:0] final_regs[32];
    bit          final_valid;
    int          abort_after = -1; // >= 0: first run it this many cycles, reset, then start over
    int          abort_hold  = 0;  // extra reset cycles after that
    bit          aborted;          // set by the driver on the cut-short run
    int          reset_leaks;      // set by the driver: state that changed during the reset
    // first and last word of each loop or address sequence; may only be entered at the first
    int          region_first[$], region_last[$];

    // Directed program: words from a hex file, data memory all zero.
    function void load_hex(string file);
        int fd;
        bit [31:0] w;
        name = file;
        fd = $fopen(file, "r");
        if (fd == 0) $fatal(1, "program_txn: cannot open %s", file);
        while ($fscanf(fd, "%h", w) == 1) words.push_back(w);
        $fclose(fd);
        foreach (data_init[i]) data_init[i] = 8'h00;
    endfunction

    // Value for a prologue register: extremes are over-weighted.
    local function bit [31:0] interesting_value();
        case ($urandom_range(0, 9))
            0:       return 32'h00000000;
            1:       return 32'hFFFFFFFF;
            2:       return 32'h80000000;
            3:       return 32'h7FFFFFFF;
            4:       return 32'h00000001;
            5:       return $urandom_range(0, 15);
            6:       return -$urandom_range(1, 16);
            default: return $urandom;
        endcase
    endfunction

    local function void push_fixed(kind_e k, bit [4:0] rd, bit [4:0] rs1, int imm,
                                   bit [4:0] rs2 = 0, bit [2:0] f3 = 0);
        instr_txn t = new();
        t.set_fixed(k, rd, rs1, imm, rs2, f3);
        instrs.push_back(t);
    endfunction

    // Append random instructions until the program is `stop` words long. Branches
    // and jumps among them land at most on word `limit`. lock = loop counter or -1.
    local function void push_random(int stop, int limit, int lock);
        while (instrs.size() < stop) begin
            int       n = instrs.size();
            instr_txn t = new();
            t.idx      = n;
            t.len      = limit + 1;
            t.lock_reg = lock;
            t.recent   = '{instrs[n-1].rd, instrs[n-2].rd};
            if (!t.randomize() with { kind == K_JALR -> idx + 2 <= local::stop; })
                $fatal(1, "instr_txn randomize failed at idx %0d of %0d", n, stop);
            if (t.kind == K_JALR) begin
                push_fixed(K_AUIPC, t.rs1, 0, 0);
                t.idx = n + 1;
            end
            instrs.push_back(t);
        end
    endfunction

    // A loop that always ends: the counter starts at 1..4, only the loop's own
    // addi writes it, and jumps in the body go forward to that addi at most.
    //     addi c, x0, N
    //   top: <body>
    //     addi c, c, -1
    //     <close>          one of five backward branches/jumps to top
    local function void push_loop(int body);
        bit [4:0] c = $urandom_range(1, 30);
        int       top, back;
        region_first.push_back(instrs.size());
        push_fixed(K_I, c, 0, $urandom_range(1, 4));
        top = instrs.size();
        push_random(top + body, top + body, c);
        push_fixed(K_I, c, c, -1);
        back = (top - instrs.size()) * 4;
        case ($urandom_range(0, 4))
            0: push_fixed(K_BRANCH, 0, c, back, 0, 3'b001);        // bne  c, x0
            1: push_fixed(K_BRANCH, 0, 0, back, c, 3'b100);        // blt  x0, c
            2: push_fixed(K_BRANCH, 0, 0, back, c, 3'b110);        // bltu x0, c
            3: push_fixed(K_BRANCH, 0, c, back, 0, 3'b101);        // bge  c, x0 (one extra pass)
            4: begin                                               // beq  c, x0, out ; jal x0, top
                push_fixed(K_BRANCH, 0, c, 8, 0, 3'b000);
                push_fixed(K_JAL, 0, 0, back - 4);
            end
        endcase
        region_last.push_back(instrs.size() - 1);
    endfunction

    // Address hazards. Random loads and stores use x31, which never changes, and a
    // random jalr always follows its auipc, so neither can wait for a base register.
    // Here the base b is computed or loaded 0..2 instructions before it is used.
    //     addi b, x31, 0             or   sw x31, off(x31) ; lw b, off(x31)
    //     <0..2 nops> ; load or store with base b
    // or  auipc b, 0 ; addi b, b, N ; sw b, off(x31) ; lw b, off(x31) ; <nops> ; jalr rd, 0(b)
    localparam int ADDR_SEQ_MAX = 7;
    local function void push_addr_seq();
        bit [4:0] b    = $urandom_range(1, 30);
        bit [4:0] r    = ($urandom_range(0, 3) == 0) ? b : $urandom_range(0, 30);   // sometimes data == base
        int       off  = ($urandom_range(0, 255) - 128) * 4;
        int       gap  = ($urandom_range(0, 1) == 0) ? 0 : $urandom_range(1, 2);
        int       form = $urandom_range(0, 4);
        bit [2:0] f3;
        region_first.push_back(instrs.size());
        case (form)
            0: push_fixed(K_I, b, BASE_REG, 0);
            4: begin
                push_fixed(K_AUIPC, b, 0, 0);
                push_fixed(K_I, b, b, (5 + gap) * 4);                  // the word after the jalr
                push_fixed(K_STORE, 0, BASE_REG, off, b, 3'b010);
                push_fixed(K_LOAD, b, BASE_REG, off, 0, 3'b010);
            end
            default: begin
                push_fixed(K_STORE, 0, BASE_REG, off, BASE_REG, 3'b010);
                push_fixed(K_LOAD, b, BASE_REG, off, 0, 3'b010);
            end
        endcase
        repeat (gap) push_fixed(K_I, 0, 0, 0);
        off = ($urandom_range(0, 255) - 128) * 4;
        if (form == 4) begin
            push_fixed(K_JALR, r, b, 0);
            instrs[$].fixed_target = 1;
        end else if ($urandom_range(0, 2) > 0) begin
            f3 = $urandom_range(0, 2);
            push_fixed(K_STORE, 0, b, off, r, f3);
        end else begin
            f3 = $urandom_range(0, 4);
            if (f3 == 3) f3 = 5;                                       // lb lh lw lhu lbu
            push_fixed(K_LOAD, r, b, off, 0, f3);
        end
        region_last.push_back(instrs.size() - 1);
    endfunction

    // A jump from before a loop into its middle would skip the counter init, and
    // the loop could then run billions of times. Entering an address sequence in the
    // middle would use a stale base. Move such targets back to the first word.
    local function void fix_region_entries();
        foreach (instrs[i]) begin
            instr_txn t = instrs[i];
            int from, target;
            if (!(t.kind inside {K_BRANCH, K_JAL, K_JALR}) || t.fixed_target) continue;
            from   = (t.kind == K_JALR) ? i - 1 : i;
            target = from + (t.imm >>> 2);
            foreach (region_first[k])
                if (i < region_first[k] && target > region_first[k] && target <= region_last[k]) begin
                    t.imm -= 4 * (target - region_first[k]);
                    void'(t.encode());
                end
        end
    endfunction

    // A branch/jump that lands on the jalr of an "auipc; jalr" pair would skip
    // the auipc, so the jalr would use a stale rs1 and could jump backwards
    // (an infinite loop). Move such targets back one word onto the auipc. That
    // is still strictly forward: the auipc slot is never the jumping instruction.
    local function void fix_pair_targets();
        bit pair_jalr[int];
        foreach (instrs[i])
            if (instrs[i].kind == K_JALR && !instrs[i].fixed_target) pair_jalr[i] = 1;
        foreach (instrs[i]) begin
            instr_txn t = instrs[i];
            int from, target;
            if (!(t.kind inside {K_BRANCH, K_JAL, K_JALR}) || t.fixed_target) continue;
            from   = (t.kind == K_JALR) ? i - 1 : i;       // jalr offsets are relative to its auipc
            target = from + (t.imm >>> 2);
            if (pair_jalr.exists(target)) begin
                t.imm -= 4;
                void'(t.encode());
            end
        end
    endfunction

    // Random program:
    //   prologue: x31 = DATA_BASE, x1..x30 = interesting values (lui + addi each)
    //   body:     body_len words: random instructions (a JALR takes two), with a
    //             bounded loop and an address-hazard sequence about once every 25 words
    //   end:      beq x0, x0, 0
    function void build_random(string n, int body_len);
        int stop;
        name = n;
        push_fixed(K_I, BASE_REG, 0, DATA_BASE);
        for (int r = 1; r <= 30; r++) begin
            bit [31:0] v  = interesting_value();
            int        lo = $signed(v[11:0]);              // addi sign-extends its immediate
            bit [31:0] hi = (v - lo) >> 12;
            push_fixed(K_LUI, r, 0, hi);
            push_fixed(K_I, r, r, lo);
        end
        stop = instrs.size() + body_len;
        while (instrs.size() < stop) begin
            int run  = $urandom_range(5, 25);
            int body = $urandom_range(2, 8);
            if (instrs.size() + run > stop) run = stop - instrs.size();
            push_random(instrs.size() + run, stop, -1);
            if (instrs.size() + body + 4 <= stop) push_loop(body);
            if (instrs.size() + ADDR_SEQ_MAX <= stop) push_addr_seq();
        end
        push_fixed(K_BRANCH, 0, 0, 0);                     // final spin
        fix_region_entries();
        fix_pair_targets();
        foreach (instrs[i]) words.push_back(instrs[i].word);
        foreach (data_init[i]) data_init[i] = $urandom;
        if ($urandom_range(0, 2) == 0) begin
            abort_after = $urandom_range(0, 200);
            abort_hold  = $urandom_range(0, 1) * $urandom_range(1, 4);
        end
    endfunction
endclass
