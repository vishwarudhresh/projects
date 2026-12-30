# Core smoke test: one or two instructions from every class.
        addi  x1, x0, 5         # x1 = 5
        addi  x2, x0, -3        # x2 = -3 (bit 30 set: must stay ADD)
        add   x3, x1, x2        # x3 = 2
        sw    x3, 16(x0)
        lw    x4, 16(x0)        # x4 = 2
        lui   x5, 0x12345       # x5 = 0x12345000
        auipc x6, 0             # x6 = pc = 0x18
        beq   x3, x4, skip      # taken
        addi  x7, x0, 99        # skipped, x7 stays 0
skip:   jal   x8, func          # x8 = 0x28
        addi  x9, x0, 1         # runs after return
done:   beq   x0, x0, done
func:   addi  x10, x0, 42
        jalr  x0, 0(x8)
