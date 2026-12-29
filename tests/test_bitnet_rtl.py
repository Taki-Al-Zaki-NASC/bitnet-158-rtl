import numpy as np
from sim.bitnet_model import (
    BitNetTileSim,
    W_NEG,
    W_POS,
    W_ZERO,
    bitnet_dot_lane,
    decode_trit,
    encode_trit,
    estimate_mac_reduction,
    pack_trits_5_per_byte,
    ternary_pe,
    unpack_trits_5_per_byte,
)


def test_ternary_pe_corner_cases():
    acc, active = ternary_pe(-128, W_NEG, 0)
    assert acc == 128
    assert active is True

    acc_z, active_z = ternary_pe(-128, W_ZERO, 42)
    assert acc_z == 42
    assert active_z is False

    acc_p, active_p = ternary_pe(127, W_POS, -10)
    assert acc_p == 117
    assert active_p is True


def test_pack_unpack_5_trits_per_byte():
    rng = np.random.default_rng(42)
    trits = rng.choice([-1, 0, 1], size=128).astype(np.int8)
    packed = pack_trits_5_per_byte(trits)
    unpacked = unpack_trits_5_per_byte(packed, len(trits))
    assert np.array_equal(trits, unpacked)
    assert (len(packed) * 8) / len(trits) <= 1.65


def test_bitnet_tile_accumulation_and_saturation():
    tile = BitNetTileSim(rows=4, lanes=16)
    act = np.full(16, 10, dtype=np.int8)
    w_trits = np.array(
        [
            [1] * 16,
            [-1] * 16,
            [0] * 16,
            [1, -1] * 8,
        ],
        dtype=np.int8,
    )
    w_codes = np.vectorize(encode_trit)(w_trits)
    q_out, raw = tile.step(act, w_codes, acc_clear=True)

    assert np.array_equal(raw, np.array([160, -160, 0, 0]))
    assert np.array_equal(q_out, np.array([127, -128, 0, 0], dtype=np.int8))
    assert tile.state.skipped_ops == 16

    q_out2, raw2 = tile.step(act, w_codes, acc_clear=False)
    assert np.array_equal(raw2, np.array([320, -320, 0, 0]))
    assert np.array_equal(q_out2, np.array([127, -128, 0, 0], dtype=np.int8))
    assert tile.state.skipped_ops == 32


def test_randomized_1000_vectors_bit_exact():
    rng = np.random.default_rng(1337)
    tile = BitNetTileSim(rows=4, lanes=16)
    for _ in range(1000):
        act = rng.integers(-128, 128, size=16, dtype=np.int8)
        w_trits = rng.choice([-1, 0, 1], size=(4, 16), p=[0.3, 0.4, 0.3]).astype(np.int8)
        w_codes = np.vectorize(encode_trit)(w_trits)
        q_out, raw = tile.step(act, w_codes, acc_clear=True)

        ref_raw = w_trits.astype(np.int64) @ act.astype(np.int64)
        ref_q = np.clip(ref_raw, -128, 127).astype(np.int8)
        assert np.array_equal(raw, ref_raw)
        assert np.array_equal(q_out, ref_q)

        for r in range(4):
            s, act_cnt = bitnet_dot_lane(act, w_codes[r])
            assert s == int(ref_raw[r])
            assert act_cnt == int(np.sum(w_trits[r] != 0))
            assert all(decode_trit(int(c)) == int(t) for c, t in zip(w_codes[r], w_trits[r]))


def test_sparsity_metrics():
    w = np.zeros((8, 16), dtype=np.int8)
    w[:, ::2] = 1
    stats = estimate_mac_reduction(w)
    assert stats["sparsity_ratio"] == 0.5
    assert stats["int8_multipliers_used"] == 0.0
    assert stats["active_add_sub_ops"] == 64.0
