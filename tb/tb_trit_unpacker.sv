module tb_trit_unpacker;

    logic [7:0] packed_byte_i;
    logic [9:0] trits_o;
    logic       valid_o;

    trit_unpacker dut (.*);

    function automatic int dec_trit(input logic [1:0] code);
        case (code)
            bitnet_pkg::W_POS:  return 1;
            bitnet_pkg::W_NEG:  return -1;
            default:            return 0;
        endcase
    endfunction

    initial begin
        int x;
        int exp_t [0:4];
        int got_t;

        for (int b = 0; b < 256; b++) begin
            packed_byte_i = b[7:0];
            #1;
            if (b < 243) begin
                if (!valid_o) $fatal(1, "Expected valid_o=1 for byte %0d", b);
                x = b;
                for (int k = 0; k < 5; k++) begin
                    exp_t[k] = (x % 3) - 1;
                    x = x / 3;
                    got_t = dec_trit(trits_o[k*2 +: 2]);
                    if (got_t !== exp_t[k]) begin
                        $fatal(1, "Byte %0d trit %0d mismatch: got %0d expected %0d", b, k, got_t, exp_t[k]);
                    end
                end
            end else begin
                if (valid_o || trits_o !== '0) begin
                    $fatal(1, "Expected invalid output zeroed for byte %0d", b);
                end
            end
        end

        $display("PASS: trit_unpacker verified across all 256 byte values");
        $finish;
    end

endmodule
