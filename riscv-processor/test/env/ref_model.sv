// Golden instruction-level RV32I model. It has its own registers, PC and
// memories and does not reuse any RTL; step() executes one instruction per the
// ISA spec and returns what that instruction should retire.
// Platform rules it shares with the core (not ISA rules): 256-word instruction
// memory and 1 KB data memory, both indexed by address bits [9:0]; FENCE, ECALL
// and EBREAK do nothing; no traps.
class ref_model;
    bit [31:0] x[32];
    bit [31:0] pc;
    bit [31:0] imem[256];
    bit [7:0]  dmem[1024];
    int        illegal_count = 0;

    function void load(program_txn p);
        foreach (x[i])    x[i] = 0;
        foreach (imem[i]) imem[i] = (i < p.words.size()) ? p.words[i] : NOP_WORD;
        dmem = p.data_init;
        pc   = 0;
    endfunction

    local function bit [7:0] rd8(bit [31:0] a);
        return dmem[a[9:0]];
    endfunction

    local function void wr8(bit [31:0] a, bit [7:0] d);
        dmem[a[9:0]] = d;
    endfunction

    local function void illegal(bit [31:0] ins);
        illegal_count++;
        $display("[REF] illegal instruction %08h at pc=%08h (treated as NOP)", ins, pc);
    endfunction

    function retire_txn step();
        retire_txn r   = new();
        bit [31:0] ins = imem[pc[9:2]];
        bit [6:0]  op  = ins[6:0];
        bit [4:0]  rd  = ins[11:7];
        bit [2:0]  f3  = ins[14:12];
        bit [4:0]  rs1 = ins[19:15];
        bit [4:0]  rs2 = ins[24:20];
        bit [6:0]  f7  = ins[31:25];
        bit [31:0] a   = x[rs1];
        bit [31:0] b   = x[rs2];
        bit [31:0] imm_i = {{20{ins[31]}}, ins[31:20]};
        bit [31:0] imm_s = {{20{ins[31]}}, ins[31:25], ins[11:7]};
        bit [31:0] imm_b = {{19{ins[31]}}, ins[31], ins[7], ins[30:25], ins[11:8], 1'b0};
        bit [31:0] imm_u = {ins[31:12], 12'b0};
        bit [31:0] imm_j = {{11{ins[31]}}, ins[31], ins[19:12], ins[20], ins[30:21], 1'b0};
        bit [31:0] next  = pc + 4;
        bit [31:0] val   = 0;
        bit [31:0] addr  = 0;
        bit        we    = 0;
        bit        taken;

        r.pc = pc;  r.instr = ins;  r.rd = rd;  r.mem_write = 0;  r.mem_addr = 0;  r.mem_wdata = 0;
        r.mem_size = f3[1:0];

        case (op)
            OPC_LUI:   begin we = 1; val = imm_u; end
            OPC_AUIPC: begin we = 1; val = pc + imm_u; end
            OPC_JAL:   begin we = 1; val = pc + 4; next = pc + imm_j; end
            OPC_JALR:  begin we = 1; val = pc + 4; next = (a + imm_i) & ~32'd1; end
            OPC_BRANCH: begin
                case (f3)
                    3'b000: taken = (a == b);
                    3'b001: taken = (a != b);
                    3'b100: taken = ($signed(a) <  $signed(b));
                    3'b101: taken = ($signed(a) >= $signed(b));
                    3'b110: taken = (a <  b);
                    3'b111: taken = (a >= b);
                    default: begin taken = 0; illegal(ins); end
                endcase
                if (taken) next = pc + imm_b;
            end
            OPC_LOAD: begin
                bit [7:0] b0, b1, b2, b3;
                addr = a + imm_i;
                b0 = rd8(addr);  b1 = rd8(addr + 1);  b2 = rd8(addr + 2);  b3 = rd8(addr + 3);
                we   = 1;
                case (f3)
                    3'b000: val = {{24{b0[7]}}, b0};                           // lb
                    3'b001: val = {{16{b1[7]}}, b1, b0};                       // lh
                    3'b010: val = {b3, b2, b1, b0};                            // lw
                    3'b100: val = {24'b0, b0};                                 // lbu
                    3'b101: val = {16'b0, b1, b0};                             // lhu
                    default: begin we = 0; illegal(ins); end
                endcase
            end
            OPC_STORE: begin
                addr = a + imm_s;
                if (f3 inside {3'b000, 3'b001, 3'b010}) begin
                    r.mem_write = 1;
                    r.mem_addr  = addr;
                    r.mem_wdata = b;
                    wr8(addr, b[7:0]);
                    if (f3 != 3'b000) wr8(addr + 1, b[15:8]);
                    if (f3 == 3'b010) begin wr8(addr + 2, b[23:16]); wr8(addr + 3, b[31:24]); end
                end else illegal(ins);
            end
            OPC_I: begin
                we = 1;
                case (f3)
                    3'b000: val = a + imm_i;                                   // addi
                    3'b010: val = ($signed(a) < $signed(imm_i)) ? 1 : 0;       // slti
                    3'b011: val = (a < imm_i) ? 1 : 0;                         // sltiu
                    3'b100: val = a ^ imm_i;                                   // xori
                    3'b110: val = a | imm_i;                                   // ori
                    3'b111: val = a & imm_i;                                   // andi
                    3'b001: if (f7 == 7'h00) val = a << ins[24:20];            // slli
                            else begin we = 0; illegal(ins); end
                    3'b101: if (f7 == 7'h00) val = a >> ins[24:20];            // srli
                            else if (f7 == 7'h20) val = $signed(a) >>> ins[24:20]; // srai
                            else begin we = 0; illegal(ins); end
                endcase
            end
            OPC_R: begin
                we = 1;
                case ({f7, f3})
                    {7'h00, 3'b000}: val = a + b;
                    {7'h20, 3'b000}: val = a - b;
                    {7'h00, 3'b001}: val = a << b[4:0];
                    {7'h00, 3'b010}: val = ($signed(a) < $signed(b)) ? 1 : 0;
                    {7'h00, 3'b011}: val = (a < b) ? 1 : 0;
                    {7'h00, 3'b100}: val = a ^ b;
                    {7'h00, 3'b101}: val = a >> b[4:0];
                    {7'h20, 3'b101}: val = $signed(a) >>> b[4:0];
                    {7'h00, 3'b110}: val = a | b;
                    {7'h00, 3'b111}: val = a & b;
                    default: begin we = 0; illegal(ins); end
                endcase
            end
            OPC_FENCE, OPC_SYSTEM: ;                                           // no side effects
            default: illegal(ins);
        endcase

        if (we && rd != 0) x[rd] = val;
        r.reg_write = we;
        r.rd_data   = val;
        r.next_pc   = next;
        pc          = next;
        return r;
    endfunction
endclass
