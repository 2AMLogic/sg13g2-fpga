// tb_logic_tile_cfgmem.v -- frame transactions into an experimental LOGIC4
// tile that holds its own configuration bits (issue #239), against the
// committed map and the stamped tile. RTL level, no timing.
//
// The DUT is named by the macro DUT (iverilog -DDUT=<module>):
//   logic_tile_cfg_latch (default) or logic_tile_cfg_ff (with -DDUT_FF, which
//   gives the DUT the rst_n port and makes the write tasks capture on clk
//   edges). A mutant store is run the same way and must FAIL.
//
// What is checked, every check comparing all 158 held bits (the DUT's
// internal cfg net, 4-state) with a model built from the committed
// verification/bitstream-2x2/logic4_configmem.map (+map=, tile X1Y1), and
// the frame pass-through outputs with the frame inputs:
//   * every frame written with ones, a walking one and a walking zero;
//   * the unused positions: frames 5..19 strobed with changed FrameData while
//     the tile is configured leave all 158 bits where they were, and frame 4
//     bits 0 and 1 reach nothing;
//   * a write to a used frame changes that frame's bits and no other's;
//   * the storage rule of the variant: for the latch, the data-valid rule
//     through the strobe window (transparent while the strobe is high, the
//     value at the fall is held, nothing after); for the flip-flop, the
//     capture rule (rising edge under the strobe, the last edge wins, no
//     edge no write);
//   * 2000 random frame writes;
//   * the committed single-tile streams (+vec=, from configmem_frames.py on
//     verification/bitstream): the 158 held bits equal the recorded .cfg of
//     each stream, and the tile logic they configure behaves as the stamped
//     logic_tile_routed does with that vector on its cfg port, under random
//     track inputs and clocks.
//
// Output contract: one terminal summary line,
//   PASS: tb_logic_tile_cfgmem (<dut>, N checks, 0 failures)
//   FAIL: tb_logic_tile_cfgmem (<dut>, N checks, M failures)
`timescale 1ns/1ps

`ifndef DUT
`define DUT logic_tile_cfg_latch
`endif
// The DUT's name as a string, for the verdict lines.
`define DUT_NAME_STR `"`DUT`"
localparam DUT_NAME = `DUT_NAME_STR;

module tb;
    localparam integer NB = 158, NF = 20, FB = 32;
    localparam integer TX = 1, TY = 1;          // the tile of the 2x2 map read: X1Y1
    localparam integer NRANDOM = 2000, NDIFF = 64;

    reg         clk = 0;
    reg         rst_n = 0;
    reg  [31:0] FrameData = 0;
    reg  [19:0] FrameStrobe = 0;
    reg  [3:0]  tin [0:3];
    wire [3:0]  tout [0:3];
    wire [3:0]  rout [0:3];
    wire [31:0] fdo;
    wire [19:0] fso;

    always #5 clk = ~clk;

`ifdef DUT_FF
    `DUT dut (
        .clk(clk), .rst_n(rst_n),
`else
    `DUT dut (
        .clk(clk),
`endif
        .FrameData(FrameData), .FrameStrobe(FrameStrobe),
        .n_in(tin[0]), .e_in(tin[1]), .s_in(tin[2]), .w_in(tin[3]),
        .n_out(tout[0]), .e_out(tout[1]), .s_out(tout[2]), .w_out(tout[3]),
        .FrameData_O(fdo), .FrameStrobe_O(fso)
    );

    wire [157:0] held = dut.cfg;

    // The model the DUT is compared with: the map's position of each held
    // bit, and the configuration the frame writes have left.
    integer pos [0:NB-1];
    reg [157:0] exp;
    logic_tile_routed u_ref (
        .clk(clk), .cfg(exp),
        .n_in(tin[0]), .e_in(tin[1]), .s_in(tin[2]), .w_in(tin[3]),
        .n_out(rout[0]), .e_out(rout[1]), .s_out(rout[2]), .w_out(rout[3])
    );

    integer checks = 0, fails = 0, diff_checks = 0;
    integer fh, i, f, k, n, c, r, cb, p, base, ntile, llen;
    integer seed = 32'h239_c0de;
    reg [7:0]   ch;
    reg [8*256-1:0] line, mapf, vecf;
    reg [159:0] want;
    reg [8*128-1:0] name, cur;
    integer ntok, nstream, nrec;

    task check(input [255:0] what);
        begin
            checks = checks + 1;
            if (held !== exp || fdo !== FrameData || fso !== FrameStrobe) begin
                fails = fails + 1;
                if (fails < 10)
                    $display("FAIL %0s: held %h expected %h (pass-through data %b strobe %b)",
                             what, held, exp, fdo === FrameData, fso === FrameStrobe);
            end
        end
    endtask

    // The tile logic under the held bits against the stamped tile under the
    // model: NDIFF random track vectors, a clock between them.
    task tile_diff(input [255:0] what);
        integer v, d;
        begin
            for (v = 0; v < NDIFF; v = v + 1) begin
                @(negedge clk);
                for (d = 0; d < 4; d = d + 1) tin[d] = $random(seed);
                #1;
                diff_checks = diff_checks + 1;
                if (tout[0] !== rout[0] || tout[1] !== rout[1] ||
                    tout[2] !== rout[2] || tout[3] !== rout[3]) begin
                    fails = fails + 1;
                    if (fails < 10)
                        $display("FAIL %0s: tile outputs %b%b%b%b, stamped tile %b%b%b%b (vector %0d)", what,
                                 tout[0], tout[1], tout[2], tout[3], rout[0], rout[1], rout[2], rout[3], v);
                end
            end
            for (d = 0; d < 4; d = d + 1) tin[d] = 4'h0;
        end
    endtask

    task model_write(input integer fr, input [31:0] data);
        begin
            for (k = 0; k < NB; k = k + 1)
                if (pos[k] / FB == fr) exp[k] = data[pos[k] % FB];
        end
    endtask

    // A legal frame write: data, the one-hot strobe of its frame, the strobe
    // released, then FrameData scrambled before anything is compared. Latch:
    // the bits take the data at the fall of the strobe. Flip-flop: at the
    // rising edge under the strobe.
    task write(input integer fr, input [31:0] data);
        begin
`ifdef DUT_FF
            @(negedge clk);
            FrameData = data; FrameStrobe = {NF{1'b0}}; FrameStrobe[fr] = 1'b1;
            @(posedge clk); #1;
            FrameStrobe = {NF{1'b0}};
            @(negedge clk);
`else
            FrameData = data; #1;
            FrameStrobe = {NF{1'b0}}; FrameStrobe[fr] = 1'b1; #1;
            FrameStrobe = {NF{1'b0}}; #1;
`endif
            model_write(fr, data);
            FrameData = ~data ^ 32'h5a5a_a5a5; #1;
        end
    endtask

    // FrameData changed and a frame strobed, without a model update: what
    // the unused frames get. The strobe spans a clock edge in either DUT.
    task strobe_only(input integer fr, input [31:0] data);
        begin
            @(negedge clk);
            FrameData = data; #1;
            FrameStrobe = {NF{1'b0}}; FrameStrobe[fr] = 1'b1;
            @(posedge clk); #1;
            FrameStrobe = {NF{1'b0}};
            @(negedge clk); #1;
        end
    endtask

    task zero_all;
        begin
            for (f = 0; f < NF; f = f + 1) write(f, 32'h0);
        end
    endtask

    task reset_all;
        begin
            rst_n = 0; FrameData = 0; FrameStrobe = 0;
            for (i = 0; i < 4; i = i + 1) tin[i] = 4'h0;
            exp = {NB{1'b0}};
            repeat (3) @(negedge clk);
            rst_n = 1;
`ifdef DUT_FF
            @(negedge clk);
            check("reset clears every bit");
`endif
        end
    endtask

    initial begin
        if (!$value$plusargs("map=%s", mapf) || !$value$plusargs("vec=%s", vecf)) begin
            $display("ERROR: tb_logic_tile_cfgmem setup: need +map= and +vec="); $finish;
        end
        for (k = 0; k < NB; k = k + 1) pos[k] = -1;

        // ---- the map: tile X1Y1's rows, every held bit exactly once
        fh = $fopen(mapf, "r");
        if (fh == 0) begin $display("ERROR: tb_logic_tile_cfgmem setup: cannot open map %0s", mapf); $finish; end
        base = -1; ntile = 0; n = 0;
        while (!$feof(fh)) begin
            ntok = $fscanf(fh, "%d %d %d %d", c, r, cb, p);
            if (ntok <= 0) begin
                // the read that reaches the end of the file (Icarus sets $feof only after it)
            end else begin
                if (ntok != 4) begin
                    $display("ERROR: tb_logic_tile_cfgmem setup: map %0s row %0d is not <col> <row> <bit> <position>", mapf, n + 1); $finish;
                end
                n = n + 1;
                if (c == TX && r == TY) begin
                    if (base < 0) base = cb;
                    if (cb - base < 0 || cb - base >= NB || pos[cb - base] >= 0) begin
                        $display("ERROR: tb_logic_tile_cfgmem setup: map %0s: tile X%0dY%0d names bit %0d twice or out of range", mapf, TX, TY, cb); $finish;
                    end
                    pos[cb - base] = p; ntile = ntile + 1;
                end
            end
        end
        $fclose(fh);
        if (ntile != NB) begin
            $display("ERROR: tb_logic_tile_cfgmem setup: map %0s has %0d rows for tile X%0dY%0d, expected %0d", mapf, ntile, TX, TY, NB); $finish;
        end
        $display("map: %0d rows, tile X%0dY%0d bits %0d..%0d (cfg[0] at frame %0d bit %0d, cfg[%0d] at frame %0d bit %0d)",
                 n, TX, TY, base, base + NB - 1, pos[0] / FB, pos[0] % FB, NB - 1, pos[NB-1] / FB, pos[NB-1] % FB);
        for (k = 0; k < NB; k = k + 1)
            if (pos[k] < 0 || pos[k] >= NF * FB) begin
                $display("ERROR: tb_logic_tile_cfgmem setup: map %0s: cfg[%0d] has no position, or one beyond frame %0d", mapf, k, NF - 1); $finish;
            end
        for (k = 0; k < NB; k = k + 1)
            for (i = 0; i < k; i = i + 1)
                if (pos[k] == pos[i]) begin
                    $display("ERROR: tb_logic_tile_cfgmem setup: map %0s: cfg[%0d] and cfg[%0d] share position %0d", mapf, k, i, pos[k]); $finish;
                end

        reset_all;
        // Latches have no reset: every frame written to zero first, so no bit
        // is unknown from here on.
        zero_all;
        check("init");

        // ---- 1. ones, walking one, walking zero on every frame
        for (f = 0; f < NF; f = f + 1) begin
            write(f, 32'hffff_ffff); check("ones");
            for (i = 0; i < FB; i = i + 1) begin
                write(f, 32'h1 << i);    check("walk1");
                write(f, ~(32'h1 << i)); check("walk0");
            end
        end

        // ---- 2. a known configuration in the five used frames
        write(0, 32'h0f0f_3c3c); write(1, 32'haaaa_5555); write(2, 32'h1234_5678);
        write(3, 32'h8000_0001); write(4, 32'hdead_beef);
        check("configured");

        // ---- 3. FrameData changed, an unused frame strobed: all 158 hold
        for (f = 5; f < NF; f = f + 1) begin
            strobe_only(f, ~32'h0f0f_3c3c); check("unused-frame-holds");
        end
        // frame 4's bits 0 and 1 carry nothing: only bits 31..2 are written
        write(4, 32'hffff_ffff); write(4, 32'h0000_0003); check("frame4-low-bits-unused");
        write(4, 32'hdead_beef); check("frame4-restored");

        // ---- 4. a write to a used frame leaves the other four frames alone
        for (f = 0; f < 5; f = f + 1) begin
            write(f, ~(f * 32'h1111_1111)); check("write-used-preserves-others");
        end

        // ---- 5. the storage rule of this variant
`ifdef DUT_FF
        // Flip-flop capture rule: a rising edge of clk under the strobe.
        @(negedge clk);
        FrameData = 32'ha5a5_0000; FrameStrobe = 20'h4; #1;
        check("ff strobe-without-edge");
        @(posedge clk); #1;
        model_write(2, 32'ha5a5_0000); check("ff capture-at-edge");
        FrameData = 32'h0000_5a5a; #1;
        check("ff data-change-without-edge");
        @(posedge clk); #1;
        model_write(2, 32'h0000_5a5a); check("ff last-edge-wins");
        FrameStrobe = 0; @(negedge clk);
        FrameData = 32'hffff_ffff;
        @(posedge clk); #1;
        check("ff strobe-low-holds");
        @(posedge clk); #1;
        FrameData = 32'h1111_1111; FrameStrobe = 20'h4; #1; FrameStrobe = 0; #1;
        @(posedge clk); #1;
        check("ff strobe-pulse-without-edge");
        @(negedge clk); FrameData = 0; #1;
`else
        // Latch data-valid rule: transparent while the strobe is high, so
        // FrameData must be valid until the strobe falls and is free after.
        FrameData = 32'ha5a5_0000; #1;
        check("latch data-without-strobe");
        FrameStrobe = 20'h4; #1;
        model_write(2, 32'ha5a5_0000); check("latch transparent-at-rise");
        FrameData = 32'h0000_5a5a; #1;
        model_write(2, 32'h0000_5a5a); check("latch transparent-follows-data");
        FrameData = 32'h1234_5678; #1;
        model_write(2, 32'h1234_5678); check("latch last-data-before-fall");
        FrameStrobe = 0; #1;
        check("latch holds-at-fall");
        FrameData = 32'hffff_ffff; #1;
        check("latch data-after-fall-holds");
        FrameData = 0; #1;
`endif
        tile_diff("configured-rules");

        // ---- 6. random frame writes against the map model
        for (i = 0; i < NRANDOM; i = i + 1) begin
            write($unsigned($random(seed)) % NF, $random(seed)); check("random");
        end
        tile_diff("configured-random");

        // ---- 7. the committed single-tile streams, frame by frame
        fh = $fopen(vecf, "r");
        if (fh == 0) begin $display("ERROR: tb_logic_tile_cfgmem setup: cannot open vectors %0s", vecf); $finish; end
        nstream = 0; nrec = 0; cur = 0;
        while (!$feof(fh)) begin
            line = 0;
            llen = $fgets(line, fh);
            if (llen == 0) continue;
            ch = line[8*(llen-1) +: 8];            // $fgets packs right-justified, '\n' included in llen
            if (ch == "S") begin
                if (nstream > 0) stream_done;
                ntok = $sscanf(line, "S %h %s", want, name);
                if (ntok != 2) begin $display("ERROR: tb_logic_tile_cfgmem setup: bad S record in %0s", vecf); $finish; end
                cur = name; nstream = nstream + 1; nrec = 0;
                reset_all;
                zero_all;
            end else if (ch == "F") begin
                ntok = $sscanf(line, "F %d %h", f, FrameData);
                if (ntok != 2 || f < 0 || f >= NF) begin $display("ERROR: tb_logic_tile_cfgmem setup: bad F record in %0s", vecf); $finish; end
                write(f, FrameData); check("stream-write"); nrec = nrec + 1;
            end
        end
        $fclose(fh);
        if (nstream > 0) stream_done;
        if (nstream < 2) begin
            $display("ERROR: tb_logic_tile_cfgmem setup: %0d streams in %0s, expected at least 2", nstream, vecf); $finish;
        end

        $display("tile-logic checks: %0d track vectors against the stamped tile, counted in the failures", diff_checks);
        if (fails == 0)
            $display("PASS: tb_logic_tile_cfgmem (%0s, %0d checks, 0 failures)", DUT_NAME, checks);
        else
            $display("FAIL: tb_logic_tile_cfgmem (%0s, %0d checks, %0d failures)", DUT_NAME, checks, fails);
        $finish;
    end

    // The last stream's verdict: the map model equals the recorded cfg (the
    // fixture is consistent with the map), the held bits equal the model, and
    // the tile logic under them is the stamped tile's under the model.
    task stream_done;
        begin
            checks = checks + 1;
            if (exp !== want[NB-1:0]) begin
                fails = fails + 1;
                $display("FAIL stream %0s: the map model of the replayed frames %h is not the recorded cfg %h", cur, exp, want[NB-1:0]);
            end
            check("stream-final");
            $display("stream %0s: %0d frame records, held bits %s the recorded cfg", cur, nrec,
                     (held === want[NB-1:0]) ? "equal" : "DIFFER from");
            tile_diff("stream-tile");
        end
    endtask

    initial begin
        #10_000_000;
        $display("FAIL: tb_logic_tile_cfgmem (%0s, timeout)", DUT_NAME); $finish;
    end
endmodule
