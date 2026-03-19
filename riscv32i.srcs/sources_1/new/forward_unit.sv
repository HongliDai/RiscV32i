module forward_unit (
  input  logic       ex_rs1_en,
  input  logic       ex_rs2_en,
  input  logic [4:0] ex_rs1,
  input  logic [4:0] ex_rs2,
  input  logic       mem_rd_en,
  input  logic [4:0] mem_rd,
  input  logic       wb_rd_en,
  input  logic [4:0] wb_rd,
  output logic [1:0] fwd_a_sel,
  output logic [1:0] fwd_b_sel
);
  always_comb begin
    fwd_a_sel = 2'b00;
    fwd_b_sel = 2'b00;

    if (ex_rs1_en && mem_rd_en && (mem_rd != 5'd0) && (mem_rd == ex_rs1))
      fwd_a_sel = 2'b01;
    else if (ex_rs1_en && wb_rd_en && (wb_rd != 5'd0) && (wb_rd == ex_rs1))
      fwd_a_sel = 2'b10;

    if (ex_rs2_en && mem_rd_en && (mem_rd != 5'd0) && (mem_rd == ex_rs2))
      fwd_b_sel = 2'b01;
    else if (ex_rs2_en && wb_rd_en && (wb_rd != 5'd0) && (wb_rd == ex_rs2))
      fwd_b_sel = 2'b10;
  end

endmodule