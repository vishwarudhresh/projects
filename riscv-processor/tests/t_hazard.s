# t_hazard: every data and control hazard a 5-stage pipeline has to handle.
# The single-cycle core runs it too and must give the same answers.

        li    s0, 0x100                 # data pointer
        li    t0, 11
        sw    t0, 0(s0)

# ---- forwarding from the instruction one, two and three ahead ----
        addi  x5, x0, 10
        add   x6, x5, x5                #@ x6 20       both operands from EX/MEM
        add   x7, x5, x6                #@ x7 30       rs1 from WB, rs2 from EX/MEM
        addi  x9, x0, 3
        nop
        nop
        add   x10, x9, x9               #@ x10 6       WB->ID bypass, both operands

# ---- two older writers of the same register: the younger one wins ----
        addi  x11, x0, 1
        addi  x11, x11, 1
        addi  x11, x11, 1
        add   x12, x11, x11             #@ x12 6

# ---- a write to x0 must not be forwarded ----
        addi  x0, x0, 99
        add   x13, x0, x0               #@ x13 0
        lw    x0, 0(s0)
        addi  x14, x0, 7                #@ x14 7

# ---- load-use: stall one cycle, then forward from WB ----
        lw    x15, 0(s0)
        addi  x16, x15, 1               #@ x16 12      rs1
        lw    x15, 0(s0)
        add   x17, x5, x15              #@ x17 21      rs2
        lw    x15, 0(s0)
        add   x18, x15, x15             #@ x18 22      both
        lw    x15, 0(s0)
        nop
        addi  x19, x15, 2               #@ x19 13      one apart: no stall

# ---- immediate bits that look like the loaded register: no stall needed ----
# (the answers are right either way; the assertion in pipe_checks.sv checks the stall)
        lw    x15, 0(s0)
        lui   x3, 0x78                  #@ x3 0x78000   instr[19:15] = 15
        lw    x15, 0(s0)
        auipc x2, 0x78                  #               instr[19:15] = 15
        lw    x15, 0(s0)
        addi  x4, x5, 15                #@ x4 25        instr[24:20] = 15

# ---- store data and store address from younger results ----
        addi  x20, x0, 77
        sw    x20, 4(s0)                #@ mem 0x104 77     store data from EX/MEM
        lw    x21, 4(s0)
        sw    x21, 8(s0)                #@ mem 0x108 77     load then store of the same value
        addi  x22, s0, 12
        sw    x20, 0(x22)               #@ mem 0x10C 77     store address from EX/MEM
        sw    x22, 16(s0)               #@ mem 0x110 0x10C  store data from WB
        lw    x23, 16(s0)               # pointer load ...
        lw    x24, 0(x23)               #@ x24 77           ... used as an address at once
        lw    x23, 16(s0)
        sw    x20, 12(x23)              #@ mem 0x118 77     loaded pointer used as a store address
        lw    x23, 16(s0)
        sw    x23, 16(x23)              #@ mem 0x11C 0x10C  loaded value is both address and data

# ---- branch operands from younger results ----
        addi  x25, x0, 5
        beq   x25, x0, fail             # stale x25 (0) would take this
        lw    x26, 0(s0)
        bne   x26, t1, b1               # load-use into a branch; t1 is 0
        j     fail
b1:

# ---- wrong path: neither squashed instruction may change state ----
        beq   x0, x0, b2
        sw    x0, 0(s0)                 #@ mem 0x100 11
        addi  x5, x0, -1                #@ x5 10
b2:     jal   x27, b3
        addi  x6, x0, -1
        sw    x0, 4(s0)
b3:     addi  x28, x27, 0               # link value read by the first instruction at the target
        sub   x28, x28, x27             #@ x28 0
        beq   x0, x0, b4                # the squashed lw must not stall the target
        lw    x29, 0(s0)
b4:     addi  x29, x29, 9               #@ x29 9

# ---- jalr with its base just computed, and just loaded ----
        jal   x30, b5                   # x30 = address of the next instruction
        j     b6                        # returned to from below, exactly once
b5:     addi  x30, x30, 0
        jalr  x0, 0(x30)                # base from EX/MEM
        j     fail
b6:     auipc x30, 0
        addi  x30, x30, 24              # address of b7
        sw    x30, 20(s0)
        lw    x30, 20(s0)
        jalr  x1, 0(x30)                # base from a load: stall, then forward
        j     fail
b7:     bgtu  x1, x0, pass
        j     fail

pass:   li    x31, 0x600D
        sw    x31, 0x3FC(x0)
done:   beq   x0, x0, done

fail:   li    x31, 0xBAD
        sw    x31, 0x3FC(x0)
fail_l: beq   x0, x0, fail_l
