`timescale 1ns/1ps

// Store the four user settings independently of playback and menu state.
module settings (
    input  wire clk,
    input  wire reset_n,
    input  wire [1:0] selected_item,
    input  wire step_up,
    input  wire step_down,
    // Volume code: 0 is silent and 24 is full volume.
    output reg  [4:0] master_volume,
    output reg  signed [4:0] low_db,
    output reg  signed [4:0] mid_db,
    output reg  signed [4:0] high_db
);
    // BTN2 cycles through these four settings in order.
    localparam [1:0] PAGE_VOLUME = 2'd0;
    localparam [1:0] PAGE_LOW = 2'd1;
    localparam [1:0] PAGE_MID = 2'd2;
    localparam [1:0] PAGE_HIGH = 2'd3;
    // Match Exercise 9/10: level 24 is unity and level 0 is digital silence.
    localparam [4:0] FULL_VOLUME = 5'd24;
    // Six lit bars share the original 0..24 scale. Zero lit bars means silence.
    localparam [4:0] VOLUME_STEP = 5'd4;
    localparam signed [4:0] MIN_GAIN_DB = -5'sd8, MAX_GAIN_DB = 5'sd8;
    localparam signed [4:0] BAND_STEP_DB = 5'sd2;

    // One press changes a band by two decibels. Holding the end setting must never wrap.
    function signed [4:0] step_band;
        input signed [4:0] current_db;
        input increase;
        begin
            step_band = current_db;
            if (increase && current_db < MAX_GAIN_DB)
                step_band = current_db + BAND_STEP_DB;
            else if (!increase && current_db > MIN_GAIN_DB)
                step_band = current_db - BAND_STEP_DB;
        end
    endfunction

    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            master_volume <= FULL_VOLUME;
            low_db  <= 0;
            mid_db  <= 0;
            high_db <= 0;
        end else if (step_up != step_down) begin
            // Write only the selected register. Pause and soft power never clear it.
            case (selected_item)
                PAGE_VOLUME: begin
                    if (step_up && master_volume < FULL_VOLUME)
                        master_volume <= master_volume + VOLUME_STEP;
                    else if (step_down && master_volume != 0)
                        master_volume <= master_volume - VOLUME_STEP;
                end
                PAGE_LOW:  low_db  <= step_band(low_db, step_up);
                PAGE_MID:  mid_db  <= step_band(mid_db, step_up);
                PAGE_HIGH: high_db <= step_band(high_db, step_up);
            endcase
        end
    end
endmodule
