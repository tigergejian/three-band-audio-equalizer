module button_debounce #(
	parameter integer DEBOUNCE_CYCLES = 367500
) (
	input wire clk_i,
	input wire reset_ni,
	input wire button_i,
	output wire button_sync_o,
	output wire button_o,
	output wire pressed_o
);

localparam integer COUNTER_WIDTH =
	(DEBOUNCE_CYCLES <= 1) ? 1 : $clog2(DEBOUNCE_CYCLES);

// Only the second flip-flop feeds logic; the first can become metastable.
reg button_meta_q, button_sync_q;
reg button_q, button_d;
reg pressed_q, pressed_d;
reg [COUNTER_WIDTH-1:0] count_q, count_d;

always @* begin
	button_d = button_q;
	pressed_d = 1'b0;
	count_d = count_q;

	if (button_sync_q == button_q) begin
		count_d = {COUNTER_WIDTH{1'b0}};
	end else if (count_q == DEBOUNCE_CYCLES - 1) begin
		// Accept only after this many consecutive samples of the new level.
		button_d = button_sync_q;
		pressed_d = button_sync_q;
		count_d = {COUNTER_WIDTH{1'b0}};
	end else begin
		count_d = count_q + 1'b1;
	end
end

always @(posedge clk_i or negedge reset_ni) begin
	if (!reset_ni) begin
		button_meta_q <= 1'b0;
		button_sync_q <= 1'b0;
		button_q <= 1'b0;
		pressed_q <= 1'b0;
		count_q <= {COUNTER_WIDTH{1'b0}};
	end else begin
		button_meta_q <= button_i;
		button_sync_q <= button_meta_q;
		button_q <= button_d;
		pressed_q <= pressed_d;
		count_q <= count_d;
	end
end

assign button_sync_o = button_sync_q;
assign button_o = button_q;
assign pressed_o = pressed_q;

endmodule
