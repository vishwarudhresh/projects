# t_branch: all six branches taken and not taken, forward and backward.
# A wrong decision jumps to "fail", which writes 0xBAD instead of 0x600D.
# x10 counts forward checks passed; x11..x16 count backward-loop iterations.

        li    x1, -1
        li    x2, 1
        li    x3, 1

# ---- forward: taken, then not taken ----
        beq   x2, x3, f1                # 1 == 1: taken
        j     fail
f1:     beq   x1, x2, fail              # -1 != 1: not taken
        addi  x10, x10, 1

        bne   x1, x2, f2                # taken
        j     fail
f2:     bne   x2, x3, fail              # not taken
        addi  x10, x10, 1

        blt   x1, x2, f3                # -1 < 1 signed: taken
        j     fail
f3:     blt   x2, x1, fail              # 1 < -1: not taken
        blt   x2, x3, fail              # equal: not taken
        addi  x10, x10, 1

        bge   x2, x1, f4                # 1 >= -1 signed: taken
        j     fail
f4:     bge   x2, x3, f4b               # equal: taken
        j     fail
f4b:    bge   x1, x2, fail              # -1 >= 1: not taken
        addi  x10, x10, 1

        bltu  x2, x1, f5                # 1 < 0xFFFFFFFF unsigned: taken
        j     fail
f5:     bltu  x1, x2, fail              # not taken (same regs as blt, opposite answer)
        addi  x10, x10, 1

        bgeu  x1, x2, f6                # 0xFFFFFFFF >= 1 unsigned: taken
        j     fail
f6:     bgeu  x2, x1, fail              # not taken
        addi  x10, x10, 1               #@ x10 6

# ---- backward: each loop branches back while its condition holds ----
        li    x5, 0
b1:     addi  x11, x11, 1               # beq: loop while (x11 < 3) == 1
        slti  x5, x11, 3
        beq   x5, x3, b1                #@ x11 3

        li    x6, 4
b2:     addi  x12, x12, 1               # bne: loop until x12 == 4
        bne   x12, x6, b2               #@ x12 4

        li    x7, -3
b3:     addi  x13, x13, 1               # blt: x7 runs -3..1, loop while x7 < 1
        addi  x7, x7, 1
        blt   x7, x3, b3                #@ x13 4

        li    x8, 3
b4:     addi  x14, x14, 1               # bge: x8 runs 3..-1, loop while x8 >= 0
        addi  x8, x8, -1
        bge   x8, x0, b4                #@ x14 4

        li    x9, 0
        li    x17, 5
b5:     addi  x15, x15, 1               # bltu: loop while x9 < 5
        addi  x9, x9, 1
        bltu  x9, x17, b5               #@ x15 5

        li    x18, 3
b6:     addi  x16, x16, 1               # bgeu: loop while x18 >= 1 (stops at 0)
        addi  x18, x18, -1
        bgeu  x18, x3, b6               #@ x16 3

pass:   li    x31, 0x600D
        sw    x31, 0x3FC(x0)
done:   beq   x0, x0, done

fail:   li    x31, 0xBAD
        sw    x31, 0x3FC(x0)
fail_l: beq   x0, x0, fail_l
