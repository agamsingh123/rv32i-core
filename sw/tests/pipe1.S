# pipe1.S - first program for the pipelined core
# There is no hazard handling yet, so nops keep dependent instructions apart.
    .macro gap
    nop
    nop
    nop
    .endm

    .section .text.init
    .globl _start
_start:
    li    x1, 5
    li    x2, 7
    gap
    add   x3, x1, x2         # 12
    lui   x4, %hi(data)
    gap
    addi  x4, x4, %lo(data)
    gap
    sw    x3, 0(x4)          # save 12
    lw    x5, 0(x4)          # load it back
    gap
    sub   x6, x5, x1         # 7
    li    x10, 1
    lui   x11, %hi(tohost)
    gap
    addi  x11, x11, %lo(tohost)
    gap
    sw    x10, 0(x11)
1:  j     1b

    .section .data
data: .word 0

    .section .tohost, "aw", @progbits
    .align 6
    .globl tohost
tohost:   .dword 0
    .align 6
    .globl fromhost
fromhost: .dword 0
