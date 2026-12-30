# t_bubble: bubble-sort 8 signed words at 0x100 into ascending order, then
# verify the order in software. Input has negatives and a duplicate.
# in:  5, -2, 9, 0, 33, -100, 7, 7
# out: -100, -2, 0, 5, 7, 7, 9, 33

        li    s0, 0x100                 # array base
        li    t0, 5
        sw    t0, 0(s0)
        li    t0, -2
        sw    t0, 4(s0)
        li    t0, 9
        sw    t0, 8(s0)
        sw    x0, 12(s0)
        li    t0, 33
        sw    t0, 16(s0)
        li    t0, -100
        sw    t0, 20(s0)
        li    t0, 7
        sw    t0, 24(s0)
        sw    t0, 28(s0)

        li    s1, 8                     # n
outer:  addi  s1, s1, -1                # pass compares a[0..s1-1] with a[1..s1]
        beqz  s1, sorted
        mv    t1, s0                    # pointer to a[j]
        mv    t2, s1                    # compares this pass
inner:  lw    t3, 0(t1)                 # a[j]
        lw    t4, 4(t1)                 # a[j+1]
        bge   t4, t3, noswap            # already in order (signed)
        sw    t4, 0(t1)
        sw    t3, 4(t1)
noswap: addi  t1, t1, 4
        addi  t2, t2, -1
        bnez  t2, inner
        j     outer

sorted: mv    t1, s0                    # check a[i] <= a[i+1] for i = 0..6
        li    t2, 7
check:  lw    t3, 0(t1)
        lw    t4, 4(t1)
        blt   t4, t3, fail
        addi  t1, t1, 4
        addi  t2, t2, -1
        bnez  t2, check
                                        #@ mem 0x100 -100
                                        #@ mem 0x104 -2
                                        #@ mem 0x108 0
                                        #@ mem 0x10C 5
                                        #@ mem 0x110 7
                                        #@ mem 0x114 7
                                        #@ mem 0x118 9
                                        #@ mem 0x11C 33

pass:   li    x31, 0x600D
        sw    x31, 0x3FC(x0)
done:   beq   x0, x0, done

fail:   li    x31, 0xBAD
        sw    x31, 0x3FC(x0)
fail_l: beq   x0, x0, fail_l
