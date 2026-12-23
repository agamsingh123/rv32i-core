module tb_regfile;
  logic        clk = 0;
  logic        we = 0;
  logic [4:0]  rs1_addr = 0, rs2_addr = 0, rd_addr = 0;
  logic [31:0] rd_data = 0, rs1_data, rs2_data;
  int checks = 0;
  int errors = 0;

  regfile dut (
    .clk_i(clk), .we_i(we),
    .rs1_addr_i(rs1_addr), .rs2_addr_i(rs2_addr),
    .rd_addr_i(rd_addr), .rd_data_i(rd_data),
    .rs1_data_o(rs1_data), .rs2_data_o(rs2_data)
  );

  initial forever #5 clk = ~clk;   // the clock: flips every 5 time units

  // put a value in a register
  task automatic write_reg(logic [4:0] addr, logic [31:0] data);
    @(negedge clk);        // set up between ticks
    we = 1;
    rd_addr = addr;
    rd_data = data;
    @(negedge clk);        // one tick has now passed, so it's written
    we = 0;
  endtask

  // read two registers and compare
  task automatic check_read(logic [4:0] addr1, logic [4:0] addr2, logic [31:0] exp1, logic [31:0] exp2);
    rs1_addr = addr1;
    rs2_addr = addr2;
    #1;
    checks++;
    if (rs1_data !== exp1 || rs2_data !== exp2) begin
      errors++;
      $display("FAIL read x%0d,x%0d: expected %h %h, got %h %h", addr1, addr2, exp1, exp2, rs1_data, rs2_data);
    end
  endtask

  initial begin
    write_reg(5'd1, 32'd5);                      // x1 = 5
    write_reg(5'd2, 32'd7);                      // x2 = 7
        check_read(5'd1, 5'd2, 32'd5, 32'd7);

    write_reg(5'd0, 32'd99);                     // try to put 99 in x0
        check_read(5'd0, 5'd1, 32'd0, 32'd5);        // read x0 and x1

    
        @(negedge clk);
    we = 0;                       // writing is OFF
    rd_addr = 5'd1;
    rd_data = 32'd55;             // try to put 55 in x1
    @(negedge clk);
    check_read(5'd1, 5'd2, 32'd5, 32'd7);   // what should x1 and x2 be?
    
        for (int i = 0; i < 32; i++)
      write_reg(5'(i), 32'(i * 100));
    for (int i = 0; i < 32; i++)
      check_read(5'(i), 5'(31 - i), 32'(i * 100), 32'((31 - i) * 100));
    
    
        
    if (errors == 0)
      $display("PASS tb_regfile: %0d checks", checks);
    else
      $fatal(1, "FAIL tb_regfile: %0d of %0d checks failed", errors, checks);
    $finish;
  end
endmodule
