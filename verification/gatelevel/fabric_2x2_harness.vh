// fabric_2x2_harness.vh -- what a gate-level bench supplies to fabric_2x2
// beyond cfg and clk, so the list exists once. Included by
// tb_fabric_gatelevel.v (the decoded configuration driven onto the cfg buses,
// issue #219) and tb_fabric_loader.v (the configuration loaded by cfg_loader
// from a FABulous frame stream, issue #229).
//
//   * three harness loopbacks: the LOOP lines of
//     verification/bitstream-2x2/cross_tile.wiring; the CAP_* ring that
//     closes these hops is not laid out, so they are not in the netlist;
//   * 19 forced LUT input pins, each at the output of the mux cell that drives
//     it: all four of u0 (the stimulus) and I[3:1] of u1..u5 (zero).
//
// Nothing else inside the DUT is forced, and no inter-tile net is forced.
// The cross-tile parity test is 16 stimulus vectors x 6 stage outputs = 96
// checks against the parity of the stimulus, an unknown value counting as a
// failure.
//
// The including module must, before the `include line:
//   `define TB_NAME "<bench name>"   -- verbatim prefix of the verdict strings
//     (a macro, not %m: inside a task %m expands to the task's scope)
// and must declare reg [3:0] stimulus, the six 4-bit edge wires x1y1_n_out,
// x1y1_w_out, x2y1_e_out, x1y1_e_in, x1y1_s_in and x2y1_w_in, and the fabric
// instance `dut`, with every clk input held low (the chain is combinational)
// and every other edge input left unknown, so a dependence on one would show
// up as a failed check.

    // One wire per stimulus bit: Icarus re-evaluates a forced scalar net, but
    // evaluates a forced bit-select only once.
    wire s0 = stimulus[0], s1 = stimulus[1], s2 = stimulus[2], s3 = stimulus[3];

    assign x2y1_w_in[0] = x2y1_e_out[3];    // u0 -> u1
    assign x1y1_e_in[0] = x1y1_w_out[3];    // u3 -> u4
    assign x1y1_s_in[0] = x1y1_n_out[3];    // u4 -> u5

    // u0..u5 as placed by the pinned route: X2Y1 C, A, D then X1Y1 B, A, D.
    wire [5:0] chain = {dut.x1y1_bel_o[3], dut.x1y1_bel_o[0], dut.x1y1_bel_o[1],
                        dut.x2y1_bel_o[3], dut.x2y1_bel_o[0], dut.x2y1_bel_o[2]};

    // LUT input k of BEL b (A=0 .. D=3) is net <tile>_lut_in[4*b+k]. u0
    // carries the stimulus; I[3:1] of u1..u5 are zero.
    task apply_lut_inputs;
        begin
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
        end
    endtask

    // failures: checks whose stage output differs from the parity of the
    // stimulus; unknowns: stage values that are unknown (each also a failure).
    task run_parity(output integer failures, output integer unknowns);
        integer vector, stage;
        begin
            failures = 0; unknowns = 0;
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
        end
    endtask

    // The bench name goes through %0s, not a macro inside the string: Icarus
    // does not expand a macro there.
    task report_parity(input integer failures, input integer unknowns);
        begin
            $display("unknown values: %0d", unknowns);
            if (failures == 0) $display("PASS: %0s (96 checks, 0 failures)", `TB_NAME);
            else $display("FAIL: %0s (96 checks, %0d failures)", `TB_NAME, failures);
        end
    endtask
