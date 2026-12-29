from dataclasses import dataclass
import numpy as np


W_ZERO = 0b00
W_POS = 0b01
W_NEG = 0b11


def encode_trit(val: int) -> int:
    if val > 0:
        return W_POS
    if val < 0:
        return W_NEG
    return W_ZERO


def decode_trit(code: int) -> int:
    if code == W_POS:
        return 1
    if code == W_NEG:
        return -1
    return 0


def pack_trits_5_per_byte(trits: np.ndarray) -> bytes:
    flat = np.asarray(trits, dtype=np.int8).ravel()
    pad = (-len(flat)) % 5
    if pad:
        flat = np.concatenate([flat, np.zeros(pad, dtype=np.int8)])
    mapped = (flat + 1).astype(np.uint16)
    out = bytearray()
    for i in range(0, len(mapped), 5):
        g = mapped[i : i + 5]
        val = int(g[0] + 3 * g[1] + 9 * g[2] + 27 * g[3] + 81 * g[4])
        out.append(val)
    return bytes(out)


def unpack_trits_5_per_byte(buf: bytes, count: int) -> np.ndarray:
    vals = []
    for b in buf:
        x = b
        for _ in range(5):
            vals.append((x % 3) - 1)
            x //= 3
    return np.asarray(vals[:count], dtype=np.int8)


def ternary_pe(act_i: int, w_code: int, acc_i: int) -> tuple[int, bool]:
    if act_i < -128 or act_i > 127:
        raise ValueError(f"INT8 activation out of range: {act_i}")
    if w_code == W_POS:
        return acc_i + act_i, True
    if w_code == W_NEG:
        return acc_i - act_i, True
    return acc_i, False


def bitnet_dot_lane(act_vec: np.ndarray, w_codes: np.ndarray) -> tuple[int, int]:
    acc = 0
    active_cnt = 0
    for a, w in zip(act_vec, w_codes):
        acc, active = ternary_pe(int(a), int(w), acc)
        if active:
            active_cnt += 1
    return acc, active_cnt


@dataclass
class TileState:
    acc: np.ndarray
    skipped_ops: int = 0


class BitNetTileSim:
    def __init__(self, rows: int = 4, lanes: int = 16, acc_w: int = 24, act_w: int = 8):
        self.rows = rows
        self.lanes = lanes
        self.acc_w = acc_w
        self.act_w = act_w
        self.state = TileState(acc=np.zeros(rows, dtype=np.int64), skipped_ops=0)

    def step(self, act_vec: np.ndarray, w_mat: np.ndarray, acc_clear: bool = False) -> tuple[np.ndarray, np.ndarray]:
        if act_vec.shape != (self.lanes,):
            raise ValueError(f"Expected act_vec shape ({self.lanes},), got {act_vec.shape}")
        if w_mat.shape != (self.rows, self.lanes):
            raise ValueError(f"Expected w_mat shape ({self.rows}, {self.lanes}), got {w_mat.shape}")

        lane_sums = np.zeros(self.rows, dtype=np.int64)
        skip_step = 0
        for r in range(self.rows):
            s, active = bitnet_dot_lane(act_vec, w_mat[r])
            lane_sums[r] = s
            skip_step += self.lanes - active

        if acc_clear:
            self.state.acc = lane_sums
        else:
            self.state.acc = self.state.acc + lane_sums

        self.state.skipped_ops += skip_step
        q_out = np.clip(self.state.acc, -128, 127).astype(np.int8)
        return q_out, self.state.acc.copy()


def estimate_mac_reduction(w_mat_trits: np.ndarray) -> dict[str, float]:
    total = int(w_mat_trits.size)
    zeros = int(np.sum(w_mat_trits == 0))
    nonzero = total - zeros
    packed_bytes = len(pack_trits_5_per_byte(w_mat_trits))
    return {
        "total_weights": float(total),
        "zero_weights": float(zeros),
        "sparsity_ratio": zeros / max(total, 1),
        "active_add_sub_ops": float(nonzero),
        "int8_multipliers_used": 0.0,
        "effective_bits_per_weight": (packed_bytes * 8.0) / max(total, 1),
    }
