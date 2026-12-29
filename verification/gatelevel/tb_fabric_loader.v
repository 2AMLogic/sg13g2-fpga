// Gate-level load of a FABulous frame stream into the assembled 2x2 fabric
// through cfg_loader (issue #229): rtl/fabric-2x2/cfg_loader.v as klt
// synthesize mapped it onto sg13g2_stdcell, wired to the LVS-matched
// fabric_2x2.lvs.v of issue #219 (layout/fabric-2x2/records/20261224-d445c14).
// Run it with verification/fabric-2x2-loader.sh, which synthesizes the loader
// and checks the fabric netlist's and the fixtures' sha256.
//
// Functional only: no delays are annotated and no timing is checked.
//
// The bench supplies only the stream: the +bin file's words, one 32-bit
// big-endian word per transfer strobe, with idle strobe-free cycles between
// words. Frame interpretation, the frame-to-bit map and storage are the
// loader's. +cfg is a decoded fixture and is used only as an oracle: once the
// loader reports loaded with strobes idle, all 632 held configuration bits are
// compared with it bit for bit, a mismatch or an unknown counting against it,
// and then the cross-tile parity test of fabric_2x2_harness.vh runs on the
// fabric the loader configured. The two results are reported separately, so a
// stream that loads to the wrong configuration is seen to fail both.
//
// +expect_reject instead requires the loader to refuse +bin: loaded stays low
// and error names the protocol fault (the stream is cut short there, so the
// comparison and the parity test are not run).
`timescale 1ns/1ps
`define TB_NAME "tb_fabric_loader"
module tb_fabric_loader;
    localparam CFG_N = 158;
    reg clk = 1'b0, rst_n = 1'b0, strobe = 1'b0, expect_reject = 1'b0;
    reg [31:0] word = 32'b0;
    always #5 clk = ~clk;

`ifdef JOINED
    // The joined top (issue #250, layout/top): one netlist holding the loader
    // and the fabric, so the 632 bits are its internal nets, read by name. The
    // runner gives the harness's internal fabric names their `fab_` prefix.
    wire loaded;
    wire [3:0] load_error;
    reg [3:0] stimulus;
    wire [3:0] x1y1_n_out, x1y1_w_out, x2y1_e_out;
    wire [3:0] x1y1_e_in, x1y1_s_in, x2y1_w_in;

    demo_2x2 dut (
        .clk(clk), .rst_n(rst_n), .word(word), .word_valid(strobe),
        .loaded(loaded), .error(load_error),
        .x1y1_clk(1'b0), .x2y1_clk(1'b0), .x1y2_clk(1'b0), .x2y2_clk(1'b0),
        .x1y1_n_out(x1y1_n_out), .x1y1_w_out(x1y1_w_out), .x2y1_e_out(x2y1_e_out),
        .x1y1_e_in(x1y1_e_in), .x1y1_s_in(x1y1_s_in), .x2y1_w_in(x2y1_w_in));

    wire [CFG_N-1:0] x1y1_cfg = dut.x1y1_cfg, x2y1_cfg = dut.x2y1_cfg,
                     x1y2_cfg = dut.x1y2_cfg, x2y2_cfg = dut.x2y2_cfg;
`else
    wire [CFG_N-1:0] x1y1_cfg, x2y1_cfg, x1y2_cfg, x2y2_cfg;
    wire loaded;
    wire [3:0] load_error;

    cfg_loader u_loader (
        .clk(clk), .rst_n(rst_n), .word(word), .word_valid(strobe),
        .x1y1_cfg(x1y1_cfg), .x2y1_cfg(x2y1_cfg), .x1y2_cfg(x1y2_cfg), .x2y2_cfg(x2y2_cfg),
        .loaded(loaded), .error(load_error));

    reg [3:0] stimulus;
    wire [3:0] x1y1_n_out, x1y1_w_out, x2y1_e_out;
    wire [3:0] x1y1_e_in, x1y1_s_in, x2y1_w_in;

    fabric_2x2 dut (
        .x1y1_clk(1'b0), .x1y1_cfg(x1y1_cfg),
        .x2y1_clk(1'b0), .x2y1_cfg(x2y1_cfg),
        .x1y2_clk(1'b0), .x1y2_cfg(x1y2_cfg),
        .x2y2_clk(1'b0), .x2y2_cfg(x2y2_cfg),
        .x1y1_n_out(x1y1_n_out), .x1y1_w_out(x1y1_w_out), .x2y1_e_out(x2y1_e_out),
        .x1y1_e_in(x1y1_e_in), .x1y1_s_in(x1y1_s_in), .x2y1_w_in(x2y1_w_in));
`endif

`include "fabric_2x2_harness.vh"

    // The held configuration, packed LSB first like a decoded .cfg:
    // X1Y1, X2Y1, X1Y2, X2Y2.
    wire [4*CFG_N-1:0] held = {x2y2_cfg, x1y2_cfg, x2y1_cfg, x1y1_cfg};

    integer fd, bytes_read, i, mismatches, unknowns, failures, chain_unknowns;
    reg [4*CFG_N-1:0] expected;
    string bin_path, cfg_path;

    initial begin
        if (!$value$plusargs("bin=%s", bin_path) || !$value$plusargs("cfg=%s", cfg_path))
            $fatal(1, "missing +bin or +cfg");
        expect_reject = $test$plusargs("expect_reject");
        fd = $fopen(bin_path, "rb");
        if (!fd) $fatal(1, "cannot open bitstream");

        // The stream: words changed on the falling edge so each is stable
        // across the rising edge that takes it. $fread fills a packed word
        // MSB first, the stream's byte order.
        repeat (3) @(negedge clk);
        rst_n = 1'b1;
        bytes_read = $fread(word, fd);
        while (bytes_read == 4) begin
            @(negedge clk); strobe = 1'b1;
            @(negedge clk); strobe = 1'b0;
            repeat (2) @(negedge clk);
            bytes_read = $fread(word, fd);
        end
        if (bytes_read != 0) $fatal(1, "partial bitstream word");
        $fclose(fd);
        repeat (10) @(negedge clk);   // loaded, with configuration writes idle

        $display("loader: loaded=%b error=%b", loaded, load_error);
        if (expect_reject) begin
            if (loaded !== 1'b0 || $isunknown(load_error) || load_error == 4'b0)
                $fatal(1, "the loader did not refuse a malformed stream");
            $display("REJECT: tb_fabric_loader (error=%b)", load_error);
            $finish;
        end
        if (loaded !== 1'b1 || load_error !== 4'b0)
            $fatal(1, "the loader did not accept the stream");

        // 1. Every held configuration bit against the decoded fixture.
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

        // 2. The cross-tile parity test on the configured fabric.
        stimulus = 0;
        apply_lut_inputs;
        run_parity(failures, chain_unknowns);
        report_parity(failures, chain_unknowns);
        $finish;
    end
endmodule
`undef TB_NAME
