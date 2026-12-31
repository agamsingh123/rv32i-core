// 5-stage pipelined RV32I core.
// Handles data hazards (forwarding), load-use hazards (one-cycle stall),
// and control hazards (flush two instructions when a branch or jump is taken).
module core_pipe
  import rv32i_pkg::*;
(
  input  logic        clk_i,
  input  logic        rst_i,
  // instruction memory
  output logic [31:0] imem_addr_o,
  input  logic [31:0] imem_rdata_i,
  // data memory
  output logic [31:0] dmem_addr_o,
  input  logic [31:0] dmem_rdata_i,
  output logic [31:0] dmem_wdata_o,
  output logic [3:0]  dmem_wmask_o
);
  localparam logic [31:0] NOP = 32'h0000_0013;    // addi x0, x0, 0

  // ==== IF: fetch the instruction ============================================
  logic [31:0] if_pc, if_instr;

  logic        ex_go;                             // EX says: we're jumping
  logic [31:0] ex_target;                         // and this is where
  logic        stall;                             // load-use hazard: wait one cycle

  always_ff @(posedge clk_i) begin
    if (rst_i)      if_pc <= 32'h8000_0000;
    else if (ex_go) if_pc <= ex_target;
    else if (!stall) if_pc <= if_pc + 32'd4;      // during a stall, stay on the same instruction
  end

  assign imem_addr_o = if_pc;
  assign if_instr    = imem_rdata_i;

  // ---- IF/ID register ----
  logic        id_valid;                          // 1 = a real instruction, 0 = empty
  logic [31:0] id_pc, id_instr;

  always_ff @(posedge clk_i) begin
    if (rst_i || ex_go) begin                     // flush: throw away the wrong instruction
      id_valid <= 1'b0;
      id_pc    <= 32'd0;
      id_instr <= NOP;
    end else if (!stall) begin                    // during a stall, keep the same instruction
      id_valid <= 1'b1;
      id_pc    <= if_pc;
      id_instr <= if_instr;
    end
  end

  // ==== ID: decode and read registers ========================================
  ctrl_t       id_ctrl;
  imm_type_e   id_imm_type;
  logic [31:0] id_rs1_data, id_rs2_data, id_imm;
  logic [31:0] rf_rs1_data, rf_rs2_data;          // straight from the register file

  // these come back from the last stage
  logic        wb_rd_we;
  logic [4:0]  wb_rd;
  logic [31:0] wb_data;

  decoder u_decoder (
    .instr_i     (id_instr),
    .rd_we_o     (id_ctrl.rd_we),
    .alu_a_sel_o (id_ctrl.alu_a_sel),
    .alu_b_sel_o (id_ctrl.alu_b_sel),
    .mem_we_o    (id_ctrl.mem_we),
    .branch_o    (id_ctrl.branch),
    .jump_o      (id_ctrl.jump),
    .wb_sel_o    (id_ctrl.wb_sel),
    .imm_type_o  (id_imm_type),
    .alu_op_o    (id_ctrl.alu_op)
  );

  immgen u_immgen (
    .instr_i    (id_instr[31:7]),
    .imm_type_i (id_imm_type),
    .imm_o      (id_imm)
  );

  regfile u_regfile (
    .clk_i      (clk_i),
    .we_i       (wb_rd_we),
    .rs1_addr_i (id_instr[19:15]),
    .rs2_addr_i (id_instr[24:20]),
    .rd_addr_i  (wb_rd),
    .rd_data_i  (wb_data),
    .rs1_data_o (rf_rs1_data),
    .rs2_data_o (rf_rs2_data)
  );

  // if WB is writing the register we're reading right now, take the new value
  assign id_rs1_data = (wb_rd_we && wb_rd != 5'd0 && wb_rd == id_instr[19:15]) ? wb_data : rf_rs1_data;
  assign id_rs2_data = (wb_rd_we && wb_rd != 5'd0 && wb_rd == id_instr[24:20]) ? wb_data : rf_rs2_data;

  // ---- ID/EX register ----
  logic        ex_valid;
  ctrl_t       ex_ctrl;
  logic [31:0] ex_pc, ex_instr, ex_rs1_data, ex_rs2_data, ex_imm;

  always_ff @(posedge clk_i) begin
    if (rst_i || ex_go || stall) begin            // flush, or a bubble for the stall
      ex_valid    <= 1'b0;
      ex_ctrl     <= '0;
      ex_pc       <= 32'd0;
      ex_instr    <= NOP;
      ex_rs1_data <= 32'd0;
      ex_rs2_data <= 32'd0;
      ex_imm      <= 32'd0;
    end else begin
      ex_valid    <= id_valid;
      ex_ctrl     <= id_ctrl;
      ex_pc       <= id_pc;
      ex_instr    <= id_instr;
      ex_rs1_data <= id_rs1_data;
      ex_rs2_data <= id_rs2_data;
      ex_imm      <= id_imm;
    end
  end

  // load-use hazard: the load in EX won't have its value until the end of MEM
  logic       ex_is_load;
  logic [4:0] ex_rd, id_rs1, id_rs2;              // register numbers
  assign ex_is_load = ex_ctrl.wb_sel == WB_MEM;
  assign ex_rd      = ex_instr[11:7];
  assign id_rs1     = id_instr[19:15];
  assign id_rs2     = id_instr[24:20];

  assign stall = ex_is_load && ex_rd != 5'd0 &&
                 (ex_rd == id_rs1 || ex_rd == id_rs2);

  // ==== EX: run the ALU ======================================================
  logic [31:0] ex_alu_a, ex_alu_b, ex_alu;

   // forwarding: get the newest value of rs1 and rs2
  logic [4:0]  ex_rs1, ex_rs2, mem_rd;            // register numbers
  logic [31:0] ex_fwd_a, ex_fwd_b, mem_fwd;       // values
  assign ex_rs1 = ex_instr[19:15];
  assign ex_rs2 = ex_instr[24:20];
  assign mem_rd = mem_instr[11:7];

  always_comb begin
    if (mem_ctrl.rd_we && mem_rd != 5'd0 && mem_rd == ex_rs1)
      ex_fwd_a = mem_fwd;                         // newest: one instruction ahead
    else if (wb_ctrl.rd_we && wb_rd != 5'd0 && wb_rd == ex_rs1)
      ex_fwd_a = wb_data;                         // two instructions ahead
    else
      ex_fwd_a = ex_rs1_data;                     // no hazard
  end

  always_comb begin
      
    if (mem_ctrl.rd_we && mem_rd != 5'd0 && mem_rd == ex_rs2)    // rs2's number
      ex_fwd_b = mem_fwd;
    else if (wb_ctrl.rd_we && wb_rd != 5'd0 && wb_rd == ex_rs2)  // rs2's number
      ex_fwd_b = wb_data;
    else
      ex_fwd_b = ex_rs2_data;                                         // rs2's value from ID
 
  end

  assign ex_alu_a = ex_ctrl.alu_a_sel ? ex_pc  : ex_fwd_a;
  assign ex_alu_b = ex_ctrl.alu_b_sel ? ex_imm : ex_fwd_b;

  alu u_alu (
    .a_i      (ex_alu_a),
    .b_i      (ex_alu_b),
    .op_i     (ex_ctrl.alu_op),
    .result_o (ex_alu)
  );

  // branches and jumps
  logic ex_taken;

  branch_unit u_branch (
    .a_i      (ex_fwd_a),                         // the newest values, not ex_rs1_data
    .b_i      (ex_fwd_b),
    .funct3_i (ex_instr[14:12]),
    .taken_o  (ex_taken)
  );

  assign ex_go     = ex_ctrl.jump || (ex_ctrl.branch && ex_taken);
  assign ex_target = {ex_alu[31:1], 1'b0};

  // ---- EX/MEM register ----
  logic        mem_valid;
  /* verilator lint_off UNUSEDSIGNAL */
  ctrl_t       mem_ctrl;                          // the ALU's switches aren't needed anymore
  /* verilator lint_on UNUSEDSIGNAL */
  logic [31:0] mem_pc, mem_instr, mem_alu, mem_rs2_data, mem_imm;

  always_ff @(posedge clk_i) begin
    if (rst_i) begin
      mem_valid    <= 1'b0;
      mem_ctrl     <= '0;
      mem_pc       <= 32'd0;
      mem_instr    <= NOP;
      mem_alu      <= 32'd0;
      mem_rs2_data <= 32'd0;
      mem_imm      <= 32'd0;
    end else begin
      mem_valid    <= ex_valid;
      mem_ctrl     <= ex_ctrl;
      mem_pc       <= ex_pc;
      mem_instr    <= ex_instr;
      mem_alu      <= ex_alu;
      mem_rs2_data <= ex_fwd_b;
      mem_imm      <= ex_imm;
    end
  end

  // ==== MEM: load or store ===================================================
  logic [31:0] mem_load, mem_result;
  logic [3:0]  mem_mask;

  lsu u_lsu (
    .addr_i       (mem_alu[1:0]),
    .funct3_i     (mem_instr[14:12]),
    .mem_rdata_i  (dmem_rdata_i),
    .store_data_i (mem_rs2_data),
    .load_data_o  (mem_load),
    .mem_wdata_o  (dmem_wdata_o),
    .mem_wmask_o  (mem_mask)
  );

  assign dmem_addr_o  = mem_alu;
  assign dmem_wmask_o = mem_ctrl.mem_we ? mem_mask : 4'b0000;

  // the value that goes into rd, if it's known before memory answers
  always_comb begin
    case (mem_ctrl.wb_sel)
      WB_PC4:  mem_fwd = mem_pc + 32'd4;
      WB_IMM:  mem_fwd = mem_imm;
      default: mem_fwd = mem_alu;
    endcase
  end

  assign mem_result = (mem_ctrl.wb_sel == WB_MEM) ? mem_load : mem_fwd;

  // ---- MEM/WB register ----
  /* verilator lint_off UNUSEDSIGNAL */
  logic        wb_valid;                          // some of these are only for the Spike log
  ctrl_t       wb_ctrl;
  logic [31:0] wb_pc, wb_instr, wb_mem_addr, wb_store_data;
  /* verilator lint_on UNUSEDSIGNAL */

  always_ff @(posedge clk_i) begin
    if (rst_i) begin
      wb_valid      <= 1'b0;
      wb_ctrl       <= '0;
      wb_pc         <= 32'd0;
      wb_instr      <= NOP;
      wb_data       <= 32'd0;
      wb_mem_addr   <= 32'd0;
      wb_store_data <= 32'd0;
    end else begin
      wb_valid      <= mem_valid;
      wb_ctrl       <= mem_ctrl;
      wb_pc         <= mem_pc;
      wb_instr      <= mem_instr;
      wb_data       <= mem_result;
      wb_mem_addr   <= mem_alu;
      wb_store_data <= mem_rs2_data;
    end
  end

  // ==== WB: write the register ===============================================
  assign wb_rd_we = wb_ctrl.rd_we;
  assign wb_rd    = wb_instr[11:7];
endmodule
