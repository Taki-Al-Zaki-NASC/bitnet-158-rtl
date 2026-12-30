module sparse_mask_unpacker #(
    parameter int LANES = 16
) (
    input  logic [LANES-1:0]   nz_mask_i,
    input  logic [LANES-1:0]   sign_bits_i,
    output logic [LANES*2-1:0] trits_o
);

    always_comb begin
        int idx;
        idx = 0;
        for (int i = 0; i < LANES; i++) begin
            if (nz_mask_i[i]) begin
                trits_o[i*2 +: 2] = sign_bits_i[idx] ? bitnet_pkg::W_NEG : bitnet_pkg::W_POS;
                idx = idx + 1;
            end else begin
                trits_o[i*2 +: 2] = bitnet_pkg::W_ZERO;
            end
        end
    end

endmodule
