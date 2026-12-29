# bitnet-158-rtl

Synthesizable SystemVerilog RTL and bit-exact Python reference model for a multiplier-free 1.58-bit ternary (`{-1, 0, +1}`) LLM inference tile.

## Architecture

- **`rtl/bitnet_pkg.sv`** — Ternary weight encoding (`W_ZERO = 2'b00`, `W_POS = 2'b01`, `W_NEG = 2'b11`) and default tile parameters (`ACT_W = 8`, `ACC_W = 24`, `LANES = 16`, `ROWS = 4`).
- **`rtl/ternary_pe.sv`** — Multiplier-free processing element replacing `INT8 × INT8` multiplication with sign-extended add/subtract/bypass logic and zero-skip activity signaling.
- **`rtl/bitnet_dot_lane.sv`** — Parameterized 16-lane reduction chain with registered output stage and active-operation counter.
- **`rtl/bitnet_tile_top.sv`** — `4 × 16` inference tile with `s_valid_i`/`s_ready_o`/`s_last_i` handshake, multi-cycle `INT24` accumulation (`acc_clear_i`), `INT8` saturation clamping (`[-128, 127]`), and cumulative skipped-operation counter (`skipped_ops_o`).
- **`sim/bitnet_model.py`** — Bit-true Python reference model and 5-trits-per-byte (`1.60 bits/weight`) packing utilities.
- **`tb/tb_bitnet_tile.sv`** & **`tests/test_bitnet_rtl.py`** — Self-checking SystemVerilog testbench and randomized `pytest` verification suite.

## Weight Encoding & Density

| Weight | 2-bit RTL Code | Operation |
| :--- | :--- | :--- |
| `0` | `2'b00` | Bypass / zero-skip |
| `+1` | `2'b01` | `acc + act` |
| `-1` | `2'b11` | `acc - act` |

For off-chip storage, 5 ternary weights (`3^5 = 243 <= 256`) pack into 1 byte (`1.60 bits/weight`).

## Verification

```bash
python -m pytest -v
```

For RTL simulation with Icarus Verilog or Verilator:

```bash
iverilog -g2012 -o sim.vvp rtl/bitnet_pkg.sv rtl/ternary_pe.sv rtl/bitnet_dot_lane.sv rtl/bitnet_tile_top.sv tb/tb_bitnet_tile.sv
vvp sim.vvp
```

## License

Copyright (c) 2026 Taki Al Zaki. All rights reserved.
