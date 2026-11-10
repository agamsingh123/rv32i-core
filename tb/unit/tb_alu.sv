module tb_alu;
import rv32i_pkg::*;
 logic [31:0] a;
 logic [31:0] b;
 logic [31:0] result;
 alu_op_e     op;
 alu dut(.a_i(a), .b_i(b), .op_i(op), .result_o(result));

 initial begin
 op = ALU_ADD;
 a = 32'd5;
 b = 32'd7;
 #1;
 $display("result = %0d", result);
 $finish;
 end
 endmodule
