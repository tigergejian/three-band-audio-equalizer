// Draw one pixel of a 96 x 64 screen. All controls belong to the same snapshot.
module oled_pixels (
    input wire clk, power_on, playing,
    input wire [1:0] page,
    input wire [4:0] value,
    input wire [6:0] x,
    input wire [5:0] y,
    output reg lit
);
    // Each character occupies a 16 x 16 cell. Each ink dot is two pixels wide.
    reg [47:0] line;
    wire [7:0] digit = "0" + (page == 0 ? (value >> 2) :
                              value[4] ? ((-value) & 5'h1f) : value);
    wire [7:0] sign_char = value[4] ? "-" : value == 0 ? " " : "+";
    always @* begin
        line = "      ";
        if (!power_on) begin
            if (y[5:4] == 1) line = " OFF  ";
        end else begin
            case (y[5:4])
                0: case (page)
                    0: line = "VOLUME";
                    1: line = "LOW   ";
                    2: line = "MID   ";
                    3: line = "HIGH  ";
                endcase
                1: if (page == 0) line = {digit, "/6   "};
                   else line = {sign_char, digit, " dB "};
                3: line = playing ? "PLAY  " : "PAUSE ";
            endcase
        end
    end

    // Register each lookup. The SPI sender spends two whole bytes on one pixel.
    reg [7:0] letter;
    always @(posedge clk) letter <= line[(5-x[6:4])*8 +: 8];

    function [34:0] glyph;
        input [7:0] ch;
        begin
            case (ch)
                "A": glyph = {5'h0e, 5'h11, 5'h11, 5'h1f, 5'h11, 5'h11, 5'h11};
                "B": glyph = {5'h1e, 5'h11, 5'h11, 5'h1e, 5'h11, 5'h11, 5'h1e};
                "D": glyph = {5'h1e, 5'h11, 5'h11, 5'h11, 5'h11, 5'h11, 5'h1e};
                "E": glyph = {5'h1f, 5'h10, 5'h10, 5'h1e, 5'h10, 5'h10, 5'h1f};
                "F": glyph = {5'h1f, 5'h10, 5'h10, 5'h1e, 5'h10, 5'h10, 5'h10};
                "G": glyph = {5'h0e, 5'h11, 5'h10, 5'h17, 5'h11, 5'h11, 5'h0f};
                "H": glyph = {5'h11, 5'h11, 5'h11, 5'h1f, 5'h11, 5'h11, 5'h11};
                "I": glyph = {5'h0e, 5'h04, 5'h04, 5'h04, 5'h04, 5'h04, 5'h0e};
                "L": glyph = {5'h10, 5'h10, 5'h10, 5'h10, 5'h10, 5'h10, 5'h1f};
                "M": glyph = {5'h11, 5'h1b, 5'h15, 5'h15, 5'h11, 5'h11, 5'h11};
                "O": glyph = {5'h0e, 5'h11, 5'h11, 5'h11, 5'h11, 5'h11, 5'h0e};
                "P": glyph = {5'h1e, 5'h11, 5'h11, 5'h1e, 5'h10, 5'h10, 5'h10};
                "S": glyph = {5'h0f, 5'h10, 5'h10, 5'h0e, 5'h01, 5'h01, 5'h1e};
                "U": glyph = {5'h11, 5'h11, 5'h11, 5'h11, 5'h11, 5'h11, 5'h0e};
                "V": glyph = {5'h11, 5'h11, 5'h11, 5'h11, 5'h11, 5'h0a, 5'h04};
                "W": glyph = {5'h11, 5'h11, 5'h11, 5'h15, 5'h15, 5'h15, 5'h0a};
                "Y": glyph = {5'h11, 5'h11, 5'h0a, 5'h04, 5'h04, 5'h04, 5'h04};
                "d": glyph = {5'h01, 5'h01, 5'h0d, 5'h13, 5'h11, 5'h11, 5'h0f};
                "0": glyph = {5'h0e, 5'h11, 5'h13, 5'h15, 5'h19, 5'h11, 5'h0e};
                "1": glyph = {5'h04, 5'h0c, 5'h04, 5'h04, 5'h04, 5'h04, 5'h0e};
                "2": glyph = {5'h0e, 5'h11, 5'h01, 5'h02, 5'h04, 5'h08, 5'h1f};
                "3": glyph = {5'h1e, 5'h01, 5'h01, 5'h0e, 5'h01, 5'h01, 5'h1e};
                "4": glyph = {5'h02, 5'h06, 5'h0a, 5'h12, 5'h1f, 5'h02, 5'h02};
                "5": glyph = {5'h1f, 5'h10, 5'h10, 5'h1e, 5'h01, 5'h01, 5'h1e};
                "6": glyph = {5'h0e, 5'h10, 5'h10, 5'h1e, 5'h11, 5'h11, 5'h0e};
                "7": glyph = {5'h1f, 5'h01, 5'h02, 5'h04, 5'h08, 5'h08, 5'h08};
                "8": glyph = {5'h0e, 5'h11, 5'h11, 5'h0e, 5'h11, 5'h11, 5'h0e};
                "+": glyph = {5'h00, 5'h04, 5'h04, 5'h1f, 5'h04, 5'h04, 5'h00};
                "-": glyph = {5'h00, 5'h00, 5'h00, 5'h1f, 5'h00, 5'h00, 5'h00};
                "/": glyph = {5'h01, 5'h01, 5'h02, 5'h04, 5'h08, 5'h10, 5'h10};
                default: glyph = 0;
            endcase
        end
    endfunction

    reg [34:0] shape;
    reg [4:0] ink;
    always @(posedge clk) begin
        shape <= glyph(letter);
        ink <= y[3:1] < 7 ? shape[(6-y[3:1])*5 +: 5] : 0;
    end

    // Six 16-pixel cells show volume. Band gains grow either side of the center.
    wire [6:0] gain_end = 7'd48 + {{2{value[4]}}, value} * 7'd5;
    wire volume_bar = x[6:4] < value[4:2] && x[3:0] >= 2 && x[3:0] <= 13;
    wire gain_bar = x == 48 || (value[4] ? (x >= gain_end && x < 48)
                                          : (x > 48 && x <= gain_end));
    reg bar;
    always @(posedge clk) begin
        bar <= power_on && y >= 36 && y <= 42 && (page == 0 ? volume_bar : gain_bar);
        lit <= bar || (x[3:1] >= 1 && x[3:1] <= 5 && ink[5-x[3:1]]);
    end
endmodule
