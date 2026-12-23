module tb_alu;
import rv32i_pkg::*;
 logic [31:0] a;
 logic [31:0] b;
 logic [31:0] result;
 alu_op_e     op;
 alu dut(.a_i(a), .b_i(b), .op_i(op), .result_o(result));
  int checks = 0;
 int errors = 0;


 function automatic logic [31:0] ref_alu(alu_op_e o, logic [31:0] x, logic [31:0] y);
   logic [4:0] sh;
   sh = y[4:0];                // low 5 bits = shift amount
   case (o)
     ALU_ADD:  return x + y;
     ALU_SUB:  return x-y;    // 1
     ALU_XOR:  return x^y;    // 2
     ALU_OR:   return x | y;    // 3
     ALU_AND:  return x & y;    // 4
     ALU_SLL:  return x << sh;    // 5
     ALU_SRL:  return x >> sh;
     ALU_SRA:  return x[31] ? ~((~x) >> sh) : (x >> sh);
     ALU_SLT:  return (int'(x) < int'(y)) ? 32'd1 : 32'd0;
     ALU_SLTU: return x < y ? 32'd1 : 32'd0;
     default:  return 32'hDEAD_BEEF;
   endcase
 endfunction

 task automatic check(alu_op_e o, logic [31:0] x, logic [31:0] y, logic [31:0] expected);
   op = o;
   a  = x;   
   b  = y;   
   #1;
      checks++;
   if (result !== expected) begin
     errors++;  
     $display("FAIL %s a=%h b=%h: expected %h, got %h", o.name(), x, y, expected, result);
   end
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
   check(ALU_SLL, 32'd1, 32'd33, 32'd2);


      for (int i = 0; i < 10000; i++) begin
     alu_op_e     o;
     logic [31:0] x, y;
     o = alu_op_e'($urandom_range(0, 9));
     x = $urandom();
     y = $urandom();
     check(o, x, y, ref_alu(o, x, y));
   end
     
      if (errors == 0)
     $display("PASS tb_alu: %0d checks", checks);
   else
     $fatal(1, "FAIL tb_alu: %0d of %0d checks failed", errors, checks);
   $finish;
 end
 endmodule
