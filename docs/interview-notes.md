# Interview Study Notes — rv32i-core

Practice saying these answers out loud in your own words. Each one points to the decision (D-NNN) it comes from. Add a new section every milestone.

---

## The project, in 30 seconds
> "I'm building an RV32I CPU in SystemVerilog, single-cycle first and then a 5-stage pipeline, targeting a Nexys A7 FPGA. My first version worked but I only checked it with waveforms, so I rebuilt it verification-first. Every instruction my core retires is compared against Spike, the official RISC-V reference simulator, by diffing commit logs."

---

## Verification strategy

**Q: How do you know your CPU is correct?**
A: I don't trust waveforms. Spike runs the same program and logs every committed instruction (PC, instruction bits, register write, memory access). My RTL produces the same kind of trace, and a script diffs them. The first mismatching line points to the exact instruction that's wrong. (D-002)

**Q: Why Spike and not your own model?**
A: If I wrote my own reference simulator, I could make the same misunderstanding in both the model and the RTL, and they'd agree while both being wrong. Spike is independent and is the official reference. (D-002)

**Q: Why rebuild instead of adding tests to the old core?**
A: Verification-first changes the structure: a retire/trace port, memories outside the core, valid bits in pipeline registers. Retrofitting all that would have been messier than designing it in. (D-001)

**Q: How does a test end with no OS?**
A: It stores `1` to a symbol called `tohost`. Spike watches that address and exits with pass. My testbench will watch the same address. That's the riscv-tests convention. (D-012)

---

## Toolchain / memory map

**Q: Why does your code start at 0x80000000?**
A: That's where Spike loads programs by default and where riscv-tests are linked. Matching it means PCs line up between my RTL and Spike with no translation. Spike runs a tiny boot ROM at 0x1000 first, which I filter out. (D-003)

**Q: You use a "riscv64" compiler for a 32-bit core?**
A: The same GCC targets both widths. `-march=rv32i -mabi=ilp32` restricts it to the 32-bit base integer ISA, and `-nostdlib` drops the C library because there's no OS. (D-011)

---

## ALU (M1)

**Q: Walk me through your ALU.**
A: It's purely combinational: two 32-bit operands, a 4-bit op enum, one 32-bit result. Ten ops: ADD, SUB, SLL, SLT, SLTU, XOR, SRL, SRA, OR, AND. It's an `always_comb` block with a default assignment and a `case` on the op. (D-015)

**Q: Why an enum instead of just using funct3?**
A: funct3 is ambiguous. ADD and SUB share it, and so do SRL and SRA (funct7 bit 30 separates each pair). Also, loads, stores, AUIPC, and JALR all need an add. So the decoder translates the instruction into an `alu_op_e`, and the ALU never sees the raw encoding. That keeps the ALU simple and puts all the encoding knowledge in one place. (D-013, D-014)

**Q: Why the default assignment at the top of `always_comb`?**
A: If some path through the block doesn't assign the output, synthesis has to hold the old value, and that infers a latch. The default guarantees the output is always driven. (D-015)

**Q: What's the difference between SRL and SRA? How do you implement SRA?**
A: SRL fills with zeros, and SRA fills with copies of the sign bit, so it's signed divide-by-$2^n$. In SystemVerilog, `>>>` is arithmetic, but it only sign-extends if the operand is signed, so I write `$signed(a) >>> shamt`. Without the `$signed`, it compiles fine and silently acts like SRL. (D-016)

**Q: Why `b[4:0]` for the shift amount?**
A: The spec says RV32I shifts use only the low 5 bits, since 5 bits can express 0–31. If I used all 32 bits, a shift by 33 would give 0 instead of shifting by 1, and that would mismatch Spike.

**Q: SLT vs SLTU?**
A: They do the same comparison, but SLT treats operands as two's-complement signed. `logic` is unsigned by default, so SLT needs `$signed()` on both sides. The 1-bit result is zero-extended to 32. The key test case is operands with different sign bits, e.g. `0xFFFFFFFF` vs `1`: SLT says 1 (−1 < 1), and SLTU says 0.

---

## Lessons learned (good "tell me about a bug" material)

- **M0:** Ran setup commands after a failed `cd`. The rest of the chain still ran, in the wrong directory, and files landed in `~`. Lesson: check `pwd`, and don't assume a command chain stopped.
- **M0:** Spike build failed with a missing `softfloat.h` because the repo uses git submodules. Fix: `git clone --recursive`.
- **M1 (ALU):** Wrote `a || b` / `a && b` (logical, 1-bit result) instead of `a | b` / `a & b` (bitwise) for OR/AND. `verilator -Wall` flagged it as WIDTHTRUNC/WIDTHEXPAND. Lesson: width warnings usually mean a real bug, so never silence them blindly.
- **M1 (ALU):** Implemented SUB as `a + ~b + 1`, i.e. two's complement: invert b and add 1. Same hardware as `a - b`.
- **M1 (git):** First commit swept in `smoke.elf` and `spike.log` because `.gitignore` didn't exist yet. Fixed with `.gitignore` + `git rm --cached`. Lesson: add `.gitignore` before the first commit, and track only source, never generated output.
