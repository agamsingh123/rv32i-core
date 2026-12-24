module decoder
  import rv32i_pkg::*;
(
  /* verilator lint_off UNUSEDSIGNAL */
  input  logic [31:0] instr_i,       // register numbers and immediates are used elsewhere
  /* verilator lint_on UNUSEDSIGNAL */
  output logic        rd_we_o,       // write a register?
  output logic        alu_a_sel_o,   // 0 = rs1, 1 = PC
  output logic        alu_b_sel_o,   // 0 = rs2, 1 = immediate
  output logic        mem_we_o,      // write memory?
  output logic        branch_o,      // might jump: ask the branch unit
  output logic        jump_o,        // always jumps
  output wb_sel_e     wb_sel_o,      // what goes into rd
  output imm_type_e   imm_type_o,    // which immediate format
  output alu_op_e     alu_op_o       // which ALU operation
);
  // the on/off switches
  always_comb begin
    // start with everything off
    rd_we_o     = 1'b0;
    alu_a_sel_o = 1'b0;
    alu_b_sel_o = 1'b0;
    mem_we_o    = 1'b0;
    branch_o    = 1'b0;
    jump_o      = 1'b0;
    wb_sel_o    = WB_ALU;
    imm_type_o  = IMM_I;

    case (instr_i[6:0])
      7'b0110011: begin              // add, sub, and, or...
        rd_we_o     = 1'b1;
      end
      7'b0010011: begin              // addi, andi, ori...
        rd_we_o     = 1'b1;
        alu_b_sel_o = 1'b1;
      end
      7'b0000011: begin              // lw, lb, lh...
        rd_we_o     = 1'b1;
        alu_b_sel_o = 1'b1;
        wb_sel_o    = WB_MEM;
      end
      7'b0100011: begin              // sw, sb, sh
        alu_b_sel_o = 1'b1;
        mem_we_o    = 1'b1;
        imm_type_o  = IMM_S;
      end
      7'b1100011: begin              // beq, bne, blt...: ALU computes PC + offset
        alu_a_sel_o = 1'b1;
        alu_b_sel_o = 1'b1;
        branch_o    = 1'b1;
        imm_type_o  = IMM_B;
      end
      7'b1101111: begin              // jal: go to PC + offset, save PC + 4
        rd_we_o     = 1'b1;
        alu_a_sel_o = 1'b1;
        alu_b_sel_o = 1'b1;
        jump_o      = 1'b1;
        wb_sel_o    = WB_PC4;
        imm_type_o  = IMM_J;
      end
      7'b1100111: begin              // jalr: go to rs1 + offset, save PC + 4
        rd_we_o     = 1'b1;
        alu_b_sel_o = 1'b1;
        jump_o      = 1'b1;
        wb_sel_o    = WB_PC4;
      end
      7'b0110111: begin              // lui: rd = immediate
        rd_we_o     = 1'b1;
        wb_sel_o    = WB_IMM;
        imm_type_o  = IMM_U;
      end
      7'b0010111: begin              // auipc: rd = PC + immediate
        rd_we_o     = 1'b1;
        alu_a_sel_o = 1'b1;
        alu_b_sel_o = 1'b1;
        imm_type_o  = IMM_U;
      end
      default: ;                     // unknown: everything stays off
    endcase
  end

  // pick the ALU operation
  always_comb begin
    alu_op_o = ALU_ADD;              // addresses and jump targets all add
    if (instr_i[6:0] == 7'b0110011 || instr_i[6:0] == 7'b0010011) begin
      case (instr_i[14:12])
        3'b000:  alu_op_o = (instr_i[5] && instr_i[30]) ? ALU_SUB : ALU_ADD;
        3'b001:  alu_op_o = ALU_SLL;
        3'b010:  alu_op_o = ALU_SLT;
        3'b011:  alu_op_o = ALU_SLTU;
        3'b100:  alu_op_o = ALU_XOR;
        3'b101:  alu_op_o = instr_i[30] ? ALU_SRA : ALU_SRL;
        3'b110:  alu_op_o = ALU_OR;
        3'b111:  alu_op_o = ALU_AND;
        default: alu_op_o = ALU_ADD;
      endcase
    end
  end
endmodule
