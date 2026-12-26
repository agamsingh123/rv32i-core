module core
  import rv32i_pkg::*;
(
  input  logic        clk_i,
  input  logic        rst_i,           // 1 = go back to the start
  // instruction memory
  output logic [31:0] imem_addr_o,     // which instruction do we want?
  input  logic [31:0] imem_rdata_i,    // the instruction
  // data memory
  output logic [31:0] dmem_addr_o,     // which address?
  input  logic [31:0] dmem_rdata_i,    // load: data coming in
  output logic [31:0] dmem_wdata_o,    // store: data going out
  output logic [3:0]  dmem_wmask_o     // store: which bytes to write
);
  logic [31:0] pc, next_pc, target;
  logic        jump, branch, taken;    // jump and branch: decoder. taken: branch unit

  // the PC register: updates on the clock
  always_ff @(posedge clk_i) begin
    if (rst_i) pc <= 32'h8000_0000;    // where the program starts
    else       pc <= next_pc;             // 1
  end

  // do we jump?
  logic go;
  assign go = jump || (branch && taken);    // 2: a branch only jumps if...

  // pick the next PC
  assign next_pc = go ? target : pc + 32'd4;       // 3 and 4
 
 
  logic [31:0] instr;                  // the current instruction
  logic [31:0] rs1_data, rs2_data;     // values read from the registers
  logic [31:0] rd_data;                // value to write back
  logic        rd_we;                 

  regfile u_regfile (
    .clk_i      (clk_i),
    .we_i       (rd_we),
    .rs1_addr_i (instr[19:15]),                // 1: rs1's bits
    .rs2_addr_i (instr[24:20]),                // 2: rs2's bits
    .rd_addr_i  (instr[11:7]),                // 3: rd's bits
    .rd_data_i  (rd_data),
    .rs1_data_o (rs1_data),
    .rs2_data_o (rs2_data)
  );

  // control switches from the decoder
  logic      alu_a_sel, alu_b_sel, mem_we;
  wb_sel_e   wb_sel;
  imm_type_e imm_type;
  alu_op_e   alu_op;

  decoder u_decoder (
    .instr_i     (instr),
    .rd_we_o     (rd_we),
    .alu_a_sel_o (alu_a_sel),
    .alu_b_sel_o (alu_b_sel),
    .mem_we_o    (mem_we),
    .branch_o    (branch),
    .jump_o      (jump),
    .wb_sel_o    (wb_sel),
    .imm_type_o  (imm_type),
    .alu_op_o    (alu_op)
  );

  // the number hidden in the instruction
  logic [31:0] imm;

  immgen u_immgen (
    .instr_i    (instr[31:7]),
    .imm_type_i (imm_type),
    .imm_o      (imm)
  );

 
 
  // choose the ALU's two inputs
  logic [31:0] alu_a, alu_b, alu_result;
  assign alu_a = alu_a_sel ? pc : rs1_data;    // 1 = PC, 0 = rs1
  assign alu_b = alu_b_sel ? imm : rs2_data;    // 1 = immediate, 0 = rs2

  alu u_alu (
    .a_i      (alu_a),
    .b_i      (alu_b),
    .op_i     (alu_op),
    .result_o (alu_result)
  );
  // should a branch be taken?
  branch_unit u_branch (
    .a_i      (rs1_data),               // rs1's value
    .b_i      (rs2_data),               // rs2's value
    .funct3_i (instr[14:12]),       // which comparison
    .taken_o  (taken)
  );

  // where a jump goes: the ALU's answer, with the last bit forced to 0
  assign target = {alu_result[31:1], 1'b0};

  // fetch: ask memory for the instruction at the PC
  assign imem_addr_o = pc;
  assign instr       = imem_rdata_i;

  // loads and stores
  logic [31:0] load_data;
  logic [3:0]  store_mask;

  lsu u_lsu (
    .addr_i       (alu_result[1:0]),
    .funct3_i     (instr[14:12]),
    .mem_rdata_i  (dmem_rdata_i),
    .store_data_i (rs2_data),
    .load_data_o  (load_data),
    .mem_wdata_o  (dmem_wdata_o),
    .mem_wmask_o  (store_mask)
  );

  assign dmem_addr_o  = alu_result;
  assign dmem_wmask_o = mem_we ? store_mask : 4'b0000;    // only stores may write

  // write back: what goes into rd?
  always_comb begin
    case (wb_sel)
      WB_ALU:  rd_data = alu_result;          // add, addi: the ALU's answer
      WB_MEM:  rd_data = load_data;          // lw: what we loaded
      WB_PC4:  rd_data = pc + 32'd4;          // jal: address of the next instruction
      WB_IMM:  rd_data = imm;          // lui: the immediate itself
      default: rd_data = alu_result;
    endcase
  end

endmodule
