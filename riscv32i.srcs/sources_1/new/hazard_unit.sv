module hazard_unit (
  input  logic        en,
  input  logic        id_rs1_en,
  input  logic        id_rs2_en,
  input  logic [4:0]  id_rs1,
  input  logic [4:0]  id_rs2,
  input  logic        ex_rd_en,
  input  logic [4:0]  ex_rd,
  input  logic        ex_is_load,
  output logic        load_use_hazard
);
  assign load_use_hazard = en && (ex_is_load && ex_rd_en && (ex_rd != 5'd0) &&
                           ((id_rs1_en && (id_rs1 == ex_rd)) || (id_rs2_en && (id_rs2 == ex_rd))));
        
endmodule