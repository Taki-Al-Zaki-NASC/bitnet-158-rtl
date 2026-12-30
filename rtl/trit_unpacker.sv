module trit_unpacker (
    input  logic [7:0]  packed_byte_i,
    output logic [9:0]  trits_o,
    output logic        valid_o
);

    function automatic logic [1:0] digit_to_trit(input logic [1:0] d);
        case (d)
            2'd0:    return bitnet_pkg::W_NEG;
            2'd1:    return bitnet_pkg::W_ZERO;
            2'd2:    return bitnet_pkg::W_POS;
            default: return bitnet_pkg::W_ZERO;
        endcase
    endfunction

    logic [7:0] q0, q1, q2, q3, q4;
    logic [1:0] r0, r1, r2, r3, r4;

    always_comb begin
        valid_o = (packed_byte_i < 8'd243);

        q0 = packed_byte_i / 8'd3;
        r0 = packed_byte_i - (q0 * 8'd3);

        q1 = q0 / 8'd3;
        r1 = q0 - (q1 * 8'd3);

        q2 = q1 / 8'd3;
        r2 = q1 - (q2 * 8'd3);

        q3 = q2 / 8'd3;
        r3 = q2 - (q3 * 8'd3);

        q4 = q3 / 8'd3;
        r4 = q3 - (q4 * 8'd3);

        if (valid_o) begin
            trits_o[1:0] = digit_to_trit(r0);
            trits_o[3:2] = digit_to_trit(r1);
            trits_o[5:4] = digit_to_trit(r2);
            trits_o[7:6] = digit_to_trit(r3);
            trits_o[9:8] = digit_to_trit(r4);
        end else begin
            trits_o = '0;
        end
    end

endmodule
