module regfile (
  input  logic        clk_i,
  input  logic        we_i,         // write enable: 1 = write this cycle
  input  logic [4:0]  rs1_addr_i,   // which register to read (port 1)
  input  logic [4:0]  rs2_addr_i,   // which register to read (port 2)
  input  logic [4:0]  rd_addr_i,    // which register to write
  input  logic [31:0] rd_data_i,    // the value to write
  output logic [31:0] rs1_data_o,
  output logic [31:0] rs2_data_o
);
  logic [31:0] regs [32];           // 32 registers, 32 bits each

  // write: on the clock edge
  always_ff @(posedge clk_i) begin
    if (we_i && rd_addr_i != 5'd0)      // 1: which register can't be written?
      regs[rd_addr_i] <= rd_data_i;          // 2: what value goes in?
  end

  // read: right away, no clock
  assign rs1_data_o = (rs1_addr_i == 5'd0) ? 32'd0 : regs[rs1_addr_i];   // 3
  assign rs2_data_o = (rs2_addr_i == 5'd0) ? 32'd0 : regs[rs2_addr_i];
endmodule
