`timescale 1ns/1ps

// The board top presents each raw key as 1 while pressed and supplies a
// separate reset. The user key is a gesture input, even while soft power is off.
module ui_controls #(
    parameter integer DEBOUNCE_CYCLES = 367_500,
    parameter integer LONG_CYCLES = 18_375_000
) (
    input  wire clk,
    input  wire reset_n,
    input  wire ubutton_pressed,
    input  wire btn1_pressed,
    input  wire btn2_pressed,
    input  wire btn3_pressed,
    output wire [2:0] ui_state,
    output wire [1:0] selected_item,
    output wire power_on,
    output wire play_enable,
    // Volume code: 0 is silent and 24 is full volume.
    output wire [4:0] master_volume,
    output wire signed [4:0] low_db,
    output wire signed [4:0] mid_db,
    output wire signed [4:0] high_db
);
    localparam integer USER = 0, PLUS = 1, MENU = 2, MINUS = 3;
    wire [3:0] raw_keys = {btn3_pressed, btn2_pressed, btn1_pressed, ubutton_pressed};
    wire [3:0] short_press, long_press;
    wire step_up, step_down;

    // Every key needs its own contact history before we can measure a hold.
    genvar key;
    generate
        for (key = 0; key < 4; key = key + 1) begin : buttons
            wire stable_level;
            button_debounce #(.DEBOUNCE_CYCLES(DEBOUNCE_CYCLES)) debounce (
                .clk_i(clk), .reset_ni(reset_n), .button_i(raw_keys[key]),
                .button_o(stable_level), .button_sync_o(), .pressed_o()
            );
            button_gesture #(.LONG_CYCLES(LONG_CYCLES)) gesture (
                .clk_i(clk), .reset_ni(reset_n), .button_i(stable_level),
                .short_press_o(short_press[key]), .long_press_o(long_press[key])
            );
        end
    endgenerate

    // Short presses act on release. A long user press toggles power once
    // and consumes the release, so powering on does not immediately pause.
    ui_fsm controller (
        .clk(clk), .reset_n(reset_n),
        .power_toggle(long_press[USER]), .pause_toggle(short_press[USER]),
        .select_next(short_press[MENU]),
        .inc_event(short_press[PLUS]), .dec_event(short_press[MINUS]),
        .ui_state(ui_state), .selected_item(selected_item),
        .power_on(power_on), .play_enable(play_enable),
        .step_up(step_up), .step_down(step_down)
    );

    settings settings (
        .clk(clk), .reset_n(reset_n), .selected_item(selected_item),
        .step_up(step_up), .step_down(step_down), .master_volume(master_volume),
        .low_db(low_db), .mid_db(mid_db), .high_db(high_db)
    );
endmodule
