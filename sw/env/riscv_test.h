// Small startup for riscv-tests, for a core with no CSRs.
// The official one sets up control registers and trap handlers.
// This one starts the test and reports the result through tohost.
#ifndef RISCV_TEST_H
#define RISCV_TEST_H

#define TESTNUM gp                       // the tests keep the test number here

#define RVTEST_RV32U
#define RVTEST_RV64U

#define RVTEST_CODE_BEGIN                 \
    .section .text.init;                  \
    .globl _start;                        \
_start:                                   \
    li TESTNUM, 0;

#define RVTEST_CODE_END

#define RVTEST_PASS                       \
    li TESTNUM, 1;                        \
    la t5, tohost;                        \
    sw TESTNUM, 0(t5);                    \
1:  j 1b;

#define RVTEST_FAIL                       \
    slli TESTNUM, TESTNUM, 1;             \
    ori TESTNUM, TESTNUM, 1;              \
    la t5, tohost;                        \
    sw TESTNUM, 0(t5);                    \
1:  j 1b;

#define EXTRA_DATA

#define RVTEST_DATA_BEGIN                 \
    .pushsection .tohost,"aw",@progbits;  \
    .align 6; .globl tohost;              \
tohost: .dword 0;                         \
    .align 6; .globl fromhost;            \
fromhost: .dword 0;                       \
    .popsection;                          \
    .align 4;

#define RVTEST_DATA_END

#endif
