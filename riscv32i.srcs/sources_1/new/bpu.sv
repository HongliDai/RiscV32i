module bpu (
  input  logic        clk,
  input  logic        rst_n,
  input  logic        q_valid,
  input  logic [31:0] q_pc,
  output logic        pred_taken,
  output logic [31:0] pred_target,
  output logic [7:0]  pred_meta,
  input  logic        t_valid,
  input  logic [31:0] t_pc,
  input  logic        t_taken,
  input  logic [31:0] t_target,
  input  logic [1:0]  t_type
);
  logic        bht_taken;
  logic [7:0]  bht_idx;
  logic        btb_hit;
  logic [31:0] btb_target;
  logic [1:0]  btb_type;
  
  bht #(.ENTRY_NUM(256)) u_bht (
    .clk    (clk),
    .rst_n  (rst_n),
    .q_valid(q_valid),
    .q_pc   (q_pc),
    .q_taken(bht_taken),
    .q_idx  (bht_idx),
    .t_valid(t_valid && (t_type == 2'b00)), // 仅 BR 更新方向
    .t_pc   (t_pc),
    .t_taken(t_taken)
  );

  btb #(.ENTRY_NUM(128)) u_btb (
    .clk     (clk),
    .rst_n   (rst_n),
    .q_valid (q_valid),
    .q_pc    (q_pc),
    .q_hit   (btb_hit),
    .q_target(btb_target),
    .q_type  (btb_type),
    .t_valid (t_valid),
    .t_pc    (t_pc),
    .t_target(t_target),
    .t_type  (t_type)
  );

  always_comb begin
    pred_taken  = 1'b0;
    pred_target = q_pc + 32'd4;

    if (q_valid && btb_hit) begin
      unique case(btb_type)
        2'b00: begin // BR
          pred_taken  = bht_taken;
          pred_target = btb_target;
        end
        2'b01: begin // JAL
          pred_taken  = 1'b1;
          pred_target = btb_target;
        end
        default: begin
          pred_taken = 1'b0;
          pred_target = q_pc + 32'd4;
        end
      endcase
    end
  end

  assign pred_meta = {btb_hit, btb_type, bht_idx[4:0]};

endmodule