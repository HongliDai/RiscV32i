module btb #(
  parameter ENTRY_NUM = 64
)(
  input  logic        clk,
  input  logic        rst_n,
  input  logic        q_valid,
  input  logic [31:0] q_pc,
  output logic        q_hit,
  output logic [31:0] q_target,
  output logic [1:0]  q_type,
  input  logic        t_valid,
  input  logic [31:0] t_pc,
  input  logic [31:0] t_target,
  input  logic [1:0]  t_type
);
  localparam IDX_W = $clog2(ENTRY_NUM);
  localparam TAG_W = 32 - IDX_W - 2;

  logic             valid [0:ENTRY_NUM-1];
  logic [TAG_W-1:0] tag [0:ENTRY_NUM-1];
  logic [31:0]      target [0:ENTRY_NUM-1];
  logic [1:0]       typ [0:ENTRY_NUM-1]; 
  
  logic [IDX_W-1:0] q_idx, t_idx;
  logic [TAG_W-1:0] q_tag, t_tag;
  integer i;

  assign q_idx = q_pc[IDX_W+1:2];
  assign q_tag = q_pc[31:IDX_W+2];
  assign t_idx = t_pc[IDX_W+1:2];
  assign t_tag = t_pc[31:IDX_W+2];

  assign q_hit    = q_valid && valid[q_idx] && (tag[q_idx] == q_tag);
  assign q_target = q_hit ? target[q_idx] : 32'b0;
  assign q_type   = q_hit ? typ[q_idx] : 2'b00;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      for(i = 0; i < ENTRY_NUM; i++) begin
        valid[i]  <= 1'b0;
        tag[i]    <= '0;
        target[i] <= 32'b0;
        typ[i]    <= 2'b00;
      end
    end else if (t_valid) begin
      valid[t_idx]  <= 1'b1;
      tag[t_idx]    <= t_tag;
      target[t_idx] <= t_target;
      typ[t_idx]    <= t_type;
    end
  end
  
endmodule