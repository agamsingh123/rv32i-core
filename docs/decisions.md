# Design Decision Log — rv32i-core

One entry per decision. Keep them short. These make good interview answers ("why did you do X instead of Y?").

**Template**

```
## D-NNN: <title>
- Date:
- Status: proposed | accepted | superseded by D-xxx
- Context: what problem forced a choice
- Options: A / B / (C)
- Decision:
- Why:
- Consequences: what this makes easier or harder
```

---

## D-001: Rebuild from scratch instead of extending the old core
- Date: 2026-10-29
- Status: accepted
- Context: The old 5-stage core worked, but it was only checked by eye in waveforms, and it felt too basic to show off.
- Options: (A) add a testbench to the old core; (B) rebuild with verification designed in from day one
- Decision: B
- Why: Verification-first changes the structure (retire port, external memories, valid bits in pipeline regs). Retrofitting all that is messier than building it in.
- Consequences: More time before a working core. The old core stays on the resume until this one passes M3.

## D-002: Use Spike as the golden reference
- Date: 2026-10-29
- Status: accepted
- Context: Need an independent model to decide what "correct" means.
- Options: (A) hand-computed expected values; (B) my own C++ ISS; (C) Spike
- Decision: C
- Why: Spike is the official RISC-V reference simulator, so its trace is trustworthy, and writing my own ISS would risk repeating my own misunderstandings in both models.
- Consequences: The tests must avoid anything Spike treats as a trap but the core doesn't implement (CSRs, misaligned access, illegal instructions).

## D-003: Reset vector at 0x8000_0000
- Date: 2026-11-06
- Status: accepted (M0 smoke test confirmed Spike starts user code here)
- Context: Spike and riscv-tests both load programs at `0x8000_0000` by default.
- Decision: Match it.
- Why: Then RTL and Spike PCs line up with no translation in the compare script.

## D-004: Memories external to the core
- Date: 2026-11-06
- Status: proposed
- Decision: `core_top` exposes IMEM/DMEM ports; memories are instantiated in the TB or FPGA wrapper.
- Why: The same RTL works with a sim memory model and with BRAM.

## D-011: Build Spike from source, cross-compile with riscv64-unknown-elf-gcc
- Date: 2026-11-06
- Status: accepted
- Context: Need a golden model and a compiler that emits RV32I machine code.
- Decision: Ubuntu's `gcc-riscv64-unknown-elf` package plus Spike built from GitHub source.
- Why: Spike has no Ubuntu package, and building it from source gets the newest version. The "riscv64" compiler can still emit 32-bit code: `-march=rv32i -mabi=ilp32` restricts it to the base 32-bit integer ISA.
- Consequences: Must clone with `--recursive` (softfloat is a git submodule).

## D-012: End-of-test signaled by a store to `tohost`
- Date: 2026-11-06
- Status: accepted
- Context: A bare-metal program has no OS to call `exit()`.
- Decision: Programs write `1` (pass) to a `tohost` symbol. Spike's host interface watches that address and exits.
- Why: It's the standard riscv-tests convention, so the RTL testbench can watch the same address and both sides end at the same instruction.
- Consequences: The final self-loop `j 1b` appears ~5000 times in Spike's log and must be trimmed before comparing.

## D-013: ALU ops are an enum in a shared package
- Date: 2026-11-06
- Status: accepted
- Context: The decoder, ALU, and testbench all need to agree on what each ALU op code means.
- Options: (A) raw bit patterns like `4'b0011`; (B) `localparam`s; (C) a `typedef enum` in `rv32i_pkg`
- Decision: C, `alu_op_e`, 4 bits wide, 10 values
- Why: Named values make the code readable, the type checker catches mismatches, and waveform viewers show `ALU_SUB` instead of `1`. One definition is shared by every file.
- Consequences: Every file that uses it needs `import rv32i_pkg::*;` and the package compiles first.

## D-014: ALU op is NOT the raw funct3 field
- Date: 2026-11-06
- Status: accepted
- Context: RISC-V's funct3 field almost identifies the ALU operation.
- Decision: The decoder translates instruction fields into an `alu_op_e`, and the ALU never sees the raw instruction.
- Why: funct3 alone is ambiguous (ADD/SUB share `000`, SRL/SRA share `101`; funct7 bit 30 separates them), and loads, stores, AUIPC, and JALR also need ADD. Keeping the ALU independent of the encoding keeps it simple and reusable.
- Consequences: The decoder holds all the encoding knowledge, so it needs its own thorough testbench.

## D-015: Purely combinational ALU
- Date: 2026-11-06
- Status: accepted
- Decision: `always_comb` with a default assignment and a `default:` case, and no clock.
- Why: In a single-cycle core the ALU result must be ready in the same cycle. In the pipeline, the EX/MEM register captures it, so the ALU itself doesn't need state. The default assignment prevents inferred latches.

## D-016: Signedness handled explicitly with `$signed`
- Date: 2026-11-06
- Status: accepted
- Context: `logic` vectors are unsigned in SystemVerilog.
- Decision: SLT uses `$signed(a) < $signed(b)`, and SRA uses `$signed(a) >>> shamt`. Everything else stays unsigned.
- Why: Without `$signed`, SLT behaves like SLTU and `>>>` behaves like `>>`. Both bugs compile cleanly and fail silently, so they're tested explicitly with sign-differing operands.

## Spec rules (not choices, but worth knowing why)
- **Shift amount = `b[4:0]`.** A 32-bit value has positions 0–31, and RV32I defines shifts using only the low 5 bits.
- **SLT/SLTU result is zero-extended** to 32 bits (`{31'b0, lt}`).
- **x0 always reads 0**, and writes to it are discarded.

---

## Open decisions (resolve before the listed milestone)

| ID | Question | Needed by |
|---|---|---|
| D-005 | `ECALL`/`EBREAK` behavior with no traps: halt sim or NOP? | M2 |
| D-006 | Harvard (separate IMEM/DMEM) or unified memory? | M2 |
| D-007 | Combinational vs synchronous memory read in single-cycle | M2 |
| D-008 | Custom minimal test env vs implementing minimal Zicsr for riscv-tests | M3 |
| D-009 | Where branches resolve (EX vs ID) | M4d |
| D-010 | Extra feature for M6 | M6 |

## D-017: ALU testbench = hand-checked cases + random vs. reference model
- Date: 2026-12-23
- Status: accepted
- Decision: 11 directed checks with hand-worked answers, plus 10,000 random checks against `ref_alu()`, which avoids copying the RTL.
- Why: Random finds cases I didn't think of. Hand-worked answers don't depend on the RTL or the model.
- Consequences: The model can be wrong too, so a mismatch means "check both."

## D-018: Register file = 2 combinational reads, 1 synchronous write, x0 hardwired to 0
- Date: 2026-12-23
- Status: accepted
- Decision: Reads are combinational. Writes happen on posedge when `we_i` is 1. Writes to x0 are ignored, and reads of x0 return 0.
- Why: One instruction reads two sources and writes one result. A clocked write means an instruction like `add x1, x1, x2` updates x1 exactly once.
- Testing: The testbench drives inputs on negedge so they are stable at posedge, which avoids races.

## D-019: Immediate generator takes a format select, tested with assembler output
- Date: 2026-12-23
- Status: accepted
- Decision: `immgen` is combinational. The decoder will pick the format with `imm_type_e` (I, S, B, U, J).
- Why: The format is decided in one place, the decoder, so immgen only rearranges bits.
- Testing: Instruction bits come from the RISC-V assembler, so expected values don't depend on my RTL.

## D-020: Separate branch unit, controlled by funct3
- Date: 2026-12-23
- Status: accepted
- Decision: A small combinational block compares rs1 and rs2 and outputs `taken`. It uses funct3 directly.
- Why: The ALU is busy computing the branch target (PC + immediate) in the same cycle, so the comparison needs its own hardware.

## D-021: Stores copy the data into every position and use a byte mask
- Date: 2026-12-24
- Status: accepted
- Decision: For sb and sh, the byte or half is repeated across all 32 bits. A 4-bit mask picks which bytes memory writes.
- Why: Repeating the data is just wiring, so no shifter is needed to line it up.
- Note: The mask is always driven, so the decoder's write enable must stop non-store instructions from writing. Misaligned addresses are not handled.

## D-022: Decoder defaults to everything off
- Date: 2026-12-24
- Status: accepted
- Decision: One combinational decoder turns the instruction into control switches. Every output gets a default first, then each opcode turns on what it needs.
- Why: Defaults prevent accidental latches, and an unknown instruction can't write a register or memory.
- Detail: SUB needs bit 30 and bit 5. There is no subi, and in addi bit 30 is part of the immediate.

## D-023: The ALU computes branch and jump targets
- Date: 2026-12-24
- Status: accepted
- Decision: `alu_a_sel` feeds the PC into the ALU for branches, jal and auipc.
- Why: The branch unit does the comparison, so the ALU is free to compute PC + offset without a second adder.

## D-024: Single-cycle core with separate instruction and data ports
- Date: 2026-12-26
- Status: accepted
- Decision: The core has one port for instructions and one for data. In simulation, both connect to the same memory array.
- Why: A single-cycle CPU fetches an instruction and does a load or store in the same cycle, so it needs two ports.
- Detail: `dmem_wmask` is forced to 0 unless the instruction is a store.

## D-025: One script assembles and runs any program, using tohost for pass/fail
- Date: 2026-12-26
- Status: accepted
- Decision: `scripts/run.sh <file.S>` builds the program, turns it into a hex file, and runs it in `tb_prog`. Writing 1 to `tohost` means pass, anything else is a failing test number. It times out after 100,000 cycles.
- Why: Spike and the official RISC-V tests use the same convention, so the same program runs on both without changes.

## D-026: Run riscv-tests with a custom startup instead of adding CSRs
- Date: 2026-12-28
- Status: accepted (settles D-008)
- Decision: `sw/env/riscv_test.h` replaces the official startup, which needs control registers and traps. The tests themselves are unchanged. `ma_data` is skipped.
- Why: The tests only need a way to start and to report through `tohost`. Adding CSRs would add hardware that RV32I doesn't require.
- Consequences: Traps and misaligned accesses are not tested. Suite version: riscv-tests commit d11abcf.

## D-027: Compare every instruction against Spike
- Date: 2026-12-28
- Status: accepted
- Decision: `tb_prog` logs each instruction in Spike's commit-log style. `scripts/cosim.sh` runs a program on both, and `compare_logs.py` stops at the first difference.
- Why: The official tests only say which test failed. This shows the exact instruction and both values.
- Consequences: The pipelined core must log instructions when they finish, in program order, so the same check works on it.

## D-028: Forward from MEM and WB, newest first
- Date: 2026-12-30
- Status: accepted
- Decision: Each ALU input takes its value from MEM if that instruction writes the register, otherwise from WB, otherwise from the register file. Registers being written in the same cycle they're read are bypassed in ID.
- Why: Without it, every dependent instruction would have to wait for write-back. MEM is checked first because it holds the more recent write.
- Detail: x0 is never forwarded. Stores also use the forwarded rs2 value. Load data is not forwarded from MEM, because on real memory it arrives too late in the cycle.

## D-029: Resolve branches in EX, flush two instructions when taken
- Date: 2026-12-30
- Status: accepted
- Decision: The pipeline always fetches PC + 4 (predict not taken). If EX finds a jump or taken branch, fetch goes to the target, and IF/ID and ID/EX become nops.
- Why: The ALU and branch unit are in EX, so that's the earliest the answer is known. A branch that isn't taken costs nothing, a taken one costs 2 cycles.
- Detail: Branches compare the forwarded values, not the ones read in ID.

## D-030: Stall one cycle for load-use hazards
- Date: 2026-12-30
- Status: accepted
- Decision: If the instruction in EX is a load and ID needs the register it loads, the PC and IF/ID hold for one cycle and a nop goes into EX. After that, normal forwarding from WB supplies the value.
- Why: Load data arrives at the end of MEM, one cycle too late to forward to the next instruction.
- Consequences: It compares rs2 even for instructions that don't use it, so it sometimes stalls when it doesn't need to. That costs a cycle but is never wrong.
