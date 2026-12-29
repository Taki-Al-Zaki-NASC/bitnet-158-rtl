module ternary_pe #(
    parameter int ACT_W = 8,
    parameter int ACC_W = 24
) (
    input  logic signed [ACT_W-1:0] act_i,
    input  logic [1:0]              w_i,
    input  logic signed [ACC_W-1:0] acc_i,
    output logic signed [ACC_W-1:0] acc_o,
    output logic                    active_o
);

    logic signed [ACC_W-1:0] act_ext;
    logic signed [ACC_W-1:0] operand;

    assign act_ext  = {{(ACC_W - ACT_W){act_i[ACT_W-1]}}, act_i};
    assign active_o = (w_i != 2'b00);

    always_comb begin
        unique case (w_i)
            2'b01:   operand = act_ext;
            2'b11:   operand = -act_ext;
            default: operand = '0;
        endcase
        acc_o = acc_i + operand;
    end

endmodule
