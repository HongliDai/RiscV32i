import rv32i_pkg::*;

module rv32i_core (
  input  logic        clk,
  input  logic        rst_n,
  output logic        imem_req,
  output logic [31:0] imem_addr,
  input  logic [31:0] imem_rdata,
  output logic        dmem_req,
  output logic        dmem_we,
  output logic [3:0]  dmem_wmask,
  output logic [31:0] dmem_addr,
  output logic [31:0] dmem_wdata,
  input  logic [31:0] dmem_rdata,
  output logic [31:0] debug_led
);
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) debug_led <= 32'b0;
    else debug_led <= debug_led + 1'b1;
  end

  // IF
  logic [31:0] pc_f, if_resp_pc, pc_n;
  logic        if_resp_valid;
  logic        load_use_hazard;
  logic        ex_redirect;
  logic [31:0] ex_redirect_pc;
  logic        bp_pred_taken, if_pred_taken;
  logic [31:0] bp_pred_target, if_pred_target;
  logic [7:0]  bp_pred_meta;
  logic        bp_mispredict;
  logic        bp_train_valid;
  logic        bp_train_taken;
  logic [31:0] bp_train_pc;
  logic [31:0] bp_train_target;
  logic [1:0]  bp_train_type;

  logic if1_valid, if1_ready, if1_allow_in, if1_allow_out;
  logic if2_valid, if2_ready, if2_allow_in, if2_allow_out;
  logic id_valid, id_ready, id_allow_in, id_allow_out;
  logic ex_valid, ex_ready, ex_allow_in, ex_allow_out;
  logic mem_valid, mem_ready, mem_allow_in, mem_allow_out;
  logic wb_valid, wb_ready, wb_allow_in, wb_allow_out;

  // IF1
  assign if1_ready = 1'b1;
  assign if1_allow_in = !if1_valid || (if1_ready && if2_allow_in);
  assign if1_allow_out = if1_valid && if1_ready;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      if1_valid <= 1'b0;
      pc_f      <= 32'b0;
    end else if (if1_allow_in) begin 
      if1_valid <= 1'b1;
      pc_f      <= pc_n;
    end
  end

  bpu u_bpu (
    .clk        (clk),
    .rst_n      (rst_n),
    .q_valid    (if1_allow_in),
    .q_pc       (pc_f),
    .pred_taken (bp_pred_taken),
    .pred_target(bp_pred_target),
    .pred_meta  (bp_pred_meta),
    .t_valid    (bp_train_valid),
    .t_pc       (bp_train_pc),
    .t_taken    (bp_train_taken),
    .t_target   (bp_train_target),
    .t_type     (bp_train_type)
  );

  always_comb begin
    if (ex_redirect) pc_n = ex_redirect_pc;
    else if (bp_pred_taken) pc_n = bp_pred_target;
    else pc_n = pc_f + 32'd4;
  end

  assign imem_req  = if1_allow_in;
  assign imem_addr = pc_f;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      if_resp_valid  <= 1'b0;
      if_resp_pc     <= 32'b0;
      if_pred_taken  <= 1'b0;
      if_pred_target <= 32'b0;
    end else begin
      if_resp_valid <= imem_req;
      if_resp_pc    <= imem_addr;
      if_pred_taken  <= bp_pred_taken;
      if_pred_target <= bp_pred_target;
    end
  end

  logic if2_kill;
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) if2_kill <= 1'b0;
    else if (ex_redirect) if2_kill <= 1'b1;
    else if (if_resp_valid && if2_kill && if2_allow_in) if2_kill <= 1'b0;  
  end

  // IF2
  logic        if_hold_valid;
  logic [31:0] if_hold_pc, if_hold_instr;
  logic        if_hold_pred_taken;
  logic [31:0] if_hold_pred_target;

  // One-entry hold buffer for instruction memory response.
  // When IF/ID is stalled, capture the current (if_resp_pc, imem_rdata) pair once,
  // then replay it when the stall is released.
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      if_hold_valid       <= 1'b0;
      if_hold_pc          <= 32'b0;
      if_hold_instr       <= 32'h0000_0013;
      if_hold_pred_taken  <= 1'b0;
      if_hold_pred_target <= 32'b0;
    end else if (ex_redirect) begin
      if_hold_valid       <= 1'b0;
      if_hold_pc          <= 32'b0;
      if_hold_instr       <= 32'h0000_0013;
      if_hold_pred_taken  <= 1'b0;
      if_hold_pred_target <= 32'b0;
    end else begin
      if (!if2_allow_in && !if_hold_valid && if_resp_valid) begin
        if_hold_valid       <= 1'b1;
        if_hold_pc          <= if_resp_pc;
        if_hold_instr       <= imem_rdata;
        if_hold_pred_taken  <= if_pred_taken;
        if_hold_pred_target <= if_pred_target;
      end else if (if2_allow_in && if_hold_valid) begin
        if_hold_valid <= 1'b0;
      end
    end
  end
 
  assign if2_ready     = 1'b1;
  assign if2_allow_in  = !if2_valid || (if2_ready && id_allow_in);
  assign if2_allow_out = if2_valid && if2_ready;

  // logic if2_valid;
  logic [31:0] if2_pc, if2_instr;
  logic        if2_pred_taken;
  logic [31:0] if2_pred_target;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      if2_valid       <= 1'b0;
      if2_pc          <= 32'b0;
      if2_instr       <= 32'h0000_0013;
      if2_pred_taken  <= 1'b0;
      if2_pred_target <= 32'b0;
    end else if (ex_redirect) begin
      if2_valid <= 1'b0;
    end else if (if2_allow_in) begin
      if (if_hold_valid) begin
        if2_valid       <= 1'b1;
        if2_pc          <= if_hold_pc;
        if2_instr       <= if_hold_instr;
        if2_pred_taken  <= if_hold_pred_taken;
        if2_pred_target <= if_hold_pred_target;
      end else if (if_resp_valid && !if2_kill) begin
        if2_valid       <= 1'b1;
        if2_pc          <= if_resp_pc;
        if2_instr       <= imem_rdata;
        if2_pred_taken  <= if_pred_taken;
        if2_pred_target <= if_pred_target;
      end else begin
        if2_valid <= 1'b0;
      end
    end
  end

  // always_ff @(posedge clk or negedge rst_n) begin
  //   if (!rst_n) begin
  //     if2_valid <= 1'b0;
  //     if2_pc    <= 32'b0;
  //     if2_instr <= 32'h0000_0013;
  //   end else begin
  //     if (ex_redirect || if2_kill) begin
  //       if2_valid <= 1'b0;
  //       if2_pc    <= 32'b0;
  //       if2_instr <= 32'h0000_0013;
  //     end else if (if_hold_valid) begin
  //       if2_valid <= 1'b1;
  //       if2_pc    <= if_hold_pc;
  //       if2_instr <= if_hold_instr;
  //     end else if (!stalls[1]) begin
  //       if2_valid <= 1'b1;
  //       if2_pc    <= if_resp_pc;
  //       if2_instr <= imem_rdata;
  //     end
  //   end
  // end

  // IF/ID
  logic [31:0] ifid_pc, ifid_instr;
  logic        ifid_pred_taken;
  logic [31:0] ifid_pred_target;

  assign id_ready     = !load_use_hazard;
  assign id_allow_in  = !id_valid || (id_ready && ex_allow_in);
  assign id_allow_out = id_valid && id_ready;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      id_valid         <= 1'b0;
      ifid_pc          <= 32'b0;
      ifid_instr       <= 32'h0000_0013; // NOP = ADDI x0,x0,0
      ifid_pred_taken  <= 1'b0;
      ifid_pred_target <= 32'b0;
    end else if (ex_redirect) begin
      id_valid <= 1'b0;
    end else if (id_allow_in) begin
      id_valid <= if2_allow_out;
      if (if2_allow_out) begin
        ifid_pc          <= if2_pc;
        ifid_instr       <= if2_instr;
        ifid_pred_taken  <= if2_pred_taken;
        ifid_pred_target <= if2_pred_target;
      end
    end
  end

  // ID
  logic [31:0] id_instr_mux;
  logic        id_legal, id_rs1_en, id_rs2_en, id_rd_en, id_alu_src_imm;
  imm_type_e   id_imm_type;
  alu_op_e     id_alu_op;
  branch_op_e  id_br_op;
  logic        id_is_branch, id_is_jal, id_is_jalr, id_is_lui, id_is_auipc;
  mem_load_e   id_mem_load;
  mem_store_e  id_mem_store;
  wb_sel_e     id_wb_sel;
  logic [4:0]  id_rs1, id_rs2, id_rd;
  logic [31:0] id_rdata1, id_rdata2, id_imm;

  assign id_instr_mux = id_valid ? ifid_instr : 32'h0000_0013;
  assign id_rs1       = id_instr_mux[19:15];
  assign id_rs2       = id_instr_mux[24:20];
  assign id_rd        = id_instr_mux[11:7];

  decoder u_decoder (
    .instr      (id_instr_mux),
    .legal      (id_legal),
    .rs1_en     (id_rs1_en),
    .rs2_en     (id_rs2_en),
    .rd_en      (id_rd_en),
    .alu_src_imm(id_alu_src_imm),
    .imm_type   (id_imm_type),
    .alu_op     (id_alu_op),
    .br_op      (id_br_op),
    .is_branch  (id_is_branch),
    .is_jal     (id_is_jal),
    .is_jalr    (id_is_jalr),
    .is_lui     (id_is_lui),
    .is_auipc   (id_is_auipc),
    .mem_load   (id_mem_load),
    .mem_store  (id_mem_store),
    .wb_sel     (id_wb_sel)
  );

  imm_gen u_imm_gen (
    .instr    (id_instr_mux),
    .imm_type (id_imm_type),
    .imm      (id_imm)
  );

  logic        wb_reg_we;
  logic [4:0]  wb_reg_rd;
  logic [31:0] wb_reg_wdata;
  logic [31:0] id_rdata1_eff, id_rdata2_eff;

  regfile u_regfile (
    .clk   (clk),
    .rst_n (rst_n),
    .we    (wb_reg_we),
    .waddr (wb_reg_rd),
    .wdata (wb_reg_wdata),
    .raddr1(id_rs1),
    .rdata1(id_rdata1),
    .raddr2(id_rs2),
    .rdata2(id_rdata2)
  );

  // WB->ID bypass: avoid sampling stale regfile data in ID/EX when a value is
  // being written back in the same cycle (especially visible after reducing
  // branch penalties with prediction).
  always_comb begin
    id_rdata1_eff = id_rdata1;
    id_rdata2_eff = id_rdata2;

    if (wb_reg_we && (wb_reg_rd != 5'd0) && (wb_reg_rd == id_rs1))
      id_rdata1_eff = wb_reg_wdata;
    if (wb_reg_we && (wb_reg_rd != 5'd0) && (wb_reg_rd == id_rs2))
      id_rdata2_eff = wb_reg_wdata;
  end

   // ID/EX
  logic [31:0] idex_pc, idex_instr, idex_rs1_data, idex_rs2_data, idex_imm;
  logic [4:0]  idex_rs1, idex_rs2, idex_rd;
  logic        idex_rs1_en, idex_rs2_en, idex_rd_en, idex_alu_src_imm;
  logic        idex_is_branch, idex_is_jal, idex_is_jalr, idex_is_lui, idex_is_auipc;
  alu_op_e     idex_alu_op;
  branch_op_e  idex_br_op;
  mem_load_e   idex_mem_load;
  mem_store_e  idex_mem_store;
  wb_sel_e     idex_wb_sel;
  logic        idex_pred_taken;
  logic [31:0] idex_pred_target;

  hazard_unit u_hazard (
    .en             (ex_valid),
    .id_rs1_en      (id_rs1_en),
    .id_rs2_en      (id_rs2_en),
    .id_rs1         (id_rs1),
    .id_rs2         (id_rs2),
    .ex_rd_en       (idex_rd_en),
    .ex_rd          (idex_rd),
    .ex_is_load     (idex_mem_load != MEM_NONE),
    .load_use_hazard(load_use_hazard)
  );

  assign ex_ready     = 1'b1;
  assign ex_allow_in  = !ex_valid || (ex_ready && mem_allow_in);
  assign ex_allow_out = ex_valid && ex_ready;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      ex_valid         <= 1'b0;
      idex_pc          <= 32'b0;
      idex_instr       <= 32'h0000_0013;
      idex_rs1_data    <= 32'b0;
      idex_rs2_data    <= 32'b0;
      idex_imm         <= 32'b0;
      idex_rs1         <= 5'b0;
      idex_rs2         <= 5'b0;
      idex_rd          <= 5'b0;
      idex_rs1_en      <= 1'b0;
      idex_rs2_en      <= 1'b0;
      idex_rd_en       <= 1'b0;
      idex_alu_src_imm <= 1'b0;
      idex_is_branch   <= 1'b0;
      idex_is_jal      <= 1'b0;
      idex_is_jalr     <= 1'b0;
      idex_is_lui      <= 1'b0;
      idex_is_auipc    <= 1'b0;
      idex_alu_op      <= ALU_ADD;
      idex_br_op       <= BR_NONE;
      idex_mem_load    <= MEM_NONE;
      idex_mem_store   <= MEMW_NONE;
      idex_wb_sel      <= WB_ALU;
      idex_pred_taken  <= 1'b0;
      idex_pred_target <= 32'b0;
    end else if (ex_redirect) begin
      ex_valid <= 1'b0;
    end else if (ex_allow_in) begin
      ex_valid <= id_allow_out;
      if (id_allow_out) begin
        idex_pc          <= ifid_pc;
        idex_instr       <= id_instr_mux;
        idex_rs1_data    <= id_rdata1_eff;
        idex_rs2_data    <= id_rdata2_eff;
        idex_imm         <= id_imm;
        idex_rs1         <= id_rs1;
        idex_rs2         <= id_rs2;
        idex_rd          <= id_rd;
        idex_rs1_en      <= id_rs1_en;
        idex_rs2_en      <= id_rs2_en;
        idex_rd_en       <= id_rd_en;
        idex_alu_src_imm <= id_alu_src_imm;
        idex_is_branch   <= id_is_branch;
        idex_is_jal      <= id_is_jal;
        idex_is_jalr     <= id_is_jalr;
        idex_is_lui      <= id_is_lui;
        idex_is_auipc    <= id_is_auipc;
        idex_alu_op      <= id_alu_op;
        idex_br_op       <= id_br_op;
        idex_mem_load    <= id_mem_load;
        idex_mem_store   <= id_mem_store;
        idex_wb_sel      <= id_wb_sel;
        idex_pred_taken  <= ifid_pred_taken;
        idex_pred_target <= ifid_pred_target;
      end
    end
  end

  // EX
  logic [1:0]  fwd_a_sel, fwd_b_sel;
  logic [31:0] ex_fwd_a, ex_fwd_b, ex_alu_b, ex_alu_y;
  logic        ex_branch_take;
  logic [31:0] ex_branch_target, ex_jalr_target;
  logic [31:0] mem_wb_data_preview;
  logic        mem_rd_en;
  logic [4:0]  mem_rd;
  logic        ex_real_taken;
  logic [31:0] ex_real_target;

  forward_unit u_forward (
    .ex_rs1_en (idex_rs1_en),
    .ex_rs2_en (idex_rs2_en),
    .ex_rs1    (idex_rs1),
    .ex_rs2    (idex_rs2),
    .mem_rd_en (mem_rd_en),
    .mem_rd    (mem_rd),
    .wb_rd_en  (wb_reg_we),
    .wb_rd     (wb_reg_rd),
    .fwd_a_sel (fwd_a_sel),
    .fwd_b_sel (fwd_b_sel)
  );

  always_comb begin
    unique case (fwd_a_sel)
      2'b01: ex_fwd_a = mem_wb_data_preview;
      2'b10: ex_fwd_a = wb_reg_wdata;
      default: ex_fwd_a = idex_rs1_data;
    endcase
    unique case (fwd_b_sel)
      2'b01: ex_fwd_b = mem_wb_data_preview;
      2'b10: ex_fwd_b = wb_reg_wdata;
      default: ex_fwd_b = idex_rs2_data;
    endcase
  end

  assign ex_alu_b = idex_alu_src_imm ? idex_imm : ex_fwd_b;

  alu u_alu (
    .op(idex_is_lui ? ALU_COPY_B : idex_alu_op),
    .a (idex_is_auipc ? idex_pc : ex_fwd_a),
    .b (idex_is_lui ? idex_imm : ex_alu_b),
    .y (ex_alu_y)
  );

  branch_unit u_branch (
    .br_op(idex_br_op),
    .a    (ex_fwd_a),
    .b    (ex_fwd_b),
    .take (ex_branch_take)
  );

  assign ex_branch_target = idex_pc + idex_imm;
  assign ex_jalr_target   = (ex_fwd_a + idex_imm) & 32'hffff_fffe;
  assign ex_real_taken    = ex_valid && ((idex_is_branch && ex_branch_take) || idex_is_jal || idex_is_jalr);
  assign bp_mispredict    = ex_valid && 
                            ((ex_real_taken != idex_pred_taken) || 
                            (ex_real_taken && idex_pred_taken && (ex_real_target != idex_pred_target)));
  assign ex_redirect      = bp_mispredict;
  assign ex_redirect_pc   = ex_real_target;
  assign bp_train_valid   = ex_valid && (idex_is_branch || idex_is_jal || idex_is_jalr);
  assign bp_train_pc      = idex_pc;
  assign bp_train_taken   = ex_real_taken;
  assign bp_train_target  = ex_real_target;
  assign bp_train_type    = idex_is_branch ? 2'b00 : idex_is_jal ? 2'b01 : 2'b10;

  always_comb begin
    if (ex_real_taken) begin
      if (idex_is_jalr) ex_real_target = ex_jalr_target;
      else ex_real_target = ex_branch_target;
    end else begin
      ex_real_target = idex_pc + 32'd4;
    end
  end

  // EX/MEM
  logic [31:0] exmem_pc4, exmem_alu_y, exmem_rs2_fwd;
  logic [4:0]  exmem_rd;
  logic        exmem_rd_en;
  mem_load_e   exmem_mem_load;
  mem_store_e  exmem_mem_store;
  wb_sel_e     exmem_wb_sel;
  logic        mem_is_load;
  logic        mem_load_wait;

  assign mem_is_load = mem_valid && (exmem_mem_load != MEM_NONE);

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) mem_load_wait <= 1'b0;
    else if (!mem_valid) mem_load_wait <= 1'b0;
    else if (mem_is_load && !mem_load_wait) mem_load_wait <= 1'b1;
    else mem_load_wait <= 1'b0;
  end

  assign mem_ready     = !mem_is_load || mem_load_wait;
  assign mem_allow_in  = !mem_valid || (mem_ready && wb_allow_in);
  assign mem_allow_out = mem_valid && mem_ready;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      mem_valid      <= 1'b0;
      exmem_pc4      <= 32'b0;
      exmem_alu_y    <= 32'b0;
      exmem_rs2_fwd  <= 32'b0;
      exmem_rd       <= 5'b0;
      exmem_rd_en    <= 1'b0;
      exmem_mem_load <= MEM_NONE;
      exmem_mem_store<= MEMW_NONE;
      exmem_wb_sel   <= WB_ALU;
    end else if (mem_allow_in) begin
      mem_valid <= ex_allow_out;
      if (ex_allow_out) begin
        exmem_pc4      <= idex_pc + 32'd4;
        exmem_alu_y    <= ex_alu_y;
        exmem_rs2_fwd  <= ex_fwd_b;
        exmem_rd       <= idex_rd;
        exmem_rd_en    <= idex_rd_en;
        exmem_mem_load <= idex_mem_load;
        exmem_mem_store<= idex_mem_store;
        exmem_wb_sel   <= idex_wb_sel;
      end
    end
  end

  // MEM
  assign dmem_req  = ((exmem_mem_load != MEM_NONE) || (exmem_mem_store != MEMW_NONE)) && !mem_load_wait && mem_valid;
  assign dmem_we   = (exmem_mem_store != MEMW_NONE);
  assign dmem_addr = exmem_alu_y;

  logic [31:0] mem_load_data;

  lsu u_lsu (
    .mem_load  (exmem_mem_load),
    .mem_store (exmem_mem_store),
    .addr      (exmem_alu_y),
    .store_data(exmem_rs2_fwd),
    .mem_rdata (dmem_rdata),
    .mem_wmask (dmem_wmask),
    .mem_wdata (dmem_wdata),
    .load_data (mem_load_data)
  );

  assign mem_rd_en = exmem_rd_en && ((exmem_mem_load == MEM_NONE) || mem_load_wait);
  assign mem_rd    = exmem_rd;
  always_comb begin
    unique case (exmem_wb_sel)
      WB_MEM:  mem_wb_data_preview = mem_load_data;
      WB_PC4:  mem_wb_data_preview = exmem_pc4;
      WB_IMM:  mem_wb_data_preview = exmem_alu_y;
      default: mem_wb_data_preview = exmem_alu_y;
    endcase
  end

  // MEM/WB
  logic [31:0] memwb_result;
  logic [4:0]  memwb_rd;
  logic        memwb_rd_en;

  assign wb_ready     = 1'b1;
  assign wb_allow_in  = !wb_valid || wb_ready;
  assign wb_allow_out = wb_valid && wb_ready;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      wb_valid     <= 1'b0;
      memwb_result <= 32'b0;
      memwb_rd     <= 5'b0;
      memwb_rd_en  <= 1'b0;
    end else if (wb_allow_in) begin
      wb_valid     <= mem_allow_out;
      if (mem_allow_out) begin
        memwb_result <= mem_wb_data_preview;
        memwb_rd     <= exmem_rd;
        memwb_rd_en  <= exmem_rd_en;
      end
    end
  end

  // WB
  assign wb_reg_we    = wb_valid && memwb_rd_en;
  assign wb_reg_rd    = memwb_rd;
  assign wb_reg_wdata = memwb_result;

endmodule
