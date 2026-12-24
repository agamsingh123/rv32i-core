module lsu (
  input  logic [1:0]  addr_i,       // last 2 bits of the address
  input  logic [2:0]  funct3_i,     // which kind of load (used in the next step)
  input  logic [31:0] mem_rdata_i,  // the 4 bytes from memory
  output logic [31:0] load_data_o   // the answer (next step)
);
  logic [7:0] byte_sel;             // the one byte we picked

  always_comb begin
    case (addr_i)
      2'b00:   byte_sel = mem_rdata_i[7:0];
      // you write 01, 10 and 11
      2'b01: byte_sel = mem_rdata_i[15:8];
      2'b10: byte_sel = mem_rdata_i[23:16];
      2'b11: byte_sel = mem_rdata_i[31:24];
      default: byte_sel = 8'd0;
    endcase
  end

  logic [15:0] half_sel;
  assign half_sel = addr_i[1] ? mem_rdata_i[31:16] : mem_rdata_i[15:0];    // 1 = left half, 0 = right half



    always_comb begin
    case (funct3_i)
      3'b000:  load_data_o = {{24{byte_sel[7]}}, byte_sel};    // lb
      3'b001:  load_data_o = {{16{half_sel[15]}}, half_sel};     // lh
      3'b010:  load_data_o = mem_rdata_i;    // lw
      3'b100:  load_data_o = {24'd0, byte_sel};    // lbu
      3'b101:  load_data_o = {16'd0, half_sel};    // lhu
      // you write lh, lw, lbu, lhu
      default: load_data_o = 32'd0;
    endcase
  end




endmodule
