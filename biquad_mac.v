// Compute one output sample for one band. The caller supplies the history.
module biquad_mac (
    input  wire clk, reset_n, start,
    input  wire signed [31:0] x0, x1, x2, y1, y2,
    input  wire signed [31:0] w0, w1, w2, w3, w4,
    output wire busy,
    output reg out_valid,
    output reg signed [31:0] sample_out
);
    localparam [2:0] IDLE = 3'd0;
    localparam [2:0] LOAD = 3'd1;
    localparam [2:0] MULTIPLY = 3'd2;
    localparam [2:0] ADD_LOW = 3'd3;
    localparam [2:0] ADD_HIGH = 3'd4;
    localparam [2:0] ROUND = 3'd5;
    localparam [2:0] SAVE = 3'd6;
    reg [2:0] state;
    reg [2:0] term;
    assign busy = (state != IDLE);

    reg signed [31:0] sample, weight;
    reg signed [63:0] product;  // Two 32-bit numbers give one 64-bit product.
    reg signed [66:0] total;    // Leave room to add all five products.
    reg carry;
    reg signed [40:0] rounded;

    // Each ROM weight is scaled by 2^26. Divide the sum by that scale once.
    localparam [25:0] HALF_STEP = 26'd33554432;
    wire signed [40:0] whole = total >>> 26;
    wire [25:0] remainder = total[25:0];
    wire round_up = (remainder > HALF_STEP) ||
                    ((remainder == HALF_STEP) && (total >= 0));

    localparam signed [31:0] MAX_SAMPLE = 32'sh7fffffff;
    localparam signed [31:0] MIN_SAMPLE = 32'sh80000000;

    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            state <= IDLE;
            out_valid <= 0;
            sample_out <= 0;
        end else begin
            out_valid <= 0;
            case (state)
                IDLE: if (start) begin
                    total <= 0;
                    term <= 0;
                    state <= LOAD;
                end

                LOAD: begin
                    // Select one sample and its weight as a pair.
                    case (term)
                        0: {sample, weight} <= {x0, w0};
                        1: {sample, weight} <= {x1, w1};
                        2: {sample, weight} <= {x2, w2};
                        3: {sample, weight} <= {y1, w3};
                        4: {sample, weight} <= {y2, w4};
                    endcase
                    state <= MULTIPLY;
                end

                MULTIPLY: begin
                    product <= sample * weight;
                    state <= ADD_LOW;
                end

                // Add the low half first, then carry into the high half.
                ADD_LOW: begin
                    {carry, total[31:0]} <= {1'b0, total[31:0]} + {1'b0, product[31:0]};
                    state <= ADD_HIGH;
                end
                ADD_HIGH: begin
                    total[66:32] <= $signed(total[66:32])
                                  + $signed(product[63:32]) + $signed({1'b0, carry});
                    if (term == 4) begin
                        state <= ROUND;
                    end else begin
                        term <= term + 1'b1;
                        state <= LOAD;
                    end
                end

                ROUND: begin
                    // Use one rounding decision after the last addition.
                    if (round_up)
                        rounded <= whole + 1;
                    else
                        rounded <= whole;
                    state <= SAVE;
                end

                SAVE: begin
                    // Clip before narrowing so a loud sample cannot wrap to the opposite sign.
                    if (rounded > MAX_SAMPLE)
                        sample_out <= MAX_SAMPLE;
                    else if (rounded < MIN_SAMPLE)
                        sample_out <= MIN_SAMPLE;
                    else
                        sample_out <= rounded[31:0];
                    out_valid <= 1;
                    state <= IDLE;
                end

                default: state <= IDLE;
            endcase
        end
    end

endmodule
