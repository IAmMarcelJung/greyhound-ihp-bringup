// SPDX-License-Identifier: Apache-2.0

`default_nettype none

// Debounce a single-bit signal.  Output only changes after the input has been
// stable (different from the current output) for 2^DEBOUNCE_BITS consecutive
// clock cycles.  Assumes the input is already metastability-free (e.g. passed
// through a synchronizer first).
module debouncer #(
    parameter int DEBOUNCE_BITS = 19  // 2^19 cycles ≈ 20.8 ms @ 25 MHz
) (
    input  logic clk,
    input  logic reset_n,
    input  logic in,
    output logic out
);
    logic [DEBOUNCE_BITS-1:0] cnt;

    always_ff @(posedge clk) begin
        if (!reset_n) begin
            cnt <= '0;
            out <= '0;
        end else begin
            if (in == out) begin
                cnt <= '0;
            end else begin
                cnt <= cnt + 1;
                if (&cnt) out <= in;
            end
        end
    end

endmodule
