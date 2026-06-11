// SPDX-License-Identifier: Apache-2.0
// TinyVGA Pmod output glue: 2-bit-per-channel colour, active-low sync.

`default_nettype none

module tinyvga_out (
    input  wire       draw_area,
    input  wire       red,
    input  wire       green,
    input  wire       blue,
    input  wire       h_sync,      // active-high from videogen
    input  wire       v_sync,
    output wire [1:0] tinyvga_r,
    output wire [1:0] tinyvga_g,
    output wire [1:0] tinyvga_b,
    output wire       tinyvga_hs,
    output wire       tinyvga_vs
);

    // Blank colour outside the active area; replicate the 1-bit pixel to both lanes.
    wire r_px = draw_area & red;
    wire g_px = draw_area & green;
    wire b_px = draw_area & blue;
    assign tinyvga_r = {r_px, r_px};
    assign tinyvga_g = {g_px, g_px};
    assign tinyvga_b = {b_px, b_px};

    // Connector expects active-low sync.
    assign tinyvga_hs = ~h_sync;
    assign tinyvga_vs = ~v_sync;

endmodule

`default_nettype wire
