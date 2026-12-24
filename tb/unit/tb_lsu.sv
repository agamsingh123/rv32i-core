module tb_lsu;
  logic [1:0]  addr;
  logic [2:0]  funct3;
  logic [31:0] mem_rdata, load_data;
  int checks = 0;
  int errors = 0;

  lsu dut (.addr_i(addr), .funct3_i(funct3), .mem_rdata_i(mem_rdata), .load_data_o(load_data));

  localparam logic [2:0] LB = 3'b000, LH = 3'b001, LW = 3'b010, LBU = 3'b100, LHU = 3'b101;

  task automatic check_load(logic [2:0] f3, logic [1:0] ad, logic [31:0] mem, logic [31:0] expected);
    funct3    = f3;
    addr      = ad;
    mem_rdata = mem;
    #1;
    checks++;
    if (load_data !== expected) begin
      errors++;
      $display("FAIL funct3=%b addr=%b mem=%h: expected %h, got %h", f3, ad, mem, expected, load_data);
    end
  endtask

  initial begin
    // every byte position
    check_load(LBU, 2'b00, 32'h8899_AABB, 32'h0000_00BB);
    check_load(LBU, 2'b01, 32'h8899_AABB, 32'h0000_00AA);
    check_load(LBU, 2'b10, 32'h8899_AABB, 32'h0000_0099);
    check_load(LBU, 2'b11, 32'h8899_AABB, 32'h0000_0088);
    // lb: negative, then positive
    check_load(LB,  2'b01, 32'h8899_AABB, 32'hFFFF_FFAA);
    check_load(LB,  2'b00, 32'h0000_007F, 32'h0000_007F);
    // half-words, both positions
    check_load(LH,  2'b10, 32'h8899_AABB, 32'hFFFF_8899);
    check_load(LHU, 2'b10, 32'h8899_AABB, 32'h0000_8899);
    check_load(LHU, 2'b00, 32'h8899_AABB, 32'h0000_AABB);
    // lh sign comes from bit 15, not bit 7
    check_load(LH,  2'b00, 32'h0000_1280, 32'h0000_1280);
    // full word
    check_load(LW,  2'b00, 32'h8899_AABB, 32'h8899_AABB);

    if (errors == 0)
      $display("PASS tb_lsu: %0d checks", checks);
    else
      $fatal(1, "FAIL tb_lsu: %0d of %0d checks failed", errors, checks);
    $finish;
  end
endmodule
