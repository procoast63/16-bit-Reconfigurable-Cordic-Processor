"""
gen_engine_vectors.py — dumps golden-model test vectors for unified_cordic.v (all 6 configs).
WHAT: For each (coord x mode) pair, draws random in-domain inputs, runs cordic_golden._cordic
      (the bit-true model) and writes "coord vec x y z exp_x exp_y exp_z" hex lines.
WHY : self-checking TB needs expected outputs from the SAME model the paper numbers come
      from. Golden ints are unbounded but RTL wraps at WIDTH bits, so every vector is traced
      step-by-step and rejected if any intermediate leaves the Q-range (overflow = domain bug).
Run : python3 gen_engine_vectors.py --width 16 --frac 14 --iters 16 --per-config 1700
"""
import argparse
import random
from fixedpoint import Fixed
from cordic_golden import _cordic, _tables, CIRCULAR, LINEAR, HYPERBOLIC

COORD_CODE = {LINEAR: 0, CIRCULAR: 1, HYPERBOLIC: 2}   # must match unified_cordic.v


def trace_in_range(mode, rotation, x, y, z, fmt, iters):
    """Same recurrence as cordic_golden._cordic, but checks every intermediate fits."""
    t = _tables(fmt.width, fmt.frac, iters, mode)
    ok = lambda v: fmt.min_code <= v <= fmt.max_code
    if not (ok(x) and ok(y) and ok(z)):
        return False
    for idx, i in enumerate(t.seq):
        d = (1 if z >= 0 else -1) if rotation else (-1 if y >= 0 else 1)
        xs, ys = x >> i, y >> i
        x, y, z = x - mode * d * ys, y + d * xs, z - d * t.e[idx]
        if not (ok(x) and ok(y) and ok(z)):
            return False
    return True


def draw(mode, rotation, rng, fmt, iters):
    """One random in-domain input triple (real values). Half gain-compensated 'function'
    inputs (cos/sin, cosh/sinh), half generic vectors to exercise all datapath paths."""
    U = rng.uniform
    tc = _tables(fmt.width, fmt.frac, iters, CIRCULAR)
    th = _tables(fmt.width, fmt.frac, iters, HYPERBOLIC)
    if mode == CIRCULAR and rotation:
        if rng.random() < 0.5:
            return fmt.to_float(tc.inv_gain_code), 0.0, U(-1.5, 1.5)
        return U(-0.55, 0.55), U(-0.55, 0.55), U(-1.5, 1.5)
    if mode == CIRCULAR and not rotation:
        return U(0.05, 0.75), U(-0.75, 0.75), U(-0.2, 0.2)
    if mode == HYPERBOLIC and rotation:
        if rng.random() < 0.5:
            return fmt.to_float(th.inv_gain_code), 0.0, U(-1.1, 1.1)
        return U(0.3, 0.8), U(-0.3, 0.3), U(-1.0, 1.0)
    if mode == HYPERBOLIC and not rotation:
        x = U(0.2, 1.9)
        return x, U(-0.8, 0.8) * x, 0.0
    if mode == LINEAR and rotation:
        return U(-1.9, 1.9), U(-0.5, 0.5), U(-0.99, 0.99)
    x = U(0.25, 1.9)                                   # LINEAR vectoring: x>0 required
    return x, U(-0.95, 0.95) * x, 0.0


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--width", type=int, default=16)
    ap.add_argument("--frac", type=int, default=14)
    ap.add_argument("--iters", type=int, default=16)
    ap.add_argument("--per-config", type=int, default=1700)
    ap.add_argument("--seed", type=int, default=2026)
    ap.add_argument("--out", default="vec_engine.txt")
    a = ap.parse_args()
    fmt = Fixed(a.width, a.frac)
    rng = random.Random(a.seed)
    hexd = (a.width + 3) // 4
    h = lambda c: f"{int(fmt.to_bits(c)):0{hexd}x}"

    lines, rejected = [], 0
    for mode in (LINEAR, CIRCULAR, HYPERBOLIC):
        for rotation in (True, False):
            n = 0
            while n < a.per_config:
                xr, yr, zr = draw(mode, rotation, rng, fmt, a.iters)
                x, y, z = fmt.to_fixed(xr), fmt.to_fixed(yr), fmt.to_fixed(zr)
                if not trace_in_range(mode, rotation, x, y, z, fmt, a.iters):
                    rejected += 1
                    continue
                ex, ey, ez = _cordic(mode, rotation, x, y, z, fmt, a.iters)
                vec = 0 if rotation else 1
                lines.append(f"{COORD_CODE[mode]} {vec} {h(x)} {h(y)} {h(z)} {h(ex)} {h(ey)} {h(ez)}")
                n += 1
    with open(a.out, "w") as f:
        f.write(f"{len(lines)}\n" + "\n".join(lines) + "\n")
    print(f"wrote {a.out}: {len(lines)} vectors ({a.per_config}/config x 6), "
          f"{fmt}, iters={a.iters}, rejected(overflow)={rejected}")


if __name__ == "__main__":
    main()
