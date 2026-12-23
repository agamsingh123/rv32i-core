module tb_immgen;
  import rv32i_pkg::*;
  logic [31:7] instr;
  logic [31:0] imm;
  imm_type_e   imm_type;
  int checks = 0;
  int errors = 0;

  immgen dut (.instr_i(instr), .imm_type_i(imm_type), .imm_o(imm));

  task automatic check(imm_type_e t, logic [31:0] ins, logic [31:0] expected);
    imm_type = t;
    instr    = ins[31:7];
    #1;
    checks++;
    if (imm !== expected) begin
      errors++;
      $display("FAIL %s instr=%h: expected %h, got %h", t.name(), ins, expected, imm);
    end
  endtask

  initial begin
    // instruction bits come from the RISC-V assembler
    check(IMM_I, 32'h00500093, 32'd5);            // addi x1, x0, 5
    check(IMM_I, 32'hfff00093, -32'd1);           // addi x1, x0, -1
    check(IMM_S, 32'h0020a423, 32'd8);            // sw x2, 8(x1)
    check(IMM_S, 32'hfe20ae23, -32'd4);           // sw x2, -4(x1)
    check(IMM_B, 32'h00208863, 32'd16);           // beq x1, x2, +16
    check(IMM_B, 32'hfe208ce3, -32'd8);           // beq x1, x2, -8
    check(IMM_B, 32'h2a2085e3, 32'd2730);         // beq x1, x2, +2730
    check(IMM_U, 32'h123450b7, 32'h1234_5000);    // lui x1, 0x12345
    check(IMM_J, 32'h001000ef, 32'd2048);         // jal x1, +2048
    check(IMM_J, 32'hffdff0ef, -32'd4);           // jal x1, -4
    check(IMM_J, 32'h2abaa0ef, 32'd699050);       // jal x1, +699050

    if (errors == 0)
      $display("PASS tb_immgen: %0d checks", checks);
    else
      $fatal(1, "FAIL tb_immgen: %0d of %0d checks failed", errors, checks);
    $finish;
  end
endmodule
