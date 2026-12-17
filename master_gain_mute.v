// Apply the volume knob after the three filters, before sending a sample to I2S.
module master_gain_mute (
    input  wire clk, reset_n, in_valid,
    input  wire signed [31:0] sample_q26,
    input  wire [4:0] master_volume,
    input  wire play_enable,
    output reg  signed [23:0] sample_pcm,
    output wire out_valid
);
    // The settings register counts by four. Use the same six bars as the OLED.
    wire [2:0] bars = master_volume[4:2];
    reg signed [15:0] gain;
    reg signed [31:0] sample, pcm;
    reg signed [47:0] product;
    reg [2:0] valid;

    // Follow each sample through the lookup, multiply and conversion.
    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) valid <= 0;
        else valid <= {valid[1:0], in_valid};
    end
    assign out_valid = valid[2];

    always @(posedge clk) begin
        // Store the gain as round(16384 * 10^(dB/20)). Steps shrink near full volume.
        sample <= sample_q26;
        if (!play_enable)
            gain <= 0;
        else begin
            case (bars)
                1: gain <= 16'sd1638;   // -20 dB
                2: gain <= 16'sd3269;   // -14 dB
                3: gain <= 16'sd5813;   //  -9 dB
                4: gain <= 16'sd9213;   //  -5 dB
                5: gain <= 16'sd13014;  //  -2 dB
                6: gain <= 16'sd16384;  //   0 dB
                default: gain <= 0;     // Silence at zero bars.
            endcase
        end

        product <= sample * gain;
        // Remove 14 gain bits and the 3 extra bits from pcm_to_q26.
        pcm <= product >>> 17;
    end

    // Clip to the signed 24-bit range before sending the sample to the DAC.
    always @* begin
        if (pcm > 32'sd8388607)
            sample_pcm = 24'sh7fffff;
        else if (pcm < -32'sd8388608)
            sample_pcm = 24'sh800000;
        else
            sample_pcm = pcm[23:0];
    end
endmodule
