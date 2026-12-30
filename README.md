# bitnet-158-rtl

**Multiplier-free 1.58-bit LLM hardware inference in SystemVerilog, with a bit-exact Python model and reproducible benchmarks.**

Normal AI accelerators spend most of their silicon area and energy on `INT8` or `FP16` multipliers. In 1.58-bit BitNet models, every weight is just **`-1`**, **`0`**, or **`+1`** — so hardware multiply-accumulate simplifies to **add, subtract, or skip**, and 5 weights pack into a single byte (`1.60 bits/weight`).

---

## Try It in 30 Seconds

### Option 1: Run in Google Colab (No local EDA tools needed)
Run Verilator lint, Icarus Verilog simulation, Yosys synthesis, and `pytest` in one click:
- **[Open `colab/BitNet_RTL_Cloud_Verification.ipynb` in Google Colab](https://colab.research.google.com/github/takialzaki/bitnet-158-rtl/blob/main/colab/BitNet_RTL_Cloud_Verification.ipynb)**

### Option 2: Run Locally
```bash
git clone https://github.com/takialzaki/bitnet-158-rtl.git
cd bitnet-158-rtl
pip install -r requirements.txt

make test   # Run 5 Python bit-exact verification tests
make demo   # Run the 64x256 end-to-end matvec benchmark
make sim    # Simulate all RTL modules with Icarus Verilog (iverilog + vvp)
```

---

## Measured Demo Results (`64 × 256` MatVec)

![64x256 Tiled MatVec Benchmark](assets/bitnet_benchmark.png)

Running `make demo` (`42%` target sparsity, `seed=42`) compares `bitnet-158-rtl` against a dense `INT8` baseline:

| Metric | Dense INT8 Baseline | `bitnet-158-rtl` |
| :--- | :---: | :---: |
| **Hardware INT8 Multipliers** | `16,384` | **`0`** |
| **Weight Memory** | `16,384 B` (`8.00 bits/w`) | **`3,277 B` (`1.60 bits/w`, 5.00x smaller)** |
| **Zero-Weight Ops Skipped** | `0%` | **`41.97%` (`6,877 / 16,384`)** |
| **Match vs Reference Matmul** | Exact | **Exact (`max diff = 0`)** |

### FPGA Synthesis Comparison (Yosys 0.66, Xilinx 7-Series `xc7`)

Measured with `make synth` (`synth_xilinx -family xc7` across `4 × 16` tiles):

| Resource | `int8_baseline_tile` | `bitnet_tile_top` | `bitnet_packed_tile` |
| :--- | :---: | :---: | :---: |
| **`DSP48E1` (Hard Multipliers)** | `64` | **`0`** | **`0`** |
| **LUTs (`LUT1`–`LUT6`)** | `283` | `2,032` | `2,543` |
| **Flip-Flops (`FDCE`)** | `196` | `251` | `251` |
| **`CARRY4`** | `32` | `827` | `827` |
| **Input Buffers (`IBUF`)** | `646` | `262` (`2.47x` fewer) | **`238` (`2.71x` fewer)** |

*Note: Replacing chained division-by-3 with a 243-entry LUT ROM in `rtl/trit_unpacker.sv` reduced each unpacker from `1,246` Yosys cells (`200 CARRY4`) to `72` cells (`0 CARRY4`, `39 LUTs`).*

---

## How It Works

![bitnet_packed_tile Hardware Block Diagram](assets/bitnet_architecture.png)

Each `4 × 16` hardware tile (`rtl/bitnet_tile_top.sv`) takes 16 `INT8` activations and `4 × 16` ternary weights, accumulates into `INT24`, and clamps back to `INT8`:

```text
  act_vec_i [16 x INT8] ──┐
                          ├──► [ 4 x 16-lane Add/Sub Units ] ──► INT24 Acc ──► Clamp [-128, 127]
  w_mat_i   [4x16 x 2b] ──┘
                                 00 -> skip (0)
                                 01 -> +act
                                 11 -> -act
```

| Weight | 2-bit Code (`bitnet_pkg.sv`) | Hardware Action |
| :---: | :---: | :--- |
| `0` | `2'b00` (`W_ZERO`) | Skip accumulation (`active_o = 0`) |
| `+1` | `2'b01` (`W_POS`) | Add activation (`acc + act`) |
| `-1` | `2'b11` (`W_NEG`) | Subtract activation (`acc - act`) |

To save memory bandwidth, `sim/bitnet_model.py` packs **5 ternary weights into 1 byte** (`3^5 = 243 <= 256`), and `rtl/trit_unpacker.sv` decodes them back in hardware. An `INT8 × INT8` tile (`rtl/int8_baseline_tile.sv`) with the same handshake is included for apples-to-apples synthesis comparisons.

---

## Project Files

**SystemVerilog RTL (`rtl/`)**
- `bitnet_pkg.sv` — Weight encoding and tile parameters (`ACT_W=8`, `ACC_W=24`, `LANES=16`, `ROWS=4`)
- `ternary_pe.sv` — Single multiplier-free processing element
- `bitnet_dot_lane.sv` — 16-lane reduction + active-op counter
- `bitnet_tile_top.sv` — `4 × 16` inference tile with AXI-Stream-style handshakes
- `trit_unpacker.sv` — 5-trit-per-byte hardware decoder
- `bitnet_packed_tile.sv` — Top-level wrapper streaming 5-trit-packed bytes into `bitnet_tile_top`
- `int8_baseline_tile.sv` — `4 × 16` `INT8 × INT8` baseline tile

**Simulation & Python (`tb/`, `sim/`, `tests/`)**
- `tb/tb_bitnet_tile.sv`, `tb/tb_trit_unpacker.sv`, `tb/tb_bitnet_packed_tile.sv`, `tb/tb_int8_baseline.sv` — Self-checking SystemVerilog testbenches (verified with Icarus Verilog 13.0)
- `sim/bitnet_model.py` — Bit-exact Python reference model and 5-trit packer/unpacker
- `sim/demo_benchmark.py` — End-to-end `64 × 256` matvec demo
- `tests/test_bitnet_rtl.py` — `pytest` suite (5 tests including 1,000 randomized vectors)

---

## Contributing & License

Contributions are welcome — especially Verilator/cocotb targets or open-PDK (`Sky130` / `ASAP7`) synthesis benchmarks comparing `bitnet_tile_top` against `int8_baseline_tile`.

Copyright (c) 2026 Taki Al Zaki. All rights reserved.
