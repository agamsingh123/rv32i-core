# Verification Plan — rv32i-core

**Version:** 0.1 (draft) · **Last updated:** 2026-11-06

## 1. Goal

Show that the core's **architectural state changes** (PC sequence, register writes, memory writes) exactly match the Spike reference simulator for every instruction it retires, across directed, compliance and random programs.

"Verified" in this repo means one thing: **automatically checked against a reference, with zero human waveform inspection needed to call a pass.**

## 2. Test levels

| Level | What | Checker | Milestone |
|---|---|---|---|
| L0: Lint | All RTL | `verilator --lint-only -Wall`, zero warnings (or each waiver justified) | Every commit |
| L1: Unit | Each datapath block alone | Self-checking SV testbench vs a reference written differently (e.g. a C++ model in Verilator, or a behavioral SV function) | M1 |
| L2: Directed program | Small asm programs per instruction class | Spike commit-log diff | M2–M3 |
| L3: Compliance | `riscv-tests` `rv32ui-p-*` | Spike diff + `tohost` pass value | M3 |
| L4: Hazard directed | Hand-written sequences per hazard | Spike diff | M4 |
| L5: Random | `riscv-dv` generated streams, many seeds | Spike diff | M5 |
| L6: Hardware | Program on Nexys A7 | Visible known result (LED / UART) | M6 |

## 3. Directed tests

### 3.1 Unit testbench checklist

| Block | Must cover |
|---|---|
| ALU | Every op; `0`, `1`, `-1`, `INT_MIN`, `INT_MAX`; shift amounts 0, 31, and `>31` (only low 5 bits used); `SLT` vs `SLTU` on sign-differing operands; plus ≥10k random vectors |
| Regfile | `x0` write ignored; read-after-write same cycle (write-through); all 32 registers |
| Imm gen | Each format with sign bit 0 and 1; B/J low bit is 0 |
| Branch unit | All 6 conditions, signed vs unsigned boundary cases |
| LSU | Every size × every byte offset; sign vs zero extension; byte enables |
| Decoder | Every one of the 40 instructions → expected `ctrl_t`; an illegal opcode raises `illegal` |

### 3.2 Hazard directed tests (M4)

| Test | Sequence | Checks |
|---|---|---|
| `fwd_exmem` | `add x1..` → `add x2, x1, ..` | EX/MEM forward path |
| `fwd_memwb` | producer, unrelated, consumer | MEM/WB forward path |
| `fwd_wb_id` | producer, 2 unrelated, consumer | Regfile write-through |
| `fwd_priority` | two producers of same `rd` back-to-back | Newest value wins |
| `load_use` | `lw x1` → `add x2, x1, ..` | One-cycle stall, correct value |
| `load_store` | `lw x1` → `sw x1` | Store data forwarding |
| `branch_taken_flush` | taken branch followed by instructions that write regs | Wrong-path instructions do **not** retire |
| `jalr_fwd` | `addi x1` → `jalr x0, 0(x1)` | Forwarding into jump target |
| `x0_no_fwd` | `addi x0, x0, 5` → `add x1, x0, x0` | x1 == 0 |

## 4. Spike co-simulation flow

```
 test.S ──gcc──► test.elf ──┬──► Spike --log-commits ──► normalize ──► spike.log ─┐
                            │                                                     ├─► diff ─► PASS/FAIL
                            └──► elf2hex ──► Verilator(core) ──► retire trace ──► rtl.log ─┘
```

1. **Build:** `riscv64-unknown-elf-gcc -march=rv32i -mabi=ilp32 -nostdlib -T sw/env/link.ld`
2. **Spike:** `spike --isa=rv32i --log-commits test.elf 2> spike_raw.log`
3. **Normalize:** script drops boot-ROM commits (PC < `0x8000_0000`), parses `pc / insn / rd write / mem write` into one fixed format per line
4. **RTL:** harness loads the hex, runs until a store to `tohost` or a cycle timeout, writes the retire trace in the same format
5. **Compare:** first mismatching line is reported with ±5 lines of context. Exit code is nonzero on any mismatch or timeout.

### Known gotcha: riscv-tests need CSRs

Stock `rv32ui-p-*` tests run CSR instructions in their startup code (`mtvec`, `mhartid`, etc.). With no Zicsr in v1, the plan is a **minimal custom test env** (`sw/env/riscv_test.h` + `link.ld`) that skips the trap setup and signals pass/fail with a plain store to `tohost`. ⚠ DECIDE: custom env vs. implementing minimal Zicsr. Log it in `decisions.md`.

## 5. Random testing (M5)

- Generator: `riscv-dv` with an RV32I-only target, configured for **no CSR, no exceptions, aligned memory only, no illegal instructions**
- Run ≥ ___ seeds per regression. Every failing seed gets saved to `sw/tests/regressions/` as a permanent directed test.

## 6. Coverage goals

Tracked by hand (a script counting the retire trace) until something better is needed:

- [ ] Each of the 40 instructions retired at least once
- [ ] Each branch both taken and not taken
- [ ] Each forwarding path exercised (EX/MEM, MEM/WB, WB→ID)
- [ ] Load-use stall hit after every load type
- [ ] Flush occurs on every branch type and `JAL`/`JALR`
- [ ] Writes to `x0` from every instruction class that writes `rd`
- [ ] Every load/store size at every legal byte offset

## 7. Pass criteria per milestone

| Milestone | Pass means |
|---|---|
| M1 | Every unit TB passes, lint clean |
| M3 | All `rv32ui` tests in scope pass with zero commit-log mismatches |
| M4 | M3 still passes **plus** all §3.2 hazard tests on the pipelined core |
| M5 | ___ random seeds, zero mismatches |

## 8. Results log

| Date | Commit | Suite | Pass / Total | Notes |
|---|---|---|---|---|
| | | | | |
