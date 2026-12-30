#!/usr/bin/env bash
# Run programs on the core and on Spike, and compare every instruction.
# Usage: scripts/cosim.sh                    (every program already in build/)
#        scripts/cosim.sh build/mine.elf     (just this one)
# Add CORE=pipe in front to test the pipelined core instead.
set -uo pipefail
cd "$(dirname "$0")/.."
command -v spike > /dev/null || { echo "spike not found"; exit 1; }
case "${CORE:-single}" in
  single) core=rtl/core.sv;      tb=tb_prog; out=build/cosim;;
  pipe)   core=rtl/core_pipe.sv; tb=tb_pipe; out=build/cosim-pipe;;
  *)      echo "CORE must be single or pipe"; exit 1;;
esac
mkdir -p "$out"

if [ $# -gt 0 ]; then elfs="$*"; else elfs=$(ls build/*.elf build/riscv-tests/*.elf 2>/dev/null); fi
[ -n "$elfs" ] || { echo "no programs found, run scripts/riscv_tests.sh first"; exit 1; }

# build the simulator once
verilator --binary -Wall --top-module $tb --Mdir build/sim-$tb \
  rtl/rv32i_pkg.sv rtl/alu.sv rtl/regfile.sv rtl/immgen.sv rtl/branch_unit.sv \
  rtl/lsu.sv rtl/decoder.sv $core tb/$tb.sv -o $tb \
  > build/verilator.log 2>&1 || { cat build/verilator.log; exit 1; }

match=0; fail=0
for elf in $elfs; do
  t=$(basename "$elf" .elf)
  riscv64-unknown-elf-objcopy -O binary "$elf" "$out/$t.bin"
  od -An -v -tx4 -w4 "$out/$t.bin" > "$out/$t.hex"
  tohost=$(riscv64-unknown-elf-nm "$elf" | awk '$3 == "tohost" {print $1}')
  rm -f "$out/$t.core.log" "$out/$t.spike.log"
  { ./build/sim-$tb/$tb "+hex=$out/$t.hex" "+tohost=$tohost" "+trace=$out/$t.core.log" > "$out/$t.sim.log" 2>&1; } 2>/dev/null
  timeout 20 spike --isa=rv32i_zifencei --log-commits --log="$out/$t.spike.log" "$elf" < /dev/null > "$out/$t.spike.out" 2>&1
  printf "%-10s " "$t"
  if python3 scripts/compare_logs.py "$out/$t.core.log" "$out/$t.spike.log" "$elf"; then
    match=$((match+1)); else fail=$((fail+1)); fi
done
echo "-----"
echo "$match match Spike, $fail do not"
[ "$fail" -eq 0 ]
