// tb_unified_cordic.v — self-checking testbench for unified_cordic.v (SIMULATION ONLY).
// WHAT: Reads vec_engine.txt (from gen_engine_vectors.py), drives each vector through the
//       engine, compares x/y/z with the golden model, and prints per-config pass counts,
//       bit-exact counts and max |error| in LSB. Dumps a VCD of the first 16 vectors only.
// WHY : "verified" must mean ~10k golden vectors across ALL 6 coord x mode configs, not a
//       hand-picked few. Engine is expected to be bit-exact (0 LSB); TOL=1 is the pass bar.
`timescale 1ns/1ps
module tb_unified_cordic;
    localparam WIDTH = 16;
    localparam TOL   = 1;          // pass if |rtl - golden| <= TOL LSB on x, y and z
    localparam MAXV  = 16384;

    reg                    clk = 1'b0, rst_n = 1'b0, start = 1'b0;
    reg  [1:0]             coord;
    reg                    vectoring;
    reg  signed [WIDTH-1:0] x_in, y_in, z_in;
    wire signed [WIDTH-1:0] x_out, y_out, z_out;
    wire                   done, busy;

    unified_cordic #(.WIDTH(WIDTH)) dut (
        .clk(clk), .rst_n(rst_n), .start(start), .coord(coord), .vectoring(vectoring),
        .x_in(x_in), .y_in(y_in), .z_in(z_in),
        .x_out(x_out), .y_out(y_out), .z_out(z_out), .done(done), .busy(busy));

    always #5 clk = ~clk;          // 100 MHz sim clock

    reg [1:0]       v_coord [0:MAXV-1];
    reg             v_vec   [0:MAXV-1];
    reg [WIDTH-1:0] v_x [0:MAXV-1], v_y [0:MAXV-1], v_z [0:MAXV-1];
    reg [WIDTH-1:0] v_ex[0:MAXV-1], v_ey[0:MAXV-1], v_ez[0:MAXV-1];

    integer nv, k, fd, rc, cfg, timeout, ex, ey, ez, worst, n_fail_print;
    integer tot[0:5], pass[0:5], exact[0:5], maxerr[0:5];
    integer total_pass, total_vec, total_timeouts;
    reg [8*12-1:0] cfg_name [0:5];

    function integer iabs; input integer v; begin iabs = (v < 0) ? -v : v; end endfunction

    initial begin
        cfg_name[0] = "lin-rot  "; cfg_name[1] = "lin-vec  ";
        cfg_name[2] = "circ-rot "; cfg_name[3] = "circ-vec ";
        cfg_name[4] = "hyp-rot  "; cfg_name[5] = "hyp-vec  ";
        for (cfg = 0; cfg < 6; cfg = cfg + 1) begin
            tot[cfg] = 0; pass[cfg] = 0; exact[cfg] = 0; maxerr[cfg] = 0;
        end
        total_timeouts = 0; n_fail_print = 0;

        fd = $fopen("vec_engine.txt", "r");
        if (fd == 0) begin $display("ERROR: cannot open vec_engine.txt"); $finish; end
        rc = $fscanf(fd, "%d\n", nv);
        if (nv > MAXV) begin $display("ERROR: %0d vectors > MAXV", nv); $finish; end
        for (k = 0; k < nv; k = k + 1)
            rc = $fscanf(fd, "%d %d %h %h %h %h %h %h\n", v_coord[k], v_vec[k],
                         v_x[k], v_y[k], v_z[k], v_ex[k], v_ey[k], v_ez[k]);
        $fclose(fd);

        $dumpfile("wave_engine.vcd");
        $dumpvars(0, tb_unified_cordic);

        coord = 0; vectoring = 0; x_in = 0; y_in = 0; z_in = 0;
        #23 rst_n = 1'b1; #10;

        for (k = 0; k < nv; k = k + 1) begin
            if (k == 16) $dumpoff;
            @(negedge clk);
            coord = v_coord[k]; vectoring = v_vec[k];
            x_in = v_x[k]; y_in = v_y[k]; z_in = v_z[k]; start = 1'b1;
            @(negedge clk); start = 1'b0;
            timeout = 0;
            while (!done && timeout < 200) begin @(posedge clk); timeout = timeout + 1; end
            if (!done) total_timeouts = total_timeouts + 1;
            #1;                                   // sample just after the done edge

            cfg = v_coord[k] * 2 + v_vec[k];
            ex = iabs($signed(x_out) - $signed(v_ex[k]));
            ey = iabs($signed(y_out) - $signed(v_ey[k]));
            ez = iabs($signed(z_out) - $signed(v_ez[k]));
            worst = (ex > ey) ? ex : ey;  worst = (worst > ez) ? worst : ez;
            tot[cfg] = tot[cfg] + 1;
            if (worst <= TOL) pass[cfg]  = pass[cfg] + 1;
            if (worst == 0)   exact[cfg] = exact[cfg] + 1;
            if (worst > maxerr[cfg]) maxerr[cfg] = worst;
            if (worst > TOL && n_fail_print < 10) begin
                n_fail_print = n_fail_print + 1;
                $display("FAIL #%0d %0s in x=%h y=%h z=%h | rtl x=%h y=%h z=%h | gold x=%h y=%h z=%h",
                         k, cfg_name[cfg], v_x[k], v_y[k], v_z[k],
                         x_out, y_out, z_out, v_ex[k], v_ey[k], v_ez[k]);
            end
        end

        total_pass = 0; total_vec = 0;
        $display("==================================================================");
        $display(" unified_cordic WIDTH=%0d  RTL vs golden  (pass = all of x,y,z within %0d LSB)", WIDTH, TOL);
        $display("   config      pass/total     bit-exact   max|err| LSB");
        for (cfg = 0; cfg < 6; cfg = cfg + 1) begin
            $display("   %0s  %5d/%-5d      %5d        %0d",
                     cfg_name[cfg], pass[cfg], tot[cfg], exact[cfg], maxerr[cfg]);
            total_pass = total_pass + pass[cfg]; total_vec = total_vec + tot[cfg];
        end
        $display("   TOTAL      %5d/%-5d   timeouts=%0d", total_pass, total_vec, total_timeouts);
        if (total_pass == total_vec && total_timeouts == 0) $display(" RESULT: ALL PASS");
        else                                                $display(" RESULT: FAIL");
        $display("==================================================================");
        $finish;
    end
endmodule
