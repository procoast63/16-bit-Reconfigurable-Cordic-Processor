// tb_cordic_processor_pipelined.v — self-checking TB for cordic_processor_pipelined.v (SIM ONLY).
// WHAT: Streams the SAME vec_processor.txt as tb_cordic_processor.v, one op per clock with all
//       op types mixed, and checks every result in order: RAW ops compare x/y/z_out, function ops
//       compare result. Prints per-op pass / bit-exact / max |err|, latency and throughput.
// WHY : shows the pipelined processor is bit-identical to the iterative one while accepting an
//       op every clock, i.e. the iterative-vs-pipelined comparison at processor level. VCD holds
//       the first 800 ns (pipe fill + first results).
`timescale 1ns/1ps
module tb_cordic_processor_pipelined;
    localparam WIDTH = 16;
    localparam TOL   = 1;
    localparam MAXV  = 16384;

    reg                     clk = 1'b0, rst_n = 1'b0, in_valid = 1'b0;
    reg  [2:0]              op = 0;
    reg  [1:0]              coord = 0;
    reg                     vectoring = 0;
    reg  signed [WIDTH-1:0] x_in = 0, y_in = 0, z_in = 0;
    wire                    out_valid;
    wire signed [WIDTH-1:0] x_out, y_out, z_out, result;

    cordic_processor_pipelined #(.WIDTH(WIDTH)) dut (
        .clk(clk), .rst_n(rst_n), .in_valid(in_valid), .op(op), .coord(coord),
        .vectoring(vectoring), .x_in(x_in), .y_in(y_in), .z_in(z_in),
        .out_valid(out_valid), .x_out(x_out), .y_out(y_out), .z_out(z_out), .result(result));

    always #5 clk = ~clk;

    reg [2:0]       v_op   [0:MAXV-1];
    reg [1:0]       v_coord[0:MAXV-1];
    reg             v_vec  [0:MAXV-1];
    reg [WIDTH-1:0] v_x[0:MAXV-1], v_y[0:MAXV-1], v_z[0:MAXV-1];
    reg [WIDTH-1:0] v_e1[0:MAXV-1], v_e2[0:MAXV-1], v_e3[0:MAXV-1];

    integer nv, k, fd, rc, o, e1, e2, e3, worst, nprint, got, total_pass, total_vec;
    integer cyc, first_in_cyc, first_out_cyc, last_out_cyc;
    integer tot[0:7], pass[0:7], exact[0:7], maxerr[0:7];
    reg [8*10-1:0] name [0:7];

    function integer iabs; input integer v; begin iabs = (v < 0) ? -v : v; end endfunction

    always @(posedge clk) cyc <= cyc + 1;

    initial begin
        name[0] = "raw      "; name[1] = "cosh     "; name[2] = "sinh     "; name[3] = "exp      ";
        name[4] = "tanh     "; name[5] = "sigmoid  "; name[6] = "relu     "; name[7] = "leaky    ";
        for (o = 0; o < 8; o = o + 1) begin tot[o] = 0; pass[o] = 0; exact[o] = 0; maxerr[o] = 0; end
        cyc = 0; got = 0; nprint = 0; first_out_cyc = -1;

        fd = $fopen("vec_processor.txt", "r");
        if (fd == 0) begin $display("ERROR: cannot open vec_processor.txt"); $finish; end
        rc = $fscanf(fd, "%d\n", nv);
        if (nv > MAXV) begin $display("ERROR: %0d vectors > MAXV", nv); $finish; end
        for (k = 0; k < nv; k = k + 1)
            rc = $fscanf(fd, "%d %d %d %h %h %h %h %h %h\n", v_op[k], v_coord[k], v_vec[k],
                         v_x[k], v_y[k], v_z[k], v_e1[k], v_e2[k], v_e3[k]);
        $fclose(fd);

        $dumpfile("wave_pipelined_processor.vcd");
        $dumpvars(0, tb_cordic_processor_pipelined);
        #800 $dumpoff;
    end

    // driver: one op per clock, no gaps (the vector file is already shuffled across op types)
    integer idx;
    initial begin
        #23 rst_n = 1'b1;
        @(negedge clk); @(negedge clk);
        for (k = 0; k < nv; k = k + 1) begin
            if (k == 0) first_in_cyc = cyc;
            idx = k;
            in_valid = 1'b1; op = v_op[idx]; coord = v_coord[idx]; vectoring = v_vec[idx];
            x_in = v_x[idx]; y_in = v_y[idx]; z_in = v_z[idx];
            @(negedge clk);
        end
        in_valid = 1'b0;
    end

    always @(posedge clk) begin
        #1;
        if (out_valid) begin
            if (first_out_cyc < 0) first_out_cyc = cyc;
            last_out_cyc = cyc;
            o = v_op[got];
            if (o == 0) begin
                e1 = iabs($signed(x_out) - $signed(v_e1[got]));
                e2 = iabs($signed(y_out) - $signed(v_e2[got]));
                e3 = iabs($signed(z_out) - $signed(v_e3[got]));
            end else begin
                e1 = iabs($signed(result) - $signed(v_e1[got])); e2 = 0; e3 = 0;
            end
            worst = (e1 > e2) ? e1 : e2;  worst = (worst > e3) ? worst : e3;
            tot[o] = tot[o] + 1;
            if (worst <= TOL) pass[o]  = pass[o] + 1;
            if (worst == 0)   exact[o] = exact[o] + 1;
            if (worst > maxerr[o]) maxerr[o] = worst;
            if (worst > TOL && nprint < 10) begin
                nprint = nprint + 1;
                $display("FAIL #%0d %0s in x=%h | got x=%h y=%h z=%h res=%h | exp %h %h %h",
                         got, name[o], v_x[got], x_out, y_out, z_out, result,
                         v_e1[got], v_e2[got], v_e3[got]);
            end
            got = got + 1;
            if (got == nv) report;
        end
    end

    task report;
        begin
            total_pass = 0; total_vec = 0;
            $display("===================================================================");
            $display(" cordic_processor_pipelined WIDTH=%0d  RTL vs golden  (pass = within %0d LSB)", WIDTH, TOL);
            $display("   op         pass/total    bit-exact   max|err| LSB");
            for (o = 0; o < 8; o = o + 1) begin
                $display("   %0s  %5d/%-5d      %5d        %0d", name[o], pass[o], tot[o], exact[o], maxerr[o]);
                total_pass = total_pass + pass[o]; total_vec = total_vec + tot[o];
            end
            $display("   TOTAL      %5d/%-5d", total_pass, total_vec);
            $display("   latency    = %0d clocks (every op)", first_out_cyc - first_in_cyc);
            $display("   throughput = %0d results in %0d clocks (1 per clock expected)",
                     nv, last_out_cyc - first_out_cyc + 1);
            if (total_pass == total_vec) $display(" RESULT: ALL PASS");
            else                         $display(" RESULT: FAIL");
            $display("===================================================================");
            $finish;
        end
    endtask
endmodule
