module tb_core;
  logic        clk = 0;
  logic        rst = 1;
  /* verilator lint_off UNUSEDSIGNAL */
  logic [31:0] imem_addr, dmem_addr;     // this small memory ignores the top bits
  /* verilator lint_on UNUSEDSIGNAL */
  logic [31:0] imem_rdata, dmem_rdata, dmem_wdata;
  logic [3:0]  dmem_wmask;
  int checks = 0;
  int errors = 0;

  core dut (
    .clk_i(clk), .rst_i(rst),
    .imem_addr_o(imem_addr), .imem_rdata_i(imem_rdata),
    .dmem_addr_o(dmem_addr), .dmem_rdata_i(dmem_rdata),
    .dmem_wdata_o(dmem_wdata), .dmem_wmask_o(dmem_wmask)
  );

  initial forever #5 clk = ~clk;

  // memory: 4096 words, starting at address 8000_0000
  logic [31:0] mem [4096];
  assign imem_rdata = mem[imem_addr[13:2]];
  assign dmem_rdata = mem[dmem_addr[13:2]];
  always_ff @(posedge clk) begin
    for (int i = 0; i < 4; i++)
      if (dmem_wmask[i]) mem[dmem_addr[13:2]][8*i +: 8] <= dmem_wdata[8*i +: 8];
  end

  task automatic check(string name, logic [31:0] got, logic [31:0] expected);
    checks++;
    if (got !== expected) begin
      errors++;
      $display("FAIL %s: expected %h, got %h", name, expected, got);
    end
  endtask

  initial begin
    mem[0]  = 32'h00000093;    //        addi x1, x0, 0      sum = 0
    mem[1]  = 32'h00100113;    //        addi x2, x0, 1      i = 1
    mem[2]  = 32'h00b00193;    //        addi x3, x0, 11
    mem[3]  = 32'h002080b3;    // loop:  add  x1, x1, x2     sum += i
    mem[4]  = 32'h00110113;    //        addi x2, x2, 1      i++
    mem[5]  = 32'hfe311ce3;    //        bne  x2, x3, loop   until i == 11
    mem[6]  = 32'h800012b7;    //        lui  x5, 0x80001    data address
    mem[7]  = 32'h0012a023;    //        sw   x1, 0(x5)      save the sum
    mem[8]  = 32'h0002a303;    //        lw   x6, 0(x5)      load it back
    mem[9]  = 32'h00c003ef;    //        jal  x7, func       call func
    mem[10] = 32'h04d00493;    //        addi x9, x0, 77     runs after func returns
    mem[11] = 32'h0000006f;    // done:  jal  x0, done       stay here
    mem[12] = 32'h00130413;    // func:  addi x8, x6, 1
    mem[13] = 32'h00038067;    //        jalr x0, 0(x7)      return

    repeat (2) @(negedge clk);
    rst = 0;                       // let it run
    repeat (100) @(negedge clk);

    check("x1 (sum of 1 to 10)",   dut.u_regfile.regs[1], 32'd55);
    check("memory at 8000_1000",   mem[1024],             32'd55);
    check("x6 (loaded back)",      dut.u_regfile.regs[6], 32'd55);
    check("x7 (return address)",   dut.u_regfile.regs[7], 32'h8000_0028);
    check("x8 (set inside func)",  dut.u_regfile.regs[8], 32'd56);
    check("x9 (set after return)", dut.u_regfile.regs[9], 32'd77);

    if (errors == 0)
      $display("PASS tb_core: %0d checks", checks);
    else
      $fatal(1, "FAIL tb_core: %0d of %0d checks failed", errors, checks);
    $finish;
  end
endmodule
