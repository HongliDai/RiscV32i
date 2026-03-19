import rv32i_pkg::*;

module branch_unit (
  input  branch_op_e br_op,
  input  logic [31:0] a,
  input  logic [31:0] b,
  output logic        take
);
  always_comb begin
    unique case (br_op)
      BR_EQ:    take = (a == b);
      BR_NE:    take = (a != b);
      BR_LT:    take = ($signed(a) < $signed(b));
      BR_GE:    take = ($signed(a) >= $signed(b));
      BR_LTU:   take = (a < b);
      BR_GEU:   take = (a >= b);
      default:  take = 1'b0;
    endcase
  end
endmodule