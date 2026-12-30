module control_tb;
logic [6:0] opcode;
logic [2:0] funct3;
logic       funct7_5;
logic reg_write, alu_src, alu_a_src, mem_read, mem_write, branch, jump, jalr;
logic [1:0] mem_to_reg;
logic [2:0] imm_type;
logic [3:0] alu_control;
int errors = 0, checks = 0;

control dut(.*);

// Expected outputs, in this order:
// rw asrc aasrc mrd mwr br jmp jalr | m2r | imm | aluctl
typedef struct packed {
    logic rw, asrc, aasrc, mrd, mwr, br, jmp, jalr;
    logic [1:0] m2r;
    logic [2:0] imm;
    logic [3:0] alu;
} ctrl_t;

task check(input string name, input [6:0] op, input [2:0] f3, input f7, input ctrl_t exp);
    ctrl_t got;
    opcode = op; funct3 = f3; funct7_5 = f7; #1;
    got = '{reg_write, alu_src, alu_a_src, mem_read, mem_write, branch, jump, jalr,
            mem_to_reg, imm_type, alu_control};
    checks++;
    if (got !== exp) begin
        $error("%-6s got  rw=%b asrc=%b aasrc=%b mrd=%b mwr=%b br=%b jmp=%b jalr=%b m2r=%b imm=%b alu=%b",
               name, got.rw, got.asrc, got.aasrc, got.mrd, got.mwr, got.br, got.jmp, got.jalr, got.m2r, got.imm, got.alu);
        $error("%-6s want rw=%b asrc=%b aasrc=%b mrd=%b mwr=%b br=%b jmp=%b jalr=%b m2r=%b imm=%b alu=%b",
               name, exp.rw, exp.asrc, exp.aasrc, exp.mrd, exp.mwr, exp.br, exp.jmp, exp.jalr, exp.m2r, exp.imm, exp.alu);
        errors++;
    end
endtask

localparam R = 7'b0110011, I = 7'b0010011, LD = 7'b0000011, ST = 7'b0100011, BR = 7'b1100011,
           LUI = 7'b0110111, AUIPC = 7'b0010111, JAL = 7'b1101111, JALR = 7'b1100111;

initial begin
    // 1. R-type: reg_write, ALU op from funct3/funct7
    //                              rw as aa mr mw br j  jr m2r    imm     alu
    check("add",  R, 3'b000, 0, '{1, 0, 0, 0, 0, 0, 0, 0, 2'b00, 3'b000, 4'b0000});
    check("sub",  R, 3'b000, 1, '{1, 0, 0, 0, 0, 0, 0, 0, 2'b00, 3'b000, 4'b0001});
    check("sll",  R, 3'b001, 0, '{1, 0, 0, 0, 0, 0, 0, 0, 2'b00, 3'b000, 4'b0101});
    check("slt",  R, 3'b010, 0, '{1, 0, 0, 0, 0, 0, 0, 0, 2'b00, 3'b000, 4'b1000});
    check("sltu", R, 3'b011, 0, '{1, 0, 0, 0, 0, 0, 0, 0, 2'b00, 3'b000, 4'b1001});
    check("xor",  R, 3'b100, 0, '{1, 0, 0, 0, 0, 0, 0, 0, 2'b00, 3'b000, 4'b0100});
    check("srl",  R, 3'b101, 0, '{1, 0, 0, 0, 0, 0, 0, 0, 2'b00, 3'b000, 4'b0110});
    check("sra",  R, 3'b101, 1, '{1, 0, 0, 0, 0, 0, 0, 0, 2'b00, 3'b000, 4'b0111});
    check("or",   R, 3'b110, 0, '{1, 0, 0, 0, 0, 0, 0, 0, 2'b00, 3'b000, 4'b0011});
    check("and",  R, 3'b111, 0, '{1, 0, 0, 0, 0, 0, 0, 0, 2'b00, 3'b000, 4'b0010});

    // 2. I-type arithmetic: alu_src=1; funct7_5 is immediate bit 10 except for srai
    check("addi",  I, 3'b000, 0, '{1, 1, 0, 0, 0, 0, 0, 0, 2'b00, 3'b000, 4'b0000});
    check("addi-", I, 3'b000, 1, '{1, 1, 0, 0, 0, 0, 0, 0, 2'b00, 3'b000, 4'b0000}); // negative imm stays ADD
    check("slli",  I, 3'b001, 0, '{1, 1, 0, 0, 0, 0, 0, 0, 2'b00, 3'b000, 4'b0101});
    check("slti",  I, 3'b010, 1, '{1, 1, 0, 0, 0, 0, 0, 0, 2'b00, 3'b000, 4'b1000});
    check("sltiu", I, 3'b011, 1, '{1, 1, 0, 0, 0, 0, 0, 0, 2'b00, 3'b000, 4'b1001});
    check("xori",  I, 3'b100, 1, '{1, 1, 0, 0, 0, 0, 0, 0, 2'b00, 3'b000, 4'b0100});
    check("srli",  I, 3'b101, 0, '{1, 1, 0, 0, 0, 0, 0, 0, 2'b00, 3'b000, 4'b0110});
    check("srai",  I, 3'b101, 1, '{1, 1, 0, 0, 0, 0, 0, 0, 2'b00, 3'b000, 4'b0111});
    check("ori",   I, 3'b110, 1, '{1, 1, 0, 0, 0, 0, 0, 0, 2'b00, 3'b000, 4'b0011});
    check("andi",  I, 3'b111, 1, '{1, 1, 0, 0, 0, 0, 0, 0, 2'b00, 3'b000, 4'b0010});

    // 3. Loads: address = rs1 + imm, writeback from memory (funct3 never changes control)
    for (int f = 0; f < 8; f++)
        check("load", LD, f[2:0], f[0], '{1, 1, 0, 1, 0, 0, 0, 0, 2'b01, 3'b000, 4'b0000});

    // 4. Stores: S-immediate, no register write
    for (int f = 0; f < 8; f++)
        check("store", ST, f[2:0], f[0], '{0, 1, 0, 0, 1, 0, 0, 0, 2'b00, 3'b001, 4'b0000});

    // 5. Branches: B-immediate, branch=1 (alu_op=SUB is unused by the datapath)
    for (int f = 0; f < 8; f++)
        check("branch", BR, f[2:0], f[0], '{0, 0, 0, 0, 0, 1, 0, 0, 2'b00, 3'b010, 4'b0001});

    // 6. LUI, AUIPC, JAL, JALR (funct3/funct7_5 must not matter)
    check("lui",   LUI,   3'b101, 1, '{1, 1, 0, 0, 0, 0, 0, 0, 2'b00, 3'b011, 4'b1010});
    check("auipc", AUIPC, 3'b101, 1, '{1, 1, 1, 0, 0, 0, 0, 0, 2'b00, 3'b011, 4'b0000});
    check("jal",   JAL,   3'b101, 1, '{1, 0, 0, 0, 0, 0, 1, 0, 2'b10, 3'b100, 4'b0000});
    check("jalr",  JALR,  3'b000, 1, '{1, 1, 0, 0, 0, 0, 1, 1, 2'b10, 3'b000, 4'b0000});

    // 7. FENCE / ECALL / EBREAK / unknown opcodes: everything 0
    check("fence", 7'b0001111, 3'b000, 0, '0);
    check("ecall", 7'b1110011, 3'b000, 0, '0);
    for (int op = 0; op < 128; op++)
        if (!(op inside {R, I, LD, ST, BR, LUI, AUIPC, JAL, JALR}))
            check("unk", op[6:0], 3'b111, 1, '0);

    if (errors == 0) $display("CONTROL_TB PASS (%0d checks)", checks);
    else             $display("CONTROL_TB FAIL (%0d of %0d checks)", errors, checks);
    $finish;
end
endmodule
