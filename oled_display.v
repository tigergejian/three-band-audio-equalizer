// SSD1331 power-up and refresh for the Digilent Pmod OLEDrgb Rev. B.
module oled_display #(parameter integer CLOCKS_PER_MS = 36_750) (
    input wire clk, reset_n, power_on, playing,
    input wire [1:0] page,
    input wire [4:0] master_volume,
    input wire signed [4:0] low_db, mid_db, high_db,
    output wire cs_n, sclk, mosi, dc,
    output reg res_n, vccen, pmoden
);
    reg [4:0] value;
    always @* begin
        case (page)
            0: value = master_volume;
            1: value = low_db;
            2: value = mid_db;
            3: value = high_db;
        endcase
    end

    // A single snapshot keeps the title, number and bar together during a redraw.
    wire [8:0] live_page = {power_on, playing, page, value};
    reg [8:0] shown;
    reg first_frame;
    reg [6:0] x;
    reg [5:0] y;
    wire lit;
    oled_pixels screen (.clk(clk), .power_on(shown[8]), .playing(shown[7]),
        .page(shown[6:5]), .value(shown[4:0]), .x(x), .y(y), .lit(lit));

    reg start, data_mode;
    reg [7:0] data;
    wire busy;
    oled_spi spi (.clk(clk), .reset_n(reset_n), .start(start), .data_mode(data_mode),
        .data(data), .busy(busy), .cs_n(cs_n), .sclk(sclk), .mosi(mosi), .dc(dc));

    // Digilent initialization bytes, followed by the window for drawing pixels.
    function [7:0] command;
        input [5:0] index;
        begin
            case (index)
                // Unlock commands
                0: command = 8'hFD;
                1: command = 8'h12;
                // Display off
                2: command = 8'hAE;
                // Horizontal address increment, RGB565
                3: command = 8'hA0;
                4: command = 8'h72;
                // Start line and offset
                5: command = 8'hA1;
                6: command = 8'h00;
                7: command = 8'hA2;
                8: command = 8'h00;
                // Normal display, 64 rows
                9: command = 8'hA4;
                10: command = 8'hA8;
                11: command = 8'h3F;
                // Panel power configuration
                12: command = 8'hAD;
                13: command = 8'h8E;
                14: command = 8'hB0;
                15: command = 8'h0B;
                // Timing and oscillator
                16: command = 8'hB1;
                17: command = 8'h31;
                18: command = 8'hB3;
                19: command = 8'hF0;
                // Precharge each color
                20: command = 8'h8A;
                21: command = 8'h64;
                22: command = 8'h8B;
                23: command = 8'h78;
                24: command = 8'h8C;
                25: command = 8'h64;
                // Precharge and VCOMH voltage
                26: command = 8'hBB;
                27: command = 8'h3A;
                28: command = 8'hBE;
                29: command = 8'h3E;
                // Master and color contrast
                30: command = 8'h87;
                31: command = 8'h06;
                32: command = 8'h81;
                33: command = 8'h91;
                34: command = 8'h82;
                35: command = 8'h50;
                36: command = 8'h83;
                37: command = 8'h7D;
                // Stop scrolling
                38: command = 8'h2E;
                // Clear the full panel before enabling VCCEN
                39: command = 8'h25;
                40: command = 8'h00;
                41: command = 8'h00;
                42: command = 8'h5F;
                43: command = 8'h3F;
                // Display on after the rail settles
                44: command = 8'hAF;
                // Full-screen address window for each redraw
                45: command = 8'h15;
                46: command = 8'h00;
                47: command = 8'h5F;
                48: command = 8'h75;
                49: command = 8'h00;
                50: command = 8'h3F;
                default: command = 0;
            endcase
        end
    endfunction

    localparam POWER = 0, RESET_LOW = 1, RESET_HIGH = 2, INIT = 3, CLEAR_WAIT = 4,
               PANEL_POWER = 5, PANEL_ON = 6, IDLE = 7, WINDOW = 8, PIXELS = 9;
    reg [3:0] state;
    reg [21:0] delay_count;
    reg [5:0] index;
    reg second_byte;
    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            state <= POWER;
            delay_count <= 0;
            res_n <= 0;
            pmoden <= 0;
            vccen <= 0;
            start <= 0;
            data_mode <= 0;
            data <= 0;
            index <= 0;
            first_frame <= 1;
            shown <= 0;
            x <= 0;
            y <= 0;
            second_byte <= 0;
        end else begin
            start <= 0;
            if (delay_count != 0)
                delay_count <= delay_count - 1'b1;
            else if (!start && !busy) begin
                case (state)
                    POWER: begin
                        pmoden <= 1;
                        res_n <= 1;
                        delay_count <= 20 * CLOCKS_PER_MS;
                        state <= RESET_LOW;
                    end
                    RESET_LOW: begin
                        res_n <= 0;
                        delay_count <= CLOCKS_PER_MS;
                        state <= RESET_HIGH;
                    end
                    RESET_HIGH: begin
                        res_n <= 1;
                        delay_count <= 2 * CLOCKS_PER_MS;
                        state <= INIT;
                    end
                    INIT, WINDOW: begin
                        start <= 1;
                        data_mode <= 0;
                        data <= command(index);
                        index <= index + 1'b1;
                        if (index == 43) state <= CLEAR_WAIT;
                        if (index == 50) state <= PIXELS;
                    end
                    CLEAR_WAIT: begin
                        delay_count <= 2 * CLOCKS_PER_MS;
                        state <= PANEL_POWER;
                    end
                    PANEL_POWER: begin
                        vccen <= 1;
                        delay_count <= 100 * CLOCKS_PER_MS;
                        state <= PANEL_ON;
                    end
                    PANEL_ON: begin
                        start <= 1;
                        data_mode <= 0;
                        data <= command(44);
                        state <= IDLE;
                    end
                    IDLE: if (first_frame || shown != live_page) begin
                        first_frame <= 0;
                        shown <= live_page;
                        index <= 45;
                        state <= WINDOW;
                    end
                    PIXELS: begin
                        // White (FFFF) and black (0000) have identical high and low bytes.
                        start <= 1;
                        data_mode <= 1;
                        data <= {8{lit}};
                        second_byte <= !second_byte;
                        if (second_byte) begin
                            if (x == 95) begin
                                x <= 0;
                                y <= y + 1'b1;
                                if (y == 63) state <= IDLE;
                            end else
                                x <= x + 1'b1;
                        end
                    end
                endcase
            end
        end
    end
endmodule
