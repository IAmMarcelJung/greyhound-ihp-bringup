// (c) KNJN LLC 2024 for fpga4fun.com
// Modified for Greyhound FPGA:
//   reg [1023:0] RAMbrickwall replaced by IHP_SRAM_1024x32.
//   The original packed-vector needs ~2000 LUTs for mux trees, which far
//   exceeds the fabric capacity.  IHP_SRAM holds 1024x32 bits; only bit-0
//   of each word is used for the brick-present flag.
//   BrickPresent is wired directly from SRAM DOUT0: the SRAM output register
//   provides the same 1-cycle latency as the original FF assignment.

`default_nettype none

/////////////////////////////////////////////////////////////////
module breakout_playfield (
    input clk,
    input [9:0] CounterX,
    ballX,
    PaddleX,
    input [8:0] CounterY,
    ballY,

    output reg DrawBall,
    DrawBorder,
    DrawPaddle,
    output DrawBrick,

    input  BrickHit_now,
    RestoreBrickwall,
    output BrickHit_acq
);

    parameter hDrawArea = 640;
    parameter vDrawArea = 480;
    parameter PADDLE_WIDTH = 65;  // pixels; keep even so ball centre-aligns naturally

    always @(posedge clk)
        DrawBall   <= (CounterX>=ballX) && (CounterX<ballX+10'd16) && (CounterY>=ballY) && (CounterY<ballY+9'd16);
    always @(posedge clk)
        DrawBorder <= (CounterX[9:2]==0) || (CounterX[9:2]==hDrawArea/4-1) || (CounterY[8:2]==0) || (CounterY[8:2]==vDrawArea/4-1);
    always @(posedge clk)
        DrawPaddle <= (CounterX>=PaddleX) && (CounterX<PaddleX+PADDLE_WIDTH) && (CounterY>=vDrawArea-9'd46) && (CounterY<vDrawArea-9'd30);

    // Brick address: brickwall starts at pixel (16,48), each cell is 32x16 px
    wire [9:0] BrickXo = CounterX - 10'd16;
    wire [4:0] BrickX_H = BrickXo[9:5];
    wire [4:0] BrickX_L = BrickXo[4:0];
    wire [8:0] BrickYo = CounterY - 9'd48;
    wire [4:0] BrickY_H = BrickYo[8:4];
    wire [3:0] BrickY_L = BrickYo[3:0];
    wire [9:0] BrickA = {BrickY_H, BrickX_H};  // 32x32 address space, 19x7 used

    // Write control
    wire sram_wen = BrickHit_now | RestoreBrickwall;
    wire sram_din0 = RestoreBrickwall ? (BrickX_H < 5'd19 & BrickY_H < 5'd7) : 1'b0;

    // Read: SRAM DOUT0 already has 1-cycle output latency, matching the original
    wire BrickPresent;

    IHP_SRAM_1024x32 brickwall_ram (
        .ADDR0 (BrickA[0]),
        .ADDR1 (BrickA[1]),
        .ADDR2 (BrickA[2]),
        .ADDR3 (BrickA[3]),
        .ADDR4 (BrickA[4]),
        .ADDR5 (BrickA[5]),
        .ADDR6 (BrickA[6]),
        .ADDR7 (BrickA[7]),
        .ADDR8 (BrickA[8]),
        .ADDR9 (BrickA[9]),
        .DIN0  (sram_din0),
        .DIN1  (1'b0),
        .DIN2  (1'b0),
        .DIN3  (1'b0),
        .DIN4  (1'b0),
        .DIN5  (1'b0),
        .DIN6  (1'b0),
        .DIN7  (1'b0),
        .DIN8  (1'b0),
        .DIN9  (1'b0),
        .DIN10 (1'b0),
        .DIN11 (1'b0),
        .DIN12 (1'b0),
        .DIN13 (1'b0),
        .DIN14 (1'b0),
        .DIN15 (1'b0),
        .DIN16 (1'b0),
        .DIN17 (1'b0),
        .DIN18 (1'b0),
        .DIN19 (1'b0),
        .DIN20 (1'b0),
        .DIN21 (1'b0),
        .DIN22 (1'b0),
        .DIN23 (1'b0),
        .DIN24 (1'b0),
        .DIN25 (1'b0),
        .DIN26 (1'b0),
        .DIN27 (1'b0),
        .DIN28 (1'b0),
        .DIN29 (1'b0),
        .DIN30 (1'b0),
        .DIN31 (1'b0),
        .BM0   (sram_wen),      // write-enable mask: only bit-0
        .BM1   (1'b0),
        .BM2   (1'b0),
        .BM3   (1'b0),
        .BM4   (1'b0),
        .BM5   (1'b0),
        .BM6   (1'b0),
        .BM7   (1'b0),
        .BM8   (1'b0),
        .BM9   (1'b0),
        .BM10  (1'b0),
        .BM11  (1'b0),
        .BM12  (1'b0),
        .BM13  (1'b0),
        .BM14  (1'b0),
        .BM15  (1'b0),
        .BM16  (1'b0),
        .BM17  (1'b0),
        .BM18  (1'b0),
        .BM19  (1'b0),
        .BM20  (1'b0),
        .BM21  (1'b0),
        .BM22  (1'b0),
        .BM23  (1'b0),
        .BM24  (1'b0),
        .BM25  (1'b0),
        .BM26  (1'b0),
        .BM27  (1'b0),
        .BM28  (1'b0),
        .BM29  (1'b0),
        .BM30  (1'b0),
        .BM31  (1'b0),
        .WEN   (sram_wen),
        .MEN   (1'b1),
        .REN   (1'b1),
        .DOUT0 (BrickPresent),
        .DOUT1 (),
        .DOUT2 (),
        .DOUT3 (),
        .DOUT4 (),
        .DOUT5 (),
        .DOUT6 (),
        .DOUT7 (),
        .DOUT8 (),
        .DOUT9 (),
        .DOUT10(),
        .DOUT11(),
        .DOUT12(),
        .DOUT13(),
        .DOUT14(),
        .DOUT15(),
        .DOUT16(),
        .DOUT17(),
        .DOUT18(),
        .DOUT19(),
        .DOUT20(),
        .DOUT21(),
        .DOUT22(),
        .DOUT23(),
        .DOUT24(),
        .DOUT25(),
        .DOUT26(),
        .DOUT27(),
        .DOUT28(),
        .DOUT29(),
        .DOUT30(),
        .DOUT31()
    );

    reg BrickHit_nowR;
    always @(posedge clk) BrickHit_nowR <= BrickHit_now;
    assign BrickHit_acq = BrickPresent & BrickHit_nowR;

    reg BrickBody;
    always @(posedge clk) BrickBody <= |BrickY_L[3:1] && |BrickX_L[4:1];
    assign DrawBrick = BrickPresent & BrickBody;

endmodule
