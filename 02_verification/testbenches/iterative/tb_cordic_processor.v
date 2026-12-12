// tb_cordic_processor.v — self-checking testbench for cordic_processor.v (SIMULATION ONLY).
// WHAT: Reads vec_processor.txt (gen_processor_vectors.py): per line "op coord vec x y z e1 e2 e3".
//       RAW vectors check x_out/y_out/z_out against (e1,e2,e3); function vectors check result
//       against e1. Prints per-op pass / bit-exact / max |err| (LSB) and cycles per result.
// WHY : proves the whole processor (FSM + engine + glue arithmetic) matches the golden model,
//       not just the engine. Pass bar TOL = 1 LSB; target is bit-exact. VCD = first 24 vectors.
`timescale 1ns/1ps
module tb_cordic_processor;
    localparam WIDTH = 16;
    localparam TOL   = 1;
    localparam MAXV  = 16384;

    reg                     clk = 1'b0, rst_n = 1'b0, start = 1'b0;
    reg  [2:0]              op;
    reg  [1:0]              coord;
    reg                     vectoring;
    reg  signed [WIDTH-1:0] x_in, y_in, z_in;
    wire signed [WIDTH-1:0] x_out, y_out, z_out, result;
    wire                    done, busy;

    cordic_processor #(.WIDTH(WIDTH)) dut (
        .clk(clk), .rst_n(rst_n), .start(start), .op(op), .coord(coord), .vectoring(vectoring),
        .x_in(x_in), .y_in(y_in), .z_in(z_in),
        .x_out(x_out), .y_out(y_out), .z_out(z_out), .result(result), .done(done), .busy(busy));

    always #5 clk = ~clk;

    reg [2:0]       v_op   [0:MAXV-1];
    reg [1:0]       v_coord[0:MAXV-1];
    reg             v_vec  [0:MAXV-1];
    reg [WIDTH-1:0] v_x[0:MAXV-1], v_y[0:MAXV-1], v_z[0:MAXV-1];
    reg [WIDTH-1:0] v_e1[0:MAXV-1], v_e2[0:MAXV-1], v_e3[0:MAXV-1];

    integer nv, k, fd, rc, o, cyc, e1, e2, e3, worst, nprint, total_pass, total_vec, timeouts;
    integer tot[0:7], pass[0:7], exact[0:7], maxerr[0:7], cyc_max[0:7];
    reg [8*10-1:0] name [0:7];

    function integer iabs; input integer v; begin iabs = (v < 0) ? -v : v; end endfunction

    initial begin
        name[0] = "raw      "; name[1] = "cosh     "; name[2] = "sinh     "; name[3] = "exp      ";
        name[4] = "tanh     "; name[5] = "sigmoid  "; name[6] = "relu     "; name[7] = "leaky    ";
        for (o = 0; o < 8; o = o + 1) begin
            tot[o] = 0; pass[o] = 0; exact[o] = 0; maxerr[o] = 0; cyc_max[o] = 0;
        end
        nprint = 0; timeouts = 0;

        fd = $fopen("vec_processor.txt", "r");
        if (fd == 0) begin $display("ERROR: cannot open vec_processor.txt"); $finish; end
        rc = $fscanf(fd, "%d\n", nv);
        if (nv > MAXV) begin $display("ERROR: %0d vectors > MAXV", nv); $finish; end
        for (k = 0; k < nv; k = k + 1)
            rc = $fscanf(fd, "%d %d %d %h %h %h %h %h %h\n", v_op[k], v_coord[k], v_vec[k],
                         v_x[k], v_y[k], v_z[k], v_e1[k], v_e2[k], v_e3[k]);
        $fclose(fd);

        $dumpfile("wave_processor.vcd");
        $dumpvars(0, tb_cordic_processor);

        op = 0; coord = 0; vectoring = 0; x_in = 0; y_in = 0; z_in = 0;
        #23 rst_n = 1'b1; #10;

        for (k = 0; k < nv; k = k + 1) begin
            if (k == 24) $dumpoff;
            @(negedge clk);
            op = v_op[k]; coord = v_coord[k]; vectoring = v_vec[k];
            x_in = v_x[k]; y_in = v_y[k]; z_in = v_z[k]; start = 1'b1;
            @(negedge clk); start = 1'b0;
            cyc = 1;
            while (!done && cyc < 300) begin @(posedge clk); #1; if (!done) cyc = cyc + 1; end
            if (!done) timeouts = timeouts + 1;

            o = v_op[k];
            if (o == 0) begin
                e1 = iabs($signed(x_out) - $signed(v_e1[k]));
                e2 = iabs($signed(y_out) - $signed(v_e2[k]));
                e3 = iabs($signed(z_out) - $signed(v_e3[k]));
            end else begin
                e1 = iabs($signed(result) - $signed(v_e1[k])); e2 = 0; e3 = 0;
            end
            worst = (e1 > e2) ? e1 : e2;  worst = (worst > e3) ? worst : e3;
            tot[o] = tot[o] + 1;
            if (worst <= TOL) pass[o]  = pass[o] + 1;
            if (worst == 0)   exact[o] = exact[o] + 1;
            if (worst > maxerr[o]) maxerr[o] = worst;
            if (cyc > cyc_max[o]) cyc_max[o] = cyc;
            if (worst > TOL && nprint < 10) begin
                nprint = nprint + 1;
                $display("FAIL #%0d %0s in x=%h | got x=%h y=%h z=%h res=%h | exp %h %h %h",
                         k, name[o], v_x[k], x_out, y_out, z_out, result, v_e1[k], v_e2[k], v_e3[k]);
            end
            @(negedge clk);
        end

        total_pass = 0; total_vec = 0;
        $display("===================================================================");
        $display(" cordic_processor WIDTH=%0d  RTL vs golden  (pass = within %0d LSB)", WIDTH, TOL);
        $display("   op         pass/total    bit-exact   max|err| LSB   cycles/result");
        for (o = 0; o < 8; o = o + 1) begin
            $display("   %0s  %5d/%-5d      %5d        %0d              %0d",
                     name[o], pass[o], tot[o], exact[o], maxerr[o], cyc_max[o]);
            total_pass = total_pass + pass[o]; total_vec = total_vec + tot[o];
        end
        $display("   TOTAL      %5d/%-5d   timeouts=%0d", total_pass, total_vec, timeouts);
        if (total_pass == total_vec && timeouts == 0) $display(" RESULT: ALL PASS");
        else                                          $display(" RESULT: FAIL");
        $display("===================================================================");
        $finish;
    end
endmodule
