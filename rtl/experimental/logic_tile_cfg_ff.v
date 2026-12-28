// logic_tile_cfg_ff.v -- experimental LOGIC4 tile that holds its own 158
// configuration bits in flip-flops behind the FABulous frame interface
// (issue #239). New here; not stamped material, and nothing here changes the
// stamped tile or ADR-0006.
//
// The same wrapper as logic_tile_cfg_latch.v -- the stamped logic_tile_routed
// driven from bits held inside the tile, the same frame-to-bit map -- with the
// other storage option: one flip-flop per held bit that captures its frame's
// FrameData bit on a rising edge of clk while its frame's FrameStrobe bit is
// high. A strobe held high over several edges lets the last of them win; a
// strobe that contains no rising edge writes nothing. FrameStrobe is not a
// clock: it is the write enable of the 158 registers, and clk is the tile's.
//
// The reset is async and active-low, as rtl/fabric-2x2/logic4_cfg_regs.v (the
// external loader's per-tile storage) has it, so the two map to the same
// cells: every flip-flop sg13g2_stdcell offers without dont_use is reset that
// way and none has an enable, so each bit is a flip-flop and a write mux. It
// costs the tile one port, rst_n, that the stamped tile does not have.

`default_nettype none
`timescale 1ns/1ps

module logic4_cfg_ff_store (
    input  wire        clk,
    input  wire        rst_n,
    input  wire [31:0] FrameData,
    input  wire [19:0] FrameStrobe,
    output wire [157:0] cfg
);

    genvar k;
    generate
        for (k = 0; k < 158; k = k + 1) begin : g_bit
            localparam integer Q = (k < 30) ? 4 : 3 - (k - 30) / 32;   // the frame of held bit k
            localparam integer B = (k < 30) ? k + 2 : (k - 30) % 32;     // its FrameData bit
            reg q;
            always @(posedge clk or negedge rst_n) begin
                if (!rst_n)                  q <= 1'b0;
                else if (FrameStrobe[Q])          q <= FrameData[B];
            end
            assign cfg[k] = q;
        end
    endgenerate

endmodule

module logic_tile_cfg_ff (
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

    logic4_cfg_ff_store u_store (
        .clk         (clk),
        .rst_n       (rst_n),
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
