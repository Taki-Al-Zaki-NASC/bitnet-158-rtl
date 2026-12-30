module tb_bitnet_packed_tile;

    localparam int ACT_W        = 8;
    localparam int ACC_W        = 24;
    localparam int LANES        = 16;
    localparam int ROWS         = 4;
    localparam int TOTAL_TRITS  = ROWS * LANES;
    localparam int PACKED_BYTES = (TOTAL_TRITS + 4) / 5;

    logic                      clk;
    logic                      rst_n;
    logic                      s_valid_i;
    logic                      s_ready_o;
    logic                      s_last_i;
    logic                      acc_clear_i;
    logic [LANES*ACT_W-1:0]    act_vec_i;
    logic [PACKED_BYTES*8-1:0] packed_w_i;
    logic                      m_valid_o;
    logic                      m_ready_i;
    logic [ROWS*ACT_W-1:0]     q_out_o;
    logic [ROWS*ACC_W-1:0]     acc_raw_o;
    logic [31:0]               skipped_ops_o;
    logic                      unpack_valid_o;

    bitnet_packed_tile #(
        .ACT_W(ACT_W),
        .ACC_W(ACC_W),
        .LANES(LANES),
        .ROWS (ROWS)
    ) dut (.*);

    initial clk = 1'b0;
    always #5 clk = ~clk;

    initial begin
        int expected [0:ROWS-1];
        int trits    [0:PACKED_BYTES*5-1];
        int act_val;
        int byte_val;

        rst_n       = 1'b0;
        s_valid_i   = 1'b0;
        s_last_i    = 1'b0;
        acc_clear_i = 1'b0;
        m_ready_i   = 1'b1;
        act_vec_i   = '0;
        packed_w_i  = '0;

        repeat (3) @(posedge clk);
        rst_n = 1'b1;
        @(posedge clk);

        for (int i = 0; i < PACKED_BYTES * 5; i++) begin
            if (i < TOTAL_TRITS)
                trits[i] = ((i % 3) - 1);
            else
                trits[i] = 0;
        end

        for (int b = 0; b < PACKED_BYTES; b++) begin
            byte_val = (trits[b*5 + 0] + 1)
                     + 3  * (trits[b*5 + 1] + 1)
                     + 9  * (trits[b*5 + 2] + 1)
                     + 27 * (trits[b*5 + 3] + 1)
                     + 81 * (trits[b*5 + 4] + 1);
            packed_w_i[b*8 +: 8] = byte_val[7:0];
        end

        for (int r = 0; r < ROWS; r++) expected[r] = 0;
        for (int c = 0; c < LANES; c++) begin
            act_val = (c * 5) - 35;
            act_vec_i[c*ACT_W +: ACT_W] = act_val[ACT_W-1:0];
            for (int r = 0; r < ROWS; r++) begin
                expected[r] += act_val * trits[r*LANES + c];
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

        if (!unpack_valid_o) $fatal(1, "Expected unpack_valid_o=1");

        for (int r = 0; r < ROWS; r++) begin
            logic signed [ACC_W-1:0] got_raw;
            got_raw = acc_raw_o[r*ACC_W +: ACC_W];
            if (got_raw !== expected[r]) begin
                $fatal(1, "Mismatch row %0d: got %0d expected %0d", r, got_raw, expected[r]);
            end
        end

        $display("PASS: bitnet_packed_tile verified (%0d skipped ops, 13 packed bytes -> 64 trits)", skipped_ops_o);
        $finish;
    end

endmodule
