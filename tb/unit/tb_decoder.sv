module tb_decoder;
  import rv32i_pkg::*;
  logic [31:0] instr;
  logic        rd_we, alu_a_sel, alu_b_sel, mem_we, branch, jump;
  wb_sel_e     wb_sel;
  imm_type_e   imm_type;
  alu_op_e     alu_op;
  int checks = 0;
  int errors = 0;

  decoder dut (
    .instr_i(instr), .rd_we_o(rd_we), .alu_a_sel_o(alu_a_sel), .alu_b_sel_o(alu_b_sel),
    .mem_we_o(mem_we), .branch_o(branch), .jump_o(jump),
    .wb_sel_o(wb_sel), .imm_type_o(imm_type), .alu_op_o(alu_op)
  );

  // sw = the six switches in order: rd_we, alu_a_sel, alu_b_sel, mem_we, branch, jump
  task automatic check(logic [31:0] ins, logic [5:0] sw, wb_sel_e wb, imm_type_e im, alu_op_e op);
    instr = ins;
    #1;
    checks++;
    if ({rd_we, alu_a_sel, alu_b_sel, mem_we, branch, jump} !== sw ||
        wb_sel !== wb || imm_type !== im || alu_op !== op) begin
      errors++;
      $display("FAIL instr=%h: expected %b %s %s %s, got %b %s %s %s", ins,
               sw, wb.name(), im.name(), op.name(),
               {rd_we, alu_a_sel, alu_b_sel, mem_we, branch, jump},
               wb_sel.name(), imm_type.name(), alu_op.name());
    end
  endtask

  initial begin
    // instruction bits come from the RISC-V assembler
    // two registers
    check(32'h002081b3, 6'b100000, WB_ALU, IMM_I, ALU_ADD);    // add   x3, x1, x2
    check(32'h402081b3, 6'b100000, WB_ALU, IMM_I, ALU_SUB);    // sub   x3, x1, x2
    check(32'h002091b3, 6'b100000, WB_ALU, IMM_I, ALU_SLL);    // sll   x3, x1, x2
    check(32'h0020a1b3, 6'b100000, WB_ALU, IMM_I, ALU_SLT);    // slt   x3, x1, x2
    check(32'h0020b1b3, 6'b100000, WB_ALU, IMM_I, ALU_SLTU);   // sltu  x3, x1, x2
    check(32'h0020c1b3, 6'b100000, WB_ALU, IMM_I, ALU_XOR);    // xor   x3, x1, x2
    check(32'h0020d1b3, 6'b100000, WB_ALU, IMM_I, ALU_SRL);    // srl   x3, x1, x2
    check(32'h4020d1b3, 6'b100000, WB_ALU, IMM_I, ALU_SRA);    // sra   x3, x1, x2
    check(32'h0020e1b3, 6'b100000, WB_ALU, IMM_I, ALU_OR);     // or    x3, x1, x2
    check(32'h0020f1b3, 6'b100000, WB_ALU, IMM_I, ALU_AND);    // and   x3, x1, x2
    // register and constant
    check(32'hfff00093, 6'b101000, WB_ALU, IMM_I, ALU_ADD);    // addi  x1, x0, -1  (must not become SUB)
    check(32'h4040d193, 6'b101000, WB_ALU, IMM_I, ALU_SRA);    // srai  x3, x1, 4
    check(32'h0040d193, 6'b101000, WB_ALU, IMM_I, ALU_SRL);    // srli  x3, x1, 4
    // memory
    check(32'h0080a283, 6'b101000, WB_MEM, IMM_I, ALU_ADD);    // lw    x5, 8(x1)
    check(32'h0050a423, 6'b001100, WB_ALU, IMM_S, ALU_ADD);    // sw    x5, 8(x1)
    // branches and jumps
    check(32'h00208863, 6'b011010, WB_ALU, IMM_B, ALU_ADD);    // beq   x1, x2, +16
    check(32'h001000ef, 6'b111001, WB_PC4, IMM_J, ALU_ADD);    // jal   x1, +2048
    check(32'h000280e7, 6'b101001, WB_PC4, IMM_I, ALU_ADD);    // jalr  x1, 0(x5)
    // big constants
    check(32'h123450b7, 6'b100000, WB_IMM, IMM_U, ALU_ADD);    // lui   x1, 0x12345
    check(32'h12345097, 6'b111000, WB_ALU, IMM_U, ALU_ADD);    // auipc x1, 0x12345
    // unknown instruction: everything off
    check(32'h00000000, 6'b000000, WB_ALU, IMM_I, ALU_ADD);

    if (errors == 0)
      $display("PASS tb_decoder: %0d checks", checks);
    else
      $fatal(1, "FAIL tb_decoder: %0d of %0d checks failed", errors, checks);
    $finish;
  end
endmodule
