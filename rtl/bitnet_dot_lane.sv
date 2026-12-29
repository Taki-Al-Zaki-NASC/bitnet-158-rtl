module bitnet_dot_lane #(
    parameter int ACT_W = 8,
    parameter int ACC_W = 24,
    parameter int LANES = 16
) (
    input  logic                              clk,
    input  logic                              rst_n,
    input  logic                              valid_i,
    input  logic [LANES*ACT_W-1:0]            act_vec_i,
    input  logic [LANES*2-1:0]                w_vec_i,
    output logic                              valid_o,
    output logic signed [ACC_W-1:0]           sum_o,
    output logic [$clog2(LANES+1)-1:0]        active_cnt_o
);

    logic signed [ACC_W-1:0] pe_chain [0:LANES];
    logic [LANES-1:0]        pe_active;
    logic signed [ACC_W-1:0] stage_sum_q;
    logic [$clog2(LANES+1)-1:0] active_comb;

    assign pe_chain[0] = '0;

    genvar i;
    generate
        for (i = 0; i < LANES; i++) begin : g_pe
            logic signed [ACT_W-1:0] act_slice;
            logic [1:0]              w_slice;

            assign act_slice = act_vec_i[i*ACT_W +: ACT_W];
            assign w_slice   = w_vec_i[i*2 +: 2];

            ternary_pe #(
                .ACT_W(ACT_W),
                .ACC_W(ACC_W)
            ) u_pe (
                .act_i   (act_slice),
                .w_i     (w_slice),
                .acc_i   (pe_chain[i]),
                .acc_o   (pe_chain[i+1]),
                .active_o(pe_active[i])
            );
        end
    endgenerate

    always_comb begin
        active_comb = '0;
        for (int k = 0; k < LANES; k++) begin
            active_comb = active_comb + {{($clog2(LANES+1)-1){1'b0}}, pe_active[k]};
        end
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            valid_o      <= 1'b0;
            stage_sum_q  <= '0;
            active_cnt_o <= '0;
        end else begin
            valid_o <= valid_i;
            if (valid_i) begin
                stage_sum_q  <= pe_chain[LANES];
                active_cnt_o <= active_comb;
            end
        end
    end

    assign sum_o = stage_sum_q;

endmodule
