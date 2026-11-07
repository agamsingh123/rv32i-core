# smoke.S - first bare-metal program
    .section .text.init
    .globl _start
_start:
    addi  x1, x0, 5          # x1 = 5
    addi  x2, x0, 7          # x2 = 7
    add   x3, x1, x2         # x3 = 12
    sub   x4, x2, x1         # x4 = 2
    la    x5, scratch        # x5 = address of scratch
    sw    x3, 0(x5)          # mem[scratch] = 12
    lw    x6, 0(x5)          # x6 = 12
    li    t0, 1              # tell Spike "done, passed"
    la    t1, tohost
    sw    t0, 0(t1)
1:  j     1b

    .section .data
scratch: .word 0

    .section .tohost, "aw", @progbits
    .align 6
    .globl tohost
tohost:   .dword 0
    .align 6
    .globl fromhost
fromhost: .dword 0
