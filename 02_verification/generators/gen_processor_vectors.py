"""
gen_processor_vectors.py — golden-model test vectors for cordic_processor.v.
WHAT: 1200 random arguments for each function op (cosh, sinh, exp, tanh, sigmoid, relu, leaky)
      plus 300 RAW vectors per engine mode (reusing gen_engine_vectors.draw). Expected results
      come from cordic_golden's hardware-matching references (cosh_sinh, exp_direct,
      tanh_direct, sigmoid_direct, relu, leaky_hw) at the chosen width/iterations.
WHY : the processor must match the SAME model the report numbers come from. Any vector whose
      engine passes would overflow the W-bit registers is rejected and counted (should be 0).
      Vectors are shuffled so every op type is mixed in the stream (pipelined TB needs this).
Run : python3 gen_processor_vectors.py --width 16 --frac 14 --iters 16
"""
import argparse
import random
from fixedpoint import Fixed
from cordic_golden import (_cordic, _tables, CIRCULAR, LINEAR, HYPERBOLIC,
                           cosh_sinh, exp_direct, tanh_direct, sigmoid_direct, relu, leaky_hw)
from gen_engine_vectors import trace_in_range, draw, COORD_CODE

OP = dict(RAW=0, COSH=1, SINH=2, EXP=3, TANH=4, SIGMOID=5, RELU=6, LEAKY=7)  # = cordic_processor.v


def hyp_passes_ok(a_code, sigmoid, needs_div, fmt, iters):
    """Replay the hardware's engine passes for one argument and check for overflow."""
    th = _tables(fmt.width, fmt.frac, iters, HYPERBOLIC)
    z = (a_code + 1) >> 1 if sigmoid else a_code
    zmax = int(fmt.to_fixed(th.zmax))
    z = max(-zmax, min(zmax, z))
    if not trace_in_range(HYPERBOLIC, True, th.inv_gain_code, 0, z, fmt, iters):
        return False
    if needs_div:
        ch, sh, _ = _cordic(HYPERBOLIC, True, th.inv_gain_code, 0, z, fmt, iters)
        if not trace_in_range(LINEAR, False, ch, sh, 0, fmt, iters):
            return False
    return True


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--width", type=int, default=16)
    ap.add_argument("--frac", type=int, default=14)
    ap.add_argument("--iters", type=int, default=16)
    ap.add_argument("--per-func", type=int, default=1200)
    ap.add_argument("--per-raw", type=int, default=300)
    ap.add_argument("--seed", type=int, default=2027)
    ap.add_argument("--out", default="vec_processor.txt")
    a = ap.parse_args()
    fmt = Fixed(a.width, a.frac); it = a.iters
    rng = random.Random(a.seed)
    hexd = (a.width + 3) // 4
    h = lambda c: f"{int(fmt.to_bits(int(c))):0{hexd}x}"
    q = lambda v: int(fmt.to_fixed(v))
    real = lambda c: float(fmt.to_float(c))
    lo, hi = fmt.min_code, fmt.max_code

    # argument ranges (codes). Hyperbolic ranges go slightly past ZMAX (~1.118) to test the clamp.
    ranges = dict(COSH=(-1.3, 1.3), SINH=(-1.3, 1.3), EXP=(-1.3, 0.8), TANH=(-1.3, 1.3),
                  SIGMOID=(fmt.min_val, fmt.max_val), RELU=(fmt.min_val, fmt.max_val),
                  LEAKY=(fmt.min_val, fmt.max_val))
    golden = dict(
        COSH=lambda x: q(cosh_sinh(x, fmt, it)[0]),
        SINH=lambda x: q(cosh_sinh(x, fmt, it)[1]),
        EXP=lambda x: q(exp_direct(x, fmt, it)),
        TANH=lambda x: q(tanh_direct(x, fmt, it)),
        SIGMOID=lambda x: q(sigmoid_direct(x, fmt, it)),
        RELU=lambda x: q(relu(x, fmt, it)),
        LEAKY=lambda x: q(leaky_hw(x, fmt, it)),
    )
    lines, rejected = [], 0
    for name in ("COSH", "SINH", "EXP", "TANH", "SIGMOID", "RELU", "LEAKY"):
        r0, r1 = ranges[name]
        n = 0
        while n < a.per_func:
            code = max(lo, min(hi, q(rng.uniform(r0, r1))))
            if name not in ("RELU", "LEAKY") and not hyp_passes_ok(
                    code, name == "SIGMOID", name in ("TANH", "SIGMOID"), fmt, it):
                rejected += 1
                continue
            exp_res = golden[name](real(code))
            lines.append(f"{OP[name]} 0 0 {h(code)} {h(0)} {h(0)} {h(exp_res)} {h(0)} {h(0)}")
            n += 1
    for mode in (LINEAR, CIRCULAR, HYPERBOLIC):           # RAW path: same draws as engine TB
        for rotation in (True, False):
            n = 0
            while n < a.per_raw:
                xr, yr, zr = draw(mode, rotation, rng, fmt, it)
                x, y, z = q(xr), q(yr), q(zr)
                if not trace_in_range(mode, rotation, x, y, z, fmt, it):
                    rejected += 1
                    continue
                ex, ey, ez = _cordic(mode, rotation, x, y, z, fmt, it)
                lines.append(f"{OP['RAW']} {COORD_CODE[mode]} {0 if rotation else 1} "
                             f"{h(x)} {h(y)} {h(z)} {h(ex)} {h(ey)} {h(ez)}")
                n += 1
    rng.shuffle(lines)          # mix all ops so the pipelined TB streams a realistic op mix
    with open(a.out, "w") as f:
        f.write(f"{len(lines)}\n" + "\n".join(lines) + "\n")
    print(f"wrote {a.out}: {len(lines)} vectors ({a.per_func}/function x 7 + {a.per_raw}/raw mode x 6), "
          f"{fmt}, iters={it}, rejected(overflow)={rejected}")


if __name__ == "__main__":
    main()
