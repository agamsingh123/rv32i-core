# mine.S - my first self-checking program
    .section .text.init
    .globl _start
_start:
    # test 1: shift right arithmetic keeps the sign
    li    x10, 1             # test number
    li    x1, -8
    srai  x2, x1, 2          # x2 = -8 >> 2
    li    x3, -2           
    bne   x2, x3, fail       # different? then fail

    # test 2: lbu fills with zeros
    li    x10, 2
    la    x4, data
    lbu   x5, 1(x4)          # load the byte at address 1
    li    x6, 0xAA           
    bne   x5, x6, fail

 li    x10, 3
    li    x7, 0xF0
    li    x8, 0xFF
    xor   x9, x7, x8
    li    x12, 0x0F          # 1 where the bits are different
    bne   x9, x12, fail


pass:
    li    x10, 1             # 1 means pass
    j     finish
fail:
    slli  x10, x10, 1        # report which test failed
    ori   x10, x10, 1
finish:
    la    x11, tohost
    sw    x10, 0(x11)
1:  j     1b

    .section .data
data: .word 0x8899AABB

    .section .tohost, "aw", @progbits
    .align 6
    .globl tohost
tohost:   .dword 0
    .align 6
    .globl fromhost
fromhost: .dword 0
