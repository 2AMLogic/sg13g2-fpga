// logic_tile_cfg_latch_qn.v -- the latch tile of logic_tile_cfg_latch.v with
// its storage written exactly as FABulous's generated LOGIC4_ConfigMem writes
// it: one config_latch instance per held bit, QN open (issue #239). New here;
// not stamped material. Kept for the measurement, not a candidate tile.
//
// klt synthesize keeps module hierarchy, so an instance of config_latch with
// QN unconnected keeps the latch behind QN: this tile maps to two latches per
// bit where logic_tile_cfg_latch.v maps to one. It exists so that figure is
// reproduced from a committed source.

`default_nettype none
`timescale 1ns/1ps

module logic4_cfg_latch_qn_store (
    input  wire [31:0]  FrameData,
    input  wire [19:0]  FrameStrobe,
    output wire [157:0] cfg
);

    genvar k;
    generate
        for (k = 0; k < 158; k = k + 1) begin : g_bit
            localparam integer Q = (k < 30) ? 4 : 3 - (k - 30) / 32;   // the frame of held bit k
            localparam integer B = (k < 30) ? k + 2 : (k - 30) % 32;     // its FrameData bit
            config_latch u_latch (
                .D  (FrameData[B]),
                .E  (FrameStrobe[Q]),
                .Q  (cfg[k]),
                .QN ()
            );
        end
    endgenerate

endmodule

module logic_tile_cfg_latch_qn (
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

    logic4_cfg_latch_qn_store u_store (
        .FrameData   (FrameData),
        .FrameStrobe (FrameStrobe),
        .cfg         (cfg)
    );

    logic_tile_routed u_tile (
        .clk   (clk),
        .cfg   (cfg),
        .n_in  (n_in),
        .e_in  (e_in),
        .s_in  (s_in),
        .w_in  (w_in),
        .n_out (n_out),
        .e_out (e_out),
        .s_out (s_out),
        .w_out (w_out)
    );

    assign FrameData_O   = FrameData;
    assign FrameStrobe_O = FrameStrobe;

endmodule

`default_nettype wire
