module tb_bitnet_tile;

    localparam int ACT_W = 8;
    localparam int ACC_W = 24;
    localparam int LANES = 16;
    localparam int ROWS  = 4;

    logic                           clk;
    logic                           rst_n;
    logic                           s_valid_i;
    logic                           s_ready_o;
    logic                           s_last_i;
    logic                           acc_clear_i;
    logic [LANES*ACT_W-1:0]         act_vec_i;
    logic [ROWS*LANES*2-1:0]        w_mat_i;
    logic                           m_valid_o;
    logic                           m_ready_i;
    logic [ROWS*ACT_W-1:0]          q_out_o;
    logic [ROWS*ACC_W-1:0]          acc_raw_o;
    logic [31:0]                    skipped_ops_o;

    bitnet_tile_top #(
        .ACT_W(ACT_W),
        .ACC_W(ACC_W),
        .LANES(LANES),
        .ROWS (ROWS)
    ) dut (.*);

    initial clk = 1'b0;
    always #5 clk = ~clk;

    function automatic logic [1:0] enc_trit(input int v);
        if (v > 0) return 2'b01;
        if (v < 0) return 2'b11;
        return 2'b00;
    endfunction

    initial begin
        int expected [0:ROWS-1];
        int w_val;
        int act_val;

        rst_n       = 1'b0;
        s_valid_i   = 1'b0;
        s_last_i    = 1'b0;
        acc_clear_i = 1'b0;
        m_ready_i   = 1'b1;
        act_vec_i   = '0;
        w_mat_i     = '0;

        repeat (3) @(posedge clk);
        rst_n = 1'b1;
        @(posedge clk);

        for (int r = 0; r < ROWS; r++) expected[r] = 0;

        for (int r = 0; r < ROWS; r++) begin
            for (int c = 0; c < LANES; c++) begin
                w_val   = (c % 3) - 1;
                act_val = (c * 7) - 50;
                if (r == 0) act_vec_i[c*ACT_W +: ACT_W] = act_val[ACT_W-1:0];
                w_mat_i[(r*LANES + c)*2 +: 2] = enc_trit(w_val);
                expected[r] += act_val * w_val;
            end
        end

        s_valid_i   <= 1'b1;
        s_last_i    <= 1'b1;
        acc_clear_i <= 1'b1;
        @(posedge clk);
        s_valid_i   <= 1'b0;
        s_last_i    <= 1'b0;
        acc_clear_i <= 1'b0;

        for (int cyc = 0; cyc < 20 && !m_valid_o; cyc++) @(posedge clk);
        if (!m_valid_o) $fatal(1, "Timeout waiting for m_valid_o");
        @(posedge clk);

        for (int r = 0; r < ROWS; r++) begin
            logic signed [ACC_W-1:0] got_raw;
            got_raw = acc_raw_o[r*ACC_W +: ACC_W];
            if (got_raw !== expected[r]) begin
                $fatal(1, "Mismatch row %0d: got %0d expected %0d", r, got_raw, expected[r]);
            end
        end

        $display("PASS: bitnet_tile_top verified (%0d skipped ops)", skipped_ops_o);
        $finish;
    end

endmodule
