module tb_alu;
import rv32i_pkg::*;
 logic [31:0] a;
 logic [31:0] b;
 logic [31:0] result;
 alu_op_e     op;
 alu dut(.a_i(a), .b_i(b), .op_i(op), .result_o(result));


 task automatic check(alu_op_e o, logic [31:0] x, logic [31:0] y, logic [31:0] expected);
   op = o;
   a  = x;   
   b  = y;   
   #1;
   if (result !== expected)   // 
     $display("FAIL %s a=%h b=%h: expected %h, got %h", o.name(), x, y, expected, result);   
   else
     $display("PASS %s", o.name());
 endtask


 initial begin
   check(ALU_ADD, 32'd5, 32'd7, 32'd12);
   check(ALU_SUB, 32'd5, 32'd7, 32'hFFFF_FFFE);
   check(ALU_ADD, 32'hFFFF_FFFF, 32'd1, 32'd0);
   check(ALU_SLT,  32'hFFFF_FFFF, 32'd1, 32'd1);   // is a < b, signed?
   check(ALU_SLTU, 32'hFFFF_FFFF, 32'd1, 32'd0);   // is a < b, unsigned?
   check(ALU_SRL, 32'h8000_0000, 32'd4, 32'h0800_0000);
   check(ALU_SRA, 32'h8000_0000, 32'd4, 32'hF800_0000);
   check(ALU_XOR, 32'hF0F0_F0F0, 32'hFF00_FF00, 32'h0FF0_0FF0);
   check(ALU_OR,  32'hF0F0_F0F0, 32'hFF00_FF00, 32'hFFF0_FFF0);
   check(ALU_AND, 32'hF0F0_F0F0, 32'hFF00_FF00, 32'hF000_F000);
   $finish;
 end
 endmodule
