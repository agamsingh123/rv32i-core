# Coding Conventions — rv32i-core

## Files
- One module per file, and the file name matches the module name (`alu.sv` → `module alu`).
- Shared types, enums and opcode constants go in `rtl/rv32i_pkg.sv` and are imported with `import rv32i_pkg::*;`.
- Testbenches are named `tb_<module>.sv`.

## Naming

| Thing | Convention | Example |
|---|---|---|
| Inputs / outputs | `_i` / `_o` suffix | `rs1_data_i`, `result_o` |
| Flop output / next value | `_q` / `_d` | `pc_q`, `pc_d` |
| Active-low | `_n` suffix | `rst_ni` |
| Pipeline-stage signals | stage prefix | `id_rs1`, `ex_alu_result`, `mem_rdata` |
| Pipeline registers | `<from>_<to>_q` | `id_ex_q` |
| Types | `_t` suffix | `ctrl_t`, `alu_op_e` (enums `_e`) |
| Constants / params | `UPPER_SNAKE` | `RESET_PC`, `XLEN` |

## RTL rules
1. Use `logic` everywhere (no `reg`/`wire`).
2. Sequential logic goes in `always_ff @(posedge clk_i)` with `<=` only.
3. Combinational logic goes in `always_comb` with `=` only, and every output gets a default assignment at the top so no latches can form.
4. Reset is synchronous and active-low (`rst_ni`), matching the Nexys A7 `CPU_RESETN` button.
5. Every `case` has a `default`. Decoder defaults set `illegal = 1'b1`.
6. No magic numbers: opcodes and funct fields come from `rv32i_pkg`.
7. RTL never uses `initial` or `$display` (testbench only), except `$readmemh` in memory models.
8. `verilator --lint-only -Wall` must be clean before committing. Any waiver needs a comment saying why.

## Testbench rules
- Every TB is **self-checking**: it ends by printing `PASS` or `FAIL: <reason>` and exits nonzero on fail.
- Every check message says expected vs. actual: `FAIL alu SUB a=... b=... exp=... got=...`.
- Random tests print their seed, so a failure can be reproduced.

## Git
- Commit message: `<area>: <what>`, e.g. `alu: add SRA and tests`, `pipe: add EX/MEM forwarding`.
- Don't commit generated files (`obj_dir/`, `*.vcd`, `*.fst`, `*.elf`, logs).
- Tag milestones: `m1-unit`, `m3-spike`, `m4-pipeline`...
