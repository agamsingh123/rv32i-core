# Design Specification — rv32i-core

**Version:** 0.1 (draft) · **Owner:** Agam · **Last updated:** 2026-11-06

Items marked **⚠ DECIDE** are open. Each gets resolved in [`decisions.md`](decisions.md) before the matching milestone starts.

---

## 1. ISA scope

### 1.1 Supported: RV32I base (v2.1 unprivileged spec)

| Class | Instructions | Count |
|---|---|---|
| U-type | `LUI`, `AUIPC` | 2 |
| Jumps | `JAL`, `JALR` | 2 |
| Branches | `BEQ`, `BNE`, `BLT`, `BGE`, `BLTU`, `BGEU` | 6 |
| Loads | `LB`, `LH`, `LW`, `LBU`, `LHU` | 5 |
| Stores | `SB`, `SH`, `SW` | 3 |
| ALU imm | `ADDI`, `SLTI`, `SLTIU`, `XORI`, `ORI`, `ANDI`, `SLLI`, `SRLI`, `SRAI` | 9 |
| ALU reg | `ADD`, `SUB`, `SLL`, `SLT`, `SLTU`, `XOR`, `SRL`, `SRA`, `OR`, `AND` | 10 |
| Misc | `FENCE`, `ECALL`, `EBREAK` | 3 |
| **Total** | | **40** |

### 1.2 Behavior of edge cases

| Case | Behavior in v1 | Notes |
|---|---|---|
| `FENCE` | Executes as NOP | Legal: single hart, in-order, no caches |
| `ECALL` / `EBREAK` | ⚠ DECIDE: halt simulation, or NOP | No trap support in v1 |
| Illegal instruction | ⚠ DECIDE: assert in sim + treat as NOP | No `mcause` without Zicsr |
| Misaligned load/store | Unsupported; tests are constrained to aligned addresses | Spike would trap, so the stimulus must not generate these |
| Misaligned jump target (`pc[1:0] != 0`) | Unsupported; same as above | `JALR` clears bit 0 per spec |
| Writes to `x0` | Discarded; `x0` always reads 0 | Must hold in forwarding paths too |

### 1.3 Explicitly out of scope (v1)

Zicsr (CSRs), traps/interrupts, M extension, compressed (C), caches, privilege modes.
Candidates for the "one extra feature" milestone: Zicsr + `mcycle`/`minstret`, M extension, or a UART MMIO peripheral.

---

## 2. Memory map

| Region | Base | Size | Notes |
|---|---|---|---|
| Instruction memory | `0x8000_0000` | ⚠ DECIDE (e.g. 16 KiB) | Matches Spike/riscv-tests default load address |
| Data memory | ⚠ DECIDE | ⚠ DECIDE | Separate (Harvard) or shared with IMEM |
| `tohost` (sim only) | from ELF symbol | 4 B | Store here = end of test, value encodes pass/fail |
| MMIO (FPGA) | ⚠ DECIDE (e.g. `0x1000_0000`) | — | LEDs / switches / UART later |

**Reset vector:** `0x8000_0000`. Spike runs a small boot ROM at `0x1000` before jumping here, so the compare script drops those commits.

---

## 3. Top-level interface

```systemverilog
module core_top (
  input  logic        clk_i,
  input  logic        rst_ni,      // active-low synchronous reset

  // Instruction memory port
  output logic [31:0] imem_addr_o,
  input  logic [31:0] imem_rdata_i,

  // Data memory port
  output logic        dmem_req_o,
  output logic        dmem_we_o,
  output logic [3:0]  dmem_be_o,   // byte enables
  output logic [31:0] dmem_addr_o,
  output logic [31:0] dmem_wdata_o,
  input  logic [31:0] dmem_rdata_i,

  // Retire / commit trace port (verification only, see §6)
  output retire_t     retire_o
);
```

Memories live **outside** the core, so the same core can use a sim model in Verilator and BRAM on the FPGA.

---

## 4. Microarchitecture — single-cycle (milestone M2)

```
 PC ─► IMEM ─► Decode ─► RegFile read ─► ALU ─► DMEM ─► Writeback mux ─► RegFile write
  ▲                         │              ▲
  └── next-PC logic ◄─ branch compare ◄────┘
```

### Blocks

| Block | File | Function |
|---|---|---|
| PC register | `rtl/pc_reg.sv` | Holds PC, loads next-PC each cycle |
| Decoder | `rtl/decoder.sv` | Instruction → control signals (`ctrl_t` struct) |
| Immediate gen | `rtl/imm_gen.sv` | I/S/B/U/J immediates, sign-extended |
| Register file | `rtl/regfile.sv` | 32×32, 2 read / 1 write, `x0` hardwired |
| ALU | `rtl/alu.sv` | 10 ops (add, sub, sll, slt, sltu, xor, srl, sra, or, and) |
| Branch unit | `rtl/branch_unit.sv` | eq/ne/lt/ge/ltu/geu → `taken` |
| Load/store unit | `rtl/lsu.sv` | Byte enables, store data alignment, load extract + sign/zero extend |
| Next-PC | in `core_top` | `pc+4` / branch target / `JAL` target / `(rs1+imm) & ~1` |

**Memory read timing:** ⚠ DECIDE. A single-cycle core needs a combinational IMEM/DMEM read, which is fine in simulation. FPGA BRAM reads are synchronous, so the pipelined version (§5) will be built around a registered read.

---

## 5. Microarchitecture — 5-stage pipeline (milestone M4)

### 5.1 Stages

| Stage | Work | Pipeline register after it |
|---|---|---|
| IF | PC → IMEM | `if_id_q` |
| ID | Decode, imm gen, regfile read, hazard detect | `id_ex_q` |
| EX | ALU, branch compare, branch/jump target | `ex_mem_q` |
| MEM | Data memory access, load extract | `mem_wb_q` |
| WB | Writeback mux → regfile | — |

Each pipeline register is a `packed struct` with a `valid` bit, so bubbles are explicit and the retire port only fires on `valid` instructions.

### 5.2 Hazard handling (planned)

| Hazard | Mechanism | Penalty |
|---|---|---|
| RAW, ALU→ALU | Forward EX/MEM → EX | 0 |
| RAW, 2 instructions apart | Forward MEM/WB → EX | 0 |
| RAW, 3 apart (WB vs ID) | Regfile write-through (write-before-read bypass) | 0 |
| Load-use | Stall IF/ID one cycle + bubble into EX | 1 cycle |
| Branch / jump | Predict not-taken, resolve in EX, flush IF/ID + ID/EX | 2 cycles if taken |
| Forwarding from `x0` | Forwarding unit ignores `rd == 0` | — |

Hazards get added **one at a time**, each with its own directed test (see verification plan §3.2).

### 5.3 Control signals (`ctrl_t`)

To be filled in during M1. Draft fields: `reg_we`, `alu_op`, `alu_src_a` (rs1/PC/zero), `alu_src_b` (rs2/imm), `mem_re`, `mem_we`, `mem_size`, `mem_unsigned`, `wb_sel` (alu/mem/pc+4), `branch`, `jal`, `jalr`, `illegal`.

---

## 6. Retire (commit trace) interface

Inspired by RVFI. One record per retired instruction:

```systemverilog
typedef struct packed {
  logic        valid;
  logic [31:0] pc;
  logic [31:0] insn;
  logic [4:0]  rd;        // 0 if no write
  logic [31:0] rd_wdata;
  logic        mem_we;
  logic [31:0] mem_addr;
  logic [31:0] mem_wdata;
  logic [3:0]  mem_be;
} retire_t;
```

The Verilator harness writes these records to a text log in the same field order as the normalized Spike log (see verification plan §4).

---

## 7. FPGA target (milestone M6)

- Board: Digilent Nexys A7-100T (XC7A100T), 100 MHz oscillator
- Reset: `CPU_RESETN` button (active-low, so it matches `rst_ni`)
- Target clock: ⚠ DECIDE after first timing report
- Memories: BRAM, initialized from a `.mem` file via `$readmemh`
- Visible output: ⚠ DECIDE (LEDs / 7-seg showing a register or a UART)
