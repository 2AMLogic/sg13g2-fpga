// cfg_loader.v -- frame-stream configuration loader for the assembled 2x2
// fabric (issue #229). New here; not stamped material.
//
// The routed tile exposes its 158 configuration bits as the raw port cfg, and
// nothing in it stores them (ADR-0006), so the assembled fabric has 632 cfg
// bits and no path from a FABulous bitstream to them other than driving the
// ports. This module sits outside the tiles: it takes the frame stream one
// 32-bit big-endian word per transfer strobe, interprets the frames, and holds
// the 632 bits on the four cfg buses until the next reset. It is the one piece
// of configuration hardware in this repository; verification/
// fabric-2x2-loader.sh maps it onto sg13g2_stdcell and records its area.
//
// Wire format, as the vendored parser (verification/common/sim/
// bitstream_parse.vh) and the committed 2x2 fixtures read it:
//   * the 5-word sync header 00AAFF01 00000001 00000000 00000000 FAB0FAB1,
//     found anywhere in the word stream;
//   * then, per frame, one select word {col[4:0], 6'b0, 1'b0, frame[19:0]}:
//     one column of the 4-wide grid, border columns included, and a one-hot
//     frame within it, followed by one data word per interior row, Y
//     descending (Y2 then Y1);
//   * the desync word 0010_0000.
//
// Frame-to-bit map. A LOGIC4 tile holds frames 0..4 of its column, and
// verification/bitstream-2x2/logic4_configmem.map says the same thing for
// every tile: cfg bit k of frame q is map position 32q + k, counted from the
// top. So tile cfg[157:0] is {f0, f1, f2, f3, f4[31:2]}; frames 5..19 carry no
// configuration bits and are not stored, and neither is border-column data.
// The map lives in logic4_cfg_regs (rtl/fabric-2x2/), instantiated once per
// tile.
//
// Protocol checks, each a sticky error bit: a malformed select or desync word
// (reserved bits set, column outside the grid, frame not one-hot), a frame
// selected twice, a frame set other than all 80 frames at desync, and a word
// after desync. On an error the stream is abandoned: nothing more is written
// and loaded stays low. loaded is high from a clean desync until reset, with
// the configuration held and writes idle.

`default_nettype none
`timescale 1ns/1ps

module cfg_loader (
    input  wire         clk,
    input  wire         rst_n,
    input  wire [31:0]  word,
    input  wire         word_valid,   // transfer strobe: word is taken this cycle
    output wire [157:0] x1y1_cfg,
    output wire [157:0] x2y1_cfg,
    output wire [157:0] x1y2_cfg,
    output wire [157:0] x2y2_cfg,
    output wire         loaded,
    output wire [3:0]   error
);

    localparam [159:0] SYNC   = 160'h00AAFF01000000010000000000000000FAB0FAB1;
    localparam [31:0]  DESYNC = 32'h0010_0000;
    localparam integer NFR     = 20;   // frames per column (frame select width)
    localparam integer NCOL    = 4;    // grid width: CAP_W, X1, X2, CAP_E
    localparam integer NDW     = 2;    // data words per frame: Y2, then Y1
    localparam integer NFRAMES = NCOL * NFR;            // select words in a complete stream
    localparam integer RESW    = 7;                     // select-word bits 26..20: reserved, then the desync bit

    localparam [2:0] ST_SYNC = 3'd0, ST_SELECT = 3'd1, ST_DATA = 3'd2,
                     ST_DONE = 3'd3, ST_ERROR = 3'd4;
    localparam [3:0] ERR_MALFORMED  = 4'b0001,
                     ERR_DUPLICATE  = 4'b0010,
                     ERR_INCOMPLETE = 4'b0100,
                     ERR_TRAILING   = 4'b1000;

    reg [2:0]         state;
    reg [127:0]       sync_sr;        // the four words before the current one
    reg [4:0]         col;
    reg [4:0]         fs;             // stored-frame select: frame bits 4..0 of the select word
    reg [NFRAMES-1:0] seen;
    reg [6:0]         nsel;           // frames selected so far: 0..NFRAMES
    reg [3:0]         error_q;
    reg [NDW-2:0]     row_c;
    integer i;

    // ------------------------------------------------------------ sync header
    wire sync_hit = {sync_sr, word} == SYNC;

    // ------------------------------------------------------------ select word
    wire [4:0]     w_col = word[31:27];
    wire [NFR-1:0] w_fs  = word[NFR-1:0];
    wire w_desync_marker  = word[NFR];
    wire w_col_ok         = w_col < NCOL;
    wire w_fs_onehot      = w_fs != 0 && (w_fs & (w_fs - 1'b1)) == 0;
    wire select_ok        = word[NFR+RESW-1:NFR] == {RESW{1'b0}} && w_col_ok && w_fs_onehot;

    reg dup;
    always @(*) begin
        dup = 1'b0;
        for (i = 0; i < NFRAMES; i = i + 1)
            if (w_col == i / NFR) dup = dup | (seen[i] & w_fs[i % NFR]);
    end

    wire accept_select = (state == ST_SELECT) && word_valid && select_ok && !dup;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) seen <= {NFRAMES{1'b0}};
        else if (accept_select)
            for (i = 0; i < NFRAMES; i = i + 1)
                if (w_col == i / NFR) seen[i] <= seen[i] | w_fs[i % NFR];
    end

    // ------------------------------------------------------------- data words
    // A data word's tile: the latched select word's column, and the row
    // counted down from Y2. Only frames a tile stores are written.
    wire in_data = (state == ST_DATA) && word_valid;
    wire wr_x1y1 = in_data && col == 1        && row_c == NDW - 1;
    wire wr_x1y2 = in_data && col == 1        && row_c == 0;
    wire wr_x2y1 = in_data && col == NCOL - 2 && row_c == NDW - 1;
    wire wr_x2y2 = in_data && col == NCOL - 2 && row_c == 0;

    logic4_cfg_regs u_x1y1 (.clk(clk), .rst_n(rst_n), .wr_frame(fs & {5{wr_x1y1}}),
                            .wr_data(word), .cfg(x1y1_cfg));
    logic4_cfg_regs u_x2y1 (.clk(clk), .rst_n(rst_n), .wr_frame(fs & {5{wr_x2y1}}),
                            .wr_data(word), .cfg(x2y1_cfg));
    logic4_cfg_regs u_x1y2 (.clk(clk), .rst_n(rst_n), .wr_frame(fs & {5{wr_x1y2}}),
                            .wr_data(word), .cfg(x1y2_cfg));
    logic4_cfg_regs u_x2y2 (.clk(clk), .rst_n(rst_n), .wr_frame(fs & {5{wr_x2y2}}),
                            .wr_data(word), .cfg(x2y2_cfg));

    // ------------------------------------------------------------- the sequence
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= ST_SYNC; sync_sr <= 128'd0; col <= 5'd0; fs <= 5'd0;
            nsel <= 7'd0; error_q <= 4'd0; row_c <= 1'b0;
        end else case (state)
            ST_SYNC: if (word_valid) begin
                sync_sr <= {sync_sr[95:0], word};
                if (sync_hit) state <= ST_SELECT;
            end
            ST_SELECT: if (word_valid) begin
                if (w_desync_marker) begin
                    if (word != DESYNC)        begin state <= ST_ERROR; error_q <= error_q | ERR_MALFORMED; end
                    else if (nsel != NFRAMES)  begin state <= ST_ERROR; error_q <= error_q | ERR_INCOMPLETE; end
                    else                        state <= ST_DONE;
                end else if (!select_ok)       begin state <= ST_ERROR; error_q <= error_q | ERR_MALFORMED; end
                else if (dup)                  begin state <= ST_ERROR; error_q <= error_q | ERR_DUPLICATE; end
                else begin
                    col <= w_col; fs <= w_fs[4:0]; nsel <= nsel + 1'b1; row_c <= 1'b0;
                    state <= ST_DATA;
                end
            end
            ST_DATA: if (word_valid) begin
                if (row_c == NDW - 1) state <= ST_SELECT;
                else row_c <= row_c + 1'b1;
            end
            ST_DONE: if (word_valid)           begin state <= ST_ERROR; error_q <= error_q | ERR_TRAILING; end
            ST_ERROR: ;   // abandoned until reset
            default: state <= ST_ERROR;
        endcase
    end

    assign loaded = state == ST_DONE;
    assign error  = error_q;

endmodule

`default_nettype wire
