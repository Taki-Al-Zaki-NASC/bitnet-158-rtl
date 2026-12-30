module tb_sparse_mask_unpacker;

    localparam int LANES = 16;

    logic [LANES-1:0]   nz_mask_i;
    logic [LANES-1:0]   sign_bits_i;
    logic [LANES*2-1:0] trits_o;

    sparse_mask_unpacker #(.LANES(LANES)) dut (.*);

    initial begin
        int expected [0:LANES-1];
        int packed_idx;
        int seed;
        seed = 12345;

        for (int t = 0; t < 200; t++) begin
            nz_mask_i   = '0;
            sign_bits_i = '0;
            packed_idx  = 0;

            for (int i = 0; i < LANES; i++) begin
                int r;
                r = ($urandom(seed) % 3) - 1;
                expected[i] = r;
                if (r != 0) begin
                    nz_mask_i[i] = 1'b1;
                    sign_bits_i[packed_idx] = (r < 0) ? 1'b1 : 1'b0;
                    packed_idx = packed_idx + 1;
                end
            end

            #1;

            for (int i = 0; i < LANES; i++) begin
                logic [1:0] got;
                got = trits_o[i*2 +: 2];
                if (expected[i] == 0 && got !== bitnet_pkg::W_ZERO)
                    $fatal(1, "Test %0d lane %0d expected W_ZERO got %b", t, i, got);
                if (expected[i] > 0 && got !== bitnet_pkg::W_POS)
                    $fatal(1, "Test %0d lane %0d expected W_POS got %b", t, i, got);
                if (expected[i] < 0 && got !== bitnet_pkg::W_NEG)
                    $fatal(1, "Test %0d lane %0d expected W_NEG got %b", t, i, got);
            end
        end

        $display("PASS: sparse_mask_unpacker verified across 200 randomized 16-lane vectors");
        $finish;
    end

endmodule
