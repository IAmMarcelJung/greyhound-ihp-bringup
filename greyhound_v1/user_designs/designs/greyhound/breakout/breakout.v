// SPDX-License-Identifier: Apache-2.0
// Breakout game for Greyhound FPGA (FABulous)
// Ported from (c) KNJN LLC 2024 fpga4fun.com

`default_nettype none

module breakout (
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

    wire rst_n = ~rst;

    // Synchronise each button into the fabric clock domain
    wire btn_left_sync, btn_right_sync;
    synchronizer #(
        .FF_COUNT(2)
    ) sync_left (
        .clk(clk),
        .reset_n(rst_n),
        .in(gpio[0]),
        .out(btn_left_sync)
    );
    synchronizer #(
        .FF_COUNT(2)
    ) sync_right (
        .clk(clk),
        .reset_n(rst_n),
        .in(gpio[1]),
        .out(btn_right_sync)
    );

    // Debounce: output only changes after 2^19 stable cycles (~20.8 ms @ 25 MHz)
    wire btn_left_dbnc, btn_right_dbnc;
    debouncer #(
        .DEBOUNCE_BITS(19)
    ) dbnc_left (
        .clk(clk),
        .reset_n(rst_n),
        .in(btn_left_sync),
        .out(btn_left_dbnc)
    );
    debouncer #(
        .DEBOUNCE_BITS(19)
    ) dbnc_right (
        .clk(clk),
        .reset_n(rst_n),
        .in(btn_right_sync),
        .out(btn_right_dbnc)
    );

    wire btn_left = ~btn_left_dbnc;  // active-low: button shorts GPIO to GND
    wire btn_right = ~btn_right_dbnc;

    // --- Paddle configuration -------------------------------------------
    localparam H_DRAW = 640;
    localparam BORDER = 4;
    localparam PADDLE_WIDTH = 128;  // pixels; must match PADDLE_WIDTH in breakout_videogen/playfield
    localparam PADDLE_STEP = 8;  // pixels moved per frame_tick (~48 Hz)
    localparam PADDLE_MIN = BORDER;
    localparam PADDLE_MAX = H_DRAW - BORDER - PADDLE_WIDTH;  // 571 with defaults
    localparam PADDLE_INIT = H_DRAW / 2 - (PADDLE_WIDTH - 1) / 2;  // centred: 288

    // ~48 Hz paddle update tick (2^19 cycles @ 25 MHz), independent of debounce timing
    reg [18:0] frame_cnt;
    wire frame_tick = &frame_cnt;
    always @(posedge clk) frame_cnt <= frame_cnt + 19'd1;

    // Paddle: clamp inside borders on every tick
    reg [9:0] PaddleX;
    always @(posedge clk)
        if (rst) PaddleX <= PADDLE_INIT;
        else if (frame_tick) begin
            if (btn_left && PaddleX > PADDLE_MIN) PaddleX <= PaddleX - PADDLE_STEP;
            else if (btn_right && PaddleX < PADDLE_MAX) PaddleX <= PaddleX + PADDLE_STEP;
        end

    wire DrawArea, hSync, vSync, red, green, blue;

    breakout_videogen #(
        .PADDLE_WIDTH(PADDLE_WIDTH)
    ) myVideoGen (
        .clk      (clk),
        .rst_ni   (~rst),
        .PaddleX  (PaddleX),
        .DrawArea (DrawArea),
        .hSync    (hSync),
        .vSync    (vSync),
        .red      (red),
        .green    (green),
        .blue     (blue),
        .Collision(),
        .BrickHit ()
    );

    // TinyVGA has 2 bits per channel; replicate the single pixel bit to both
    wire r_px = DrawArea & red;
    wire g_px = DrawArea & green;
    wire b_px = DrawArea & blue;
    assign tinyvga_r  = {r_px, r_px};
    assign tinyvga_g  = {g_px, g_px};
    assign tinyvga_b  = {b_px, b_px};

    // videogen produces active-high sync; TinyVGA connector expects active-low
    assign tinyvga_hs = ~hSync;
    assign tinyvga_vs = ~vSync;

endmodule
