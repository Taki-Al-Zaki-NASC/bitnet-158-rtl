import math
import numpy as np
from sim.bitnet_model import pack_trits_5_per_byte


def shannon_entropy_ternary(p0: float) -> float:
    p_nz = (1.0 - p0) / 2.0
    h = 0.0
    if p0 > 0:
        h -= p0 * math.log2(p0)
    if p_nz > 0:
        h -= 2.0 * p_nz * math.log2(p_nz)
    return h


def pack_bitmask_sign_16(trits: np.ndarray) -> tuple[bytes, int]:
    """Pack 16-trit lanes as [16-bit non-zero mask] + [1-bit sign per non-zero weight]."""
    flat = np.asarray(trits, dtype=np.int8).ravel()
    pad = (-len(flat)) % 16
    if pad:
        flat = np.concatenate([flat, np.zeros(pad, dtype=np.int8)])

    total_bits = 0
    out_bits: list[int] = []
    for i in range(0, len(flat), 16):
        blk = flat[i : i + 16]
        nz_mask = [1 if v != 0 else 0 for v in blk]
        signs = [1 if v < 0 else 0 for v in blk if v != 0]
        out_bits.extend(nz_mask)
        out_bits.extend(signs)
        total_bits += 16 + len(signs)

    # Pack bitlist into bytes
    rem = (-len(out_bits)) % 8
    if rem:
        out_bits.extend([0] * rem)
    buf = bytearray()
    for i in range(0, len(out_bits), 8):
        byte = 0
        for b in range(8):
            byte |= (out_bits[i + b] & 1) << b
        buf.append(byte)
    return bytes(buf), total_bits


def unpack_bitmask_sign_16(buf: bytes, count: int) -> np.ndarray:
    bits = []
    for byte in buf:
        for b in range(8):
            bits.append((byte >> b) & 1)
    vals: list[int] = []
    idx = 0
    while len(vals) < count:
        mask = bits[idx : idx + 16]
        idx += 16
        for m in mask:
            if m == 0:
                vals.append(0)
            else:
                s = bits[idx]
                idx += 1
                vals.append(-1 if s == 1 else 1)
    return np.asarray(vals[:count], dtype=np.int8)


def main() -> None:
    rng = np.random.default_rng(42)
    n_weights = 65536
    print("p0 (sparsity) | H(p0) b/w | Dense 2b | 5-Trit/B | Bitmask+Sign b/w | vs 5-Trit")
    print("-" * 78)
    for p0 in [0.20, 0.333, 0.42, 0.50, 0.60, 0.70, 0.80]:
        p_nz = (1.0 - p0) / 2.0
        w = rng.choice([-1, 0, 1], size=n_weights, p=[p_nz, p0, p_nz]).astype(np.int8)

        h = shannon_entropy_ternary(p0)
        b_5trit = (len(pack_trits_5_per_byte(w)) * 8.0) / n_weights
        buf_bm, bits_bm = pack_bitmask_sign_16(w)
        rec = unpack_bitmask_sign_16(buf_bm, n_weights)
        assert np.array_equal(w, rec), f"Round-trip failed at p0={p0}"
        b_bm = bits_bm / n_weights
        gain = (1.0 - b_bm / b_5trit) * 100.0
        print(f"   {p0:6.3f}     |   {h:5.3f}   |  2.000   |  {b_5trit:5.3f}   |      {b_bm:5.3f}       | {gain:+6.2f}%")


if __name__ == "__main__":
    main()
