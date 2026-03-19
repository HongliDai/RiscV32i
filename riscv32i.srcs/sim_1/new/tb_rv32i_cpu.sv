`timescale 1ns / 1ps

module tb_rv32i_cpu();

  logic clk;
  logic rst_n;
  logic [31:0] led;

  top_rv32i_cpu u_top (
    .clk  (clk),
    .rst_n(rst_n),
    .led  (led)
  );

  initial begin
    clk = 0;
    forever #5 clk = ~clk;
  end

  initial begin
    rst_n = 0;
    #20;
    rst_n = 1;

    #5000;
    $display("=== Simulation End ===");
    for (int i = 0; i < 32; i++) begin
      $display("x%0d = 0x%8h", i, u_top.u_core.u_regfile.regs[i]);
    end
    
    $finish;
  end

endmodule