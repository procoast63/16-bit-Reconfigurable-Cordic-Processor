"""
cordic_golden.py — Unified fixed-point CORDIC golden model (the hardware twin).
WHAT: ONE parameterized CORDIC engine (circular/linear/hyperbolic x rotation/vectoring,
      Walther unified form), plus thin per-function wrappers for every target activation
      (tanh, sigmoid, exp, softmax, gelu, swish, softplus, relu, leaky_relu) and the raw
      primitives (cos/sin, cosh/sinh, mul, div, ln). Range reduction gives full-range
      validity; everything runs in Q-format with arithmetic (truncating) shifts.
WHY : this is the numerical REFERENCE the Verilog is checked against, the thing MNIST
      swaps in, and the source of every error number. Transcendentals go through CORDIC;
      the affine/polynomial glue (x*,+,*0.5) is modeled as a fixed-point multiplier,
      exactly as the hardware splits the work. Verilog will mirror this file.
"""
import math
from functools import lru_cache
import numpy as np
from fixedpoint import Fixed, Q2_10

CIRCULAR, LINEAR, HYPERBOLIC = 1, 0, -1
LN2 = math.log(2.0)

class _Tab:
    __slots__ = ("seq", "e", "gain", "inv_gain_code", "zmax")
    def __init__(s, seq, e, gain): s.seq, s.e, s.gain = seq, e, gain

@lru_cache(maxsize=64)
def _tables(width, frac, iters, mode):
    fmt = Fixed(width, frac)
    if mode == HYPERBOLIC:
        reps, k = set(), 4
        while k <= iters: reps.add(k); k = 3*k+1
        seq = []
        for i in range(1, iters+1):
            seq.append(i)
            if i in reps: seq.append(i)
        ef = [math.atanh(2.0**-i) for i in seq]
        gain = 1.0
        for i in seq: gain *= math.sqrt(1.0 - 2.0**(-2*i))
    elif mode == CIRCULAR:
        seq = list(range(0, iters))
        ef = [math.atan(2.0**-i) for i in seq]
        gain = 1.0
        for i in seq: gain *= math.sqrt(1.0 + 2.0**(-2*i))
    else:  # LINEAR
        seq = list(range(1, iters+1))
        ef = [2.0**-i for i in seq]
        gain = 1.0
    t = _Tab(seq, [fmt.to_fixed(e) for e in ef], gain)
    t.inv_gain_code = fmt.to_fixed(1.0/gain)
    t.zmax = float(sum(ef))
    return t

def _cordic(mode, rotation, x, y, z, fmt, iters):
    """Core unified CORDIC on integer codes. Returns (x,y,z) codes."""
    t = _tables(fmt.width, fmt.frac, iters, mode)
    for idx, i in enumerate(t.seq):
        if rotation: d = 1 if z >= 0 else -1          # drive z -> 0
        else:        d = -1 if y >= 0 else 1          # drive y -> 0
        xs, ys = x >> i, y >> i
        x = x - mode * d * ys                          # mode: +1 circ, 0 lin, -1 hyp
        y = y + d * xs
        z = z - d * t.e[idx]
    return x, y, z

# ---- primitives (float in, float out; quantized to fmt) --------------------
def _clamp_code(c, fmt):
    return max(fmt.min_code, min(fmt.max_code, c))

def cos_sin(theta, fmt=Q2_10, iters=12):
    t = _tables(fmt.width, fmt.frac, iters, CIRCULAR)
    z = _clamp_code(fmt.to_fixed(theta), fmt)
    x, y, _ = _cordic(CIRCULAR, True, t.inv_gain_code, 0, z, fmt, iters)
    return fmt.to_float(x), fmt.to_float(y)

def cosh_sinh(theta, fmt=Q2_10, iters=12):
    t = _tables(fmt.width, fmt.frac, iters, HYPERBOLIC)
    zc = fmt.to_fixed(theta)
    zc = max(-fmt.to_fixed(t.zmax), min(fmt.to_fixed(t.zmax), zc))
    x, y, _ = _cordic(HYPERBOLIC, True, t.inv_gain_code, 0, zc, fmt, iters)
    return fmt.to_float(x), fmt.to_float(y)

def mul(a, b, fmt=Q2_10, iters=12):            # linear rotation: y0=0 -> y=a*b  (|b|<1)
    x, y, _ = _cordic(LINEAR, True, fmt.to_fixed(a), 0, fmt.to_fixed(b), fmt, iters)
    return fmt.to_float(y)

def div(num, den, fmt=Q2_10, iters=12):        # linear vectoring: z=num/den   (|num/den|<1)
    _, _, z = _cordic(LINEAR, False, fmt.to_fixed(den), fmt.to_fixed(num), 0, fmt, iters)
    return fmt.to_float(z)

def ln(w, fmt=Q2_10, iters=12):                # hyperbolic vectoring: ln(w)=2*atanh((w-1)/(w+1))
    _, _, z = _cordic(HYPERBOLIC, False, fmt.to_fixed(w+1.0), fmt.to_fixed(w-1.0), 0, fmt, iters)
    return fmt.to_float(z) * 2.0

# fixed-point multiplier model (affine/polynomial glue, NOT CORDIC)
def _fxmul(a, b, fmt):
    return fmt.to_float(_clamp_code(int(math.floor(a*b*fmt.scale + 0.5)), fmt))

# ---- range-reduced exp -----------------------------------------------------
def exp(x, fmt=Q2_10, iters=12):
    k = round(x / LN2)
    r = x - k * LN2                     # r in [-ln2/2, ln2/2] (in hyperbolic domain)
    ch, sh = cosh_sinh(r, fmt, iters)   # e^r = cosh r + sinh r
    er_code = _clamp_code(fmt.to_fixed(ch + sh), fmt)
    out = er_code << k if k >= 0 else er_code >> (-k)   # * 2^k by shifting
    return fmt.to_float(_clamp_code(out, fmt))

# ---- activation functions (full range) -------------------------------------
def tanh(x, fmt=Q2_10, iters=12):
    s = -1.0 if x < 0 else 1.0
    u = exp(-2.0*abs(x), fmt, iters)            # u in (0,1], no overflow
    uc = fmt.to_fixed(u)
    num = fmt.to_float(fmt.to_fixed(1.0) - uc)  # 1-u
    den = fmt.to_float(fmt.to_fixed(1.0) + uc)  # 1+u
    return s * div(num, den, fmt, iters)

def sigmoid(x, fmt=Q2_10, iters=12):            # spec: (1+tanh(x/2))/2
    return fmt.to_float(fmt.to_fixed((1.0 + tanh(x/2.0, fmt, iters)) * 0.5))

def gelu(x, fmt=Q2_10, iters=12):               # tanh approximation
    inner = 0.7978845608 * (x + 0.044715 * x*x*x)
    return _fxmul(0.5*x, 1.0 + tanh(inner, fmt, iters), fmt)

def swish(x, fmt=Q2_10, iters=12):
    return _fxmul(x, sigmoid(x, fmt, iters), fmt)

def softplus(x, fmt=Q2_10, iters=12):           # stable: relu(x)+ln(1+exp(-|x|))
    u = exp(-abs(x), fmt, iters)                # (0,1]
    return max(x, 0.0) + ln(fmt.to_float(fmt.to_fixed(1.0 + u)), fmt, iters)

def relu(x, fmt=Q2_10, iters=12):
    return fmt.to_float(fmt.to_fixed(max(0.0, x)))

def leaky_relu(x, alpha=0.01, fmt=Q2_10, iters=12):
    return fmt.to_float(fmt.to_fixed(x if x > 0 else alpha*x))

def softmax(xs, fmt=Q2_10, iters=12):
    # The SUM of exponentials can be as large as the number of classes, which
    # overflows a narrow format (Q2.10 caps near 2). Accumulate and divide in a
    # WIDER format (same fraction bits, +6 integer bits -> handles ~64 classes).
    # Each exp argument is <= 0 after max-subtraction, so each exp is in (0, 1].
    xs = np.asarray(xs, float); m = xs.max()
    wide = Fixed(fmt.frac + 6, fmt.frac)
    es = np.array([wide.to_float(wide.to_fixed(exp(float(v - m), fmt, iters))) for v in xs])
    s  = wide.to_float(wide.to_fixed(es.sum()))
    return np.array([div(float(e), float(s), wide, iters) for e in es])

# ---- array helper ----------------------------------------------------------
def apply(fn, xs, fmt=Q2_10, iters=12):
    return np.array([fn(float(x), fmt, iters) for x in np.asarray(xs, float)])

# ---- self-test: MAE / RMSE / max-abs vs NumPy ------------------------------
def _metrics(approx, true):
    e = approx - true
    return np.mean(np.abs(e)), math.sqrt(np.mean(e*e)), np.max(np.abs(e))

if __name__ == "__main__":
    fmt = Q2_10
    print(f"{fmt}  iters=12   (errors in real units)")
    print(f"{'func':9s} {'range':14s} {'MAE':>10s} {'RMSE':>10s} {'maxABS':>10s} {'maxLSB':>8s}")
    Q6_10 = Fixed(16,10)   # wider integer range for UNBOUNDED activations
    tests = [
        ("cos",   lambda x,f,i: cos_sin(x,f,i)[0], np.cos,              (-1.5,1.5), Q2_10),
        ("sin",   lambda x,f,i: cos_sin(x,f,i)[1], np.sin,              (-1.5,1.5), Q2_10),
        ("cosh",  lambda x,f,i: cosh_sinh(x,f,i)[0], np.cosh,           (-1.0,1.0), Q2_10),
        ("sinh",  lambda x,f,i: cosh_sinh(x,f,i)[1], np.sinh,           (-1.0,1.0), Q2_10),
        ("exp",   exp, np.exp,                                          (-4.0,0.6), Q2_10),
        ("tanh",  tanh, np.tanh,                                        (-6.0,6.0), Q2_10),
        ("sigmoid", sigmoid, lambda x: 1/(1+np.exp(-x)),                (-6.0,6.0), Q2_10),
        ("gelu",  gelu, lambda x: 0.5*x*(1+np.tanh(0.7978845608*(x+0.044715*x**3))), (-4.0,4.0), Q6_10),
        ("swish", swish, lambda x: x/(1+np.exp(-x)),                    (-4.0,4.0), Q6_10),
        ("softplus", softplus, lambda x: np.log1p(np.exp(-np.abs(x)))+np.maximum(x,0), (-4.0,4.0), Q6_10),
        ("relu",  relu, lambda x: np.maximum(0,x),                      (-1.9,1.9), Q2_10),
    ]
    for name, fn, ref, (lo,hi), ff in tests:
        xs = np.linspace(lo, hi, 1201)
        a = apply(fn, xs, ff); t = ref(xs)
        mae, rmse, mx = _metrics(a, t)
        tag = "Q2.10" if ff is Q2_10 else "Q6.10"
        print(f"{name:9s} [{lo:+.1f},{hi:+.1f}] {tag}  {mae:10.2e} {rmse:10.2e} {mx:10.2e} {mx/ff.resolution:8.1f}")
    # softmax sanity
    sm = softmax([2.0,1.0,0.1]); print(f"\nsoftmax([2,1,0.1]) = {np.round(sm,4)}  sum={sm.sum():.4f}  (true {np.round(np.exp([2,1,.1])/np.exp([2,1,.1]).sum(),4)})")

# ---- hardware-matching references (in-domain; mirror the Verilog wrapper FSM) ----
def exp_direct(x, fmt=Q2_10, iters=12):
    ch, sh = cosh_sinh(x, fmt, iters)
    return fmt.to_float(_clamp_code(fmt.to_fixed(ch + sh), fmt))
def tanh_direct(x, fmt=Q2_10, iters=12):
    ch, sh = cosh_sinh(x, fmt, iters)
    return div(sh, ch, fmt, iters)                       # linear-vectoring divide
def sigmoid_direct(x, fmt=Q2_10, iters=12):
    t = tanh_direct(x/2.0, fmt, iters)
    return fmt.to_float(fmt.to_fixed((1.0 + t) * 0.5))
def leaky_hw(x, fmt=Q2_10, iters=12):                    # power-of-2 slope 1/16
    return fmt.to_float(fmt.to_fixed(x if x > 0 else x/16.0))
