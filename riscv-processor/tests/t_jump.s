# t_jump: jal (forward, backward, no-link), jalr (call, return, odd target),
# lui, auipc, and lui + addi for a 32-bit constant with a negative low half.
# Addresses in the left column were worked out by hand; check them against t_jump.lst.

        j     main                      # 00
back:   addi  x14, x0, 7                # 04  reached by a backward jal
        jalr  x0, 0(x13)                # 08  return through x13

main:   lui   x2, 0x12345               # 0c  #@ x2  0x12345000
        lui   x3, 0xFFFFF               # 10  #@ x3  0xFFFFF000
        auipc x4, 0                     # 14  #@ x4  0x00000014
        auipc x5, 1                     # 18  #@ x5  0x00001018
        lui   x6, 0xDEADC               # 1c  0xDEADBEEF: low half 0xEEF is negative (-273),
        addi  x6, x6, -273              # 20  so the upper part is rounded up to 0xDEADC
                                        #     #@ x6  0xDEADBEEF
        li    x15, 0xDEADBEEF           # 24,28  assembler's li must split it the same way
                                        #     #@ x15 0xDEADBEEF
        jal   x1, func                  # 2c  call: x1 = 0x30   #@ x1 0x00000030
        addi  x7, x7, 1                 # 30  runs after return  #@ x7 1
        jal   x0, skip                  # 34  jump, no link
        addi  x7, x7, 100               # 38  skipped
skip:   auipc x8, 0                     # 3c  #@ x8  0x0000003C
        jalr  x9, 20(x8)                # 40  -> 0x50, x9 = 0x44  #@ x9 0x00000044
        addi  x7, x7, 100               # 44  skipped
        addi  x7, x7, 100               # 48  skipped
        addi  x7, x7, 100               # 4c  skipped
        jalr  x11, 0x1D(x8)             # 50  0x3c+0x1d = 0x59, bit 0 cleared -> 0x58
                                        #     #@ x11 0x00000054
        addi  x7, x7, 100               # 54  skipped
        jal   x13, back                 # 58  backward jal, x13 = 0x5c  #@ x13 0x0000005C
                                        #     #@ x14 7
pass:   li    x31, 0x600D               # 5c,60
        sw    x31, 0x3FC(x0)            # 64
done:   beq   x0, x0, done              # 68

func:   addi  x12, x0, 42               # 6c  #@ x12 42
        ret                             # 70  jalr x0, 0(x1)
