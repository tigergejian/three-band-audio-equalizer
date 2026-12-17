// Connect the board buttons and the Exercise 9/10 audio port to the equalizer.
module main #(
    parameter integer DEBOUNCE_CYCLES = 367_500,
    parameter integer LONG_CYCLES = 18_375_000,
    parameter integer OLED_CLOCKS_PER_MS = 36_750
) (
    input  wire pin_clk_i, ubutton_n,
    input  wire btn1_pressed, btn2_pressed, btn3_pressed,
    output wire i2s_adc_mclk_o, i2s_adc_sclk_o, i2s_adc_lrclk_o,
    output wire oled_cs_n, oled_mosi, oled_dc, oled_sclk,
    output wire oled_res_n, oled_vccen, oled_pmoden,
    input  wire i2s_adc_sdout_i,
    output wire i2s_dac_mclk_o, i2s_dac_sclk_o, i2s_dac_lrclk_o, i2s_dac_sdin_o
);
    // Start everything on the same audio clock once the PLL has locked.
    wire clk, pll_locked;
    pll u_pll (.clock_in(pin_clk_i), .clock_out(clk), .locked(pll_locked));

    reg [1:0] reset_pipe;
    always @(posedge clk or negedge pll_locked) begin
        if (!pll_locked)
            reset_pipe <= 2'b00;
        else
            reset_pipe <= {reset_pipe[0], 1'b1};
    end
    wire reset_n = reset_pipe[1];

    // The on-board user button reads low when held. The UI expects a one.
    wire play_enable, power_on;
    wire [1:0] selected_item;
    wire [4:0] master_volume;
    wire signed [4:0] low_db, mid_db, high_db;
    ui_controls #(.DEBOUNCE_CYCLES(DEBOUNCE_CYCLES), .LONG_CYCLES(LONG_CYCLES)) controls (
        .clk(clk), .reset_n(reset_n), .ubutton_pressed(!ubutton_n),
        .btn1_pressed(btn1_pressed), .btn2_pressed(btn2_pressed), .btn3_pressed(btn3_pressed),
        .play_enable(play_enable), .master_volume(master_volume),
        .low_db(low_db), .mid_db(mid_db), .high_db(high_db),
        .ui_state(), .selected_item(selected_item), .power_on(power_on)
    );

    // Show the selected setting on the OLED plugged into PMOD1B.
    oled_display #(.CLOCKS_PER_MS(OLED_CLOCKS_PER_MS)) display (
        .clk(clk), .reset_n(reset_n), .power_on(power_on), .playing(play_enable),
        .page(selected_item), .master_volume(master_volume),
        .low_db(low_db), .mid_db(mid_db), .high_db(high_db),
        .cs_n(oled_cs_n), .mosi(oled_mosi), .dc(oled_dc), .sclk(oled_sclk),
        .res_n(oled_res_n), .vccen(oled_vccen), .pmoden(oled_pmoden)
    );

    // Receive one left/right pair from the serial input.
    wire signed [23:0] input_left, input_right;
    wire input_valid;
    i2s_adc receiver (
        .clk_i(clk), .reset_ni(reset_n),
        .i2s_adc_mclk_o(i2s_adc_mclk_o), .i2s_adc_sclk_o(i2s_adc_sclk_o),
        .i2s_adc_lrclk_o(i2s_adc_lrclk_o), .i2s_adc_sdout_i(i2s_adc_sdout_i),
        .sample_l_o(input_left), .sample_r_o(input_right), .sample_ready_o(input_valid)
    );

    // The ADC sends a pair every 384 clocks. Both channels share one set of gains.
    wire signed [23:0] output_left, output_right;
    wire output_valid;
    audio_core audio (
        .clk(clk), .reset_n(reset_n), .in_valid(input_valid), .in_ready(),
        .sample_l_i(input_left), .sample_r_i(input_right),
        .low_db(low_db), .mid_db(mid_db), .high_db(high_db),
        .master_volume(master_volume), .play_enable(play_enable),
        .sample_l_o(output_left), .sample_r_o(output_right), .out_valid(output_valid)
    );

    // Hand the DAC a fresh pair only after the core has finished it.
    i2s_dac transmitter (
        .clk_i(clk), .reset_ni(reset_n),
        .i2s_dac_mclk_o(i2s_dac_mclk_o), .i2s_dac_sclk_o(i2s_dac_sclk_o),
        .i2s_dac_lrclk_o(i2s_dac_lrclk_o), .i2s_dac_sdin_o(i2s_dac_sdin_o),
        .sample_l_i(output_left), .sample_r_i(output_right), .sample_ready_i(output_valid)
    );
endmodule
