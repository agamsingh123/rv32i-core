module tb_lsu;
  logic [1:0]  addr;
  logic [2:0]  funct3;
  logic [31:0] mem_rdata, load_data;
  logic [31:0] store_data, mem_wdata;
  logic [3:0]  mem_wmask;
  int checks = 0;
  int errors = 0;

  lsu dut (
    .addr_i(addr), .funct3_i(funct3),
    .mem_rdata_i(mem_rdata), .load_data_o(load_data),
    .store_data_i(store_data), .mem_wdata_o(mem_wdata), .mem_wmask_o(mem_wmask)
  );

  localparam logic [2:0] LB = 3'b000, LH = 3'b001, LW = 3'b010, LBU = 3'b100, LHU = 3'b101;
  localparam logic [2:0] SB = 3'b000, SH = 3'b001, SW = 3'b010;

  task automatic check_load(logic [2:0] f3, logic [1:0] ad, logic [31:0] mem, logic [31:0] expected);
    funct3    = f3;
    addr      = ad;
    mem_rdata = mem;
    #1;
    checks++;
    if (load_data !== expected) begin
      errors++;
      $display("FAIL load funct3=%b addr=%b mem=%h: expected %h, got %h", f3, ad, mem, expected, load_data);
    end
  endtask

  task automatic check_store(logic [2:0] f3, logic [1:0] ad, logic [31:0] data, logic [3:0] exp_mask, logic [31:0] exp_data);
    funct3     = f3;
    addr       = ad;
    store_data = data;
    #1;
    checks++;
    if (mem_wmask !== exp_mask || mem_wdata !== exp_data) begin
      errors++;
      $display("FAIL store funct3=%b addr=%b: expected %b %h, got %b %h", f3, ad, exp_mask, exp_data, mem_wmask, mem_wdata);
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

    // stores: right mask, right data
    check_store(SB, 2'b00, 32'h1234_5678, 4'b0001, 32'h7878_7878);
    check_store(SB, 2'b01, 32'h1234_5678, 4'b0010, 32'h7878_7878);
    check_store(SB, 2'b10, 32'h1234_5678, 4'b0100, 32'h7878_7878);
    check_store(SB, 2'b11, 32'h1234_5678, 4'b1000, 32'h7878_7878);
    check_store(SH, 2'b00, 32'h1234_5678, 4'b0011, 32'h5678_5678);
    check_store(SH, 2'b10, 32'h1234_5678, 4'b1100, 32'h5678_5678);
    check_store(SW, 2'b00, 32'h1234_5678, 4'b1111, 32'h1234_5678);

    if (errors == 0)
      $display("PASS tb_lsu: %0d checks", checks);
    else
      $fatal(1, "FAIL tb_lsu: %0d of %0d checks failed", errors, checks);
    $finish;
  end
endmodule
