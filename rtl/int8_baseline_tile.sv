module int8_baseline_tile #(
    parameter int ACT_W = 8,
    parameter int ACC_W = 24,
    parameter int LANES = 16,
    parameter int ROWS  = 4
) (
    input  logic                             clk,
    input  logic                             rst_n,
    input  logic                             s_valid_i,
    output logic                             s_ready_o,
    input  logic                             s_last_i,
    input  logic                             acc_clear_i,
    input  logic [LANES*ACT_W-1:0]           act_vec_i,
    input  logic [ROWS*LANES*ACT_W-1:0]      w_mat_i,
    output logic                             m_valid_o,
    input  logic                             m_ready_i,
    output logic [ROWS*ACT_W-1:0]            q_out_o,
    output logic [ROWS*ACC_W-1:0]            acc_raw_o
);

    logic signed [ACC_W-1:0] lane_sum [0:ROWS-1];
    logic signed [ACC_W-1:0] acc_reg  [0:ROWS-1];
    logic                    lane_valid_q;
    logic                    pipe_last_q;
    logic                    pipe_clear_q;
    logic                    out_valid_q;
    logic                    pipe_en;

    assign s_ready_o = ~out_valid_q | m_ready_i;
    assign pipe_en   = s_valid_i & s_ready_o;

    genvar r;
    generate
        for (r = 0; r < ROWS; r++) begin : g_row
            logic signed [ACC_W-1:0] row_comb;

            always_comb begin
                row_comb = '0;
                for (int c = 0; c < LANES; c++) begin
                    logic signed [ACT_W-1:0] a_val;
                    logic signed [ACT_W-1:0] w_val;
                    logic signed [2*ACT_W-1:0] prod;
                    a_val = act_vec_i[c*ACT_W +: ACT_W];
                    w_val = w_mat_i[(r*LANES + c)*ACT_W +: ACT_W];
                    prod  = a_val * w_val;
                    row_comb = row_comb + {{(ACC_W-2*ACT_W){prod[2*ACT_W-1]}}, prod};
                end
            end

            always_ff @(posedge clk or negedge rst_n) begin
                if (!rst_n) begin
                    lane_sum[r] <= '0;
                    acc_reg[r]  <= '0;
                end else begin
                    if (pipe_en) begin
                        lane_sum[r] <= row_comb;
                    end
                    if (lane_valid_q) begin
                        if (pipe_clear_q) begin
                            acc_reg[r] <= lane_sum[r];
                        end else begin
                            acc_reg[r] <= acc_reg[r] + lane_sum[r];
                        end
                    end
                end
            end

            logic signed [ACC_W-1:0] acc_val;
            logic signed [ACT_W-1:0] sat_val;

            assign acc_val = acc_reg[r];

            always_comb begin
                if (acc_val > 24'sd127) begin
                    sat_val = 8'sd127;
                end else if (acc_val < -24'sd128) begin
                    sat_val = -8'sd128;
                end else begin
                    sat_val = acc_val[ACT_W-1:0];
                end
            end

            assign acc_raw_o[r*ACC_W +: ACC_W] = acc_reg[r];
            assign q_out_o[r*ACT_W +: ACT_W]   = sat_val;
        end
    endgenerate

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            lane_valid_q <= 1'b0;
            pipe_last_q  <= 1'b0;
            pipe_clear_q <= 1'b0;
            out_valid_q  <= 1'b0;
        end else begin
            lane_valid_q <= pipe_en;
            if (pipe_en) begin
                pipe_last_q  <= s_last_i;
                pipe_clear_q <= acc_clear_i;
            end
            if (lane_valid_q) begin
                if (pipe_last_q) begin
                    out_valid_q <= 1'b1;
                end
            end else if (out_valid_q && m_ready_i) begin
                out_valid_q <= 1'b0;
            end
        end
    end

    assign m_valid_o = out_valid_q;

endmodule
