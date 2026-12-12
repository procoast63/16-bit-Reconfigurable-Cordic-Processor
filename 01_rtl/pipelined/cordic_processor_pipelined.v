// cordic_processor_pipelined.v — 16-bit reconfigurable CORDIC processor, PIPELINED version.
// WHAT: Same op codes and same results as cordic_processor.v (RAW, cosh, sinh, exp, tanh, sigmoid,
//       relu, leaky), but built from TWO pipelined engines in series: engine A does the hyperbolic
//       (or RAW) pass, engine B does the linear-vectoring divide for tanh/sigmoid; ops that need no
//       divide ride through B on the pass-through lane (coord = 3). Accepts a new op EVERY clock.
// WHY : the iterative processor reuses one engine over time (20 or 38 clocks per op); this one
//       spends area to remove the waiting. Every op has the same latency (39 clocks), so results
//       leave in the order they entered with no stalls or reordering logic. Bit-exact twin of the
//       iterative processor: same rounding (round-half-up), same clamp, same saturation.
`timescale 1ns/1ps
module cordic_processor_pipelined #(
    parameter WIDTH = 16                         // must equal ROM_WIDTH in cordic_rom.vh
) (
    input  wire                    clk,
    input  wire                    rst_n,        // async active-low reset (valid bits only)
    input  wire                    in_valid,     // 1 = a new op enters this clock
    input  wire [2:0]              op,           // same codes as cordic_processor.v
    input  wire [1:0]              coord,        // RAW only
    input  wire                    vectoring,    // RAW only
    input  wire signed [WIDTH-1:0] x_in,         // RAW: x ; functions: argument a
    input  wire signed [WIDTH-1:0] y_in,         // RAW only
    input  wire signed [WIDTH-1:0] z_in,         // RAW only
    output reg                     out_valid,    // 1 = outputs below hold a finished op
    output reg  signed [WIDTH-1:0] x_out,        // RAW results
    output reg  signed [WIDTH-1:0] y_out,
    output reg  signed [WIDTH-1:0] z_out,
    output reg  signed [WIDTH-1:0] result        // function result f(a)
);
    `include "cordic_rom.vh"

    localparam [2:0] OP_RAW = 3'd0, OP_COSH = 3'd1, OP_SINH = 3'd2, OP_EXP  = 3'd3,
                     OP_TANH = 3'd4, OP_SIGMOID = 3'd5, OP_RELU = 3'd6, OP_LEAKY = 3'd7;
    localparam [1:0] COORD_LIN = 2'd0, COORD_HYP = 2'd2, COORD_PASS = 2'd3;

    localparam signed [WIDTH:0] MAXV = (1 <<< (WIDTH-1)) - 1;
    localparam signed [WIDTH:0] MINV = -(1 <<< (WIDTH-1));

    // =============== front end: decode op -> engine A inputs (combinational) ===============
    wire signed [WIDTH:0] a_ext   = {x_in[WIDTH-1], x_in};
    wire signed [WIDTH:0] a_half  = (a_ext + 1) >>> 1;             // round-half-up a/2
    wire signed [WIDTH:0] a_16th  = (a_ext + 8) >>> 4;             // round-half-up a/16
    wire signed [WIDTH:0] hyp_raw = (op == OP_SIGMOID) ? a_half : a_ext;
    wire signed [WIDTH-1:0] hyp_arg = (hyp_raw >  ZMAX_HYP) ?  ZMAX_HYP :
                                      (hyp_raw < -ZMAX_HYP) ? -ZMAX_HYP : hyp_raw[WIDTH-1:0];

    reg  [1:0]              a_coord;
    reg                     a_vec;
    reg  signed [WIDTH-1:0] a_x, a_y, a_z;
    always @(*) begin
        case (op)
            OP_RAW:   begin a_coord = coord;      a_vec = vectoring;
                            a_x = x_in;           a_y = y_in;  a_z = z_in; end
            OP_RELU:  begin a_coord = COORD_PASS; a_vec = 1'b0;           // result carried in x
                            a_x = x_in[WIDTH-1] ? {WIDTH{1'b0}} : x_in; a_y = 0; a_z = 0; end
            OP_LEAKY: begin a_coord = COORD_PASS; a_vec = 1'b0;
                            a_x = x_in[WIDTH-1] ? a_16th[WIDTH-1:0] : x_in; a_y = 0; a_z = 0; end
            default:  begin a_coord = COORD_HYP;  a_vec = 1'b0;           // cosh/sinh/exp/tanh/sigmoid
                            a_x = INV_GAIN_HYP;   a_y = 0;     a_z = hyp_arg; end
        endcase
    end

    // =============== engine A ===============
    wire                    a_ov;
    wire signed [WIDTH-1:0] a_xo, a_yo, a_zo;
    wire [2:0]              a_op;
    pipelined_cordic #(.WIDTH(WIDTH), .TAG_W(3)) u_engine_a (
        .clk(clk), .rst_n(rst_n), .in_valid(in_valid), .coord(a_coord), .vectoring(a_vec),
        .x_in(a_x), .y_in(a_y), .z_in(a_z), .tag_in(op),
        .out_valid(a_ov), .x_out(a_xo), .y_out(a_yo), .z_out(a_zo), .tag_out(a_op));

    // =============== middle: engine A outputs -> engine B inputs (combinational) ===============
    wire signed [WIDTH:0]   exp_sum = {a_xo[WIDTH-1], a_xo} + {a_yo[WIDTH-1], a_yo};
    wire signed [WIDTH-1:0] exp_sat = (exp_sum > MAXV) ? MAXV[WIDTH-1:0] :
                                      (exp_sum < MINV) ? MINV[WIDTH-1:0] : exp_sum[WIDTH-1:0];
    reg  [1:0]              b_coord;
    reg                     b_vec;
    reg  signed [WIDTH-1:0] b_x, b_y, b_z;
    always @(*) begin
        b_coord = COORD_PASS; b_vec = 1'b0; b_x = a_xo; b_y = a_yo; b_z = a_zo;   // default: pass
        case (a_op)
            OP_COSH:    b_x = a_xo;
            OP_SINH:    b_x = a_yo;
            OP_EXP:     b_x = exp_sat;
            OP_TANH,
            OP_SIGMOID: begin b_coord = COORD_LIN; b_vec = 1'b1;              // z = sinh / cosh
                              b_x = a_xo; b_y = a_yo; b_z = 0; end
            default:    ;                                                    // RAW, RELU, LEAKY
        endcase
    end

    // =============== engine B ===============
    wire                    b_ov;
    wire signed [WIDTH-1:0] b_xo, b_yo, b_zo;
    wire [2:0]              b_op;
    pipelined_cordic #(.WIDTH(WIDTH), .TAG_W(3)) u_engine_b (
        .clk(clk), .rst_n(rst_n), .in_valid(a_ov), .coord(b_coord), .vectoring(b_vec),
        .x_in(b_x), .y_in(b_y), .z_in(b_z), .tag_in(a_op),
        .out_valid(b_ov), .x_out(b_xo), .y_out(b_yo), .z_out(b_zo), .tag_out(b_op));

    // =============== back end: final result register ===============
    wire signed [WIDTH+1:0] sig_sum = {{2{b_zo[WIDTH-1]}}, b_zo} + ONE_FX + 1;  // (1+tanh)/2, RHU
    wire signed [WIDTH+1:0] sig_val = sig_sum >>> 1;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) out_valid <= 1'b0;
        else        out_valid <= b_ov;
    end
    always @(posedge clk) begin
        x_out <= b_xo; y_out <= b_yo; z_out <= b_zo;
        case (b_op)
            OP_TANH:    result <= b_zo;
            OP_SIGMOID: result <= sig_val[WIDTH-1:0];
            OP_RAW:     result <= 0;
            default:    result <= b_xo;                // cosh, sinh, exp, relu, leaky
        endcase
    end
endmodule
