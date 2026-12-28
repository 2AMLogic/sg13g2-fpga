// tile_cfgmem_mutants.v -- two broken in-tile configuration stores for the
// negative controls of tb_logic_tile_cfgmem.v (issue #239). Verification
// material only; no design uses them. Each has the ports and the internal
// cfg net of the variant it corrupts, so the bench runs it unchanged, and
// each must make the bench FAIL:
//   logic_tile_cfg_latch_mut_stuck_frame   every latch enabled by FrameStrobe[0]:
//                                          a frame-select fault, so a write to
//                                          any other frame reaches nothing and
//                                          one to frame 0 reaches every frame
//   logic_tile_cfg_ff_mut_ungated          every register captures FrameData on
//                                          every edge: the strobe is ignored,
//                                          so all five frames take the last
//                                          data written to any of them
`default_nettype none
`timescale 1ns/1ps

module logic_tile_cfg_latch_mut_stuck_frame (
    input  wire        clk,
    input  wire [31:0] FrameData,
    input  wire [19:0] FrameStrobe,
    input  wire [3:0]  n_in,
    input  wire [3:0]  e_in,
    input  wire [3:0]  s_in,
    input  wire [3:0]  w_in,
    output wire [3:0]  n_out,
    output wire [3:0]  e_out,
    output wire [3:0]  s_out,
    output wire [3:0]  w_out,
    output wire [31:0] FrameData_O,
    output wire [19:0] FrameStrobe_O
);
    wire [157:0] cfg;
    genvar k;
    generate
        for (k = 0; k < 158; k = k + 1) begin : g_bit
            localparam integer Q = (k < 30) ? 4 : 3 - (k - 30) / 32;   // the frame of held bit k
            localparam integer B = (k < 30) ? k + 2 : (k - 30) % 32;     // its FrameData bit
            config_latch u_latch (.D(FrameData[B]), .E(FrameStrobe[0]), .Q(cfg[k]), .QN());   // the fault: frame 0's strobe for every bit
        end
    endgenerate
    logic_tile_routed u_tile (.clk(clk), .cfg(cfg), .n_in(n_in), .e_in(e_in), .s_in(s_in), .w_in(w_in),
                              .n_out(n_out), .e_out(e_out), .s_out(s_out), .w_out(w_out));
    assign FrameData_O   = FrameData;
    assign FrameStrobe_O = FrameStrobe;
endmodule

module logic_tile_cfg_ff_mut_ungated (
    input  wire        clk,
    input  wire        rst_n,
    input  wire [31:0] FrameData,
    input  wire [19:0] FrameStrobe,
    input  wire [3:0]  n_in,
    input  wire [3:0]  e_in,
    input  wire [3:0]  s_in,
    input  wire [3:0]  w_in,
    output wire [3:0]  n_out,
    output wire [3:0]  e_out,
    output wire [3:0]  s_out,
    output wire [3:0]  w_out,
    output wire [31:0] FrameData_O,
    output wire [19:0] FrameStrobe_O
);
    wire [157:0] cfg;
    genvar k;
    generate
        for (k = 0; k < 158; k = k + 1) begin : g_bit
            localparam integer Q = (k < 30) ? 4 : 3 - (k - 30) / 32;   // the frame of held bit k
            localparam integer B = (k < 30) ? k + 2 : (k - 30) % 32;     // its FrameData bit
            reg q;
            always @(posedge clk or negedge rst_n) begin
                if (!rst_n) q <= 1'b0;
                else        q <= FrameData[B];              // the fault: no strobe
            end
            assign cfg[k] = q;
        end
    endgenerate
    logic_tile_routed u_tile (.clk(clk), .cfg(cfg), .n_in(n_in), .e_in(e_in), .s_in(s_in), .w_in(w_in),
                              .n_out(n_out), .e_out(e_out), .s_out(s_out), .w_out(w_out));
    assign FrameData_O   = FrameData;
    assign FrameStrobe_O = FrameStrobe;
endmodule

`default_nettype wire
