// unified_cordic.v — iterative unified CORDIC engine (Walther form), 16-bit default (Q2.14).
// WHAT: ONE shift-add datapath, runtime-selected: coord = linear/circular/hyperbolic,
//       vectoring = 0 (rotation, drive z->0) / 1 (vectoring, drive y->0). One micro-rotation
//       per clock; done pulses when the per-coord step count (from the ROM) is reached.
// WHY : the core of the processor. Shift/angle tables come from cordic_rom.vh, generated
//       from the Python golden model, so WIDTH/ITERS changes cannot desync RTL and model.
//       Verilog-2001, synthesizable (case-ROM functions, no initial blocks, no reals).
`timescale 1ns/1ps
module unified_cordic #(
    parameter WIDTH = 16                       // must equal ROM_WIDTH in cordic_rom.vh
) (
    input  wire                    clk,
    input  wire                    rst_n,      // async active-low reset
    input  wire                    start,      // 1-cycle pulse, ignored while busy
    input  wire [1:0]              coord,      // 0=LINEAR 1=CIRCULAR 2=HYPERBOLIC
    input  wire                    vectoring,  // 0=rotation 1=vectoring
    input  wire signed [WIDTH-1:0] x_in,
    input  wire signed [WIDTH-1:0] y_in,
    input  wire signed [WIDTH-1:0] z_in,
    output reg  signed [WIDTH-1:0] x_out,
    output reg  signed [WIDTH-1:0] y_out,
    output reg  signed [WIDTH-1:0] z_out,
    output reg                     done,       // 1-cycle pulse, outputs valid with it
    output reg                     busy
);
    `include "cordic_rom.vh"

    localparam [1:0] COORD_LIN = 2'd0, COORD_CIRC = 2'd1, COORD_HYP = 2'd2;

    // Elaboration-time guard: a ROM generated for another WIDTH must not compile.
    generate
        if (WIDTH != ROM_WIDTH) begin : g_width_check
            ERROR_cordic_rom_vh_WIDTH_mismatch_regenerate_rom u_err ();
        end
    endgenerate

    // ---------------- state ----------------
    reg signed [WIDTH-1:0] x_r, y_r, z_r;
    reg        [1:0]       coord_r;
    reg                    vec_r;
    reg        [5:0]       step;

    // ---------------- one micro-rotation (combinational) ----------------
    wire        [4:0]       shamt   = rom_shift(coord_r, step);
    wire signed [WIDTH-1:0] angle   = rom_angle(coord_r, step);
    wire        [5:0]       n_steps = rom_nsteps(coord_r);

    wire signed [WIDTH-1:0] x_sh = x_r >>> shamt;   // arithmetic (sign-preserving) shift
    wire signed [WIDTH-1:0] y_sh = y_r >>> shamt;

    // d = +1 : rotation -> z >= 0 ; vectoring -> y < 0
    wire d_pos = vec_r ? y_r[WIDTH-1] : ~z_r[WIDTH-1];

    // x update: circular x - d*y_sh ; hyperbolic x + d*y_sh ; linear x unchanged
    reg signed [WIDTH-1:0] x_nxt;
    always @(*) begin
        case (coord_r)
            COORD_CIRC: x_nxt = d_pos ? (x_r - y_sh) : (x_r + y_sh);
            COORD_HYP:  x_nxt = d_pos ? (x_r + y_sh) : (x_r - y_sh);
            default:    x_nxt = x_r;
        endcase
    end
    wire signed [WIDTH-1:0] y_nxt = d_pos ? (y_r + x_sh)  : (y_r - x_sh);
    wire signed [WIDTH-1:0] z_nxt = d_pos ? (z_r - angle) : (z_r + angle);

    wire last_step = (step == n_steps - 6'd1);

    // ---------------- control + registers ----------------
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            x_r <= 0; y_r <= 0; z_r <= 0; coord_r <= COORD_LIN; vec_r <= 1'b0; step <= 6'd0;
            x_out <= 0; y_out <= 0; z_out <= 0; done <= 1'b0; busy <= 1'b0;
        end else begin
            done <= 1'b0;
            if (start && !busy) begin
                x_r <= x_in; y_r <= y_in; z_r <= z_in;
                coord_r <= coord; vec_r <= vectoring;
                step <= 6'd0; busy <= 1'b1;
            end else if (busy) begin
                x_r <= x_nxt; y_r <= y_nxt; z_r <= z_nxt;
                if (last_step) begin
                    x_out <= x_nxt; y_out <= y_nxt; z_out <= z_nxt;
                    done  <= 1'b1;  busy <= 1'b0;
                end else begin
                    step <= step + 6'd1;
                end
            end
        end
    end
endmodule
