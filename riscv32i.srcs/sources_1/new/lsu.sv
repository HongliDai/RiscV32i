  import rv32i_pkg::*;

module lsu (
  input  mem_load_e   mem_load,
  input  mem_store_e  mem_store,
  input  logic [31:0] addr,
  input  logic [31:0] store_data,
  input  logic [31:0] mem_rdata,
  output logic [3:0]  mem_wmask,
  output logic [31:0] mem_wdata,
  output logic [31:0] load_data
);
  logic [1:0] aofs;
  logic [7:0]  b0, b1, b2, b3;
  logic [15:0] h0, h1;
  assign aofs = addr[1:0];
  assign b0 = mem_rdata[7:0];
  assign b1 = mem_rdata[15:8];
  assign b2 = mem_rdata[23:16];
  assign b3 = mem_rdata[31:24];
  assign h0 = mem_rdata[15:0];
  assign h1 = mem_rdata[31:16];

  always_comb begin
    mem_wmask = 4'b0000;
    mem_wdata = 32'b0;
    unique case (mem_store)
      MEMW_SB: begin
        mem_wdata = {4{store_data[7:0]}};
        unique case (aofs)
          2'd0: mem_wmask = 4'b0001;
          2'd1: mem_wmask = 4'b0010;
          2'd2: mem_wmask = 4'b0100;
          2'd3: mem_wmask = 4'b1000;
        endcase
      end
      MEMW_SH: begin
        mem_wdata = {2{store_data[15:0]}};
        mem_wmask = aofs[1] ? 4'b1100 : 4'b0011;
      end
      MEMW_SW: begin
        mem_wdata = store_data;
        mem_wmask = 4'b1111;
      end
      default: begin
        mem_wdata = 32'b0;
        mem_wmask = 4'b0000;
      end
    endcase
  end

  always_comb begin
    load_data = 32'b0;
    unique case (mem_load)
      MEM_LB: begin
        unique case (aofs)
          2'd0: load_data = {{24{b0[7]}}, b0};
          2'd1: load_data = {{24{b1[7]}}, b1};
          2'd2: load_data = {{24{b2[7]}}, b2};
          2'd3: load_data = {{24{b3[7]}}, b3};
        endcase
      end
      MEM_LBU: begin
        unique case (aofs)
          2'd0: load_data = {24'b0, b0};
          2'd1: load_data = {24'b0, b1};
          2'd2: load_data = {24'b0, b2};
          2'd3: load_data = {24'b0, b3};
        endcase
      end
      MEM_LH:  load_data = aofs[1] ? {{16{h1[15]}}, h1} : {{16{h0[15]}}, h0};
      MEM_LHU: load_data = aofs[1] ? {16'b0, h1} : {16'b0, h0};
      MEM_LW:  load_data = mem_rdata;
      default: load_data = 32'b0;
    endcase
  end
endmodule