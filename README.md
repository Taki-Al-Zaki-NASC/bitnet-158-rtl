# bitnet-158-rtl

A synthesizable SystemVerilog RTL core and bit-exact Python reference model for **1.58-bit ternary (`{-1, 0, +1}`) LLM inference** without hardware multipliers.

Instead of `INT8 × INT8` or `FP16` MAC arrays, each processing element reduces multiply-accumulate operations to sign-extended addition, subtraction, or zero-skipping.

---

## Microarchitecture

```text
  act_vec_i [16 x INT8] ──┐
                          ├──► [ bitnet_dot_lane x 4 ] ──► INT24 Acc ──► Clamp [-128, 127] ──► q_out_o
  w_mat_i   [4x16 x 2b] ──┘         │                                                                 
                             ternary_pe (x16):                                                        
                             00: skip (active=0)                                                      
                             01: acc + act                                                            
                             11: acc - act                                                            
                                    └──► skipped_ops_o (32-bit zero-skip counter)                     
```

### Design Highlights

- **Zero Hardware Multipliers:** `rtl/ternary_pe.sv` replaces `8×8` multipliers with a 3-way sign-extended mux (`+act`, `-act`, `0`), cutting combinational area and dynamic switching power.
- **Zero-Weight Skipping:** `2'b00` weights deassert `active_o` and bypass accumulation while incrementing `skipped_ops_o` at the tile level (`rtl/bitnet_tile_top.sv`).
- **AXI-Stream-Style Handshake:** `s_valid_i / s_ready_o / s_last_i` input flow control, `acc_clear_i` for multi-cycle tiling over wide hidden dimensions, and `m_valid_o / m_ready_i` output backpressure.
- **Dense Off-Chip Packing:** `sim/bitnet_model.py` packs 5 ternary weights (`3^5 = 243 <= 256`) into a single byte (`1.60 bits/weight`), close to the `log2(3) ≈ 1.585` theoretical limit.

---

## Weight Encoding

| Ternary Weight | 2-bit RTL Code (`bitnet_pkg.sv`) | PE Operation | `active_o` |
| :---: | :---: | :--- | :---: |
| `0` | `2'b00` (`W_ZERO`) | Bypass (`operand = 0`) | `0` |
| `+1` | `2'b01` (`W_POS`) | `acc_i + act_ext` | `1` |
| `-1` | `2'b11` (`W_NEG`) | `acc_i - act_ext` | `1` |

---

## Repository Layout

| Path | Description |
| :--- | :--- |
| `rtl/bitnet_pkg.sv` | Ternary encoding enum and default tile parameters (`ACT_W=8`, `ACC_W=24`, `LANES=16`, `ROWS=4`) |
| `rtl/ternary_pe.sv` | Multiplier-free ternary processing element |
| `rtl/bitnet_dot_lane.sv` | Parameterized 16-lane combinational reduction chain + registered output & active counter |
| `rtl/bitnet_tile_top.sv` | `4 × 16` inference tile with multi-cycle `INT24` accumulation and `INT8` saturation |
| `rtl/trit_unpacker.sv` | Combinational 5-trit-per-byte (`1.60 bits/weight`) hardware decoder |
| `rtl/int8_baseline_tile.sv` | `4 × 16` `INT8 × INT8` MAC baseline tile with matching handshake interface |
| `tb/tb_bitnet_tile.sv` | Self-checking SystemVerilog testbench for `bitnet_tile_top` |
| `tb/tb_trit_unpacker.sv` | Exhaustive 256-byte testbench for `trit_unpacker` |
| `tb/tb_int8_baseline.sv` | Self-checking testbench for `int8_baseline_tile` |
| `sim/bitnet_model.py` | Bit-true Python reference model, 5-trit packer/unpacker, and sparsity estimator |
| `sim/demo_benchmark.py` | End-to-end `64 × 256` tiled matvec demo comparing storage, sparsity, and multiplier count |
| `tests/test_bitnet_rtl.py` | `pytest` verification suite (corner cases, packing, saturation, 1,000-vector randomized test) |

---

## Quickstart & Verification

### 1. Python Bit-Exact Verification (`pytest`)

```bash
pip install -r requirements.txt
make test
```

All 5 test suites pass (`test_ternary_pe_corner_cases`, `test_pack_unpack_5_trits_per_byte`, `test_bitnet_tile_accumulation_and_saturation`, `test_randomized_1000_vectors_bit_exact`, `test_sparsity_metrics`).

### 2. RTL Simulation (Icarus Verilog)

```bash
make sim
```

Verified locally with Icarus Verilog 13.0 (`PASS: bitnet_tile_top verified (20 skipped ops)`, `PASS: trit_unpacker verified across all 256 byte values`, and `PASS: int8_baseline_tile verified`).

### 3. End-to-End Tiled MatVec Demo (`64 × 256`)

```bash
make demo
```

Measured output on `64 × 256` ternary weights (`42%` target sparsity, `seed=42`):
- **Bit-exact vs reference matmul:** `PASS (max diff = 0)`
- **Zero-weight sparsity:** `41.97%` (`6,877 / 16,384` ops skipped)
- **INT8 multipliers used:** `0` (vs `16,384` MACs in dense INT8)
- **Weight storage (5-trit/byte):** `3,277 B` vs `16,384 B` INT8 (`5.00x` smaller, `1.600 bits/weight`)

### 4. Cloud Verification & Synthesis (Google Colab)

Run full **Verilator lint + Icarus Verilog simulation + Yosys gate-level synthesis + pytest** in an isolated Google Colab sandbox without local EDA setup:

- **[Open `colab/BitNet_RTL_Cloud_Verification.ipynb` in Google Colab](https://colab.research.google.com/github/takialzaki/bitnet-158-rtl/blob/main/colab/BitNet_RTL_Cloud_Verification.ipynb)**

---

## Contributing

Contributions are welcome — especially for Verilator/cocotb co-simulation targets or open-PDK (`Sky130` / `ASAP7`) synthesis area/power benchmarks comparing `bitnet_tile_top` against `int8_baseline_tile`. Open an issue or send a pull request.

## License

Copyright (c) 2026 Taki Al Zaki. All rights reserved.
