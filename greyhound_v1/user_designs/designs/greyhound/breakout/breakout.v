// SPDX-License-Identifier: Apache-2.0
// Breakout game for Greyhound FPGA (FABulous)
// Ported from (c) KNJN LLC 2024 fpga4fun.com

`default_nettype none

module breakout #(
    // Input sanitization
    parameter DEBOUNCE_BITS = 17,
    parameter SYNCHRONIZER_DEPTH = 2,
    // Manual reset: both buttons held for RESET_HOLD_CYCLES
    parameter RESET_HOLD_CYCLES = 12_500_000,  // 0.5 s at 25 MHz
    // Paddle configuration
    parameter H_DRAW = 640,
    parameter BORDER = 4,
    parameter PADDLE_WIDTH = 128,  // must match PADDLE_WIDTH in breakout_videogen/playfield
    parameter PADDLE_STEP = 8,  // pixels moved per frame_tick (~48 Hz)
    // Game config
    parameter BRICK_ROWS = 1,
    parameter BRICK_COLUMNS = 1,
    parameter WIN_ONLY = 0  // 1: cannot lose (bottom bounces); 0: a missed ball -> lose
) (
    output wire [1:0] tinyvga_r,
    output wire [1:0] tinyvga_g,
    output wire [1:0] tinyvga_b,
    output wire       tinyvga_hs,
    output wire       tinyvga_vs,
    input  wire [1:0] gpio         // gpio[0]=left, gpio[1]=right; active-low (button to GND)
);

    // Derived paddle bounds (not meant to be overridden independently)
    localparam PADDLE_MIN = BORDER;
    localparam PADDLE_MAX = H_DRAW - BORDER - PADDLE_WIDTH;  // 508 with defaults
    localparam PADDLE_INIT = H_DRAW / 2 - (PADDLE_WIDTH - 1) / 2;  // centred

    wire clk;
    (* keep *) Global_Clock clk_i (.CLK(clk));

    wire rst;
    (* keep *)
    WARMBOOT warmboot_i (
        .SLOT0(1'b0),
        .SLOT1(1'b0),
        .SLOT2(1'b0),
        .SLOT3(1'b0),
        .BOOT (1'b0),
        .RESET(rst)
    );

    // Synchronise the async WARMBOOT reset into the clk domain (active-low rst_n).
    wire rst_n;
    synchronizer #(
        .FF_COUNT(SYNCHRONIZER_DEPTH)
    ) rst_sync_i (
        .clk    (clk),
        .reset_n(1'b1),
        .in     (~rst),
        .out    (rst_n)
    );

    wire btn_left;
    wire btn_right;
    wire both_btns;
    wire btn_hold_done;

    gamepad #(
        .DEBOUNCE_BITS(DEBOUNCE_BITS),
        .SYNCHRONIZER_DEPTH(SYNCHRONIZER_DEPTH),
        .RESET_HOLD_CYCLES(RESET_HOLD_CYCLES)
    ) gamepad_inst (
        .clk  (clk),
        .rst_n(rst_n),
        .gpio (gpio[1:0]),

        .btn_left(btn_left),
        .btn_right(btn_right),
        .both_btns(both_btns),
        .btn_hold_done(btn_hold_done)
    );

    // game_rst_n: active-low, asserted by WARMBOOT reset or by button hold
    wire game_rst_n = rst_n & ~btn_hold_done;


    // ~48 Hz paddle update tick (2^19 cycles @ 25 MHz), independent of debounce timing
    reg [18:0] frame_cnt;
    wire frame_tick = &frame_cnt;
    always @(posedge clk)
        if (!game_rst_n) frame_cnt <= 19'd0;
        else frame_cnt <= frame_cnt + 19'd1;

    // Paddle: clamp inside borders on every tick
    reg [9:0] paddle_x;
    always @(posedge clk)
        if (!game_rst_n) paddle_x <= PADDLE_INIT;
        else if (frame_tick) begin
            if (btn_left && paddle_x > PADDLE_MIN) paddle_x <= paddle_x - PADDLE_STEP;
            else if (btn_right && paddle_x < PADDLE_MAX) paddle_x <= paddle_x + PADDLE_STEP;
        end

    wire draw_area, h_sync, v_sync, red, green, blue;

    breakout_videogen #(
        .PADDLE_WIDTH(PADDLE_WIDTH),
        .BRICK_ROWS  (BRICK_ROWS),
        .BRICK_COLS  (BRICK_COLUMNS),
        .WIN_ONLY    (WIN_ONLY)
    ) myVideoGen (
        .clk      (clk),
        .rst_ni   (game_rst_n),
        .paddle_x (paddle_x),
        .draw_area(draw_area),
        .h_sync   (h_sync),
        .v_sync   (v_sync),
        .red      (red),
        .green    (green),
        .blue     (blue),
        .collision(),
        .brick_hit()
    );

    // TinyVGA has 2 bits per channel; replicate the single pixel bit to both
    wire r_px = draw_area & red;
    wire g_px = draw_area & green;
    wire b_px = draw_area & blue;
    assign tinyvga_r  = {r_px, r_px};
    assign tinyvga_g  = {g_px, g_px};
    assign tinyvga_b  = {b_px, b_px};

    // videogen produces active-high sync; TinyVGA connector expects active-low
    assign tinyvga_hs = ~h_sync;
    assign tinyvga_vs = ~v_sync;

endmodule
