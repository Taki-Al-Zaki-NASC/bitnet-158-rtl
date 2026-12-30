import time
import numpy as np

from sim.bitnet_model import (
    BitNetTileSim,
    encode_trit,
    estimate_mac_reduction,
    pack_trits_5_per_byte,
    unpack_trits_5_per_byte,
)


def run_demo(hidden_dim: int = 256, out_rows: int = 64, sparsity: float = 0.42, seed: int = 42) -> None:
    rng = np.random.default_rng(seed)
    p_nz = (1.0 - sparsity) / 2.0
    w_trits = rng.choice([-1, 0, 1], size=(out_rows, hidden_dim), p=[p_nz, sparsity, p_nz]).astype(np.int8)
    act_vec = rng.integers(-64, 64, size=hidden_dim, dtype=np.int8)

    packed = pack_trits_5_per_byte(w_trits)
    unpacked = unpack_trits_5_per_byte(packed, w_trits.size).reshape(w_trits.shape)
    assert np.array_equal(w_trits, unpacked), "5-trit pack/unpack round-trip mismatch"

    w_codes = np.vectorize(encode_trit)(unpacked)

    rows_per_tile = 4
    lanes = 16
    tile = BitNetTileSim(rows=rows_per_tile, lanes=lanes)

    rtl_out = np.zeros(out_rows, dtype=np.int64)
    t0 = time.perf_counter()
    for r0 in range(0, out_rows, rows_per_tile):
        for c0 in range(0, hidden_dim, lanes):
            _, acc_raw = tile.step(
                act_vec[c0 : c0 + lanes],
                w_codes[r0 : r0 + rows_per_tile, c0 : c0 + lanes],
                acc_clear=(c0 == 0),
            )
        rtl_out[r0 : r0 + rows_per_tile] = acc_raw
    elapsed_ms = (time.perf_counter() - t0) * 1000.0

    ref_out = (w_trits.astype(np.int64) @ act_vec.astype(np.int64))
    assert np.array_equal(rtl_out, ref_out), "Tile accumulation mismatch against dense matmul"

    stats = estimate_mac_reduction(w_trits)
    int8_bytes = w_trits.size

    print(f"BitNet 1.58-bit End-to-End Tiled MatVec Demo ({out_rows}x{hidden_dim})")
    print(f"  Bit-exact vs reference matmul : PASS (max diff = {np.max(np.abs(rtl_out - ref_out))})")
    print(f"  Zero-weight sparsity          : {stats['sparsity_ratio'] * 100:.2f}% ({tile.state.skipped_ops}/{w_trits.size} ops skipped)")
    print(f"  INT8 multipliers used         : {int(stats['int8_multipliers_used'])} (vs {w_trits.size} in INT8 baseline)")
    print(f"  Weight storage (5-trit/byte)  : {len(packed):,} B vs {int8_bytes:,} B INT8 ({int8_bytes / len(packed):.2f}x smaller, {stats['effective_bits_per_weight']:.3f} bits/w)")
    print(f"  Python tile sim runtime       : {elapsed_ms:.2f} ms")


if __name__ == "__main__":
    run_demo()
