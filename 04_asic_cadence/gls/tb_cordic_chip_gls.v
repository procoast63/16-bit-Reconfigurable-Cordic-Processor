// tb_cordic_chip_gls.v (gate-level copy of tb_cordic_chip.v: no VCD dump, no WIDTH override, no declaration initialisers) — self-checking testbench for the tapeout top cordic_chip.v (SIMULATION ONLY).
// WHAT: Drives the chip ONLY through its pins, like a tester would: writes CONFIG/X/Y/Z over the
//       16-bit data_in bus, holds start high for 3 clocks (checks the edge detector), waits for done,
//       then reads RESULT (functions) or X/Y/Z (RAW) via out_sel. Uses the same vec_processor.txt.
// WHY : proves the narrow-pin wrapper, reset synchronizer and registered I/O did not change a single
//       bit of the verified processor's results. Also reports cycles per operation at the pins.
`timescale 1ns/1ps
module tb_cordic_chip;
    localparam WIDTH = 16;
    localparam MAXV  = 16384;

    reg              clk, rst_n, ld, start;
    reg  [WIDTH-1:0] data_in;
    reg  [1:0]       ld_sel, out_sel;
    wire [WIDTH-1:0] data_out;
    wire             done, busy;

    cordic_chip dut (
        .clk(clk), .rst_n(rst_n), .data_in(data_in), .ld_sel(ld_sel), .ld(ld), .start(start),
        .out_sel(out_sel), .data_out(data_out), .done(done), .busy(busy));

    // GLS copy: initial values set in an initial block, not in declarations
    initial begin clk = 1'b0; rst_n = 1'b0; ld = 1'b0; start = 1'b0; data_in = 0; ld_sel = 0; out_sel = 0; end
    always #5 clk = ~clk;

    reg [2:0]       v_op   [0:MAXV-1];
    reg [1:0]       v_coord[0:MAXV-1];
    reg             v_vec  [0:MAXV-1];
    reg [WIDTH-1:0] v_x[0:MAXV-1], v_y[0:MAXV-1], v_z[0:MAXV-1];
    reg [WIDTH-1:0] v_e1[0:MAXV-1], v_e2[0:MAXV-1], v_e3[0:MAXV-1];

    integer nv, k, fd, rc, o, cyc, maxcyc, nprint, timeouts;
    integer tot[0:7], pass[0:7], maxcyc_op[0:7];
    reg [WIDTH-1:0] r1, r2, r3;
    reg ok;
    reg [8*10-1:0] name [0:7];

    task write_reg; input [1:0] sel; input [WIDTH-1:0] val;
        begin @(negedge clk); ld_sel = sel; data_in = val; ld = 1'b1; @(negedge clk); ld = 1'b0; end
    endtask
    task read_reg; input [1:0] sel; output [WIDTH-1:0] val;
        begin @(negedge clk); out_sel = sel; @(negedge clk); @(negedge clk); val = data_out; end
    endtask

    initial begin
        name[0] = "raw      "; name[1] = "cosh     "; name[2] = "sinh     "; name[3] = "exp      ";
        name[4] = "tanh     "; name[5] = "sigmoid  "; name[6] = "relu     "; name[7] = "leaky    ";
        for (o = 0; o < 8; o = o + 1) begin tot[o] = 0; pass[o] = 0; maxcyc_op[o] = 0; end
        nprint = 0; timeouts = 0;

        fd = $fopen("vec_processor.txt", "r");
        if (fd == 0) begin $display("ERROR: cannot open vec_processor.txt"); $finish; end
        rc = $fscanf(fd, "%d\n", nv);
        for (k = 0; k < nv; k = k + 1)
            rc = $fscanf(fd, "%d %d %d %h %h %h %h %h %h\n", v_op[k], v_coord[k], v_vec[k],
                         v_x[k], v_y[k], v_z[k], v_e1[k], v_e2[k], v_e3[k]);
        $fclose(fd);


        #37 rst_n = 1'b1;                                 // release reset off the clock edge
        repeat (4) @(negedge clk);
        for (k = 0; k < nv; k = k + 1) begin
            if (k == 6) $dumpoff;
            write_reg(2'd0, {10'd0, v_vec[k], v_coord[k], v_op[k]});
            write_reg(2'd1, v_x[k]);
            write_reg(2'd2, v_y[k]);
            write_reg(2'd3, v_z[k]);
            @(negedge clk); start = 1'b1;
            cyc = 0;
            while (!done && cyc < 200) begin
                @(negedge clk); cyc = cyc + 1;
                if (cyc == 3) start = 1'b0;                 // start held 3 clocks: must run only once
            end
            start = 1'b0;
            if (!done) timeouts = timeouts + 1;
            o = v_op[k];
            if (cyc > maxcyc_op[o]) maxcyc_op[o] = cyc;
            if (o == 0) begin
                read_reg(2'd1, r1); read_reg(2'd2, r2); read_reg(2'd3, r3);
                ok = (r1 == v_e1[k]) && (r2 == v_e2[k]) && (r3 == v_e3[k]);
            end else begin
                read_reg(2'd0, r1);
                ok = (r1 == v_e1[k]);
            end
            tot[o] = tot[o] + 1;
            if (ok) pass[o] = pass[o] + 1;
            else if (nprint < 10) begin
                nprint = nprint + 1;
                $display("FAIL #%0d %0s x=%h | got %h %h %h | exp %h %h %h", k, name[o], v_x[k],
                         r1, r2, r3, v_e1[k], v_e2[k], v_e3[k]);
            end
        end

        $display("===================================================================");
        $display(" cordic_chip (tapeout top) WIDTH=%0d  driven through pins only, bit-exact check", WIDTH);
        $display("   op         bit-exact/total   clocks start->done (max)");
        rc = 0;
        for (o = 0; o < 8; o = o + 1) begin
            $display("   %0s  %5d/%-5d          %0d", name[o], pass[o], tot[o], maxcyc_op[o]);
            rc = rc + tot[o] - pass[o];
        end
        $display("   timeouts = %0d", timeouts);
        if (rc == 0 && timeouts == 0) $display(" RESULT: ALL PASS");
        else                          $display(" RESULT: FAIL");
        $display("===================================================================");
        $finish;
    end
endmodule
