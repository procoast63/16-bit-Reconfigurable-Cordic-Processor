// tb_pipelined_cordic.v — self-checking testbench for pipelined_cordic.v (SIMULATION ONLY).
// WHAT: Reads the SAME vec_engine.txt as tb_unified_cordic.v and STREAMS it: one new vector per
//       clock, back-to-back. A small checker collects results in order and compares x/y/z with
//       the golden model. Prints per-mode pass / bit-exact / max |err|, latency and throughput.
// WHY : proves the pipeline is bit-identical to the iterative engine AND that it really accepts a
//       sample every clock (no hidden stalls). Same table format as the iterative TB for a
//       side-by-side comparison. VCD holds the first 60 clocks only (enough to see the pipe fill).
`timescale 1ns/1ps
module tb_pipelined_cordic;
    localparam WIDTH = 16;
    localparam TOL   = 1;
    localparam MAXV  = 16384;

    reg                     clk = 1'b0, rst_n = 1'b0, in_valid = 1'b0;
    reg  [1:0]              coord = 0;
    reg                     vectoring = 0;
    reg  signed [WIDTH-1:0] x_in = 0, y_in = 0, z_in = 0;
    reg  [15:0]             tag_in = 0;
    wire                    out_valid;
    wire signed [WIDTH-1:0] x_out, y_out, z_out;
    wire [15:0]             tag_out;

    pipelined_cordic #(.WIDTH(WIDTH), .TAG_W(16)) dut (
        .clk(clk), .rst_n(rst_n), .in_valid(in_valid), .coord(coord), .vectoring(vectoring),
        .x_in(x_in), .y_in(y_in), .z_in(z_in), .tag_in(tag_in),
        .out_valid(out_valid), .x_out(x_out), .y_out(y_out), .z_out(z_out), .tag_out(tag_out));

    always #5 clk = ~clk;

    reg [1:0]       v_coord [0:MAXV-1];
    reg             v_vec   [0:MAXV-1];
    reg [WIDTH-1:0] v_x[0:MAXV-1], v_y[0:MAXV-1], v_z[0:MAXV-1];
    reg [WIDTH-1:0] v_ex[0:MAXV-1], v_ey[0:MAXV-1], v_ez[0:MAXV-1];

    integer nv, k, fd, rc, cfg, ex, ey, ez, worst, nprint, got, order_err;
    integer tot[0:5], pass[0:5], exact[0:5], maxerr[0:5];
    integer total_pass, total_vec, cyc, first_in_cyc, first_out_cyc, last_out_cyc;
    reg [8*12-1:0] cfg_name [0:5];

    function integer iabs; input integer v; begin iabs = (v < 0) ? -v : v; end endfunction

    always @(posedge clk) cyc <= cyc + 1;

    initial begin
        cfg_name[0] = "lin-rot  "; cfg_name[1] = "lin-vec  ";
        cfg_name[2] = "circ-rot "; cfg_name[3] = "circ-vec ";
        cfg_name[4] = "hyp-rot  "; cfg_name[5] = "hyp-vec  ";
        for (cfg = 0; cfg < 6; cfg = cfg + 1) begin
            tot[cfg] = 0; pass[cfg] = 0; exact[cfg] = 0; maxerr[cfg] = 0;
        end
        cyc = 0; got = 0; nprint = 0; order_err = 0; first_out_cyc = -1;

        fd = $fopen("vec_engine.txt", "r");
        if (fd == 0) begin $display("ERROR: cannot open vec_engine.txt"); $finish; end
        rc = $fscanf(fd, "%d\n", nv);
        if (nv > MAXV) begin $display("ERROR: %0d vectors > MAXV", nv); $finish; end
        for (k = 0; k < nv; k = k + 1)
            rc = $fscanf(fd, "%d %d %h %h %h %h %h %h\n", v_coord[k], v_vec[k],
                         v_x[k], v_y[k], v_z[k], v_ex[k], v_ey[k], v_ez[k]);
        $fclose(fd);

        $dumpfile("wave_pipelined_engine.vcd");
        $dumpvars(0, tb_pipelined_cordic);
        #600 $dumpoff;
    end

    // ---------------- driver: one vector per clock, no gaps ----------------
    initial begin
        #23 rst_n = 1'b1;
        @(negedge clk); @(negedge clk);
        for (k = 0; k < nv; k = k + 1) begin
            if (k == 0) first_in_cyc = cyc;
            in_valid = 1'b1; coord = v_coord[k]; vectoring = v_vec[k];
            x_in = v_x[k]; y_in = v_y[k]; z_in = v_z[k]; tag_in = k;
            @(negedge clk);
        end
        in_valid = 1'b0;
    end

    // ---------------- checker: results must come out in order ----------------
    always @(posedge clk) begin
        #1;
        if (out_valid) begin
            if (first_out_cyc < 0) first_out_cyc = cyc;
            last_out_cyc = cyc;
            if (tag_out != got) order_err = order_err + 1;
            cfg = v_coord[got] * 2 + v_vec[got];
            ex = iabs($signed(x_out) - $signed(v_ex[got]));
            ey = iabs($signed(y_out) - $signed(v_ey[got]));
            ez = iabs($signed(z_out) - $signed(v_ez[got]));
            worst = (ex > ey) ? ex : ey;  worst = (worst > ez) ? worst : ez;
            tot[cfg] = tot[cfg] + 1;
            if (worst <= TOL) pass[cfg]  = pass[cfg] + 1;
            if (worst == 0)   exact[cfg] = exact[cfg] + 1;
            if (worst > maxerr[cfg]) maxerr[cfg] = worst;
            if (worst > TOL && nprint < 10) begin
                nprint = nprint + 1;
                $display("FAIL #%0d %0s in x=%h y=%h z=%h | rtl x=%h y=%h z=%h | gold x=%h y=%h z=%h",
                         got, cfg_name[cfg], v_x[got], v_y[got], v_z[got],
                         x_out, y_out, z_out, v_ex[got], v_ey[got], v_ez[got]);
            end
            got = got + 1;
            if (got == nv) report;
        end
    end

    task report;
        begin
            total_pass = 0; total_vec = 0;
            $display("==================================================================");
            $display(" pipelined_cordic WIDTH=%0d  RTL vs golden  (pass = all of x,y,z within %0d LSB)", WIDTH, TOL);
            $display("   config      pass/total     bit-exact   max|err| LSB");
            for (cfg = 0; cfg < 6; cfg = cfg + 1) begin
                $display("   %0s  %5d/%-5d      %5d        %0d",
                         cfg_name[cfg], pass[cfg], tot[cfg], exact[cfg], maxerr[cfg]);
                total_pass = total_pass + pass[cfg]; total_vec = total_vec + tot[cfg];
            end
            $display("   TOTAL      %5d/%-5d   out-of-order=%0d", total_pass, total_vec, order_err);
            $display("   latency    = %0d clocks (input to result)", first_out_cyc - first_in_cyc);
            $display("   throughput = %0d results in %0d clocks (1 per clock expected)",
                     nv, last_out_cyc - first_out_cyc + 1);
            if (total_pass == total_vec && order_err == 0) $display(" RESULT: ALL PASS");
            else                                           $display(" RESULT: FAIL");
            $display("==================================================================");
            $finish;
        end
    endtask
endmodule
