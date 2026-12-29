#!/usr/bin/env python3
"""Compare the core's instruction log with Spike's, one instruction at a time."""
import re
import subprocess
import sys

LINE = re.compile(
    r"core\s+0: 3 0x(?P<pc>[0-9a-f]+) \(0x(?P<instr>[0-9a-f]+)\)"
    r"(?:\s+x(?P<rd>\d+)\s+0x(?P<val>[0-9a-f]+))?"
    r"(?:\s+mem 0x(?P<addr>[0-9a-f]+)(?: 0x(?P<data>[0-9a-f]+))?)?\s*$"
)
START = 0x80000000


def read_log(path):
    """Turn each log line into a dictionary, starting at the program's first instruction."""
    steps = []
    with open(path) as log:
        for text in log:
            if not text.endswith("\n"):
                break                    # cut off when the core timed out
            match = LINE.match(text)
            if not match:
                sys.exit(f"{path}: can't read this line: {text!r}")
            step = {k: (None if v is None else int(v, 10 if k == "rd" else 16))
                    for k, v in match.groupdict().items()}
            if steps or step["pc"] == START:
                steps.append(step)
    return steps


def show(step):
    text = f"pc={step['pc']:08x} instr={step['instr']:08x}"
    if step["rd"] is not None:
        text += f"  x{step['rd']}={step['val']:08x}"
    if step["addr"] is not None:
        text += f"  mem[{step['addr']:08x}]"
    if step["data"] is not None:
        text += f"={step['data']:x}"
    return text


def disassemble(elf, pc):
    out = subprocess.run(
        ["riscv64-unknown-elf-objdump", "-d", f"--start-address={pc}", f"--stop-address={pc + 4}", elf],
        capture_output=True, text=True).stdout.strip().splitlines()
    return " ".join(out[-1].split()[2:]) if out else "?"


def main():
    core_log, spike_log, elf = sys.argv[1:4]
    core, spike = read_log(core_log), read_log(spike_log)
    if not core:
        sys.exit("FAIL  the core's log is empty")
    for i, mine in enumerate(core):
        if i >= len(spike):
            sys.exit(f"FAIL  Spike stopped after {i} instructions, the core kept going")
        if mine != spike[i]:
            print(f"FAIL  first mismatch at instruction {i + 1}: {disassemble(elf, spike[i]['pc'])}")
            for before in core[max(0, i - 3):i]:
                print(f"        both:  {show(before)}")
            print(f"        core:  {show(mine)}")
            print(f"        spike: {show(spike[i])}")
            sys.exit(1)
    print(f"MATCH  {len(core)} instructions")


main()
