# Milestones — rv32i-core

No dates, just **done-when** criteria. Work in bursts; a milestone is done when its check passes, not when time runs out.

**Rule:** the old CPU stays on the resume until this one passes M3. Resume claims only what's in the "Done" column.

| # | Milestone | Done when | Status |
|---|---|---|---|
| M0 | Toolchain | `riscv64-unknown-elf-gcc` builds a bare-metal `.S`, Spike runs it with `--log-commits`, and the log shows the expected register writes | ✅ done |
| M1 | Unit blocks | ALU, regfile, imm gen, branch unit, LSU, decoder each have a self-checking TB that prints PASS; `make unit` runs them all; lint clean | ⬜ |
| M2 | Single-cycle core | A hand-written program (e.g. sum 1..10, store result) produces the right memory value in Verilator | ⬜ |
| M3 | Spike harness | `make test T=<name>` diffs RTL vs Spike automatically; all in-scope `rv32ui` tests pass on the single-cycle core | ⬜ |
| M4a | Pipeline, no hazards | 5-stage core passes M3 tests when the program has NOPs inserted between dependent instructions | ⬜ |
| M4b | + Forwarding | `fwd_*` hazard tests pass, no NOPs needed for ALU→ALU | ⬜ |
| M4c | + Load-use stall | `load_use`, `load_store` pass | ⬜ |
| M4d | + Branch flush | `branch_taken_flush`, `jalr_fwd` pass; full `rv32ui` passes on pipelined core | ⬜ |
| M5 | Random | riscv-dv streams run in regression, ___ seeds, zero mismatches | ⬜ |
| M6 | FPGA + 1 feature | Runs on Nexys A7 with a visible result; one extra feature (Zicsr counters / M ext / UART) verified the same way | ⬜ |

## Current focus

**M1:** ALU (`rtl/rv32i_pkg.sv`, `rtl/alu.sv`) lint-clean, then its self-checking testbench.

### M0 checklist
- [ ] `riscv64-unknown-elf-gcc --version` works in WSL
- [ ] `spike --help` works
- [ ] Write `sw/tests/smoke.S` (a few `addi`s + store to `tohost`)
- [ ] Write `sw/env/link.ld` with `.text` at `0x8000_0000` and a `tohost` symbol
- [ ] `spike --isa=rv32i --log-commits smoke.elf` exits cleanly
- [ ] Paste the commit log into devlog and explain each field

## Resume-safe wording by stage

| After | You can say |
|---|---|
| M2 | "Designing an RV32I core in SystemVerilog; single-cycle datapath working in Verilator" |
| M3 | "...verified against the Spike ISA simulator via commit-log comparison; passes N/N rv32ui tests" |
| M4d | "5-stage pipelined RV32I core with full forwarding and hazard detection, passes N/N rv32ui tests vs Spike" |
| M5 | "...plus K randomized riscv-dv programs with zero mismatches" |
