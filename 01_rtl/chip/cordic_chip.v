// cordic_chip.v — CHIP-LEVEL TOP for tapeout: cordic_processor behind a narrow, registered pin interface.
// WHAT: 42 signal pins instead of ~120. One 16-bit input bus loads 4 internal registers (CONFIG, X, Y, Z)
//       using ld + ld_sel; one 16-bit output bus reads 4 results (RESULT, X, Y, Z) using out_sel.
//       All 14 operations of cordic_processor remain available. Adds a 2-flop reset synchronizer,
//       registers every input and output, and turns the start pin into a single-clock pulse.
// WHY : every pin of a real chip needs a ~100 um I/O pad; fewer pins = smaller die and an easier pad
//       ring. Registered I/O and a synchronized reset remove I/O-timing and reset-recovery problems in
//       signoff. The verified processor/engine RTL is NOT modified, only wrapped.
`timescale 1ns/1ps
module cordic_chip #(
    parameter WIDTH = 16
) (
    input  wire             clk,
    input  wire             rst_n,      // async active-low from the pad; synchronized inside
    input  wire [WIDTH-1:0] data_in,    // shared input bus
    input  wire [1:0]       ld_sel,     // 0 = CONFIG, 1 = X (or function argument), 2 = Y, 3 = Z
    input  wire             ld,         // 1 = write data_in into the register chosen by ld_sel
    input  wire             start,      // rising edge starts one operation (can be held high)
    input  wire [1:0]       out_sel,    // 0 = RESULT, 1 = X_OUT, 2 = Y_OUT, 3 = Z_OUT
    output reg  [WIDTH-1:0] data_out,   // shared output bus (registered)
    output reg              done,       // 1-clock pulse: data_out is valid for the new results
    output reg              busy
);
    // CONFIG register bit map (load with ld_sel = 0):
    //   [2:0] op         0 RAW, 1 cosh, 2 sinh, 3 exp, 4 tanh, 5 sigmoid, 6 relu, 7 leaky
    //   [4:3] coord      RAW only: 0 linear, 1 circular, 2 hyperbolic
    //   [5]   vectoring  RAW only: 0 rotation, 1 vectoring
    //   [15:6] unused (write 0)

    // ---------------- reset synchronizer: async assert, sync de-assert ----------------
    reg [1:0] rst_sync;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) rst_sync <= 2'b00;
        else        rst_sync <= {rst_sync[0], 1'b1};
    end
    wire rst_n_s = rst_sync[1];

    // ---------------- input pin registers ----------------
    reg [WIDTH-1:0] din_q;
    reg [1:0]       ld_sel_q, out_sel_q;
    reg             ld_q, start_q, start_qq;
    always @(posedge clk or negedge rst_n_s) begin
        if (!rst_n_s) begin
            din_q <= 0; ld_sel_q <= 0; out_sel_q <= 0; ld_q <= 1'b0; start_q <= 1'b0; start_qq <= 1'b0;
        end else begin
            din_q <= data_in; ld_sel_q <= ld_sel; out_sel_q <= out_sel;
            ld_q  <= ld;      start_q  <= start;  start_qq  <= start_q;
        end
    end
    wire start_pulse = start_q & ~start_qq;          // rising edge -> exactly one clock

    // ---------------- operand / configuration registers ----------------
    reg [5:0]       cfg;
    reg [WIDTH-1:0] x_reg, y_reg, z_reg;
    always @(posedge clk or negedge rst_n_s) begin
        if (!rst_n_s) begin
            cfg <= 0; x_reg <= 0; y_reg <= 0; z_reg <= 0;
        end else if (ld_q) begin
            case (ld_sel_q)
                2'd0: cfg   <= din_q[5:0];
                2'd1: x_reg <= din_q;
                2'd2: y_reg <= din_q;
                2'd3: z_reg <= din_q;
            endcase
        end
    end

    // ---------------- the verified processor ----------------
    wire signed [WIDTH-1:0] p_x, p_y, p_z, p_res;
    wire                    p_done, p_busy;
    cordic_processor #(.WIDTH(WIDTH)) u_core (
        .clk(clk), .rst_n(rst_n_s), .start(start_pulse),
        .op(cfg[2:0]), .coord(cfg[4:3]), .vectoring(cfg[5]),
        .x_in(x_reg), .y_in(y_reg), .z_in(z_reg),
        .x_out(p_x), .y_out(p_y), .z_out(p_z), .result(p_res),
        .done(p_done), .busy(p_busy));

    // ---------------- output pin registers ----------------
    always @(posedge clk or negedge rst_n_s) begin
        if (!rst_n_s) begin
            data_out <= 0; done <= 1'b0; busy <= 1'b0;
        end else begin
            case (out_sel_q)
                2'd0: data_out <= p_res;
                2'd1: data_out <= p_x;
                2'd2: data_out <= p_y;
                default: data_out <= p_z;
            endcase
            done <= p_done;            // delayed with data_out so both arrive on the same clock
            busy <= p_busy | start_pulse;
        end
    end
endmodule
