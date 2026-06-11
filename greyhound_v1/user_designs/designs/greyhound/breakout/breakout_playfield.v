// (c) KNJN LLC 2024 for fpga4fun.com
// Modified for Greyhound FPGA:
//   reg [1023:0] RAMbrickwall replaced by IHP_SRAM_1024x32.
//   The original packed-vector needs ~2000 LUTs for mux trees, which far
//   exceeds the fabric capacity.  IHP_SRAM holds 1024x32 bits; only bit-0
//   of each word is used for the brick-present flag.
//   brick_present is wired directly from SRAM DOUT0: the SRAM output register
//   provides the same 1-cycle latency as the original FF assignment.

`default_nettype none

/////////////////////////////////////////////////////////////////
module breakout_playfield (
    input clk,
    input rst_ni,
    input [9:0] counter_x,
    ball_x,
    paddle_x,
    input [8:0] counter_y,
    ball_y,

    output reg draw_ball,
    draw_border,
    draw_paddle,
    output draw_brick,

    input  brick_hit_now,
    restore_brickwall
);

    parameter H_DRAW_AREA = 640;
    parameter V_DRAW_AREA = 480;
    parameter PADDLE_WIDTH = 65;  // pixels; keep even so ball centre-aligns naturally

    parameter BORDER = 8;  // border thickness (px), all four sides
    // Per-side overscan margins (gap from screen edge to outer wall face). Tune per monitor.
    // Keep INSET_LEFT+BORDER <= BRICK_X_START and INSET_RIGHT+BORDER <= right brick margin.
    parameter INSET_LEFT = 0;
    parameter INSET_RIGHT = 0;

    parameter BRICK_X_START = 48;  // left edge of brick grid; centres a 17-col wall, leaving 48px side margins
    parameter BRICK_Y_START = 48;  // top edge of brick grid (px from screen top)
    parameter BRICK_COLS = 17;  // number of brick columns (32 px wide each)
    parameter BRICK_ROWS = 7;  // number of brick rows (16 px tall each)
    parameter BRICK_BOTTOM_LIMIT = V_DRAW_AREA / 2;  // bricks must not extend below this Y
    parameter WIN_ONLY = 1;  // 1: bottom border present (cannot lose); 0: bottom open (ball can fall)

    always @(posedge clk)
        draw_ball   <= (counter_x>=ball_x) && (counter_x<ball_x+10'd16) && (counter_y>=ball_y) && (counter_y<ball_y+9'd16);
    // Side walls are inset per side (INSET_LEFT/INSET_RIGHT) so monitor horizontal overscan
    // doesn't clip them. Top/bottom stay at the edge (vertical overscan is negligible here).
    // Bottom edge is omitted when WIN_ONLY=0 so a missed ball falls through.
    always @(posedge clk)
        draw_border <= (counter_x >= INSET_LEFT && counter_x < INSET_LEFT + BORDER)
                    || (counter_x >= H_DRAW_AREA - INSET_RIGHT - BORDER && counter_x < H_DRAW_AREA - INSET_RIGHT)
                    || (counter_y < BORDER)
                    || (WIN_ONLY && counter_y >= V_DRAW_AREA - BORDER);
    always @(posedge clk)
        draw_paddle <= (counter_x>=paddle_x) && (counter_x<paddle_x+PADDLE_WIDTH) && (counter_y>=V_DRAW_AREA-9'd46) && (counter_y<V_DRAW_AREA-9'd30);

    // Brick address: each cell is 32x16 px; grid origin at (BRICK_X_START, BRICK_Y_START)
    wire [9:0] brick_xo = counter_x - BRICK_X_START[9:0];
    wire [4:0] brick_x_h = brick_xo[9:5];
    wire [4:0] brick_x_l = brick_xo[4:0];
    wire [8:0] brick_yo = counter_y - BRICK_Y_START[8:0];
    wire [4:0] brick_y_h = brick_yo[8:4];
    wire [3:0] brick_y_l = brick_yo[3:0];
    wire [9:0] brick_a = {brick_y_h, brick_x_h};  // 32x32 address space

    // Address by the live raster cell: read for display/collision, write on restore/hit.
    wire [9:0] sram_addr = brick_a;

    // Restore paints the wall as the raster scans; a hit clears one cell.
    wire sram_wen = restore_brickwall | brick_hit_now;

    // Restore writes 1 where a brick belongs, 0 elsewhere; a hit writes 0.
    wire sram_din0 = restore_brickwall
        & (brick_x_h < BRICK_COLS[4:0]) & (brick_y_h < BRICK_ROWS[4:0])
        & (counter_y < BRICK_BOTTOM_LIMIT[8:0]);

    wire [31:0] brick_dout;

    sram_wrapper brickwall_ram (
        .addr(sram_addr),
        .din ({31'b0, sram_din0}),
        .bm  ({31'b0, sram_wen}),
        .wen (sram_wen),
        .men (1'b1),
        .ren (1'b1),
        .dout(brick_dout)
    );

    // Read: SRAM DOUT0 already has 1-cycle output latency, matching the original
    wire brick_present = brick_dout[0];

    reg brick_body;
    always @(posedge clk) brick_body <= |brick_y_l[3:1] && |brick_x_l[4:1];
    // Shown live during restore via SRAM write-through, so the wall is visible while reset is held.
    assign draw_brick = brick_present & brick_body;

endmodule
