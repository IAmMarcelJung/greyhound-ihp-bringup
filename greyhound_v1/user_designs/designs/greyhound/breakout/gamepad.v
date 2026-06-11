module gamepad #(
    parameter DEBOUNCE_BITS      = 17,
    parameter SYNCHRONIZER_DEPTH = 2,
    parameter RESET_HOLD_CYCLES  = 25_000_000
) (
    input wire       clk,
    input wire       rst_n,
    input wire [1:0] gpio,

    output wire btn_left,
    output wire btn_right,
    output wire both_btns,
    output wire btn_hold_done
);

    // Synchronize inputs into the clock domain
    wire btn_left_sync;
    wire btn_right_sync;

    synchronizer #(
        .FF_COUNT(SYNCHRONIZER_DEPTH)
    ) sync_left (
        .clk(clk),
        .reset_n(rst_n),
        .in(gpio[0]),
        .out(btn_left_sync)
    );

    synchronizer #(
        .FF_COUNT(SYNCHRONIZER_DEPTH)
    ) sync_right (
        .clk(clk),
        .reset_n(rst_n),
        .in(gpio[1]),
        .out(btn_right_sync)
    );

    // Debounced button signals (raw GPIO polarity)
    wire btn_left_dbnc;
    wire btn_right_dbnc;

    debouncer #(
        .DEBOUNCE_BITS(DEBOUNCE_BITS)
    ) dbnc_left (
        .clk(clk),
        .reset_n(rst_n),
        .in(btn_left_sync),
        .out(btn_left_dbnc)
    );

    debouncer #(
        .DEBOUNCE_BITS(DEBOUNCE_BITS)
    ) dbnc_right (
        .clk(clk),
        .reset_n(rst_n),
        .in(btn_right_sync),
        .out(btn_right_dbnc)
    );

    // Active-low buttons: pressed = 1
    assign btn_left  = ~btn_left_dbnc;
    assign btn_right = ~btn_right_dbnc;

    // Both buttons pressed
    assign both_btns = btn_left & btn_right;

    // Hold counter
    reg [24:0] btn_hold_cnt;

    assign btn_hold_done = (btn_hold_cnt == RESET_HOLD_CYCLES - 1);

    always @(posedge clk) begin
        if (!rst_n || !both_btns) btn_hold_cnt <= 25'd0;
        else if (!btn_hold_done) btn_hold_cnt <= btn_hold_cnt + 25'd1;
    end

endmodule
