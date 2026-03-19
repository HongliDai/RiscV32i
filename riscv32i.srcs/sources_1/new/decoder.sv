  import rv32i_pkg::*;

module decoder (
  input  logic [31:0] instr,
  output logic        legal,
  output logic        rs1_en,
  output logic        rs2_en,
  output logic        rd_en,
  output logic        alu_src_imm,
  output imm_type_e   imm_type,
  output alu_op_e     alu_op,
  output branch_op_e  br_op,
  output logic        is_branch,
  output logic        is_jal,
  output logic        is_jalr,
  output logic        is_lui,
  output logic        is_auipc,
  output mem_load_e   mem_load,
  output mem_store_e  mem_store,
  output wb_sel_e     wb_sel
);
  logic [6:0] opcode;
  logic [2:0] funct3;
  logic [6:0] funct7;

  assign opcode = instr[6:0];
  assign funct3 = instr[14:12];
  assign funct7 = instr[31:25];

  always_comb begin
    legal       = 1'b1;
    rs1_en      = 1'b0;
    rs2_en      = 1'b0;
    rd_en       = 1'b0;
    alu_src_imm = 1'b0;
    imm_type    = IMM_I;
    alu_op      = ALU_ADD;
    br_op       = BR_NONE;
    is_branch   = 1'b0;
    is_jal      = 1'b0;
    is_jalr     = 1'b0;
    is_lui      = 1'b0;
    is_auipc    = 1'b0;
    mem_load    = MEM_NONE;
    mem_store   = MEMW_NONE;
    wb_sel      = WB_ALU;

    unique case (opcode)
      7'b011_0011: begin // R-type
        rs1_en = 1'b1;
        rs2_en = 1'b1;
        rd_en  = 1'b1;
        wb_sel = WB_ALU;
        unique case (funct3)
          3'b000: alu_op = funct7[5] ? ALU_SUB : ALU_ADD;
          3'b001: alu_op = ALU_SLL;
          3'b010: alu_op = ALU_SLT;
          3'b011: alu_op = ALU_SLTU;
          3'b100: alu_op = ALU_XOR;
          3'b101: alu_op = funct7[5] ? ALU_SRA : ALU_SRL;
          3'b110: alu_op = ALU_OR;
          3'b111: alu_op = ALU_AND;
          default: legal = 1'b0;
        endcase
      end
      7'b001_0011: begin // I-type ALU
        rs1_en      = 1'b1;
        rd_en       = 1'b1;
        alu_src_imm = 1'b1;
        imm_type    = IMM_I;
        wb_sel      = WB_ALU;
        unique case (funct3)
          3'b000: alu_op = ALU_ADD;  // ADDI
          3'b010: alu_op = ALU_SLT;  // SLTI
          3'b011: alu_op = ALU_SLTU; // SLTIU
          3'b100: alu_op = ALU_XOR;  // XORI
          3'b110: alu_op = ALU_OR;   // ORI
          3'b111: alu_op = ALU_AND;  // ANDI
          3'b001: alu_op = ALU_SLL;  // SLLI
          3'b101: alu_op = funct7[5] ? ALU_SRA : ALU_SRL; // SRLI/SRAI
          default: legal = 1'b0;
        endcase
      end
      7'b000_0011: begin // LOAD
        rs1_en      = 1'b1;
        rd_en       = 1'b1;
        alu_src_imm = 1'b1;
        imm_type    = IMM_I;
        alu_op      = ALU_ADD;
        wb_sel      = WB_MEM;
        unique case (funct3)
          3'b000: mem_load = MEM_LB;
          3'b001: mem_load = MEM_LH;
          3'b010: mem_load = MEM_LW;
          3'b100: mem_load = MEM_LBU;
          3'b101: mem_load = MEM_LHU;
          default: legal = 1'b0;
        endcase
      end
      7'b010_0011: begin // STORE
        rs1_en      = 1'b1;
        rs2_en      = 1'b1;
        alu_src_imm = 1'b1;
        imm_type    = IMM_S;
        alu_op      = ALU_ADD;
        unique case (funct3)
          3'b000: mem_store = MEMW_SB;
          3'b001: mem_store = MEMW_SH;
          3'b010: mem_store = MEMW_SW;
          default: legal = 1'b0;
        endcase
      end
      7'b110_0011: begin // BRANCH
        rs1_en    = 1'b1;
        rs2_en    = 1'b1;
        imm_type  = IMM_B;
        is_branch = 1'b1;
        unique case (funct3)
          3'b000: br_op = BR_EQ;
          3'b001: br_op = BR_NE;
          3'b100: br_op = BR_LT;
          3'b101: br_op = BR_GE;
          3'b110: br_op = BR_LTU;
          3'b111: br_op = BR_GEU;
          default: legal = 1'b0;
        endcase
      end
      7'b110_1111: begin // JAL
        rd_en    = 1'b1;
        is_jal   = 1'b1;
        imm_type = IMM_J;
        wb_sel   = WB_PC4;
      end
      7'b110_0111: begin // JALR
        rs1_en      = 1'b1;
        rd_en       = 1'b1;
        is_jalr     = 1'b1;
        alu_src_imm = 1'b1;
        imm_type    = IMM_I;
        wb_sel      = WB_PC4;
      end
      7'b011_0111: begin // LUI
        rd_en    = 1'b1;
        is_lui   = 1'b1;
        imm_type = IMM_U;
        wb_sel   = WB_IMM;
      end
      7'b001_0111: begin // AUIPC
        rd_en    = 1'b1;
        is_auipc = 1'b1;
        imm_type = IMM_U;
        wb_sel   = WB_ALU;
      end
      default: begin
        legal = 1'b0;
      end
    endcase
  end
endmodule