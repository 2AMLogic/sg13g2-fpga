// Gate-level functional replay of G3's six-LUT cross-tile chain on the netlist
// that klt lvs matched for the assembled 2x2 fabric (issue #219):
// layout/fabric-2x2/records/20261224-d445c14/fabric_2x2.lvs.v. Run it with
// verification/fabric-2x2-gatelevel.sh, which checks the netlist sha256.
//
// Functional only: no delays are annotated and no timing is checked. The
// decoded configuration is applied straight to the four cfg buses; no FABulous
// frame stream is loaded.
//
// This file is the one place listing what the bench supplies beyond cfg: the
// three harness loopbacks and the 19 forced LUT input pins below. Nothing else
// inside the DUT is forced, and no inter-tile net is forced. clk is held low
// (the chain is combinational) and every other edge input is left unknown, so
// a dependence on one would show up as a failed check.
`timescale 1ns/1ps
module tb_fabric_gatelevel;
    localparam CFG_N = 158;
    reg [4*CFG_N-1:0] cfg;          // LSB first: X1Y1, X2Y1, X1Y2, X2Y2
    reg [3:0] stimulus;
    wire [3:0] x1y1_n_out, x1y1_w_out, x2y1_e_out;
    wire [3:0] x1y1_e_in, x1y1_s_in, x2y1_w_in;

    // One wire per stimulus bit: Icarus re-evaluates a forced scalar net, but
    // evaluates a forced bit-select only once.
    wire s0 = stimulus[0], s1 = stimulus[1], s2 = stimulus[2], s3 = stimulus[3];

    // Harness loopbacks: the LOOP lines of
    // verification/bitstream-2x2/cross_tile.wiring. The CAP_* ring that closes
    // these hops is not laid out, so they are not in the netlist.
    assign x2y1_w_in[0] = x2y1_e_out[3];    // u0 -> u1
    assign x1y1_e_in[0] = x1y1_w_out[3];    // u3 -> u4
    assign x1y1_s_in[0] = x1y1_n_out[3];    // u4 -> u5

    fabric_2x2 dut (
        .x1y1_clk(1'b0), .x1y1_cfg(cfg[0*CFG_N +: CFG_N]),
        .x2y1_clk(1'b0), .x2y1_cfg(cfg[1*CFG_N +: CFG_N]),
        .x1y2_clk(1'b0), .x1y2_cfg(cfg[2*CFG_N +: CFG_N]),
        .x2y2_clk(1'b0), .x2y2_cfg(cfg[3*CFG_N +: CFG_N]),
        .x1y1_n_out(x1y1_n_out), .x1y1_w_out(x1y1_w_out), .x2y1_e_out(x2y1_e_out),
        .x1y1_e_in(x1y1_e_in), .x1y1_s_in(x1y1_s_in), .x2y1_w_in(x2y1_w_in));

    // u0..u5 as placed by the pinned route: X2Y1 C, A, D then X1Y1 B, A, D.
    wire [5:0] chain = {dut.x1y1_bel_o[3], dut.x1y1_bel_o[0], dut.x1y1_bel_o[1],
                        dut.x2y1_bel_o[3], dut.x2y1_bel_o[0], dut.x2y1_bel_o[2]};

    integer fd, vector, stage, failures = 0, unknowns = 0;
    string cfg_path;

    initial begin
        if (!$value$plusargs("cfg=%s", cfg_path)) $fatal(1, "missing +cfg");
        fd = $fopen(cfg_path, "r");
        if (!fd || $fscanf(fd, "%h", cfg) != 1 || $isunknown(cfg)) $fatal(1, "cannot read cfg");
        $fclose(fd);

        // Forced pins. LUT input k of BEL b (A=0 .. D=3) is net
        // <tile>_lut_in[4*b+k]; each is forced at the output of the mux cell
        // that drives it. u0 carries the stimulus; I[3:1] of u1..u5 are zero.
        stimulus = 0;
        force dut.x2y1_u_sm__217_.X = s0;  // u0 I0: x2y1_lut_in[8]
        force dut.x2y1_u_sm__218_.X = s1;  // u0 I1: x2y1_lut_in[9]
        force dut.x2y1_u_sm__219_.X = s2;  // u0 I2: x2y1_lut_in[10]
        force dut.x2y1_u_sm__220_.X = s3;  // u0 I3: x2y1_lut_in[11]
        force dut.x2y1_u_sm__203_.X = 1'b0;         // u1 I1: x2y1_lut_in[1]
        force dut.x2y1_u_sm__204_.X = 1'b0;         // u1 I2: x2y1_lut_in[2]
        force dut.x2y1_u_sm__205_.X = 1'b0;         // u1 I3: x2y1_lut_in[3]
        force dut.x2y1_u_sm__222_.X = 1'b0;         // u2 I1: x2y1_lut_in[13]
        force dut.x2y1_u_sm__230_.X = 1'b0;         // u2 I2: x2y1_lut_in[14]
        force dut.x2y1_u_sm__231_.X = 1'b0;         // u2 I3: x2y1_lut_in[15]
        force dut.x1y1_u_sm__207_.X = 1'b0;         // u3 I1: x1y1_lut_in[5]
        force dut.x1y1_u_sm__215_.X = 1'b0;         // u3 I2: x1y1_lut_in[6]
        force dut.x1y1_u_sm__216_.X = 1'b0;         // u3 I3: x1y1_lut_in[7]
        force dut.x1y1_u_sm__203_.X = 1'b0;         // u4 I1: x1y1_lut_in[1]
        force dut.x1y1_u_sm__204_.X = 1'b0;         // u4 I2: x1y1_lut_in[2]
        force dut.x1y1_u_sm__205_.X = 1'b0;         // u4 I3: x1y1_lut_in[3]
        force dut.x1y1_u_sm__222_.X = 1'b0;         // u5 I1: x1y1_lut_in[13]
        force dut.x1y1_u_sm__230_.X = 1'b0;         // u5 I2: x1y1_lut_in[14]
        force dut.x1y1_u_sm__231_.X = 1'b0;         // u5 I3: x1y1_lut_in[15]

        for (vector = 0; vector < 16; vector = vector + 1) begin
            stimulus = vector;
            #5;
            // Each forced cell must be the driver of the net named beside it.
            if (dut.x2y1_lut_in[11:8] !== stimulus ||
                {dut.x2y1_lut_in[15:13], dut.x2y1_lut_in[3:1], dut.x1y1_lut_in[15:13],
                 dut.x1y1_lut_in[7:5], dut.x1y1_lut_in[3:1]} !== 15'b0)
                $fatal(1, "a forced LUT input net does not carry its forced value");
            for (stage = 0; stage < 6; stage = stage + 1) begin
                if ($isunknown(chain[stage])) unknowns = unknowns + 1;
                if (chain[stage] !== ^stimulus) failures = failures + 1;
            end
        end
        $display("unknown values: %0d", unknowns);
        if (failures == 0) $display("PASS: tb_fabric_gatelevel (96 checks, 0 failures)");
        else $display("FAIL: tb_fabric_gatelevel (96 checks, %0d failures)", failures);
        $finish;
    end
endmodule
