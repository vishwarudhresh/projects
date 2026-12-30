# t_alu: every R-type and I-type ALU op, shift edge cases, signed vs unsigned
# compare, and writes to x0. Results stay in registers; the annotation comments
# (hash-at reg value) are what core_tb checks. Every test ends by writing
# 0x600D to 0x3FC and spinning.

        li    x1, 0x12345678            # lui + addi
        li    x2, -1                    # 0xFFFFFFFF
        li    x3, 1
        li    x4, 0x80000000            # lui only (low 12 bits are 0)
        li    x29, 0xF0F0F0F0
        li    x20, 31
        li    x21, 4
        li    x22, 33                   # only rs2[4:0] = 1 is used by shifts

# ---- R-type ----
        add   x5,  x1, x3               #@ x5  0x12345679
        sub   x6,  x3, x1               #@ x6  0xEDCBA989
        and   x7,  x1, x29              #@ x7  0x10305070
        or    x8,  x1, x29              #@ x8  0xF2F4F6F8
        xor   x9,  x1, x29              #@ x9  0xE2C4A688
        sll   x10, x1, x21              #@ x10 0x23456780
        srl   x11, x4, x20              #@ x11 0x00000001  shift by 31
        sra   x12, x4, x20              #@ x12 0xFFFFFFFF  SRA of a negative value
        sra   x13, x1, x21              #@ x13 0x01234567  SRA of a positive value
        slt   x14, x2, x3               #@ x14 1           -1 < 1 signed
        sltu  x15, x2, x3               #@ x15 0           0xFFFFFFFF > 1 unsigned
        sll   x22, x3, x22              #@ x22 2           shift amount 33 -> 1

# ---- I-type ----
        addi  x16, x1, -1               #@ x16 0x12345677  negative imm must stay ADD
        slti  x17, x2, 0                #@ x17 1
        sltiu x18, x3, -1               #@ x18 1           imm sign-extends to 0xFFFFFFFF
        xori  x19, x1, -1               #@ x19 0xEDCBA987  NOT
        ori   x23, x1, 0x0F0            #@ x23 0x123456F8
        andi  x24, x1, 0x0FF            #@ x24 0x00000078
        slli  x25, x3, 31               #@ x25 0x80000000
        srli  x26, x2, 28               #@ x26 0x0000000F
        srai  x27, x4, 0                #@ x27 0x80000000  shift by 0
        srai  x28, x29, 4               #@ x28 0xFF0F0F0F
        slli  x30, x1, 0                #@ x30 0x12345678

# ---- writes to x0 are discarded ----
        addi  x0, x0, 5
        add   x0, x1, x1
        lui   x0, 0xFFFFF               #@ x0  0
        add   x0, x0, x0                # reads of x0 still give 0

# ---- registers that must be unchanged ----
        nop                             #@ x1  0x12345678
        nop                             #@ x2  0xFFFFFFFF
        nop                             #@ x4  0x80000000

pass:   li    x31, 0x600D
        sw    x31, 0x3FC(x0)
done:   beq   x0, x0, done
