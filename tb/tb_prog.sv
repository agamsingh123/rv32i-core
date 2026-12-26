// Runs any program from a hex file until it writes to tohost.
module tb_prog;
  logic        clk = 0;
  logic        rst = 1;
  /* verilator lint_off UNUSEDSIGNAL */
  logic [31:0] imem_addr;                // this small memory ignores the top bits
  /* verilator lint_on UNUSEDSIGNAL */
  logic [31:0] dmem_addr, imem_rdata, dmem_rdata, dmem_wdata;
  logic [3:0]  dmem_wmask;

  core dut (
    .clk_i(clk), .rst_i(rst),
    .imem_addr_o(imem_addr), .imem_rdata_i(imem_rdata),
    .dmem_addr_o(dmem_addr), .dmem_rdata_i(dmem_rdata),
    .dmem_wdata_o(dmem_wdata), .dmem_wmask_o(dmem_wmask)
  );

  initial forever #5 clk = ~clk;

  // memory: 64 KB, starting at address 8000_0000
  logic [31:0] mem [16384];
  assign imem_rdata = mem[imem_addr[15:2]];
  assign dmem_rdata = mem[dmem_addr[15:2]];
  always_ff @(posedge clk) begin
    for (int i = 0; i < 4; i++)
      if (dmem_wmask[i]) mem[dmem_addr[15:2]][8*i +: 8] <= dmem_wdata[8*i +: 8];
  end

  string       hex_file;
  logic [31:0] tohost;
  int          cycles = 0;

  initial begin
    if (!$value$plusargs("hex=%s", hex_file)) $fatal(1, "missing +hex=<file>");
    if (!$value$plusargs("tohost=%h", tohost)) $fatal(1, "missing +tohost=<address>");
    for (int i = 0; i < 16384; i++) mem[i] = 32'd0;
    $readmemh(hex_file, mem);

    repeat (2) @(negedge clk);
    rst = 0;

    // run until the program writes to tohost, or give up
    while (!(dmem_wmask != 4'b0000 && dmem_addr == tohost)) begin
      @(negedge clk);
      cycles++;
      if (cycles > 100000) $fatal(1, "FAIL: timed out, pc=%h", imem_addr);
    end

    if (dmem_wdata == 32'd1)
      $display("PASS (%0d cycles)", cycles);
    else
      $fatal(1, "FAIL: test number %0d (%0d cycles)", dmem_wdata >> 1, cycles);
    $finish;
  end
endmodule
