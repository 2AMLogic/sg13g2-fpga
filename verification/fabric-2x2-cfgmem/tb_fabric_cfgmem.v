// Zero-delay gate-level load of a FABulous frame stream into the assembled 2x2
// fabric of latch-configured tiles (issue #248): the fabric_2x2.lvs.v that
// `klt lvs` matched against the assembly (layout/fabric-2x2-cfgmem/). Run it
// with verification/fabric-2x2-cfgmem.sh. Functional only: no timing.
//
// The bench is the frame source, which is not part of the layout. It reads the
// +bin file's words and, per frame record, drives each row's FrameData at the
// WEST edge (x1y1, x1y2) and the column's one-hot FrameStrobe at the SOUTH edge
// (x1y2, x2y2), holding the data across the strobe's falling edge and then
// inverting it. Nothing else reaches the other tiles: X2 gets its data and Y1
// its strobes through the assembled frame nets. +cfg is used only as an oracle,
// after the whole stream, and then the cross-tile parity test of
// verification/gatelevel/fabric_2x2_harness.vh runs unchanged (its three
// harness loopbacks and 19 forced LUT inputs are the only other stimulus).
`timescale 1ns/1ps
`define TB_NAME "tb_fabric_cfgmem"
module tb_fabric_cfgmem;
    localparam CFG_N = 158;

    reg [31:0] data_y1 = 32'b0, data_y2 = 32'b0;
    reg [19:0] strobe_x1 = 20'b0, strobe_x2 = 20'b0;

    reg [3:0] stimulus;
    wire [3:0] x1y1_n_out, x1y1_w_out, x2y1_e_out;
    wire [3:0] x1y1_e_in, x1y1_s_in, x2y1_w_in;
    wire [31:0] data_east_y1, data_east_y2;
    wire [19:0] strobe_north_x1, strobe_north_x2;

    fabric_2x2 dut (
        .x1y1_clk(1'b0), .x2y1_clk(1'b0), .x1y2_clk(1'b0), .x2y2_clk(1'b0),
        .x1y1_FrameData(data_y1), .x1y2_FrameData(data_y2),
        .x1y2_FrameStrobe(strobe_x1), .x2y2_FrameStrobe(strobe_x2),
        .x2y1_FrameData_O(data_east_y1), .x2y2_FrameData_O(data_east_y2),
        .x1y1_FrameStrobe_O(strobe_north_x1), .x2y1_FrameStrobe_O(strobe_north_x2),
        .x1y1_n_out(x1y1_n_out), .x1y1_w_out(x1y1_w_out), .x2y1_e_out(x2y1_e_out),
        .x1y1_e_in(x1y1_e_in), .x1y1_s_in(x1y1_s_in), .x2y1_w_in(x2y1_w_in));

`include "fabric_2x2_harness.vh"

    // The held configuration (the latch outputs), packed LSB first like a
    // decoded .cfg: X1Y1, X2Y1, X1Y2, X2Y2.
    wire [4*CFG_N-1:0] held = {dut.x2y2_cfg, dut.x1y2_cfg, dut.x2y1_cfg, dut.x1y1_cfg};

    integer fd, i, col, frame, frames, applied, mismatches, unknowns, failures, chain_unknowns;
    reg [31:0] word, row2, row1;
    reg [4*CFG_N-1:0] expected;
    reg [79:0] seen;
    string bin_path, cfg_path;

    task next_word(output reg [31:0] w);
        if ($fread(w, fd) != 4) $fatal(1, "truncated bitstream");
    endtask

    // One transaction: data set up, strobe high, strobe low with the data
    // still valid, then the data is taken away.
    task write_frame(input integer x, input integer f, input [31:0] d1, input [31:0] d2);
        begin
            data_y1 = d1; data_y2 = d2;
            #5 if (x == 1) strobe_x1[f] = 1'b1; else strobe_x2[f] = 1'b1;
            #5 strobe_x1 = 20'b0; strobe_x2 = 20'b0;
            #5 if (data_east_y1 !== d1 || data_east_y2 !== d2) begin
                if (!$test$plusargs("cut")) $fatal(1, "FrameData does not arrive at the east edge");
            end
            data_y1 = ~d1; data_y2 = ~d2;
            #5;
        end
    endtask

    initial begin
        if (!$value$plusargs("bin=%s", bin_path) || !$value$plusargs("cfg=%s", cfg_path))
            $fatal(1, "missing +bin or +cfg");
        // the strobes arrive at the north edge of their own column
        strobe_x1 = 20'hfffff; #5;
        if (strobe_north_x1 !== 20'hfffff || strobe_north_x2 !== 20'h00000)
            $fatal(1, "column X1 strobes do not arrive at its north edge alone");
        strobe_x1 = 20'b0; strobe_x2 = 20'hfffff; #5;
        if (strobe_north_x2 !== 20'hfffff || strobe_north_x1 !== 20'h00000)
            $fatal(1, "column X2 strobes do not arrive at its north edge alone");
        strobe_x2 = 20'b0; #5;
        // That wrote all-ones-strobe with data 0 into every latch; return them
        // to unknown, so every bit checked below was written by the stream.
        data_y1 = 32'bx; data_y2 = 32'bx;
        strobe_x1 = 20'hfffff; strobe_x2 = 20'hfffff; #5;
        strobe_x1 = 20'b0; strobe_x2 = 20'b0; #5;
        data_y1 = 32'b0; data_y2 = 32'b0;
        if (held !== {4*CFG_N{1'bx}}) $fatal(1, "the latches were not returned to unknown");

        fd = $fopen(bin_path, "rb");
        if (!fd) $fatal(1, "cannot open bitstream");
        // header: sync word and the fixed words before the first frame
        next_word(word); if (word !== 32'h00AAFF01) $fatal(1, "bad sync header");
        next_word(word); next_word(word); next_word(word);
        next_word(word); if (word !== 32'hFAB0FAB1) $fatal(1, "bad sync header");

        // records: a select word (column in bits 31..27, one-hot frame in
        // 19..0) and the two rows' data, south row (Y2) first; then desync
        frames = 0; applied = 0; seen = 80'b0;
        next_word(word);
        while (word !== 32'h00100000) begin
            col = word[31:27];
            frame = -1;
            for (i = 0; i < 20; i = i + 1) if (word[i]) frame = i;
            if (col > 3 || frame < 0 || word[19:0] !== (20'b1 << frame) || word[26:20] !== 7'b0
                || seen[20*col + frame]) $fatal(1, "bad frame-select word %h", word);
            seen[20*col + frame] = 1'b1;
            next_word(row2); next_word(row1);
            if (col == 1 || col == 2) begin
                write_frame(col, frame, row1, row2);
                applied = applied + 1;
            end else if (row1 !== 32'b0 || row2 !== 32'b0)
                $fatal(1, "data for a column with no configuration bits");
            frames = frames + 1;
            next_word(word);
        end
        if (frames != 80 || $fread(word, fd) != 0) $fatal(1, "incomplete or trailing stream");
        $fclose(fd);
        $display("stream: %0d frame records, %0d written to columns X1 and X2", frames, applied);

        fd = $fopen(cfg_path, "r");
        if (!fd || $fscanf(fd, "%h", expected) != 1 || $isunknown(expected))
            $fatal(1, "cannot read cfg");
        $fclose(fd);
        mismatches = 0; unknowns = 0;
        for (i = 0; i < 4*CFG_N; i = i + 1) begin
            if ($isunknown(held[i])) unknowns = unknowns + 1;
            else if (held[i] !== expected[i]) mismatches = mismatches + 1;
        end
        $display("config: %0d bits compared, %0d mismatches, %0d unknowns",
                 4*CFG_N, mismatches, unknowns);

        stimulus = 0;
        apply_lut_inputs;
        run_parity(failures, chain_unknowns);
        report_parity(failures, chain_unknowns);
        $finish;
    end
endmodule
`undef TB_NAME
