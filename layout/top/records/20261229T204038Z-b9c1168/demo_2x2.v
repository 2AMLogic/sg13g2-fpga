module demo_2x2 (clk, loaded, rst_n, word_valid, error, x1y1_clk, x1y1_e_in, x1y1_n_out, x1y1_s_in, x1y1_w_out, x1y2_clk, x1y2_e_in, x1y2_n_in, x1y2_s_out, x1y2_w_out, x2y1_clk, x2y1_e_out, x2y1_n_out, x2y1_s_in, x2y1_w_in, x2y2_clk, x2y2_e_out, x2y2_n_in, x2y2_s_out, x2y2_w_in);
  input clk;
  output loaded;
  input rst_n;
  input word_valid;
  output [3:0] error;
  input x1y1_clk;
  input [3:0] x1y1_e_in;
  output [3:0] x1y1_n_out;
  input [3:0] x1y1_s_in;
  output [3:0] x1y1_w_out;
  input x1y2_clk;
  input [3:0] x1y2_e_in;
  input [3:0] x1y2_n_in;
  output [3:0] x1y2_s_out;
  output [3:0] x1y2_w_out;
  input x2y1_clk;
  output [3:0] x2y1_e_out;
  output [3:0] x2y1_n_out;
  input [3:0] x2y1_s_in;
  input [3:0] x2y1_w_in;
  input x2y2_clk;
  output [3:0] x2y2_e_out;
  input [3:0] x2y2_n_in;
  output [3:0] x2y2_s_out;
  input [3:0] x2y2_w_in;
  wire [157:0] x1y1_cfg;
  wire [157:0] x2y1_cfg;
  wire [157:0] x1y2_cfg;
  wire [157:0] x2y2_cfg;
  cfg_loader u_loader (
    .clk(clk),
    .loaded(loaded),
    .rst_n(rst_n),
    .word_valid(word_valid),
    .error(error),
    .x1y1_cfg(x1y1_cfg),
    .x1y2_cfg(x1y2_cfg),
    .x2y1_cfg(x2y1_cfg),
    .x2y2_cfg(x2y2_cfg));
  fabric_2x2 u_fabric (
    .x1y1_clk(x1y1_clk),
    .x1y1_cfg(x1y1_cfg),
    .x1y1_e_in(x1y1_e_in),
    .x1y1_n_out(x1y1_n_out),
    .x1y1_s_in(x1y1_s_in),
    .x1y1_w_out(x1y1_w_out),
    .x1y2_clk(x1y2_clk),
    .x1y2_cfg(x1y2_cfg),
    .x1y2_e_in(x1y2_e_in),
    .x1y2_n_in(x1y2_n_in),
    .x1y2_s_out(x1y2_s_out),
    .x1y2_w_out(x1y2_w_out),
    .x2y1_clk(x2y1_clk),
    .x2y1_cfg(x2y1_cfg),
    .x2y1_e_out(x2y1_e_out),
    .x2y1_n_out(x2y1_n_out),
    .x2y1_s_in(x2y1_s_in),
    .x2y1_w_in(x2y1_w_in),
    .x2y2_clk(x2y2_clk),
    .x2y2_cfg(x2y2_cfg),
    .x2y2_e_out(x2y2_e_out),
    .x2y2_n_in(x2y2_n_in),
    .x2y2_s_out(x2y2_s_out),
    .x2y2_w_in(x2y2_w_in));
endmodule
