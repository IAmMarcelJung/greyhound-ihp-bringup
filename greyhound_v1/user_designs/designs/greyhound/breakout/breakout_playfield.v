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
    restore_brickwall,
    output brick_hit_acq
);

    parameter H_DRAW_AREA = 640;
    parameter V_DRAW_AREA = 480;
    parameter PADDLE_WIDTH = 65;  // pixels; keep even so ball centre-aligns naturally

    parameter BRICK_X_START = 16;  // left edge of brick grid (px from screen left)
    parameter BRICK_Y_START = 48;  // top edge of brick grid (px from screen top)
    parameter BRICK_COLS = 19;  // number of brick columns (32 px wide each)
    parameter BRICK_ROWS = 7;  // number of brick rows (16 px tall each)
    parameter BRICK_BOTTOM_LIMIT = V_DRAW_AREA / 2;  // bricks must not extend below this Y

    always @(posedge clk)
        draw_ball   <= (counter_x>=ball_x) && (counter_x<ball_x+10'd16) && (counter_y>=ball_y) && (counter_y<ball_y+9'd16);
    always @(posedge clk)
        draw_border <= (counter_x[9:2]==0) || (counter_x[9:2]==H_DRAW_AREA/4-1) || (counter_y[8:2]==0) || (counter_y[8:2]==V_DRAW_AREA/4-1);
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

    // On every reset, sweep all 1024 SRAM cells to 0 before the scan-based restore.
    // This prevents the IHP SRAM's unknown power-on state from showing phantom bricks.
    reg        clr_done;
    reg  [9:0] clr_addr;
    wire       clr_busy = !clr_done;

    always @(posedge clk)
        if (!rst_ni) begin
            clr_done <= 1'b0;
            clr_addr <= 10'd0;
        end else if (!clr_done) begin
            if (&clr_addr) clr_done <= 1'b1;  // all 1024 cells written
            clr_addr <= clr_addr + 10'd1;
        end

    // During clear: drive SRAM with sequential address; otherwise use brick grid address
    wire [9:0] sram_addr = clr_busy ? clr_addr : brick_a;

    // Write control: clear takes priority (writes 0), then scan-based restore, then hit clears
    wire sram_wen = clr_busy | brick_hit_now | restore_brickwall;
    wire sram_din0 = clr_busy ? 1'b0
        : (restore_brickwall
            ? (brick_x_h < BRICK_COLS[4:0] & brick_y_h < BRICK_ROWS[4:0]
               & counter_y < BRICK_BOTTOM_LIMIT[8:0])
            : 1'b0);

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

    reg  brick_hit_now_r;
    always @(posedge clk) brick_hit_now_r <= brick_hit_now;
    assign brick_hit_acq = brick_present & brick_hit_now_r;

    reg brick_body;
    always @(posedge clk) brick_body <= |brick_y_l[3:1] && |brick_x_l[4:1];
    // Suppress during clear (SRAM being zeroed) and restore (bricks being written).
    assign draw_brick = !clr_busy & !restore_brickwall & brick_present & brick_body;

endmodule
