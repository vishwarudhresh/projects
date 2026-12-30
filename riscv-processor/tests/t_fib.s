# t_fib: store F(0)..F(29) as words at 0x200, leave F(30) in x1.

        li    x1, 0                     # a = F(i)
        li    x2, 1                     # b = F(i+1)
        li    x3, 0x200                 # store pointer
        li    x4, 30                    # iterations
loop:   sw    x1, 0(x3)
        add   x5, x1, x2                # next = a + b
        mv    x1, x2
        mv    x2, x5
        addi  x3, x3, 4
        addi  x4, x4, -1
        bnez  x4, loop
                                        #@ x1 832040        F(30)
                                        #@ mem 0x200 0
                                        #@ mem 0x204 1
                                        #@ mem 0x208 1
                                        #@ mem 0x228 55      F(10)
                                        #@ mem 0x274 514229  F(29)
        li    x6, 832040                # self-check before signing off
        bne   x1, x6, fail

pass:   li    x31, 0x600D
        sw    x31, 0x3FC(x0)
done:   beq   x0, x0, done

fail:   li    x31, 0xBAD
        sw    x31, 0x3FC(x0)
fail_l: beq   x0, x0, fail_l
