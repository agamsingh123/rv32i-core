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
   $finish;
 end
 endmodule
