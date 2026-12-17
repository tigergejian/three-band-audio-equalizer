`timescale 1ns/1ps

// Accept one-clock button events and select the setting that may change.
module ui_fsm (
    input  wire       clk,
    input  wire       reset_n,
    input  wire       power_toggle,
    input  wire       pause_toggle,
    input  wire       select_next,
    input  wire       inc_event,
    input  wire       dec_event,
    output wire [2:0] ui_state,
    output reg  [1:0] selected_item,
    output wire       power_on,
    output wire       play_enable,
    output wire       step_up,
    output wire       step_down
);

localparam [1:0] OFF = 2'd0, PAUSED = 2'd1, PLAYING = 2'd2;
localparam [1:0] PAGE_VOLUME = 2'd0;
localparam [1:0] PAGE_HIGH = 2'd3;
reg [1:0] mode;

// Two registers encode the drawing: mode selects off/pause/play, and the
// two-bit item selects master, low, mid, or high in that order.
assign power_on    = (mode == PAUSED) || (mode == PLAYING);
assign play_enable = (mode == PLAYING);
assign ui_state    = play_enable ? (3'd2 + {1'b0, selected_item})
                                 : (mode == PAUSED ? 3'd1 : 3'd0);

// The settings bank samples the strobe and item together on the rising edge.
// A simultaneous mode change or menu move must not write the old item.
wire can_adjust;
assign can_adjust = reset_n && play_enable && !power_toggle && !pause_toggle && !select_next;
assign step_up   = can_adjust && inc_event && !dec_event;
assign step_down = can_adjust && dec_event && !inc_event;

always @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin
        mode <= OFF;
        selected_item <= PAGE_VOLUME;
    end else if (power_toggle) begin
        if (mode == OFF) begin
            // A fresh power-on opens the master-volume page.
            mode <= PLAYING;
            selected_item <= PAGE_VOLUME;
        end else begin
            mode <= OFF;
        end
    end else if (pause_toggle) begin
        // Keep the selected item so resume brings back the same page.
        if (mode == PLAYING)
            mode <= PAUSED;
        else if (mode == PAUSED)
            mode <= PLAYING;
    end else if (play_enable && select_next) begin
        if (selected_item == PAGE_HIGH)
            selected_item <= PAGE_VOLUME;
        else
            selected_item <= selected_item + 2'd1;
    end
end

endmodule
