.PHONY: test sim demo clean

test:
	python -m pytest -v

sim:
	iverilog -g2012 -o sim.vvp rtl/bitnet_pkg.sv rtl/ternary_pe.sv rtl/bitnet_dot_lane.sv rtl/bitnet_tile_top.sv tb/tb_bitnet_tile.sv
	vvp sim.vvp
	iverilog -g2012 -o sim_unpack.vvp rtl/bitnet_pkg.sv rtl/trit_unpacker.sv tb/tb_trit_unpacker.sv
	vvp sim_unpack.vvp
	iverilog -g2012 -o sim_int8.vvp rtl/int8_baseline_tile.sv tb/tb_int8_baseline.sv
	vvp sim_int8.vvp
	iverilog -g2012 -o sim_packed.vvp rtl/bitnet_pkg.sv rtl/ternary_pe.sv rtl/bitnet_dot_lane.sv rtl/bitnet_tile_top.sv rtl/trit_unpacker.sv rtl/bitnet_packed_tile.sv tb/tb_bitnet_packed_tile.sv
	vvp sim_packed.vvp

demo:
	python -m sim.demo_benchmark

clean:
	rm -rf __pycache__ .pytest_cache *.vvp *.vcd
