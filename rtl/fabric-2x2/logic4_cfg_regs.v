// logic4_cfg_regs.v -- the configuration storage of one LOGIC4 tile as the
// loader writes it (issue #229). New here; not stamped material.
//
// The FABulous frame-to-bit map of the 2x2 fabric
// (verification/bitstream-2x2/logic4_configmem.map, identical for every
// tile): tile cfg bit k of frame q is map position 32q + k, counted from the
// top of the 158-bit vector. So the tile's cfg[157:0] is {f0, f1, f2, f3,
// f4[31:2]} for its column and row -- five frame registers of 32 bits, the
// last contributing its top 30 bits.
//
// A write sets the whole slice of one frame register. Frames 5..19 of the
// stream carry no configuration bits and never reach this module; the two
// low bits of a frame-4 word are not configuration bits and are dropped.
// The reset is async and active-low because every flip-flop sg13g2_stdcell
// offers without dont_use is (the smallest, sg13g2_dfrbpq_1, is what this
// maps to, with no enable, so each bit also needs its write mux); it clears
// every bit.

`default_nettype none
`timescale 1ns/1ps

module logic4_cfg_regs (
    input  wire        clk,
    input  wire        rst_n,
    input  wire [4:0]  wr_frame,   // one-hot frame register select; 0 holds
    input  wire [31:0] wr_data,
    output wire [157:0] cfg
);

    localparam integer NFR_CFG = 5;    // frame registers
    localparam integer TAIL    = 30;   // bits the last one contributes

    reg [157:0] cfg_q;
    assign cfg = cfg_q;

    integer k;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) cfg_q <= 158'd0;
        else begin
            for (k = 0; k < NFR_CFG - 1; k = k + 1)
                if (wr_frame[k]) cfg_q[157-32*k -: 32] <= wr_data;
            if (wr_frame[NFR_CFG-1]) cfg_q[TAIL-1:0] <= wr_data[31 -: TAIL];
        end
    end

endmodule

`default_nettype wire
