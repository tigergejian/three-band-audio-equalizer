// Filter the left and right samples, then apply their shared volume setting.
module audio_core (
    input  wire clk, reset_n,
    input  wire in_valid,
    output wire in_ready,
    input  wire signed [23:0] sample_l_i, sample_r_i,
    input  wire signed [4:0] low_db, mid_db, high_db,
    // Volume code: 0 is silent and 24 is full volume.
    input  wire [4:0] master_volume,
    input  wire play_enable,
    output reg  out_valid,
    output reg  signed [23:0] sample_l_o, sample_r_o
);
    // A band number selects one of the three filters.
    localparam [1:0] BAND_LOW = 2'd0;
    localparam [1:0] BAND_MID = 2'd1;
    localparam [1:0] BAND_HIGH = 2'd2;

    // Follow one stereo frame from input to output.
    localparam [1:0] WAIT_FOR_INPUT = 2'd0;
    localparam [1:0] START_FILTER = 2'd1;
    localparam [1:0] WAIT_FOR_FILTER = 2'd2;
    localparam [1:0] WAIT_FOR_VOLUME = 2'd3;
    reg [1:0] state;
    reg [1:0] band;
    reg is_right_channel;
    assign in_ready = reset_n && state == WAIT_FOR_INPUT;

    // Inside the filters, one PCM count is stored as eight counts.
    function signed [31:0] pcm_to_q26;
        input signed [23:0] pcm;
        begin
            pcm_to_q26 = pcm * 32'sd8;
        end
    endfunction

    // Save one set of controls for the entire stereo frame.
    reg signed [4:0] frame_gain_db [0:2];
    reg [4:0] frame_volume;
    reg frame_play_enable;
    reg signed [31:0] filter_input, right_input;

    wire signed [31:0] b0, b1, b2, a1, a2;
    coeff_rom coefficients (
        .clk(clk), .band(band), .gain_db(frame_gain_db[band]),
        .b0(b0), .b1(b1), .b2(b2), .a1(a1), .a2(a2)
    );

    // Keep four old samples for each channel and band.
    // Left mid uses address 1. Right mid uses address 5.
    wire [2:0] history_address = {is_right_channel, band};
    reg [127:0] band_history [0:7];
    reg [7:0] has_history;
    reg signed [31:0] x1, x2, y1, y2;
    // The two feedback terms need a minus sign. Prepare them while the MAC starts.
    reg signed [31:0] feedback1, feedback2;
    always @(posedge clk) begin
        feedback1 <= -a1;
        feedback2 <= -a2;
    end

    wire filter_done;
    wire signed [31:0] filter_output;
    // Run the same five-term calculation once per band.
    biquad_mac filter (
        .clk(clk), .reset_n(reset_n), .start(state == START_FILTER),
        .x0(filter_input), .x1(x1), .x2(x2), .y1(y1), .y2(y2),
        .w0(b0), .w1(b1), .w2(b2), .w3(feedback1), .w4(feedback2),
        .busy(), .out_valid(filter_done), .sample_out(filter_output)
    );

    // Read the old samples when the MAC starts. Its first LOAD is one clock later.
    always @(posedge clk) begin
        if (state == START_FILTER) begin
            if (has_history[history_address])
                {x1, x2, y1, y2} <= band_history[history_address];
            else
                {x1, x2, y1, y2} <= 128'd0;
        end
        if (state == WAIT_FOR_FILTER && filter_done)
            band_history[history_address] <= {filter_input, x1, filter_output, y1};
    end

    // Each channel goes through the same volume control after its high band.
    wire last_band_done = filter_done && band == BAND_HIGH;
    wire signed [23:0] volume_output;
    wire volume_done;
    reg signed [23:0] left_pcm;
    master_gain_mute volume (
        .clk(clk), .reset_n(reset_n), .in_valid(last_band_done),
        .sample_q26(filter_output), .master_volume(frame_volume),
        .play_enable(frame_play_enable), .sample_pcm(volume_output), .out_valid(volume_done)
    );

    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            state <= WAIT_FOR_INPUT;
            has_history <= 0;
            is_right_channel <= 0;
            band <= BAND_LOW;
            out_valid <= 0;
            sample_l_o <= 0;
            sample_r_o <= 0;
        end else begin
            out_valid <= 0;
            case (state)
                WAIT_FOR_INPUT: if (in_valid) begin
                    // Keep both channels on the same settings for this frame.
                    frame_gain_db[BAND_LOW] <= low_db;
                    frame_gain_db[BAND_MID] <= mid_db;
                    frame_gain_db[BAND_HIGH] <= high_db;
                    frame_volume <= master_volume;
                    frame_play_enable <= play_enable;
                    filter_input <= pcm_to_q26(sample_l_i);
                    right_input <= pcm_to_q26(sample_r_i);
                    is_right_channel <= 0;
                    band <= BAND_LOW;
                    state <= START_FILTER;
                end
                START_FILTER: state <= WAIT_FOR_FILTER;
                WAIT_FOR_FILTER: if (filter_done) begin
                    has_history[history_address] <= 1'b1;
                    if (band == BAND_HIGH) begin
                        state <= WAIT_FOR_VOLUME;
                    end else begin
                        filter_input <= filter_output;
                        band <= band + 2'd1;  // Low to mid, then mid to high.
                        state <= START_FILTER;
                    end
                end
                WAIT_FOR_VOLUME: if (volume_done) begin
                    if (!is_right_channel) begin
                        left_pcm <= volume_output;
                        filter_input <= right_input;
                        is_right_channel <= 1;
                        band <= BAND_LOW;
                        state <= START_FILTER;
                    end else begin
                        sample_l_o <= left_pcm;
                        sample_r_o <= volume_output;
                        out_valid <= 1;
                        state <= WAIT_FOR_INPUT;
                    end
                end
                default: state <= WAIT_FOR_INPUT;
            endcase
        end
    end
endmodule
