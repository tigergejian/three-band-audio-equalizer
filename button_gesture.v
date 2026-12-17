`timescale 1ns/1ps

// Feed button_i with the stable active-high button_o from button_debounce.
module button_gesture #(
    // At 36.75 MHz the default is half a second. Use at least one cycle.
    parameter integer LONG_CYCLES = 18_375_000
) (
    input  wire clk_i,
    input  wire reset_ni,
    input  wire button_i,
    output reg  short_press_o,
    output reg  long_press_o
);

    localparam integer COUNT_WIDTH = (LONG_CYCLES <= 1) ? 1 : $clog2(LONG_CYCLES);
    localparam [COUNT_WIDTH-1:0] LAST_COUNT = LONG_CYCLES - 1;

    reg [COUNT_WIDTH-1:0] held_cycles;
    reg long_sent;

    always @(posedge clk_i or negedge reset_ni) begin
        if (!reset_ni) begin
            held_cycles   <= 0;
            long_sent     <= 0;
            short_press_o <= 0;
            long_press_o  <= 0;
        end else begin
            short_press_o <= 0;
            long_press_o  <= 0;

            if (!button_i) begin
                // A release closes a short press only if no long event was sent.
                short_press_o <= (held_cycles != 0) && !long_sent;
                held_cycles <= 0;
                long_sent   <= 0;
            end else if (!long_sent) begin
                // The current high sample completes the count on this edge.
                if (held_cycles == LAST_COUNT) begin
                    long_press_o <= 1;
                    long_sent    <= 1;
                end else begin
                    held_cycles <= held_cycles + 1'b1;
                end
            end
        end
    end
endmodule
