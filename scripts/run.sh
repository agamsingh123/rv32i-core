#!/usr/bin/env bash
# Assemble a program and run it on the core.
# Usage: scripts/run.sh sw/tests/smoke.S
set -euo pipefail
cd "$(dirname "$0")/.."
src=$1
name=$(basename "$src" .S)
mkdir -p build

# assembly -> elf -> plain text, one 32-bit word per line
riscv64-unknown-elf-gcc -march=rv32i -mabi=ilp32 -nostdlib -nostartfiles \
  -T sw/env/link.ld "$src" -o "build/$name.elf"
riscv64-unknown-elf-objcopy -O binary "build/$name.elf" "build/$name.bin"
od -An -v -tx4 -w4 "build/$name.bin" > "build/$name.hex"
tohost=$(riscv64-unknown-elf-nm "build/$name.elf" | awk '$3 == "tohost" {print $1}')

# build the simulator (output hidden unless it fails)
verilator --binary -Wall --top-module tb_prog --Mdir build/sim \
  rtl/rv32i_pkg.sv rtl/alu.sv rtl/regfile.sv rtl/immgen.sv rtl/branch_unit.sv \
  rtl/lsu.sv rtl/decoder.sv rtl/core.sv tb/tb_prog.sv -o tb_prog \
  > build/verilator.log 2>&1 || { cat build/verilator.log; exit 1; }

echo -n "$name: "
./build/sim/tb_prog "+hex=build/$name.hex" "+tohost=$tohost" | grep -E "PASS|FAIL"
