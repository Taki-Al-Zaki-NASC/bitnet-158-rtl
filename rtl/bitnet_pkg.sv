package bitnet_pkg;

    localparam int ACT_W = 8;
    localparam int ACC_W = 24;
    localparam int LANES = 16;
    localparam int ROWS  = 4;

    typedef enum logic [1:0] {
        W_ZERO = 2'b00,
        W_POS  = 2'b01,
        W_NEG  = 2'b11
    } ternary_w_t;

endpackage
