module tb_branch_unit;
  logic [31:0] a, b;
  logic [2:0]  funct3;
  logic        taken;
  int checks = 0;
  int errors = 0;

  branch_unit dut (.a_i(a), .b_i(b), .funct3_i(funct3), .taken_o(taken));

  localparam logic [2:0] BEQ = 3'b000, BNE = 3'b001, BLT = 3'b100,
                         BGE = 3'b101, BLTU = 3'b110, BGEU = 3'b111;

  task automatic check(logic [2:0] f3, logic [31:0] x, logic [31:0] y, logic expected);
    funct3 = f3;
    a = x;
    b = y;
    #1;
    checks++;
    if (taken !== expected) begin
      errors++;
      $display("FAIL funct3=%b a=%h b=%h: expected %b, got %b", f3, x, y, expected, taken);
    end
  endtask

  initial begin
    // equal: 5 and 5
    check(BEQ,  32'd5, 32'd5, 1'b1);
    check(BNE,  32'd5, 32'd5, 1'b0);
    check(BLT,  32'd5, 32'd5, 1'b0);
    check(BGE,  32'd5, 32'd5, 1'b1);
    check(BLTU, 32'd5, 32'd5, 1'b0);
    check(BGEU, 32'd5, 32'd5, 1'b1);

    // -1 and 1: signed says less, unsigned says greater
    check(BEQ,  -32'd1, 32'd1, 1'b0);
    check(BNE,  -32'd1, 32'd1, 1'b1);
    check(BLT,  -32'd1, 32'd1, 1'b1);
    check(BGE,  -32'd1, 32'd1, 1'b0);
    check(BLTU, -32'd1, 32'd1, 1'b0);
    check(BGEU, -32'd1, 32'd1, 1'b1);

    if (errors == 0)
      $display("PASS tb_branch_unit: %0d checks", checks);
    else
      $fatal(1, "FAIL tb_branch_unit: %0d of %0d checks failed", errors, checks);
    $finish;
  end
endmodule
