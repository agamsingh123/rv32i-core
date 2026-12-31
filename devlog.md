# Dev Log — rv32i-core

Raw notes for later blog posts and the README. Write the entry while it's fresh; polish later.

**Entry template**
```
## YYYY-MM-DD — <short title>
**Milestone:** M_
**Did:**
**Learned:** (concept, in my own words)
**Bug:** symptom → root cause → fix → how a test would have caught it
**Decision:** (link D-NNN)
**Blog/README idea:**
```

---

## 2026-11-06 — Kickoff: docs before code
**Milestone:** M0
**Did:** Set up the docs skeleton: design spec, verification plan, milestones, decision log, conventions.
**Learned:**
**Decision:** D-001 (rebuild), D-002 (Spike as reference)
**Blog/README idea:** "Why my first CPU 'worked' but wasn't verified," about waveform-checking vs. self-checking against a golden model.

## 2026-11-06 — M0 done: toolchain + Spike
**Milestone:** M0 ✅
**Did:** Installed riscv64-unknown-elf-gcc, built Spike from source, ran smoke.S (addi/add/sub/sw/lw + tohost) with --log-commits. exit=0, x3=12, store/load lines correct.
**Learned:** Spike log line = privilege mode, PC, instruction bits, reg write, mem access. First 5 lines are Spike's boot ROM at 0x1000; real code starts at 0x80000000. The final `j` spins ~5000 times before Spike sees tohost.
**Bug:** Commands ran from the wrong folder after a failed `cd`, so files ended up in ~ instead of the repo. Fix: check `pwd`.
**Decision:** D-003 accepted, D-011, D-012.

## 2026-11-06 — M1 started: ALU
**Milestone:** M1
**Did:** Wrote `rv32i_pkg.sv` (alu_op_e enum).
**Decision:** D-013 (enum in package), D-014 (ALU op ≠ funct3), D-015 (combinational), D-016 ($signed for SLT/SRA)
**Bug:** OR/AND written with `||`/`&&` (logical) instead of `|`/`&` (bitwise). Lint caught it with width warnings, and I fixed it.

## 2026-12-23: ALU verified
**Milestone:** M1
**Did:** Finished tb_alu: check task, reference model, random loop. 10,011 checks pass.
**Bug:** Random tests failed only on SLL. The hand-worked SLL test passed, so I checked the reference model: it shifted right instead of left.
**Learned:** A failing test can mean the testbench is wrong. `|` works on bits, `||` is true/false.

## 2026-12-23: Register file verified
**Milestone:** M1
**Did:** Wrote regfile.sv and tb_regfile. 35 checks pass: basic reads, x0, write enable off, all 32 registers.
**Bug:** Both read ports used the write address (rd) instead of rs1/rs2. Lint can't catch this because it's valid code.
**Learned:** rs = source, rd = destination. Compare the address to 0, not the contents of regs[0].

## 2026-12-23: Immediate generator verified
**Milestone:** M1
**Did:** Wrote immgen.sv (I, S, B, U, J) and tb_immgen. 11 checks pass, including negatives.
**Bug:** Sliced S-type by immediate position ([11:5]) instead of instruction position ([31:25]).
**Learned:** Sign extension copies the top bit. Copying one bit is not the same as grabbing 20 bits.

## 2026-12-23: Branch unit verified
**Milestone:** M1
**Did:** Wrote branch_unit.sv (beq, bne, blt, bge, bltu, bgeu) and tb_branch_unit. 12 checks pass.
**Bug:** Used > instead of >= for bge and bgeu. Only shows up when both inputs are equal.
**Learned:** Test the boundary case. Use !== in testbenches and != in RTL.

## 2026-12-24: Load/store unit verified
**Milestone:** M1
**Did:** Wrote lsu.sv: byte/half select, sign and zero extension, store mask and data. 18 checks pass.
**Bug:** lh used 24 copies of bit 7 (copied from lb) instead of 16 copies of bit 15. Caught in review. Test value 1280 covers it, because bits 15 and 7 differ.
**Learned:** A mask is one on/off switch per byte, not a number. Pick test values where the right and wrong bit are different.
**TODO:** Rewrite the branch, immgen, lsu and regfile testbenches myself from a blank file.

## 2026-12-24: Decoder verified, M1 complete
**Milestone:** M1 done
**Did:** Finished decoder.sv for all 9 RV32I opcodes used so far. 21 checks pass with instruction bits from the assembler.
**Learned:** The opcode picks the type of instruction, funct3 and bit 30 pick the exact one.

## 2026-12-26: The CPU runs its first program
**Milestone:** M2
**Did:** Wired all six blocks into core.sv with the PC, muxes and write-back. Ran a 14-instruction program: loop, store, load, function call and return. 6 checks pass.
**Bug:** Wrote next_pc into rd for jal instead of pc + 4. They only differ on a jump, so the function would never return. Caught in review; tb_core also fails if it's put back.
**Learned:** Register number vs value: instr[19:15] is which register, rs1_data is what's in it.

## 2026-12-26: Programs load from files
**Milestone:** M3 step 1
**Did:** Added scripts/run.sh and tb_prog.sv. smoke.S, which ran on Spike in November, now runs to completion on my core in 11 cycles.
**Learned:** Program path: assembly -> elf -> hex -> memory. tohost is how a bare-metal program reports pass or fail. smoke.S does not check its own answers, so its PASS only means it reached the end.

## 2026-12-28: Official RISC-V tests pass
**Milestone:** M3 step 2
**Did:** Added scripts/riscv_tests.sh. 42 rv32ui tests pass, 0 fail, 1 skipped (misaligned access).
**Checked the tests:** Putting back the old lh sign bit, bge and jal link bugs makes tests fail.
**Next:** Compare every instruction against Spike.

## 2026-12-28: The core matches Spike
**Milestone:** M3 done
**Did:** Added instruction logging and co-simulation. 44 programs, about 12,000 instructions, no differences.
**Checked the checker:** Breaking sra on purpose points straight at the bad instruction and shows both answers.
**Bug:** The comparison crashed on half-written logs when a program timed out. Fixed.
**Next:** M4, the 5-stage pipeline.

## 2026-12-30: Pipeline registers and forwarding
**Milestone:** M4 steps 1 and 2
**Did:** Added the four pipeline registers, then forwarding for both ALU inputs. smoke.S matches Spike with no nops.
**Learned:** Carry only what later stages need: rs1 is done after EX, rs2 is still needed for stores. Forward the newest value.
**Next:** Branches and jumps, then the load-use stall.

## 2026-12-30: Branches and jumps in the pipeline
**Milestone:** M4 step 3
**Did:** Added branch resolution in EX and flushing. 39 of 45 programs match Spike.
**Learned:** A taken branch wastes 2 cycles, because two wrong instructions were already fetched. In EX, always use the forwarded values.
**Next:** The six that still fail are all loads: the load-use hazard.

## 2026-12-30: The pipeline is complete
**Milestone:** M4 done
**Did:** Added the load-use stall. All 45 programs match Spike: 12,263 instructions in 13,779 cycles, CPI 1.12.
**Learned:** Hazard checks compare register numbers, never values. A bubble is a nop inserted during a stall.
**Next:** M5, random programs.
