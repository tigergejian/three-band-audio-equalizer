module i2s_adc(
	input wire clk_i,
	input wire reset_ni,
	output wire i2s_adc_mclk_o,
	output wire i2s_adc_sclk_o,
	output wire i2s_adc_lrclk_o,
	input wire i2s_adc_sdout_i,
	output wire signed [23:0] sample_r_o,
	output wire signed [23:0] sample_l_o,
	output wire sample_ready_o
);

localparam SCLK_TO_LRCLK = 'd64;//SCLK to LRCLK = 64 (as in datasheet)
localparam MCLK_TO_SCLK = 'd6; 
parameter LEFT_CHANNEL = 1'b0;
parameter RIGHT_CHANNEL = 1'b1;

reg sclk_q, sclk_d;
reg sclk_trigger_q, sclk_trigger_d;
reg lrclk_q, lrclk_d;
reg shift_register_clear_q, shift_register_clear_d;
reg [6:0] lrclk_counter_q, lrclk_counter_d;
reg [2:0] sclk_counter_q, sclk_counter_d;

assign i2s_adc_mclk_o = clk_i; //the mclk is choosen to be the MCLK with 36.75MHz clk
assign i2s_adc_sclk_o = sclk_q;
assign i2s_adc_lrclk_o = lrclk_q;

//note:
//the device is operated in external serial mode
//LRCLK changes on falling sclk, LRCLK = 96kHz => MCLK/384
//sdin MSB is read at second rinsing edge of SCLK after LRCLK change

//generate sclk
always @ (posedge clk_i, negedge reset_ni)
begin
	if(!reset_ni) begin
		sclk_q <= 1'b0;
		sclk_counter_q <= 'b0;
		sclk_trigger_q <= 1'b0;
	end else begin	
		sclk_q <= sclk_d;
		sclk_counter_q <= sclk_counter_d;
		sclk_trigger_q <= sclk_trigger_d;
	end
end

always @ (*) 
begin
	sclk_d = sclk_q;
	sclk_counter_d = sclk_counter_q + 1;
	sclk_trigger_d = 1'b0;
	if (sclk_counter_q == (MCLK_TO_SCLK/2) -1) begin
		sclk_d = 1'b0;
	end else if (sclk_counter_q >= MCLK_TO_SCLK - 1) begin
		sclk_counter_d = 'b0;
		sclk_d = 1'b1;
	end	else if (sclk_counter_q == MCLK_TO_SCLK -2) begin //shift trigger to rising edge position
		sclk_trigger_d = 1'b1;
	end
end

//generate lrclk
always @ (posedge clk_i, negedge reset_ni)
begin
	if(!reset_ni) begin
		lrclk_q <= LEFT_CHANNEL;
		lrclk_counter_q <= 'b0;
	end else begin
		lrclk_q <= lrclk_d;
		lrclk_counter_q <= lrclk_counter_d;
	end
end
	
always @ (*)
begin	
	lrclk_d = lrclk_q;
	lrclk_counter_d = lrclk_counter_q;
	if (sclk_trigger_q == 1'b1) begin
		if (lrclk_counter_q < (SCLK_TO_LRCLK) - 1) begin
			lrclk_counter_d = lrclk_counter_q + 1;
		end else begin
			lrclk_counter_d = 'b0;
		end
	
	end

	// CS5343 requires LRCLK transitions at the falling SCLK edge. The
	// bit counter advances at rising edges, so its values are 32 and 0
	// at the following falling edges marking channel boundaries.
	if (sclk_counter_q == (MCLK_TO_SCLK/2) - 1) begin
		if (lrclk_counter_q == SCLK_TO_LRCLK/2) begin
			lrclk_d = RIGHT_CHANNEL;
		end else if (lrclk_counter_q == 0) begin
			lrclk_d = LEFT_CHANNEL;
		end
	end
end

//generate the shift register clear signal, and store the old shift register value in the output and set ready to 1
always @ (posedge clk_i, negedge reset_ni)
begin
	if(!reset_ni) begin
		shift_register_clear_q <= 'b0;
	end else begin
		shift_register_clear_q <= shift_register_clear_d;
	end
end
	
always @ (*)
begin	
	shift_register_clear_d = 1'b0;
	if ((lrclk_counter_q == (SCLK_TO_LRCLK) - 1) & (sclk_counter_q == MCLK_TO_SCLK -2)) begin 
		shift_register_clear_d = 1'b1;
	end
end

// Receive the serial ADC stream: two 32-bit slots contain two 24-bit samples.
// The existing trigger timing places the samples at [61:38] and [29:6].

reg sample_ready_q, sample_ready_d;
reg [63:0] shift_register_q, shift_register_d;
reg [23:0] sample_r_buffered_q, sample_r_buffered_d;
reg [23:0] sample_l_buffered_q, sample_l_buffered_d;


always @ (posedge clk_i or negedge reset_ni)
begin
	if (!reset_ni) begin
		shift_register_q <= 64'b0;
		sample_r_buffered_q <= 24'b0;
		sample_l_buffered_q <= 24'b0;
		sample_ready_q <= 1'b0;
	end else begin
		shift_register_q <= shift_register_d;
		sample_r_buffered_q <= sample_r_buffered_d;
		sample_l_buffered_q <= sample_l_buffered_d;
		sample_ready_q <= sample_ready_d;
	end
end

always @ (*)
begin
	shift_register_d = shift_register_q;
	sample_r_buffered_d = sample_r_buffered_q;
	sample_l_buffered_d = sample_l_buffered_q;
	sample_ready_d = 1'b0;

	// Clear and trigger coincide at the frame boundary. Read the OLD register
	// before clearing it; shifting first would move both sample slices by one.
	if (shift_register_clear_q) begin
		sample_r_buffered_d = shift_register_q[29:6];
		sample_l_buffered_d = shift_register_q[61:38];
		shift_register_d = 64'b0;
		sample_ready_d = 1'b1;
	end else if (sclk_trigger_q) begin
		shift_register_d = {shift_register_q[62:0], i2s_adc_sdout_i};
	end
end


assign sample_ready_o = sample_ready_q;
assign sample_r_o = sample_r_buffered_q;
assign sample_l_o = sample_l_buffered_q;

endmodule
