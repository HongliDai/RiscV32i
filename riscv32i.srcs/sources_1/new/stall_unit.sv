module stall_uint (
  input  logic       stall_pc,
  input  logic       stall_if1,
  input  logic       stall_if2,
  input  logic       stall_id,
  input  logic       stall_ex,
  input  logic       stall_mem,
  input  logic       stall_wb,
  output logic [6:0] stalls  
);
  always_comb begin
    if (stall_wb)
        stalls = 7'b111_1111;
    else if (stall_mem)
        stalls = 7'b011_1111;
    else if (stall_ex)
        stalls = 7'b001_1111;
    else if (stall_id)
        stalls = 7'b000_1111;
    else if (stall_if2)
        stalls = 7'b000_0111;
    else if (stall_if1)
        stalls = 7'b000_0011;
    else if (stall_pc)
        stalls = 7'b000_0001;
    else 
        stalls = 7'b000_0000;
  end

endmodule