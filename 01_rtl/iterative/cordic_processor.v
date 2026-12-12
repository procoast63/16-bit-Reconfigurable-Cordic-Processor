// cordic_processor.v — 16-bit reconfigurable CORDIC processor (top level, iterative engine).
// WHAT: One shared unified_cordic engine + a control FSM. op selects either RAW access to any of
//       the 6 engine operations (x/y/z in, x/y/z out) or a function of a = x_in:
//       cosh, sinh, exp, tanh, sigmoid (1 or 2 engine passes) and relu, leaky-relu (no engine).
// WHY : this is the "processor" of Objective 1: runtime-selectable functions on one datapath.
//       All rounding (a/2, a/16, (1+t)/2) is round-half-up to match the golden model bit-exactly
//       (the old 12-bit wrapper truncated, which is why it needed a 3-LSB tolerance).
//       In-domain only: hyperbolic argument is clamped to +-ZMAX_HYP (~1.118); exp saturates.
`timescale 1ns/1ps
module cordic_processor #(
    parameter WIDTH = 16                         // must equal ROM_WIDTH in cordic_rom.vh
) (
    input  wire                    clk,
    input  wire                    rst_n,        // async active-low reset
    input  wire                    start,        // 1-cycle pulse, ignored while busy
    input  wire [2:0]              op,           // see OP_* below
    input  wire [1:0]              coord,        // RAW only: 0 lin, 1 circ, 2 hyp
    input  wire                    vectoring,    // RAW only: 0 rotation, 1 vectoring
    input  wire signed [WIDTH-1:0] x_in,         // RAW: x ; functions: argument a
    input  wire signed [WIDTH-1:0] y_in,         // RAW only
    input  wire signed [WIDTH-1:0] z_in,         // RAW only
    output reg  signed [WIDTH-1:0] x_out,        // RAW results (engine x, y, z)
    output reg  signed [WIDTH-1:0] y_out,
    output reg  signed [WIDTH-1:0] z_out,
    output reg  signed [WIDTH-1:0] result,       // function result f(a)
    output reg                     done,         // 1-cycle pulse, outputs valid with it
    output wire                    busy
);
    `include "cordic_rom.vh"                     // ROM_*, INV_GAIN_HYP, ZMAX_HYP, ONE_FX

    // ---------------- op codes ----------------
    localparam [2:0] OP_RAW = 3'd0, OP_COSH = 3'd1, OP_SINH = 3'd2, OP_EXP  = 3'd3,
                     OP_TANH = 3'd4, OP_SIGMOID = 3'd5, OP_RELU = 3'd6, OP_LEAKY = 3'd7;
    localparam [1:0] COORD_LIN = 2'd0, COORD_HYP = 2'd2;

    // ---------------- FSM states ----------------
    localparam [1:0] S_IDLE = 2'd0, S_PASS1 = 2'd1, S_PASS2 = 2'd2;
    reg [1:0] state;
    reg [2:0] op_r;
    assign busy = (state != S_IDLE);

    localparam signed [WIDTH:0] MAXV = (1 <<< (WIDTH-1)) - 1;     // +32767 at 16 bits
    localparam signed [WIDTH:0] MINV = -(1 <<< (WIDTH-1));        // -32768

    // ---------------- engine instance + its input registers ----------------
    reg                    eng_start, eng_vec;
    reg  [1:0]             eng_coord;
    reg  signed [WIDTH-1:0] eng_x, eng_y, eng_z;
    wire signed [WIDTH-1:0] eng_xo, eng_yo, eng_zo;
    wire                   eng_done, eng_busy;

    unified_cordic #(.WIDTH(WIDTH)) u_engine (
        .clk(clk), .rst_n(rst_n), .start(eng_start), .coord(eng_coord), .vectoring(eng_vec),
        .x_in(eng_x), .y_in(eng_y), .z_in(eng_z),
        .x_out(eng_xo), .y_out(eng_yo), .z_out(eng_zo), .done(eng_done), .busy(eng_busy));

    // ---------------- combinational helpers (one extra bit => no overflow) ----------------
    wire signed [WIDTH:0] a_ext     = {x_in[WIDTH-1], x_in};
    wire signed [WIDTH:0] a_half    = (a_ext + 1) >>> 1;          // round-half-up a/2
    wire signed [WIDTH:0] a_16th    = (a_ext + 8) >>> 4;          // round-half-up a/16
    // hyperbolic argument: a (or a/2 for sigmoid), clamped to the convergence range
    wire signed [WIDTH:0] hyp_raw   = (op == OP_SIGMOID) ? a_half : a_ext;
    wire signed [WIDTH-1:0] hyp_arg = (hyp_raw >  ZMAX_HYP) ?  ZMAX_HYP :
                                      (hyp_raw < -ZMAX_HYP) ? -ZMAX_HYP : hyp_raw[WIDTH-1:0];
    // exp = cosh + sinh, saturated to the Q-range
    wire signed [WIDTH:0]   exp_sum = {eng_xo[WIDTH-1], eng_xo} + {eng_yo[WIDTH-1], eng_yo};
    wire signed [WIDTH-1:0] exp_sat = (exp_sum > MAXV) ? MAXV[WIDTH-1:0] :
                                      (exp_sum < MINV) ? MINV[WIDTH-1:0] : exp_sum[WIDTH-1:0];
    // sigmoid = (1 + tanh(a/2)) / 2, round-half-up
    wire signed [WIDTH+1:0] sig_sum = {{2{eng_zo[WIDTH-1]}}, eng_zo} + ONE_FX + 1;
    wire signed [WIDTH+1:0] sig_val = sig_sum >>> 1;

    // ---------------- control ----------------
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= S_IDLE; op_r <= OP_RAW; done <= 1'b0;
            eng_start <= 1'b0; eng_coord <= COORD_LIN; eng_vec <= 1'b0;
            eng_x <= 0; eng_y <= 0; eng_z <= 0;
            x_out <= 0; y_out <= 0; z_out <= 0; result <= 0;
        end else begin
            done <= 1'b0; eng_start <= 1'b0;                 // default: pulses last 1 cycle
            case (state)
            S_IDLE: if (start) begin
                op_r <= op;
                case (op)
                OP_RELU: begin                               // no engine: max(0, a)
                    result <= x_in[WIDTH-1] ? {WIDTH{1'b0}} : x_in; done <= 1'b1;
                end
                OP_LEAKY: begin                              // no engine: a>0 ? a : a/16
                    result <= x_in[WIDTH-1] ? a_16th[WIDTH-1:0] : x_in; done <= 1'b1;
                end
                OP_RAW: begin                                // pass straight to the engine
                    eng_coord <= coord; eng_vec <= vectoring;
                    eng_x <= x_in; eng_y <= y_in; eng_z <= z_in;
                    eng_start <= 1'b1; state <= S_PASS1;
                end
                default: begin                               // cosh/sinh/exp/tanh/sigmoid
                    eng_coord <= COORD_HYP; eng_vec <= 1'b0; // pass 1: hyperbolic rotation
                    eng_x <= INV_GAIN_HYP; eng_y <= 0; eng_z <= hyp_arg;
                    eng_start <= 1'b1; state <= S_PASS1;
                end
                endcase
            end
            S_PASS1: if (eng_done) begin
                case (op_r)
                OP_RAW:  begin x_out <= eng_xo; y_out <= eng_yo; z_out <= eng_zo;
                               done <= 1'b1; state <= S_IDLE; end
                OP_COSH: begin result <= eng_xo;  done <= 1'b1; state <= S_IDLE; end
                OP_SINH: begin result <= eng_yo;  done <= 1'b1; state <= S_IDLE; end
                OP_EXP:  begin result <= exp_sat; done <= 1'b1; state <= S_IDLE; end
                default: begin                               // tanh/sigmoid: pass 2 = sinh/cosh
                    eng_coord <= COORD_LIN; eng_vec <= 1'b1;  // linear vectoring: z = y/x
                    eng_x <= eng_xo; eng_y <= eng_yo; eng_z <= 0;
                    eng_start <= 1'b1; state <= S_PASS2;
                end
                endcase
            end
            S_PASS2: if (eng_done) begin
                result <= (op_r == OP_SIGMOID) ? sig_val[WIDTH-1:0] : eng_zo;
                done <= 1'b1; state <= S_IDLE;
            end
            default: state <= S_IDLE;
            endcase
        end
    end
endmodule
