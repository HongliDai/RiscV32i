module bht #(
    parameter int ENTRY_NUM = 256
)(
  input  logic                         clk,
  input  logic                         rst_n,
  input  logic                         q_valid,
  input  logic [31:0]                  q_pc,
  output logic                         q_taken,
  output logic [$clog2(ENTRY_NUM)-1:0] q_idx,
  input  logic                         t_valid,
  input  logic [31:0]                  t_pc,
  input  logic                         t_taken
);
  localparam int IDX_W = $clog2(ENTRY_NUM);

  logic [1:0] bht_table [0:ENTRY_NUM-1];
  logic [IDX_W-1:0] t_idx;
  integer i;

  assign q_taken = q_valid ? bht_table[q_idx][1] : 1'b0;
  assign q_idx = q_pc[IDX_W+1:2];
  assign t_idx = t_pc[IDX_W+1:2];

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      for(i = 0; i < ENTRY_NUM; i++)
        bht_table[i] = 2'b01;
    end else if (t_valid) begin
      unique case(bht_table[t_idx])
        2'b00: bht_table[t_idx] <= t_taken ? 2'b01 : 2'b00;
        2'b01: bht_table[t_idx] <= t_taken ? 2'b10 : 2'b00;
        2'b10: bht_table[t_idx] <= t_taken ? 2'b11 : 2'b01;
        2'b11: bht_table[t_idx] <= t_taken ? 2'b11 : 2'b10;
      endcase
    end
  end
  
endmodule