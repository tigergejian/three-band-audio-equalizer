// Send one SSD1331 byte, most significant bit first. The display reads rising edges.
module oled_spi (
    input wire clk, reset_n, start, data_mode,
    input wire [7:0] data,
    output reg busy, cs_n, sclk, dc,
    output wire mosi
);
    reg [7:0] bits;
    reg [2:0] bit_number;
    reg [1:0] divider;
    assign mosi = bits[7];

    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            busy <= 0;
            cs_n <= 1;
            sclk <= 0;
            dc <= 0;
            bits <= 0;
            divider <= 0;
            bit_number <= 0;
        end else if (!busy) begin
            if (start) begin
                busy <= 1;
                cs_n <= 0;
                dc <= data_mode;
                bits <= data;
                bit_number <= 7;
                divider <= 0;
            end
        end else begin
            divider <= divider + 1'b1;
            if (divider == 3) begin
                sclk <= !sclk;
                if (sclk) begin
                    bits <= bits << 1;
                    if (bit_number == 0) begin
                        cs_n <= 1;
                        busy <= 0;
                    end else
                        bit_number <= bit_number - 1'b1;
                end
            end
        end
    end
endmodule
