// pipelined_cordic.v — fully PIPELINED unified CORDIC engine (Walther form), 16-bit default (Q2.14).
// WHAT: Same maths and same 6 operations as unified_cordic.v (coord = lin/circ/hyp, vectoring =
//       rotation/vectoring), but unrolled: one hardware stage per micro-rotation (18 stages =
//       longest mode, hyperbolic). A new input can enter EVERY clock; results leave 19 clocks later.
// WHY : the iterative engine is small but gives one result per ~18 clocks; this one is ~18x larger
//       but gives one result per clock. Building both from the SAME ROM is the iterative-vs-
//       pipelined comparison of the project. coord = 3 is a pass-through (NOP) lane, used by the
//       pipelined processor to carry results that need no CORDIC work. Verilog-2001, synthesizable.
`timescale 1ns/1ps
module pipelined_cordic #(
    parameter WIDTH = 16,                        // must equal ROM_WIDTH in cordic_rom.vh
    parameter TAG_W = 1                          // user sideband carried alongside each sample
) (
    input  wire                    clk,
    input  wire                    rst_n,        // async active-low reset (valid bits only)
    input  wire                    in_valid,     // 1 = a new sample enters this clock
    input  wire [1:0]              coord,        // 0 LINEAR, 1 CIRCULAR, 2 HYPERBOLIC, 3 PASS-THROUGH
    input  wire                    vectoring,    // 0 rotation (z->0), 1 vectoring (y->0)
    input  wire signed [WIDTH-1:0] x_in,
    input  wire signed [WIDTH-1:0] y_in,
    input  wire signed [WIDTH-1:0] z_in,
    input  wire [TAG_W-1:0]        tag_in,
    output wire                    out_valid,    // 1 = x/y/z/tag_out hold a finished sample
    output wire signed [WIDTH-1:0] x_out,
    output wire signed [WIDTH-1:0] y_out,
    output wire signed [WIDTH-1:0] z_out,
    output wire [TAG_W-1:0]        tag_out
);
    `include "cordic_rom.vh"                     // rom_shift / rom_angle / rom_nsteps, ROM_MAX_STEPS

    localparam NSTAGE = ROM_MAX_STEPS;           // 18 for 16 iterations (hyperbolic repeats 4, 13)
    localparam [1:0] COORD_LIN = 2'd0, COORD_CIRC = 2'd1, COORD_HYP = 2'd2;

    generate
        if (WIDTH != ROM_WIDTH) begin : g_width_check
            ERROR_cordic_rom_vh_WIDTH_mismatch_regenerate_rom u_err ();
        end
    endgenerate

    // ---------------- pipeline buses: slot 0 = input register, slot k+1 = after stage k ----------
    // Each slot is a slice of a flat wire bus; the flip-flops themselves live inside each stage's
    // generate block (no 2-D arrays -> clean in Vivado, Genus and Yosys).
    wire [NSTAGE:0]            v_b;
    wire [2*(NSTAGE+1)-1:0]    c_b;
    wire [NSTAGE:0]            m_b;
    wire [WIDTH*(NSTAGE+1)-1:0] x_b, y_b, z_b;
    wire [TAG_W*(NSTAGE+1)-1:0] t_b;

    // input register (slot 0)
    reg                    v0;
    reg        [1:0]       c0;
    reg                    m0;
    reg signed [WIDTH-1:0] x0, y0, z0;
    reg        [TAG_W-1:0] t0;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) v0 <= 1'b0;
        else        v0 <= in_valid;
    end
    always @(posedge clk) begin                   // datapath needs no reset (valid qualifies it)
        c0 <= coord; m0 <= vectoring; t0 <= tag_in;
        x0 <= x_in;  y0 <= y_in;      z0 <= z_in;
    end
    assign v_b[0] = v0;                 assign c_b[1:0] = c0;           assign m_b[0] = m0;
    assign x_b[WIDTH-1:0] = x0;         assign y_b[WIDTH-1:0] = y0;     assign z_b[WIDTH-1:0] = z0;
    assign t_b[TAG_W-1:0] = t0;

    // ---------------- one stage per micro-rotation ----------------
    genvar k;
    generate
        for (k = 0; k < NSTAGE; k = k + 1) begin : g_stage
            // Per-stage CONSTANTS (evaluated at elaboration): one shift + one angle per mode.
            localparam [4:0]       SH_LIN  = rom_shift(COORD_LIN,  k);
            localparam [4:0]       SH_CIRC = rom_shift(COORD_CIRC, k);
            localparam [4:0]       SH_HYP  = rom_shift(COORD_HYP,  k);
            localparam signed [WIDTH-1:0] A_LIN  = rom_angle(COORD_LIN,  k);
            localparam signed [WIDTH-1:0] A_CIRC = rom_angle(COORD_CIRC, k);
            localparam signed [WIDTH-1:0] A_HYP  = rom_angle(COORD_HYP,  k);
            localparam             ACT_LIN  = (k < rom_nsteps(COORD_LIN));   // stage used by mode?
            localparam             ACT_CIRC = (k < rom_nsteps(COORD_CIRC));
            localparam             ACT_HYP  = (k < rom_nsteps(COORD_HYP));

            wire                    vs = v_b[k];
            wire        [1:0]       c  = c_b[2*k +: 2];
            wire                    ms = m_b[k];
            wire signed [WIDTH-1:0] xs = x_b[WIDTH*k +: WIDTH];
            wire signed [WIDTH-1:0] ys = y_b[WIDTH*k +: WIDTH];
            wire signed [WIDTH-1:0] zs = z_b[WIDTH*k +: WIDTH];
            wire        [TAG_W-1:0] ts = t_b[TAG_W*k +: TAG_W];

            // fixed shifts are just wiring; a 3-way mux picks the one for this sample's mode
            wire signed [WIDTH-1:0] x_sh = (c == COORD_CIRC) ? (xs >>> SH_CIRC) :
                                           (c == COORD_HYP)  ? (xs >>> SH_HYP)  : (xs >>> SH_LIN);
            wire signed [WIDTH-1:0] y_sh = (c == COORD_CIRC) ? (ys >>> SH_CIRC) :
                                           (c == COORD_HYP)  ? (ys >>> SH_HYP)  : (ys >>> SH_LIN);
            wire signed [WIDTH-1:0] ang  = (c == COORD_CIRC) ? A_CIRC :
                                           (c == COORD_HYP)  ? A_HYP  : A_LIN;
            wire active = (c == COORD_LIN)  ? ACT_LIN  :
                          (c == COORD_CIRC) ? ACT_CIRC :
                          (c == COORD_HYP)  ? ACT_HYP  : 1'b0;               // coord 3: pass-through

            // d = +1 : rotation -> z >= 0 ; vectoring -> y < 0   (identical to unified_cordic.v)
            wire d_pos = ms ? ys[WIDTH-1] : ~zs[WIDTH-1];

            reg signed [WIDTH-1:0] x_nxt;
            always @(*) begin
                case (c)
                    COORD_CIRC: x_nxt = d_pos ? (xs - y_sh) : (xs + y_sh);
                    COORD_HYP:  x_nxt = d_pos ? (xs + y_sh) : (xs - y_sh);
                    default:    x_nxt = xs;
                endcase
            end
            wire signed [WIDTH-1:0] y_nxt = d_pos ? (ys + x_sh) : (ys - x_sh);
            wire signed [WIDTH-1:0] z_nxt = d_pos ? (zs - ang)  : (zs + ang);

            // this stage's pipeline register
            reg                    v_q;
            reg        [1:0]       c_q;
            reg                    m_q;
            reg signed [WIDTH-1:0] x_q, y_q, z_q;
            reg        [TAG_W-1:0] t_q;
            always @(posedge clk or negedge rst_n) begin
                if (!rst_n) v_q <= 1'b0;
                else        v_q <= vs;
            end
            always @(posedge clk) begin
                c_q <= c;  m_q <= ms;  t_q <= ts;
                x_q <= active ? x_nxt : xs;
                y_q <= active ? y_nxt : ys;
                z_q <= active ? z_nxt : zs;
            end
            assign v_b[k+1]                     = v_q;
            assign c_b[2*(k+1) +: 2]            = c_q;
            assign m_b[k+1]                     = m_q;
            assign x_b[WIDTH*(k+1) +: WIDTH]    = x_q;
            assign y_b[WIDTH*(k+1) +: WIDTH]    = y_q;
            assign z_b[WIDTH*(k+1) +: WIDTH]    = z_q;
            assign t_b[TAG_W*(k+1) +: TAG_W]    = t_q;
        end
    endgenerate

    assign out_valid = v_b[NSTAGE];
    assign x_out     = x_b[WIDTH*NSTAGE +: WIDTH];
    assign y_out     = y_b[WIDTH*NSTAGE +: WIDTH];
    assign z_out     = z_b[WIDTH*NSTAGE +: WIDTH];
    assign tag_out   = t_b[TAG_W*NSTAGE +: TAG_W];
endmodule
