module top_rv32i_cpu (
  input  logic       clk,
  input  logic       rst_n,
  output logic [31:0] led
);
  logic        imem_req;
  logic [31:0] imem_addr, imem_rdata;
  logic        dmem_req, dmem_we;
  logic [3:0]  dmem_wmask;
  logic [31:0] dmem_addr, dmem_wdata, dmem_rdata;

  rv32i_core u_core (
    .clk       (clk),
    .rst_n     (rst_n),
    .imem_req  (imem_req),
    .imem_addr (imem_addr),
    .imem_rdata(imem_rdata),
    .dmem_req  (dmem_req),
    .dmem_we   (dmem_we),
    .dmem_wmask(dmem_wmask),
    .dmem_addr (dmem_addr),
    .dmem_wdata(dmem_wdata),
    .dmem_rdata(dmem_rdata),
    .debug_led (led)
  );

  blk_mem_rom u_rom (
    .clka(clk),
    .ena(imem_req),
    .addra(imem_addr[31:2]),
    .douta(imem_rdata)
  );

  blk_mem_ram u_ram (
    .clka(clk),
    .ena(dmem_req),
    .wea(dmem_wmask),
    .addra(dmem_addr[31:2]),
    .dina(dmem_wdata),
    .douta(dmem_rdata)
  );

endmodule
