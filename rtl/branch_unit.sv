module branch_unit (
  input  logic [31:0] a_i,         // rs1
  input  logic [31:0] b_i,         // rs2
  input  logic [2:0]  funct3_i,    // which comparison
  output logic        taken_o      // 1 = take the branch
);
  always_comb begin
    case (funct3_i)
      3'b000:  taken_o = (a_i == b_i);                      // beq:  equal
      3'b001:  taken_o = (a_i != b_i);                              // bne:  not equal
      3'b100:  taken_o = ($signed(a_i) < $signed(b_i));     // blt:  less than, signed
      3'b101:  taken_o = ($signed(a_i) >= $signed(b_i));                            // bge:  greater or equal, signed
      3'b110:  taken_o = (a_i < b_i);                            // bltu: less than, unsigned
      3'b111:  taken_o = (a_i >= b_i);                              // bgeu: greater or equal, unsigned
      default: taken_o = 1'b0;
    endcase
  end
endmodule
