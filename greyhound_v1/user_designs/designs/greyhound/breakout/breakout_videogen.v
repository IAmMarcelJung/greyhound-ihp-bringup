// (c) KNJN LLC 2024 for fpga4fun.com
// Modified for Greyhound FPGA: added rst_ni so RestoreBrickwall initialises
// correctly (FABulous FFs always power on to 0, never to 1).

////////////////////////////////////////////////////////////////////////
module breakout_videogen (
    input clk,
    input rst_ni,
    input [9:0] PaddleX,
    output reg DrawArea,
    hSync,
    vSync,
    output red,
    green,
    blue,
    output reg Collision,
    BrickHit
);

    //localparam ballspeed = 2; // ball moves 4 pixels per frame
    localparam ballspeed = 3;  // ball moves 8 pixels per frame
    reg [9:0] ballX;
    reg [8:0] ballY;
    reg ball_dirX, ball_dirY;

    ////////////////////////////////////////////////////////////////////////
    parameter hDrawArea = 640;
    parameter hSyncPorch = 16;
    parameter hSyncLen = 96;
    parameter hFrameSize = 800;

    parameter vDrawArea = 480;
    parameter vSyncPorch = 10;
    parameter vSyncLen = 2;
    parameter vFrameSize = 525;

    parameter PADDLE_WIDTH = 65;

    reg [9:0] CounterX;
    reg [8:0] CounterY;
    always @(posedge clk) CounterX <= (CounterX == hFrameSize - 1) ? 10'd0 : CounterX + 10'd1;
    always @(posedge clk)
        if (CounterX == hFrameSize - 1)
            CounterY <= (CounterY == vFrameSize - 1) ? 9'd0 : CounterY + 9'd1;
    always @(posedge clk) DrawArea <= (CounterX < hDrawArea) & (CounterY < vDrawArea);
    always @(posedge clk)
        hSync <= (CounterX>=hDrawArea+hSyncPorch) & (CounterX<hDrawArea+hSyncPorch+hSyncLen);
    always @(posedge clk)
        vSync <= (CounterY>=vDrawArea+vSyncPorch) & (CounterY<vDrawArea+vSyncPorch+vSyncLen);

    ////////////////////////////////////////////////////////////////////////
    wire DrawBall, DrawBorder, DrawPaddle, DrawBrick, BrickHit_now, BrickHit_acq;
    reg RestoreBrickwall;
    reg MoveBall;
    breakout_playfield #(
        .hDrawArea   (hDrawArea),
        .vDrawArea   (vDrawArea),
        .PADDLE_WIDTH(PADDLE_WIDTH)
    ) game (
        .clk(clk),
        .PaddleX(PaddleX),
        .CounterX(MoveBall ? ballX + {6'h00, {4{CounterX[0]}}} : CounterX),
        .CounterY(MoveBall ? ballY + {5'h00, {4{CounterX[1]}}} : CounterY),
        .ballX(ballX),
        .ballY(ballY),
        .DrawBall(DrawBall),
        .DrawBorder(DrawBorder),
        .DrawPaddle(DrawPaddle),
        .DrawBrick(DrawBrick),
        .BrickHit_now(BrickHit_now),
        .BrickHit_acq(BrickHit_acq),
        .RestoreBrickwall(RestoreBrickwall)
    );

    // update ball position during off-screen timing
    wire FrameTick = (CounterX == hFrameSize - 1) & (CounterY == vDrawArea - 1);
    always @(posedge clk) MoveBall <= MoveBall ? ~&CounterX[ballspeed+2:0] : FrameTick;
    wire BounceableOject = DrawBorder | DrawPaddle | DrawBrick;
    reg [3:0] HBC;
    always @(posedge clk) HBC <= {BounceableOject, HBC[3:1]};
    wire [15:0] updateDirX = 16'b01101101_10110110;
    wire [15:0] updateDirY = 16'b01111001_10011110;
    always @(posedge clk)
        if (MoveBall & CounterX[2:0] == 3'h5 & updateDirX[HBC])
            ball_dirX <= (~HBC[0] & HBC[1]) | (~HBC[2] & HBC[3]);
    always @(posedge clk)
        if (!rst_ni) ball_dirY <= 1'b1;  // start moving up
        else if (MoveBall & CounterX[2:0] == 3'h5 & updateDirY[HBC])
            ball_dirY <= (~HBC[0] & ~HBC[1]) | (HBC[2] & HBC[3]);
    always @(posedge clk)
        if (!rst_ni) ballX <= (hDrawArea - 16) / 2;  // horizontal centre
        else if (MoveBall & CounterX[2:0] == 3'h7) ballX <= ballX + {{9{ball_dirX}}, 1'b1};
    always @(posedge clk)
        if (!rst_ni) ballY <= 3 * vDrawArea / 4;  // lower quarter
        else if (MoveBall & CounterX[2:0] == 3'h7) ballY <= ballY + {{8{ball_dirY}}, 1'b1};

    // collision and brick-hit stats
    reg [2:0] BHA;
    always @(posedge clk) BHA <= {DrawBrick, BHA[2:1]};
    assign BrickHit_now = MoveBall & CounterX[2] & BHA[0];
    always @(posedge clk)
        if (!rst_ni) BrickHit <= 1'b0;
        else if (FrameTick) BrickHit <= 1'b0;
        else if (BrickHit_now) BrickHit <= 1'b1;
    reg [7:0] BrickHit_count;
    always @(posedge clk)
        if (!rst_ni) BrickHit_count <= 8'h00;
        else BrickHit_count <= RestoreBrickwall ? 8'h00 : BrickHit_count + BrickHit_acq;

    // RestoreBrickwall: must start HIGH so the IHP_SRAM brickwall is written on
    // the very first frame.  FABulous FFs all power on to 0, so we rely on the
    // WARMBOOT reset pulse (active-low rst_ni) to force the initial 1.
    always @(posedge clk)
        if (!rst_ni) RestoreBrickwall <= 1'b1;
        else
            RestoreBrickwall <= RestoreBrickwall ? ~FrameTick : (BrickHit_count==19*7) & ballY[8];

    always @(posedge clk)
        if (!rst_ni) Collision <= 1'b0;
        else if (FrameTick) Collision <= 1'b0;
        else if (MoveBall & CounterX[2] & HBC[1]) Collision <= 1'b1;

    wire DrawAll = DrawBall | DrawBorder | DrawPaddle | DrawBrick;
    assign red   = DrawBrick;
    assign green = DrawAll;
    assign blue  = DrawAll;
endmodule
