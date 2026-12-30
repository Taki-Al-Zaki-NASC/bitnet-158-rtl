module bitnet_packed_tile #(
    parameter int ACT_W       = 8,
    parameter int ACC_W       = 24,
    parameter int LANES       = 16,
    parameter int ROWS        = 4,
    parameter int TOTAL_TRITS = ROWS * LANES,
    parameter int PACKED_BYTES = (TOTAL_TRITS + 4) / 5
) (
    input  logic                         clk,
    input  logic                         rst_n,
    input  logic                         s_valid_i,
    output logic                         s_ready_o,
    input  logic                         s_last_i,
    input  logic                         acc_clear_i,
    input  logic [LANES*ACT_W-1:0]       act_vec_i,
    input  logic [PACKED_BYTES*8-1:0]    packed_w_i,
    output logic                         m_valid_o,
    input  logic                         m_ready_i,
    output logic [ROWS*ACT_W-1:0]        q_out_o,
    output logic [ROWS*ACC_W-1:0]        acc_raw_o,
    output logic [31:0]                  skipped_ops_o,
    output logic                         unpack_valid_o
);

    logic [PACKED_BYTES*10-1:0] unpacked_all;
    logic [PACKED_BYTES-1:0]    byte_valid;
    logic [ROWS*LANES*2-1:0]    w_mat_unpacked;

    genvar b;
    generate
        for (b = 0; b < PACKED_BYTES; b++) begin : g_unpack
            trit_unpacker u_unpack (
                .packed_byte_i(packed_w_i[b*8 +: 8]),
                .trits_o      (unpacked_all[b*10 +: 10]),
                .valid_o      (byte_valid[b])
            );
        end
    endgenerate

    assign unpack_valid_o = &byte_valid;
    assign w_mat_unpacked = unpacked_all[ROWS*LANES*2-1:0];

    bitnet_tile_top #(
        .ACT_W(ACT_W),
        .ACC_W(ACC_W),
        .LANES(LANES),
        .ROWS (ROWS)
    ) u_tile (
        .clk          (clk),
        .rst_n        (rst_n),
        .s_valid_i    (s_valid_i & unpack_valid_o),
        .s_ready_o    (s_ready_o),
        .s_last_i     (s_last_i),
        .acc_clear_i  (acc_clear_i),
        .act_vec_i    (act_vec_i),
        .w_mat_i      (w_mat_unpacked),
        .m_valid_o    (m_valid_o),
        .m_ready_i    (m_ready_i),
        .q_out_o      (q_out_o),
        .acc_raw_o    (acc_raw_o),
        .skipped_ops_o(skipped_ops_o)
    );

endmodule
