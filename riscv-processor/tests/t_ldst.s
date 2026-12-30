# t_ldst: sb/sh/sw then lb/lbu/lh/lhu/lw. Checks little-endian byte order and
# sign vs zero extension.

        li    x1, 0x8899AABB
        li    x2, 0x100                 # base address
        sw    x1, 0(x2)                 # 0x100..0x103 = BB AA 99 88

        lbu   x3, 0(x2)                 #@ x3  0x000000BB  lowest address = low byte
        lbu   x4, 3(x2)                 #@ x4  0x00000088
        lb    x5, 0(x2)                 #@ x5  0xFFFFFFBB  sign-extended
        lb    x6, 1(x2)                 #@ x6  0xFFFFFFAA
        lh    x7, 0(x2)                 #@ x7  0xFFFFAABB
        lhu   x8, 2(x2)                 #@ x8  0x00008899
        lh    x9, 2(x2)                 #@ x9  0xFFFF8899
        lw    x10, 0(x2)                #@ x10 0x8899AABB

        li    x11, 0x7F
        sb    x11, 4(x2)                # 0x104 = 7F (rest of that word is 0)
        lb    x12, 4(x2)                #@ x12 0x0000007F  sign bit clear: no extension
        li    x13, 0x12345678
        sh    x13, 6(x2)                # only the low half: 0x106 = 78, 0x107 = 56
        lw    x14, 4(x2)                #@ x14 0x5678007F

        li    x15, 0xCC
        sb    x15, 1(x2)                # overwrite one byte inside the word
        lw    x16, 0(x2)                #@ x16 0x8899CCBB
        lhu   x17, 0(x2)                #@ x17 0x0000CCBB

        addi  x18, x2, 12
        sw    x13, -4(x18)              # negative offset: address 0x108
        lw    x19, 8(x2)                #@ x19 0x12345678
        lh    x20, 0x10A(x0)            #@ x20 0x00001234  upper half of that word

        li    x21, 0x3F8
        sw    x1, 0(x21)                # highest data word below the signature
        lw    x22, 0x3F8(x0)            #@ x22 0x8899AABB

        sh    x15, 0x200(x0)            # sh of 0x00CC
        lh    x23, 0x200(x0)            #@ x23 0x000000CC
        li    x24, -2
        sh    x24, 0x202(x0)            # 0xFFFE
        lw    x25, 0x200(x0)            #@ x25 0xFFFE00CC
        lhu   x26, 0x202(x0)            #@ x26 0x0000FFFE
        lh    x27, 0x202(x0)            #@ x27 0xFFFFFFFE

        nop                             #@ mem 0x100 0x8899CCBB
        nop                             #@ mem 0x104 0x5678007F
        nop                             #@ mem 0x108 0x12345678
        nop                             #@ mem 0x200 0xFFFE00CC
        nop                             #@ mem 0x3F8 0x8899AABB

pass:   li    x31, 0x600D
        sw    x31, 0x3FC(x0)
done:   beq   x0, x0, done
