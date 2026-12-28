// logic_tile_cfg_latch.v -- experimental LOGIC4 tile that holds its own 158
// configuration bits in FABulous frame latches (issue #239). New here; not
// stamped material, and nothing here changes the stamped tile or ADR-0006.
//
// The stamped logic_tile_routed exposes its configuration as the raw port
// cfg[157:0] and stores nothing. This wrapper closes that port inside the
// tile: the 158 bits are the Q of 158 transparent-high latches, the
// config_latch of the stamped Fabric/models_pack.v that the generated
// LOGIC4_ConfigMem instantiates, each enabled by its frame's FrameStrobe bit
// and fed by its frame's FrameData bit. The tile logic is the stamped module,
// instantiated as it is and driven from the held bits. The store writes the
// latch of each bit out itself rather than instantiating config_latch, whose
// second output QN no tile reads: klt synthesize keeps module hierarchy, so
// an instance of config_latch with QN open keeps a second latch per bit.
//
// Mapping: klt synthesize's dfflibmap maps flip-flops only; the request's
// latch_map names the library latch for the inferred $_DLATCH_P_ (SG13G2:
// sg13g2_dlhq_1, transparent while GATE is high, no reset).
//
// Frame-to-bit map (verification/bitstream-2x2/logic4_configmem.map, the same
// 158 rows for every tile; verification/bitstream/logic4_configmem.map for the
// single-tile harness): held bit k sits at map position 32q + b, frame q and
// FrameData bit b, as rtl/fabric-2x2/logic4_cfg_regs.v reads it too:
// cfg[29:0] is frame 4 bits 31..2 and cfg[157:30] is frames 3, 2, 1, 0 in
// that order, each whole, so cfg[157:0] = {f0, f1, f2, f3, f4[31:2]}. Frame 4
// bits 0 and 1 and frames 5..19 hold no bit, and no latch is enabled by them.
//
// Interface, as FABulous generates it for a tile: FrameData enters from the
// west and FrameStrobe from the south; both leave again as FrameData_O and
// FrameStrobe_O for the next tile of the row and the column (the generated
// tile buffers them through my_buf, a wire). clk is the tile's own clock, for
// the BEL flip-flops only: the storage has no clock and no reset, and its
// bits are defined once a frame has been written to them.

`default_nettype none
`timescale 1ns/1ps

module logic4_cfg_latch_store (
    input  wire [31:0]  FrameData,
    input  wire [19:0]  FrameStrobe,
    output wire [157:0] cfg
);

    genvar k;
    generate
        for (k = 0; k < 158; k = k + 1) begin : g_bit
            localparam integer Q = (k < 30) ? 4 : 3 - (k - 30) / 32;   // the frame of held bit k
            localparam integer B = (k < 30) ? k + 2 : (k - 30) % 32;     // its FrameData bit
            reg q;
            // config_latch of the stamped Fabric/models_pack.v, transparent while
            // E is high: the same always block, with its QN left out
            always @(*) if (FrameStrobe[Q]) q = FrameData[B];
            assign cfg[k] = q;
        end
    endgenerate

endmodule

module logic_tile_cfg_latch (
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

    logic4_cfg_latch_store u_store (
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
