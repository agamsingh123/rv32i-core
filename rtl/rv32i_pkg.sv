package rv32i_pkg;

  // which operation the ALU does
  typedef enum logic [3:0] {
    ALU_ADD,
    ALU_SUB,
    ALU_SLL,
    ALU_SLT,
    ALU_SLTU,
    ALU_XOR,
    ALU_SRL,
    ALU_SRA,
    ALU_OR,
    ALU_AND
  } alu_op_e;

  // which immediate format an instruction uses
  typedef enum logic [2:0] { IMM_I, IMM_S, IMM_B, IMM_U, IMM_J } imm_type_e;

  // where the value written to rd comes from
  typedef enum logic [1:0] { WB_ALU, WB_MEM, WB_PC4, WB_IMM } wb_sel_e;

  // all the decoder switches in one bundle, so they travel down the pipeline together
  typedef struct packed {
    logic    rd_we;
    logic    alu_a_sel;
    logic    alu_b_sel;
    logic    mem_we;
    logic    branch;
    logic    jump;
    wb_sel_e wb_sel;
    alu_op_e alu_op;
  } ctrl_t;

endpackage
