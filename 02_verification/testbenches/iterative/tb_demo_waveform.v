// tb_demo_waveform.v — 4 hand-picked runs for the presentation waveform (SIMULATION ONLY).
// WHAT: Drives one textbook example per mode through unified_cordic (16-bit, Q2.14):
//       cos/sin(pi/6), cosh/sinh(0.5), magnitude+atan(0.6,0.4), divide 0.5/0.8. Prints the
//       RTL result in real units next to the exact math value, and dumps wave_demo.vcd.
// WHY : the 10k-vector TB proves correctness but its waveform is unreadable; this one is
//       short and recognisable on a slide. x_val/y_val/z_val are REAL copies of the
//       registers (code/16384) so GTKWave can plot them as analog convergence curves.
`timescale 1ns/1ps
module tb_demo_waveform;
    localparam WIDTH = 16;
    localparam real SCALE = 16384.0;              // 2^14 for Q2.14

    reg                     clk = 1'b0, rst_n = 1'b0, start = 1'b0;
    reg  [1:0]              coord;
    reg                     vectoring;
    reg  signed [WIDTH-1:0] x_in, y_in, z_in;
    wire signed [WIDTH-1:0] x_out, y_out, z_out;
    wire                    done, busy;

    unified_cordic #(.WIDTH(WIDTH)) dut (
        .clk(clk), .rst_n(rst_n), .start(start), .coord(coord), .vectoring(vectoring),
        .x_in(x_in), .y_in(y_in), .z_in(z_in),
        .x_out(x_out), .y_out(y_out), .z_out(z_out), .done(done), .busy(busy));

    always #5 clk = ~clk;

    // real-valued mirrors of the datapath registers (for analog plots in GTKWave)
    real x_val, y_val, z_val;
    always @(dut.x_r or dut.y_r or dut.z_r) begin
        x_val = $signed(dut.x_r) / SCALE;
        y_val = $signed(dut.y_r) / SCALE;
        z_val = $signed(dut.z_r) / SCALE;
    end

    task run;
        input [1:0] c; input v;
        input signed [WIDTH-1:0] xi, yi, zi;
        begin
            @(negedge clk);
            coord = c; vectoring = v; x_in = xi; y_in = yi; z_in = zi; start = 1'b1;
            @(negedge clk); start = 1'b0;
            @(posedge done); #1;
            repeat (3) @(negedge clk);           // small gap between runs on the waveform
        end
    endtask

    real kc;
    initial begin
        $dumpfile("wave_demo.vcd");
        $dumpvars(0, tb_demo_waveform);
        coord = 0; vectoring = 0; x_in = 0; y_in = 0; z_in = 0;
        #23 rst_n = 1'b1; #10;
        kc = 1.6467602581;                        // circular CORDIC gain (16 iters)

        $display("==================================================================");
        $display(" unified_cordic demo  (Q2.14, values in real units)");
        // 1) circular rotation: x0=1/Kc, z0=pi/6  ->  x=cos, y=sin
        run(2'd1, 1'b0, 16'sd9949, 16'sd0, 16'sd8579);
        $display(" circ-rot  z=pi/6     cos: rtl %8.5f  exact %8.5f | sin: rtl %8.5f  exact %8.5f",
                 $signed(x_out)/SCALE, $cos(3.14159265/6.0), $signed(y_out)/SCALE, $sin(3.14159265/6.0));
        // 2) hyperbolic rotation: x0=1/Kh, z0=0.5  ->  x=cosh, y=sinh
        run(2'd2, 1'b0, 16'sd19784, 16'sd0, 16'sd8192);
        $display(" hyp-rot   z=0.5     cosh: rtl %8.5f  exact %8.5f | sinh: rtl %8.5f  exact %8.5f",
                 $signed(x_out)/SCALE, $cosh(0.5), $signed(y_out)/SCALE, $sinh(0.5));
        // 3) circular vectoring: (x,y)=(0.6,0.4) -> x=Kc*sqrt(x^2+y^2), z=atan(y/x)
        run(2'd1, 1'b1, 16'sd9830, 16'sd6554, 16'sd0);
        $display(" circ-vec  (0.6,0.4)  mag: rtl %8.5f  exact %8.5f | atan: rtl %8.5f  exact %8.5f",
                 $signed(x_out)/SCALE, kc*$sqrt(0.6*0.6+0.4*0.4), $signed(z_out)/SCALE, $atan(0.4/0.6));
        // 4) linear vectoring: (x,y)=(0.8,0.5) -> z=y/x
        run(2'd0, 1'b1, 16'sd13107, 16'sd8192, 16'sd0);
        $display(" lin-vec   0.5/0.8    div: rtl %8.5f  exact %8.5f",
                 $signed(z_out)/SCALE, 0.5/0.8);
        $display("==================================================================");
        $finish;
    end
endmodule
