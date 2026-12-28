#!/usr/bin/env bash
# Run the official rv32ui tests on the core.
# Usage: scripts/riscv_tests.sh          (all of them)
#        scripts/riscv_tests.sh add lb   (just these)
set -uo pipefail
cd "$(dirname "$0")/.."
suite=${RISCV_TESTS:-$HOME/riscv-tests}/isa
[ -d "$suite" ] || { echo "riscv-tests not found at $suite"; exit 1; }
out=build/riscv-tests
mkdir -p "$out"

# not run: ma_data needs misaligned loads and stores, which this core doesn't support
skip="ma_data"

if [ $# -gt 0 ]; then tests="$*"
else tests=$(cd "$suite/rv32ui" && ls ./*.S | sed 's|./||; s|\.S$||'); fi

# build the simulator once
verilator --binary -Wall --top-module tb_prog --Mdir build/sim \
  rtl/rv32i_pkg.sv rtl/alu.sv rtl/regfile.sv rtl/immgen.sv rtl/branch_unit.sv \
  rtl/lsu.sv rtl/decoder.sv rtl/core.sv tb/tb_prog.sv -o tb_prog \
  > build/verilator.log 2>&1 || { cat build/verilator.log; exit 1; }

pass=0; fail=0
for t in $tests; do
  case " $skip " in *" $t "*) echo "SKIP  $t"; continue;; esac
  riscv64-unknown-elf-gcc -march=rv32i_zifencei -mabi=ilp32 -nostdlib -nostartfiles \
    -Isw/env -I"$suite/macros/scalar" -T sw/env/link.ld \
    "$suite/rv32ui/$t.S" -o "$out/$t.elf" || { echo "FAIL  $t (did not assemble)"; fail=$((fail+1)); continue; }
  riscv64-unknown-elf-objcopy -O binary "$out/$t.elf" "$out/$t.bin"
  od -An -v -tx4 -w4 "$out/$t.bin" > "$out/$t.hex"
  tohost=$(riscv64-unknown-elf-nm "$out/$t.elf" | awk '$3 == "tohost" {print $1}')
  if { ./build/sim/tb_prog "+hex=$out/$t.hex" "+tohost=$tohost" > "$out/$t.log" 2>&1; } 2>/dev/null; then
    echo "PASS  $t"; pass=$((pass+1))
  else
    echo "FAIL  $t   $(grep -o 'FAIL:.*' "$out/$t.log" | head -1)"; fail=$((fail+1))
  fi
done
echo "-----"
echo "$pass passed, $fail failed"
[ "$fail" -eq 0 ]
