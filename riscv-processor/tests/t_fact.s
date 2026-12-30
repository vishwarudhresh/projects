# t_fact: n! for n = 2..10 with no multiply instruction. A "mul" subroutine
# multiplies by repeated addition; results are stored as words at 0x200.

        li    s0, 1                     # running factorial
        li    s1, 2                     # n
        li    s2, 11                    # stop when n reaches 11
        li    s3, 0x200                 # store pointer
fact:   mv    a0, s0
        mv    a1, s1
        jal   ra, mul                   # a0 = s0 * n
        mv    s0, a0
        sw    s0, 0(s3)
        addi  s3, s3, 4
        addi  s1, s1, 1
        bne   s1, s2, fact
                                        #@ s0 3628800       10!
                                        #@ mem 0x200 2
                                        #@ mem 0x204 6
                                        #@ mem 0x20C 120     5!
                                        #@ mem 0x220 3628800
        li    t1, 3628800
        bne   s0, t1, fail

pass:   li    x31, 0x600D
        sw    x31, 0x3FC(x0)
done:   beq   x0, x0, done

fail:   li    x31, 0xBAD
        sw    x31, 0x3FC(x0)
fail_l: beq   x0, x0, fail_l

# a0 = a0 * a1 (a1 >= 0), clobbers t0 and a1
mul:    li    t0, 0
mul_lp: beqz  a1, mul_end
        add   t0, t0, a0
        addi  a1, a1, -1
        j     mul_lp
mul_end: mv   a0, t0
        ret
