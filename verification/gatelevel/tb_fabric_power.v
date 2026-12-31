// Activity-collection replay of the G3 cross-tile parity design on the
// LVS-matched netlist of the assembled 2x2 fabric (issue #262). Run it through
// layout/fabric-2x2/power/run.py, which checks the input hashes.
//
// The stimulus, loopbacks, forced LUT inputs and the 96 parity checks are the
// shared fabric_2x2_harness.vh. Unlike tb_fabric_gatelevel.v, the edge inputs
// the harness does not loop back are tied low here, so that no combinational
// net of the fabric is unknown while activity is measured. All four clocks are
// held low, so no flip-flop is ever written: all 16 FF outputs are forced to 0,
// a stated assumption about their power-up state. Zero delay: no SDF, and no
// specify delays are enabled.
//
// The 16 vectors are applied twice. The first pass is the warm-up: it leaves
// the fabric in the state vector 15 produces, so the second (measured) pass
// includes the wrap-around 15 -> 0 transition and repeats periodically. The
// VCD covers both passes; the window bounds are printed for the reader of it.
`timescale 1ns/1ps
`define TB_NAME "tb_fabric_power"
module tb_fabric_power;
    localparam CFG_N = 158;
    reg [4*CFG_N-1:0] cfg;          // LSB first: X1Y1, X2Y1, X1Y2, X2Y2
    reg [3:0] stimulus;
    wire [3:0] x1y1_n_out, x1y1_w_out, x2y1_e_out;
    wire [3:0] x1y1_e_in, x1y1_s_in, x2y1_w_in;

    fabric_2x2 dut (
        .x1y1_clk(1'b0), .x1y1_cfg(cfg[0*CFG_N +: CFG_N]),
        .x2y1_clk(1'b0), .x2y1_cfg(cfg[1*CFG_N +: CFG_N]),
        .x1y2_clk(1'b0), .x1y2_cfg(cfg[2*CFG_N +: CFG_N]),
        .x2y2_clk(1'b0), .x2y2_cfg(cfg[3*CFG_N +: CFG_N]),
        .x1y1_n_out(x1y1_n_out), .x1y1_w_out(x1y1_w_out), .x2y1_e_out(x2y1_e_out),
        .x1y1_e_in(x1y1_e_in), .x1y1_s_in(x1y1_s_in), .x2y1_w_in(x2y1_w_in),
        .x1y2_e_in(4'b0), .x1y2_n_in(4'b0), .x2y1_s_in(4'b0),
        .x2y2_n_in(4'b0), .x2y2_w_in(4'b0));

    assign x1y1_e_in[3:1] = 3'b0;
    assign x1y1_s_in[3:1] = 3'b0;
    assign x2y1_w_in[3:1] = 3'b0;

`include "fabric_2x2_harness.vh"

    // The unclocked flip-flops, held at 0.
    task hold_ff_state;
        begin
            force dut.x1y1_g_slice_0__u_slice__18_.Q = 1'b0;
            force dut.x1y1_g_slice_1__u_slice__18_.Q = 1'b0;
            force dut.x1y1_g_slice_2__u_slice__18_.Q = 1'b0;
            force dut.x1y1_g_slice_3__u_slice__18_.Q = 1'b0;
            force dut.x1y2_g_slice_0__u_slice__18_.Q = 1'b0;
            force dut.x1y2_g_slice_1__u_slice__18_.Q = 1'b0;
            force dut.x1y2_g_slice_2__u_slice__18_.Q = 1'b0;
            force dut.x1y2_g_slice_3__u_slice__18_.Q = 1'b0;
            force dut.x2y1_g_slice_0__u_slice__18_.Q = 1'b0;
            force dut.x2y1_g_slice_1__u_slice__18_.Q = 1'b0;
            force dut.x2y1_g_slice_2__u_slice__18_.Q = 1'b0;
            force dut.x2y1_g_slice_3__u_slice__18_.Q = 1'b0;
            force dut.x2y2_g_slice_0__u_slice__18_.Q = 1'b0;
            force dut.x2y2_g_slice_1__u_slice__18_.Q = 1'b0;
            force dut.x2y2_g_slice_2__u_slice__18_.Q = 1'b0;
            force dut.x2y2_g_slice_3__u_slice__18_.Q = 1'b0;
        end
    endtask

    integer fd, failures, unknowns;
    time window_start;
    string cfg_path, vcd_path;

    initial begin
        if (!$value$plusargs("cfg=%s", cfg_path)) $fatal(1, "missing +cfg");
        if (!$value$plusargs("vcd=%s", vcd_path)) $fatal(1, "missing +vcd");
        fd = $fopen(cfg_path, "r");
        if (!fd || $fscanf(fd, "%h", cfg) != 1 || $isunknown(cfg)) $fatal(1, "cannot read cfg");
        $fclose(fd);
        $dumpfile(vcd_path);
        $dumpvars(1, dut);

        stimulus = 0;
        apply_lut_inputs;
        hold_ff_state;
        run_parity(failures, unknowns);
        if (failures != 0 || unknowns != 0) $fatal(1, "warm-up pass failed");
        window_start = $time;
        run_parity(failures, unknowns);
        $display("window_ns: %0d %0d", window_start, $time);
        report_parity(failures, unknowns);
        $finish;
    end
endmodule
`undef TB_NAME
