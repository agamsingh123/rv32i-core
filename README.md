# rv32i-core

A 5-stage pipelined RV32I CPU in SystemVerilog, verified against the **Spike** ISA reference simulator and targeted at the **Nexys A7 (Artix-7)** FPGA.

> **Status:** 🚧 Rebuild in progress. See [`docs/milestones.md`](docs/milestones.md) for where things stand.

## CPU block diagram

![RV32I single-cycle CPU block diagram](docs/cpu-diagram.svg)

### 5-stage pipeline

![5-stage pipeline diagram](docs/pipeline-diagram.svg)

## Why this project exists

This is a ground-up rebuild of an earlier pipelined core. The first version worked, but I checked it by looking at waveforms. This version is built **verification-first**: every retired instruction is compared against Spike, so "it works" means "it matches the golden model on N tests", not "the waveform looked right."

## Highlights (fill in as they become true)

- [ ] RV32I base ISA (see [spec](docs/design-spec.md#1-isa-scope) for exact scope)
- [ ] Classic 5-stage pipeline: IF / ID / EX / MEM / WB
- [ ] Full forwarding, load-use stall, branch flush
- [ ] Self-checking unit testbenches for every datapath block
- [ ] Commit-log co-simulation against Spike
- [ ] Passes `rv32ui` tests from `riscv-tests`: __/__
- [ ] Passes ___ randomized instruction streams from `riscv-dv`
- [ ] Runs on Nexys A7 at ___ MHz

## Repo layout

```
rv32i-core/
├── rtl/            # synthesizable SystemVerilog (one module per file)
│   └── rv32i_pkg.sv
├── tb/
│   ├── unit/       # self-checking testbenches per block
│   └── core/       # top-level Verilator harness + commit-trace writer
├── sw/
│   ├── tests/      # directed assembly tests
│   ├── env/        # minimal test env (linker script, start code, pass/fail)
│   └── riscv-tests/ (submodule)
├── scripts/        # Spike runner, log compare, regression
├── fpga/           # Nexys A7 constraints + top wrapper
├── docs/
└── devlog.md
```

## Quick start

```bash
# prerequisites: verilator (5.x), riscv64-unknown-elf-gcc (or riscv32), spike
make lint          # verilator --lint-only -Wall on all RTL
make unit          # run all unit testbenches
make test T=add    # build one test, run RTL + Spike, diff commit logs
make regress       # everything
```

## Documentation

| Doc | What's in it |
|---|---|
| [design-spec.md](docs/design-spec.md) | ISA scope, memory map, microarchitecture, interfaces |
| [verification-plan.md](docs/verification-plan.md) | How correctness is proven, test levels, pass criteria, coverage |
| [milestones.md](docs/milestones.md) | Milestone plan with "done when" criteria |
| [decisions.md](docs/decisions.md) | Design decisions and the reasoning behind them |
| [conventions.md](docs/conventions.md) | Coding style, naming, file rules |
| [devlog.md](devlog.md) | Running log of concepts, bugs, fixes |

## How AI was used

I'm building this project to learn CPU design, and I used an AI assistant (Claude) as a tutor.

- **Design (`rtl/`):** The design was broken down to me with AI and I designed each component myself with AI checks+lints for syntax errors.
- **Testbenches (`tb/`):** I built the ALU testbench step by step with AI guidance. The testbenches for the register file, immediate generator, branch unit, load/store unit, decoder, full core, program runner and test scripts were mostly AI-generated.

**Next:** I'm learning to write testbenches myself, and plan to rewrite the AI-generated ones from scratch, then explore UVM.

## Test results

- **Official riscv-tests (rv32ui):** 42 of 43 pass. The one not run, `ma_data`, needs misaligned loads and stores, which this core doesn't support.
- The core has no CSRs, so the tests use a small custom startup (`sw/env/riscv_test.h`). The test programs themselves are unchanged.

To run them, clone [riscv-tests](https://github.com/riscv-software-src/riscv-tests) into your home folder, then run `scripts/riscv_tests.sh`.

- **Spike co-simulation:** 44 programs (about 12,000 instructions) match the Spike reference simulator. Every instruction's PC, encoding, register write and memory access is compared. Run it with `scripts/cosim.sh`.
- **5-stage pipeline (`rtl/core_pipe.sv`):** matches Spike on the same 45 programs, with forwarding, load-use stalls and branch flushing. Average CPI on these programs is 1.12. Run it with `CORE=pipe scripts/cosim.sh`.
