// (c) KNJN LLC 2024 for fpga4fun.com
// Modified for Greyhound FPGA: rst_ni brings the playfield to a known state;
// no power-on FF value is assumed (all init state comes from the reset pulse).

////////////////////////////////////////////////////////////////////////
module breakout_videogen #(
    parameter H_DRAW_AREA  = 640,
    parameter H_SYNC_PORCH = 16,
    parameter H_SYNC_LEN   = 96,
    parameter H_FRAME_SIZE = 800,

    parameter V_DRAW_AREA  = 480,
    parameter V_SYNC_PORCH = 10,
    parameter V_SYNC_LEN   = 2,
    parameter V_FRAME_SIZE = 525,

    parameter PADDLE_WIDTH = 65,

    parameter BORDER      = 8,  // border thickness (px), all four sides
    parameter INSET_LEFT  = 0,  // overscan margin: gap from left screen edge to left wall
    parameter INSET_RIGHT = 0,  // overscan margin: gap from right screen edge to right wall

    parameter BRICK_X_START      = 48,  // centres a 17-col (544px) wall, leaving 48px margins for the side walls
    parameter BRICK_Y_START      = 48,
    parameter BRICK_COLS         = 17,
    parameter BRICK_ROWS         = 7,
    parameter BRICK_BOTTOM_LIMIT = V_DRAW_AREA / 2,

    parameter BALL_SPEED = 2,  // ball moves 4 px/frame (set 3 for 8 px/frame)
    parameter WIN_ONLY   = 1,  // 1: cannot lose (bottom bounces); 0: a missed ball -> lose
    parameter LIVES      = 3   // missed balls allowed before game over (only when WIN_ONLY=0)
) (
    input clk,
    input rst_ni,
    input [9:0] paddle_x,
    input serve,                  // button press launches the parked ball
    output draw_area,
    h_sync,
    v_sync,
    output red,
    green,
    blue,
    output reg collision,
    brick_hit,
    output game_over
);

    reg [9:0] ball_x;
    reg [8:0] ball_y;
    reg ball_dir_x, ball_dir_y;

    wire [9:0] counter_x, counter_y;
    vga_timing #(
        .H_DRAW_AREA (H_DRAW_AREA),
        .H_SYNC_PORCH(H_SYNC_PORCH),
        .H_SYNC_LEN  (H_SYNC_LEN),
        .H_FRAME_SIZE(H_FRAME_SIZE),
        .V_DRAW_AREA (V_DRAW_AREA),
        .V_SYNC_PORCH(V_SYNC_PORCH),
        .V_SYNC_LEN  (V_SYNC_LEN),
        .V_FRAME_SIZE(V_FRAME_SIZE)
    ) timing (
        .clk      (clk),
        .counter_x(counter_x),
        .counter_y(counter_y),
        .draw_area(draw_area),
        .h_sync   (h_sync),
        .v_sync   (v_sync)
    );

    ////////////////////////////////////////////////////////////////////////
    wire draw_ball, draw_border, draw_paddle, draw_brick, brick_hit_now;
    reg restore_brickwall;
    reg restore_armed;
    reg move_ball;
    breakout_playfield #(
        .H_DRAW_AREA       (H_DRAW_AREA),
        .V_DRAW_AREA       (V_DRAW_AREA),
        .PADDLE_WIDTH      (PADDLE_WIDTH),
        .BORDER            (BORDER),
        .INSET_LEFT        (INSET_LEFT),
        .INSET_RIGHT       (INSET_RIGHT),
        .BRICK_X_START     (BRICK_X_START),
        .BRICK_Y_START     (BRICK_Y_START),
        .BRICK_COLS        (BRICK_COLS),
        .BRICK_ROWS        (BRICK_ROWS),
        .BRICK_BOTTOM_LIMIT(BRICK_BOTTOM_LIMIT),
        .WIN_ONLY          (WIN_ONLY)
    ) game (
        .clk(clk),
        .rst_ni(rst_ni),
        .paddle_x(paddle_x),
        .counter_x(move_ball ? ball_x + {6'h00, {4{counter_x[0]}}} : counter_x),
        .counter_y(move_ball ? ball_y + {5'h00, {4{counter_x[1]}}} : counter_y),
        .ball_x(ball_x),
        .ball_y(ball_y),
        .draw_ball(draw_ball),
        .draw_border(draw_border),
        .draw_paddle(draw_paddle),
        .draw_brick(draw_brick),
        .brick_hit_now(brick_hit_now),
        .restore_brickwall(restore_brickwall)
    );

    // update ball position during off-screen timing
    wire frame_tick = (counter_x == H_FRAME_SIZE - 1) & (counter_y == V_DRAW_AREA - 1);

    // Game over: win when a full play-frame elapses with no brick drawn (robust to
    // brick count); lose when the ball reaches the open bottom (only if WIN_ONLY=0).
    reg seen_brick, won, lost;
    always @(posedge clk)
        if (!rst_ni) seen_brick <= 1'b0;
        else if (frame_tick) seen_brick <= 1'b0;
        else if (draw_brick) seen_brick <= 1'b1;

    // Lives: a missed ball costs a life and re-parks the ball (bricks survive); the game
    // is only lost on the final life. ball_lost stays high until the ball moves, so edge-
    // detect it into a single-cycle `miss` pulse before counting.
    reg [2:0] lives;
    wire ball_lost = !WIN_ONLY && (ball_y >= V_DRAW_AREA - 16);
    reg  ball_lost_d;
    always @(posedge clk) ball_lost_d <= ball_lost;
    wire miss    = ball_lost & ~ball_lost_d;
    wire respawn = miss & (lives > 3'd1);          // re-park if lives remain

    always @(posedge clk)
        if (!rst_ni) lives <= LIVES[2:0];
        else if (miss & (lives != 3'd0)) lives <= lives - 3'd1;

    always @(posedge clk)
        if (!rst_ni) {won, lost} <= 2'b00;
        else begin
            if (frame_tick & ~seen_brick & ~restore_brickwall) won <= 1'b1;
            if (miss & (lives == 3'd1)) lost <= 1'b1;   // out of lives -> game over
        end
    assign game_over = won | lost;

    // Serve-on-press: the ball stays parked at its start position once the wall
    // is ready, and only launches on the first button press.
    reg served;
    always @(posedge clk)
        if (!rst_ni || respawn) served <= 1'b0;   // re-park: wait for a fresh serve press
        else if (!restore_brickwall && serve) served <= 1'b1;

    // Freeze the ball (and all collisions) during (re)init, before serve, and after game over.
    always @(posedge clk)
        if (!rst_ni) move_ball <= 1'b0;
        else if (restore_brickwall | game_over | !served) move_ball <= 1'b0;
        else move_ball <= move_ball ? ~&counter_x[BALL_SPEED+2:0] : frame_tick;
    wire bounceable_object = draw_border | draw_paddle | draw_brick;
    reg [3:0] hbc;
    always @(posedge clk) hbc <= {bounceable_object, hbc[3:1]};
    wire [15:0] update_dir_x = 16'b01101101_10110110;
    wire [15:0] update_dir_y = 16'b01111001_10011110;
    always @(posedge clk)
        if (!rst_ni || respawn) ball_dir_x <= 1'b0;  // deterministic start direction (right)
        else if (move_ball & counter_x[2:0] == 3'h5 & update_dir_x[hbc])
            ball_dir_x <= (~hbc[0] & hbc[1]) | (~hbc[2] & hbc[3]);
    always @(posedge clk)
        if (!rst_ni || respawn) ball_dir_y <= 1'b1;  // start moving up
        else if (move_ball & counter_x[2:0] == 3'h5 & update_dir_y[hbc])
            ball_dir_y <= (~hbc[0] & ~hbc[1]) | (hbc[2] & hbc[3]);
    always @(posedge clk)
        if (!rst_ni || respawn) ball_x <= (H_DRAW_AREA - 16) / 2;  // horizontal centre
        else if (move_ball & counter_x[2:0] == 3'h7) ball_x <= ball_x + {{9{ball_dir_x}}, 1'b1};
    always @(posedge clk)
        if (!rst_ni || respawn) ball_y <= 3 * V_DRAW_AREA / 4;  // lower quarter
        else if (move_ball & counter_x[2:0] == 3'h7) ball_y <= ball_y + {{8{ball_dir_y}}, 1'b1};

    // collision and brick-hit stats
    reg [2:0] bha;
    always @(posedge clk) bha <= {draw_brick, bha[2:1]};
    assign brick_hit_now = move_ball & counter_x[2] & bha[0];
    always @(posedge clk)
        if (!rst_ni) brick_hit <= 1'b0;
        else if (frame_tick) brick_hit <= 1'b0;
        else if (brick_hit_now) brick_hit <= 1'b1;

    // Reset arms a restore that runs for one full frame-aligned frame, guaranteeing
    // every cell is written. restore_brickwall stays high meanwhile and move_ball is
    // held low, so the game can't start before the wall is ready. No auto-restart:
    // a cleared wall is a win and stays frozen until the next reset.
    always @(posedge clk)
        if (!rst_ni) begin
            restore_armed     <= 1'b1;
            restore_brickwall <= 1'b1;
        end else if (frame_tick) begin
            if (restore_armed) begin
                restore_armed     <= 1'b0;  // consume the request...
                restore_brickwall <= 1'b1;  // ...and hold high for the next full frame
            end else if (restore_brickwall) begin
                restore_brickwall <= 1'b0;  // full frame scanned -> wall ready, game may start
            end
        end

    always @(posedge clk)
        if (!rst_ni) collision <= 1'b0;
        else if (frame_tick) collision <= 1'b0;
        else if (move_ball & counter_x[2] & hbc[1]) collision <= 1'b1;

    // ~1.5 Hz flash for the game-over state
    reg [23:0] blink_cnt;
    always @(posedge clk) blink_cnt <= blink_cnt + 24'd1;
    wire blink = blink_cnt[23];

    // Normal play: bricks red, everything else cyan.  Game over: all elements
    // blink -- green on a win, red on a loss.
    wire draw_all = draw_ball | draw_border | draw_paddle | draw_brick;
    assign red   = game_over ? (draw_all & blink & lost) : draw_brick;
    assign green = game_over ? (draw_all & blink & won) : draw_all;
    assign blue  = game_over ? 1'b0 : draw_all;
endmodule
