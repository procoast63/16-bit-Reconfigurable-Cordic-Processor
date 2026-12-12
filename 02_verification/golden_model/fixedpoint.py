"""
fixedpoint.py — Fixed-point Q(m.n) quantization helpers for the CORDIC FYP.
WHAT : Float <-> signed fixed-point integer "code" at a configurable total
       width and fraction-bit count (default Q2.10 = 12 bits, 10 frac bits).
WHY  : Golden model, quantized-MNIST, and Verilog vector files must all share
       ONE rounding+saturation rule so software and hardware agree to <=1 LSB.
       Rule = round-half-up then saturate; mirrors the Verilog datapath
       (add half-LSB, arithmetic-shift/truncate, clamp) so numbers line up.
"""
from dataclasses import dataclass
import numpy as np


@dataclass(frozen=True)
class Fixed:
    """Signed two's-complement fixed-point format Q(width-frac).frac."""
    width: int = 12   # total bits, sign included
    frac:  int = 10   # fractional bits (default Q2.10)

    # --- derived constants -------------------------------------------------
    @property
    def scale(self) -> int:
        return 1 << self.frac            # 2**frac == value of "1.0" as a code

    @property
    def max_code(self) -> int:
        return (1 << (self.width - 1)) - 1

    @property
    def min_code(self) -> int:
        return -(1 << (self.width - 1))

    @property
    def resolution(self) -> float:
        return 1.0 / self.scale          # 1 LSB in real units

    @property
    def max_val(self) -> float:
        return self.max_code / self.scale

    @property
    def min_val(self) -> float:
        return self.min_code / self.scale

    # --- conversions -------------------------------------------------------
    def to_fixed(self, x):
        """Float -> integer code (round-half-up, then saturate to range).
        Accepts scalar or numpy array; returns int, or int64 array."""
        arr = np.asarray(x, dtype=np.float64)
        code = np.floor(arr * self.scale + 0.5)
        code = np.clip(code, self.min_code, self.max_code).astype(np.int64)
        return int(code) if code.ndim == 0 else code

    def to_float(self, code):
        """Integer code -> float real value."""
        return np.asarray(code, dtype=np.int64) / self.scale

    def quantize(self, x):
        """Round-trip a float through the format (float in, float out)."""
        return self.to_float(self.to_fixed(x))

    def to_bits(self, code):
        """Integer code -> unsigned two's-complement bit pattern (for the
        $readmemh vector dumps later). Scalars or arrays."""
        mask = (1 << self.width) - 1
        return np.asarray(code, dtype=np.int64) & mask

    def __str__(self):
        return (f"Q{self.width - self.frac}.{self.frac} "
                f"(width={self.width}, frac={self.frac})")


# Project default format.
Q2_10 = Fixed(width=12, frac=10)


def _demo():
    print("=" * 62)
    print("fixed-point helper self-test")
    print("=" * 62)
    for fmt in (Fixed(8, 6), Fixed(12, 10), Fixed(16, 14)):
        xs = np.linspace(fmt.min_val, fmt.max_val, 20001)
        err = np.max(np.abs(fmt.quantize(xs) - xs))
        ok = err <= 0.5 * fmt.resolution + fmt.resolution * 1e-6
        print(f"\n{fmt}")
        print(f"  range = [{fmt.min_val:+.5f}, {fmt.max_val:+.5f}]  "
              f"1 LSB = {fmt.resolution:.3e}")
        print(f"  max |round-trip err| = {err:.3e}  "
              f"(<= 0.5 LSB = {0.5 * fmt.resolution:.3e} ? {ok})")

    print("\nsample conversions in Q2.10:")
    fmt = Q2_10
    for x in (0.0, 0.5, -0.5, 1.0, 0.333333, -1.75, 1.999, 5.0, -9.0):
        c = fmt.to_fixed(x)
        back = float(fmt.to_float(c))
        note = "  <-- SATURATED" if (x > fmt.max_val or x < fmt.min_val) else ""
        print(f"  x={x:+9.5f} -> code={c:6d} (0x{int(fmt.to_bits(c)):03X}) "
              f"-> {back:+9.5f}  err={back - x:+.3e}{note}")
    print("\nOK: fixedpoint.py ran.")


if __name__ == "__main__":
    _demo()
