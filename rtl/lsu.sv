module lsu (
  input  logic [1:0]  addr_i,       // last 2 bits of the address
  input  logic [2:0]  funct3_i,     // which kind of load (used in the next step)
  input  logic [31:0] mem_rdata_i,  // the 4 bytes from memory
   input  logic [31:0] store_data_i,  // store: the register value to write
  output logic [31:0] load_data_o,   // the answer (next step)
   output logic [31:0] mem_wdata_o,   // store: data sent to memory
  output logic [3:0]  mem_wmask_o    // store: which bytes to write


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

  // store: which bytes get written
  always_comb begin
    case (funct3_i[1:0])                                   // low 2 bits = size
      2'b00:   mem_wmask_o = 4'b0001 << addr_i;            // sb
      2'b01:   mem_wmask_o = addr_i[1] ? 4'b1100 : 4'b0011; // sh
      2'b10:   mem_wmask_o = 4'b1111;                      // sw
      default: mem_wmask_o = 4'b0000;
    endcase
  end

    // store: copy the data into every spot, the mask picks which one lands
  always_comb begin
    case (funct3_i[1:0])
      2'b00:   mem_wdata_o = {4{store_data_i[7:0]}};   // sb: 4 copies of the low byte
      2'b01:   mem_wdata_o = {2{store_data_i[15:0]}};                   // sh: 2 copies of the low half
      default: mem_wdata_o = store_data_i;                     // sw: the whole word, as is
    endcase
  end



endmodule
