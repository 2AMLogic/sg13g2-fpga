// Gate-level functional replay of G3's six-LUT cross-tile chain on the netlist
// that klt lvs matched for the assembled 2x2 fabric (issue #219):
// layout/fabric-2x2/records/20261224-d445c14/fabric_2x2.lvs.v. Run it with
// verification/fabric-2x2-gatelevel.sh, which checks the netlist sha256.
//
// Functional only: no delays are annotated and no timing is checked. The
// decoded configuration is applied straight to the four cfg buses; no FABulous
// frame stream is loaded (that path is tb_fabric_loader.v, issue #229).
//
// What the bench supplies beyond cfg -- the three harness loopbacks and the
// 19 forced LUT input pins -- and the parity test are the shared
// fabric_2x2_harness.vh. clk is held low (the chain is combinational) and
// every other edge input is left unknown, so a dependence on one would show up
// as a failed check.
`timescale 1ns/1ps
`define TB_NAME "tb_fabric_gatelevel"
module tb_fabric_gatelevel;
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
        .x1y1_e_in(x1y1_e_in), .x1y1_s_in(x1y1_s_in), .x2y1_w_in(x2y1_w_in));

`include "fabric_2x2_harness.vh"

    integer fd, failures, unknowns;
    string cfg_path;

    initial begin
        if (!$value$plusargs("cfg=%s", cfg_path)) $fatal(1, "missing +cfg");
        fd = $fopen(cfg_path, "r");
        if (!fd || $fscanf(fd, "%h", cfg) != 1 || $isunknown(cfg)) $fatal(1, "cannot read cfg");
        $fclose(fd);

        stimulus = 0;
        apply_lut_inputs;
        run_parity(failures, unknowns);
        report_parity(failures, unknowns);
        $finish;
    end
endmodule
`undef TB_NAME
