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
    // Display / paddle configuration
    parameter H_DRAW_AREA = 640,  // visible width; shared by paddle bounds and videogen
    parameter BORDER = 8,  // border thickness (px), all four sides
    parameter INSET_LEFT  = 0,  // overscan margin: gap from left screen edge to left wall (tune per monitor)
    parameter INSET_RIGHT = 0,  // overscan margin: gap from right screen edge to right wall
    parameter PADDLE_WIDTH = 128,  // must match PADDLE_WIDTH in breakout_videogen/playfield
    parameter PADDLE_STEP = 8,  // pixels moved per frame_tick (~48 Hz)
    // Game config
    parameter BRICK_ROWS = 10,
    parameter BRICK_COLUMNS = 17,  // 17*32=544px, centred -> 48px margin each side for overscan-safe walls
    parameter WIN_ONLY = 0,  // 1: cannot lose (bottom bounces); 0: a missed ball -> lose
    parameter LIVES = 3  // missed balls allowed before game over (only when WIN_ONLY=0)
) (
    output wire [1:0] tinyvga_r,
    output wire [1:0] tinyvga_g,
    output wire [1:0] tinyvga_b,
    output wire       tinyvga_hs,
    output wire       tinyvga_vs,
    input  wire [1:0] gpio         // gpio[0]=left, gpio[1]=right; active-low (button to GND)
);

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

    wire game_over;
    wire [9:0] paddle_x;

    breakout_paddle #(
        .H_DRAW_AREA (H_DRAW_AREA),
        .BORDER      (BORDER),
        .INSET_LEFT  (INSET_LEFT),
        .INSET_RIGHT (INSET_RIGHT),
        .PADDLE_WIDTH(PADDLE_WIDTH),
        .PADDLE_STEP (PADDLE_STEP)
    ) paddle_inst (
        .clk      (clk),
        .rst_ni   (game_rst_n),
        .btn_left (btn_left),
        .btn_right(btn_right),
        .game_over(game_over),
        .paddle_x (paddle_x)
    );

    wire draw_area, h_sync, v_sync, red, green, blue;

    breakout_videogen #(
        .H_DRAW_AREA (H_DRAW_AREA),
        .BORDER      (BORDER),
        .INSET_LEFT  (INSET_LEFT),
        .INSET_RIGHT (INSET_RIGHT),
        .PADDLE_WIDTH(PADDLE_WIDTH),
        .BRICK_ROWS  (BRICK_ROWS),
        .BRICK_COLS  (BRICK_COLUMNS),
        .WIN_ONLY    (WIN_ONLY),
        .LIVES       (LIVES)
    ) myVideoGen (
        .clk      (clk),
        .rst_ni   (game_rst_n),
        .paddle_x (paddle_x),
        .serve    (btn_left | btn_right),
        .draw_area(draw_area),
        .h_sync   (h_sync),
        .v_sync   (v_sync),
        .red      (red),
        .green    (green),
        .blue     (blue),
        .collision(),
        .brick_hit(),
        .game_over(game_over)
    );

    tinyvga_out vga_out (
        .draw_area (draw_area),
        .red       (red),
        .green     (green),
        .blue      (blue),
        .h_sync    (h_sync),
        .v_sync    (v_sync),
        .tinyvga_r (tinyvga_r),
        .tinyvga_g (tinyvga_g),
        .tinyvga_b (tinyvga_b),
        .tinyvga_hs(tinyvga_hs),
        .tinyvga_vs(tinyvga_vs)
    );

endmodule
