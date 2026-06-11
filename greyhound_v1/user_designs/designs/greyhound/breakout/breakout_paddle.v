// SPDX-License-Identifier: Apache-2.0
// Paddle: button-driven horizontal position, clamped inside the borders.

`default_nettype none

module breakout_paddle #(
    parameter H_DRAW_AREA  = 640,
    parameter BORDER       = 8,
    parameter INSET_LEFT   = 0,     // must match the videogen side-wall insets
    parameter INSET_RIGHT  = 0,
    parameter PADDLE_WIDTH = 128,
    parameter PADDLE_STEP  = 8     // pixels moved per update tick
) (
    input  wire       clk,
    input  wire       rst_ni,     // active-low (game reset)
    input  wire       btn_left,
    input  wire       btn_right,
    input  wire       game_over,  // freeze movement once the game has ended
    output reg  [9:0] paddle_x
);

    localparam PADDLE_MIN  = INSET_LEFT + BORDER;                 // inner face of left wall
    localparam PADDLE_MAX  = H_DRAW_AREA - INSET_RIGHT - BORDER - PADDLE_WIDTH;
    localparam PADDLE_INIT = H_DRAW_AREA / 2 - (PADDLE_WIDTH - 1) / 2;  // centred

    // ~48 Hz update tick (2^19 cycles @ 25 MHz), independent of debounce timing
    reg [18:0] frame_cnt;
    wire frame_tick = &frame_cnt;
    always @(posedge clk)
        if (!rst_ni) frame_cnt <= 19'd0;
        else frame_cnt <= frame_cnt + 19'd1;

    always @(posedge clk)
        if (!rst_ni) paddle_x <= PADDLE_INIT;
        else if (frame_tick && !game_over) begin
            if (btn_left && paddle_x > PADDLE_MIN) paddle_x <= paddle_x - PADDLE_STEP;
            else if (btn_right && paddle_x < PADDLE_MAX) paddle_x <= paddle_x + PADDLE_STEP;
        end

endmodule

`default_nettype wire
