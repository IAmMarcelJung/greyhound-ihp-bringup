// SPDX-License-Identifier: Apache-2.0
// VGA timing: free-running pixel/line counters, active-area and (active-high) sync.

`default_nettype none

module vga_timing #(
    parameter H_DRAW_AREA  = 640,
    parameter H_SYNC_PORCH = 16,
    parameter H_SYNC_LEN   = 96,
    parameter H_FRAME_SIZE = 800,

    parameter V_DRAW_AREA  = 480,
    parameter V_SYNC_PORCH = 10,
    parameter V_SYNC_LEN   = 2,
    parameter V_FRAME_SIZE = 525
) (
    input  wire       clk,
    output reg  [9:0] counter_x,
    output reg  [9:0] counter_y,  // 10 bits: must reach V_FRAME_SIZE-1 (524)
    output reg        draw_area,
    output reg        h_sync,     // active-high
    output reg        v_sync
);

    always @(posedge clk) counter_x <= (counter_x == H_FRAME_SIZE - 1) ? 10'd0 : counter_x + 10'd1;
    always @(posedge clk)
        if (counter_x == H_FRAME_SIZE - 1)
            counter_y <= (counter_y == V_FRAME_SIZE - 1) ? 10'd0 : counter_y + 10'd1;
    always @(posedge clk) draw_area <= (counter_x < H_DRAW_AREA) & (counter_y < V_DRAW_AREA);
    always @(posedge clk)
        h_sync <= (counter_x>=H_DRAW_AREA+H_SYNC_PORCH) & (counter_x<H_DRAW_AREA+H_SYNC_PORCH+H_SYNC_LEN);
    always @(posedge clk)
        v_sync <= (counter_y>=V_DRAW_AREA+V_SYNC_PORCH) & (counter_y<V_DRAW_AREA+V_SYNC_PORCH+V_SYNC_LEN);

endmodule

`default_nettype wire
