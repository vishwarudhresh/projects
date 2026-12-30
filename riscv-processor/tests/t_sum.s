# t_sum: write a 10-element signed array to 0x100, then sum it in a loop.
# Expected sum: 5 - 3 + 100 + 7 - 50 + 2047 + 1 + 2 + 3 - 1 = 2111

        li    s0, 0x100                 # array base
        li    t0, 5
        sw    t0, 0(s0)
        li    t0, -3
        sw    t0, 4(s0)
        li    t0, 100
        sw    t0, 8(s0)
        li    t0, 7
        sw    t0, 12(s0)
        li    t0, -50
        sw    t0, 16(s0)
        li    t0, 2047
        sw    t0, 20(s0)
        li    t0, 1
        sw    t0, 24(s0)
        li    t0, 2
        sw    t0, 28(s0)
        li    t0, 3
        sw    t0, 32(s0)
        li    t0, -1
        sw    t0, 36(s0)

        li    a0, 0                     # sum
        mv    t1, s0                    # pointer
        li    t2, 10                    # count
loop:   lw    t3, 0(t1)
        add   a0, a0, t3
        addi  t1, t1, 4
        addi  t2, t2, -1
        bnez  t2, loop
        sw    a0, 0x300(x0)             #@ a0 2111
                                        #@ mem 0x300 2111
                                        #@ mem 0x110 0xFFFFFFCE  -50
        li    t4, 2111
        bne   a0, t4, fail

pass:   li    x31, 0x600D
        sw    x31, 0x3FC(x0)
done:   beq   x0, x0, done

fail:   li    x31, 0xBAD
        sw    x31, 0x3FC(x0)
fail_l: beq   x0, x0, fail_l
