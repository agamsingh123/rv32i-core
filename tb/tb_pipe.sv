// Same as tb_prog, but for the pipelined core.
// Instructions are logged when they finish (in WB), so the log is in program order.
// With +trace=<file>, also logs every instruction in the same style as Spike.
module tb_pipe;
  logic        clk = 0;
  logic        rst = 1;
  /* verilator lint_off UNUSEDSIGNAL */
  logic [31:0] imem_addr;                // this small memory ignores the top bits
  /* verilator lint_on UNUSEDSIGNAL */
  logic [31:0] dmem_addr, imem_rdata, dmem_rdata, dmem_wdata;
  logic [3:0]  dmem_wmask;

  core_pipe dut (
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

  // instruction log: PC, bits, register written, memory accessed
  int    trace = 0;
  string trace_file;
  always_ff @(posedge clk) begin
    if (trace != 0 && !rst && dut.wb_valid) begin
      $fwrite(trace, "core   0: 3 0x%h (0x%h)", dut.wb_pc, dut.wb_instr);
      if (dut.wb_rd_we && dut.wb_rd != 5'd0) $fwrite(trace, " x%0d 0x%h", dut.wb_rd, dut.wb_data);
      if (dut.wb_ctrl.wb_sel == rv32i_pkg::WB_MEM) $fwrite(trace, " mem 0x%h", dut.wb_mem_addr);
      if (dut.wb_ctrl.mem_we)
        case (dut.wb_instr[13:12])
          2'b00:   $fwrite(trace, " mem 0x%h 0x%h", dut.wb_mem_addr, dut.wb_store_data[7:0]);
          2'b01:   $fwrite(trace, " mem 0x%h 0x%h", dut.wb_mem_addr, dut.wb_store_data[15:0]);
          default: $fwrite(trace, " mem 0x%h 0x%h", dut.wb_mem_addr, dut.wb_store_data);
        endcase
      $fwrite(trace, "\n");
    end
  end

  string       hex_file;
  logic [31:0] result;
  logic [31:0] tohost;
  int          cycles = 0;

  initial begin
    if (!$value$plusargs("hex=%s", hex_file)) $fatal(1, "missing +hex=<file>");
    if (!$value$plusargs("tohost=%h", tohost)) $fatal(1, "missing +tohost=<address>");
    if ($value$plusargs("trace=%s", trace_file)) trace = $fopen(trace_file, "w");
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

    result = dmem_wdata;
    repeat (2) @(negedge clk);         // let the last store finish and get logged
    if (trace != 0) $fclose(trace);

    if (result == 32'd1)
      $display("PASS (%0d cycles)", cycles);
    else
      $fatal(1, "FAIL: test number %0d (%0d cycles)", result >> 1, cycles);
    $finish;
  end
endmodule
