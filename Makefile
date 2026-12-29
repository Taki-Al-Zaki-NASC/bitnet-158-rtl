.PHONY: test sim clean

test:
	python -m pytest -v

sim:
	iverilog -g2012 -o sim.vvp rtl/bitnet_pkg.sv rtl/ternary_pe.sv rtl/bitnet_dot_lane.sv rtl/bitnet_tile_top.sv tb/tb_bitnet_tile.sv
	vvp sim.vvp

clean:
	rm -rf __pycache__ .pytest_cache sim.vvp *.vcd
