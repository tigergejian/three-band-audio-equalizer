// Select the five coefficients for one band. The audio core subtracts a1 and a2.
// Each signed integer represents its coefficient multiplied by 2^26.
module coeff_rom (
    input  wire clk,
    input  wire [1:0] band,
    input  wire signed [4:0] gain_db,
    output wire signed [31:0] b0, b1, b2, a1, a2
);
    // A band number selects one of the three filters.
    localparam [1:0] BAND_LOW = 2'd0;
    localparam [1:0] BAND_MID = 2'd1;
    localparam [1:0] BAND_HIGH = 2'd2;
    localparam [159:0] PASSTHROUGH = {32'sd67108864, 128'd0};

    // A rising edge reads all five words for the selected stage into row.
    (* ram_style = "block" *) reg [159:0] coeffs [0:127];
    reg [159:0] row;
    always @(posedge clk)
        row <= coeffs[{band, gain_db}];

    assign {b0, b1, b2, a1, a2} = row;

    // One table row holds five signed 32-bit coefficients, in this order.
    function [159:0] pack_row;
        input signed [31:0] b0_value, b1_value, b2_value, a1_value, a2_value;
        pack_row = {b0_value, b1_value, b2_value, a1_value, a2_value};
    endfunction

    integer address;
    initial begin
        // Zero dB and unused addresses both pass the sample through.
        for (address = 0; address < 128; address = address + 1)
            coeffs[address] = PASSTHROUGH;

        // Low section at 200 Hz.
        coeffs[{BAND_LOW, -5'sd8}] = pack_row(66_820_012, -132_654_426, 65_841_630, -132_648_971, 65_558_233);
        coeffs[{BAND_LOW, -5'sd6}] = pack_row(66_892_941, -132_740_747, 65_855_908, -132_736_716, 65_644_016);
        coeffs[{BAND_LOW, -5'sd4}] = pack_row(66_965_234, -132_822_213, 65_866_075, -132_819_553, 65_725_105);
        coeffs[{BAND_LOW, -5'sd2}] = pack_row(67_037_129, -132_899_080, 65_872_162, -132_897_758, 65_801_749);
        coeffs[{BAND_LOW, 5'sd2}] = pack_row(67_180_676, -133_039_969, 65_872_162, -133_041_292, 65_942_650);
        coeffs[{BAND_LOW, 5'sd4}] = pack_row(67_252_802, -133_104_430, 65_866_075, -133_107_096, 66_007_347);
        coeffs[{BAND_LOW, 5'sd6}] = pack_row(67_325_484, -133_165_175, 65_855_908, -133_169_220, 66_068_484);
        coeffs[{BAND_LOW, 5'sd8}] = pack_row(67_398_965, -133_222_391, 65_841_630, -133_227_869, 66_126_252);
        // Mid section at 1000 Hz.
        coeffs[{BAND_MID, -5'sd8}] = pack_row(65_112_685, -127_309_857, 62_472_037, -127_309_857, 60_475_858);
        coeffs[{BAND_MID, -5'sd6}] = pack_row(65_626_488, -127_997_761, 62_647_624, -127_997_761, 61_165_248);
        coeffs[{BAND_MID, -5'sd4}] = pack_row(66_126_678, -128_617_153, 62_768_163, -128_617_153, 61_785_977);
        coeffs[{BAND_MID, -5'sd2}] = pack_row(66_618_895, -129_174_260, 62_834_257, -129_174_260, 62_344_287);
        coeffs[{BAND_MID, 5'sd2}] = pack_row(67_602_437, -130_124_313, 62_802_818, -130_124_313, 63_296_391);
        coeffs[{BAND_MID, 5'sd4}] = pack_row(68_105_639, -130_527_516, 62_703_690, -130_527_516, 63_700_465);
        coeffs[{BAND_MID, 5'sd6}] = pack_row(68_624_724, -130_888_984, 62_546_853, -130_888_984, 64_062_713);
        coeffs[{BAND_MID, 5'sd8}] = pack_row(69_166_241, -131_212_834, 62_329_885, -131_212_834, 64_387_262);
        // High section at 4000 Hz.
        coeffs[{BAND_HIGH, -5'sd8}] = pack_row(29_099_525, -44_814_365, 18_262_849, -114_494_745, 49_933_890);
        coeffs[{BAND_HIGH, -5'sd6}] = pack_row(35_851_980, -56_102_002, 23_084_163, -113_348_568, 49_073_844);
        coeffs[{BAND_HIGH, -5'sd4}] = pack_row(44_179_715, -70_173_122, 29_144_219, -112_138_348, 48_180_296);
        coeffs[{BAND_HIGH, -5'sd2}] = pack_row(54_448_718, -87_699_943, 36_752_224, -110_860_936, 47_253_071);
        coeffs[{BAND_HIGH, 5'sd2}] = pack_row(82_712_684, -136_637_770, 58_240_120, -108_091_498, 45_297_668);
        coeffs[{BAND_HIGH, 5'sd4}] = pack_row(101_938_177, -170_337_838, 73_185_736, -106_592_777, 44_269_988);
        coeffs[{BAND_HIGH, 5'sd6}] = pack_row(125_616_484, -212_169_417, 91_857_966, -105_013_494, 43_209_663);
        coeffs[{BAND_HIGH, 5'sd8}] = pack_row(154_765_401, -264_045_971, 115_156_747, -103_350_180, 42_117_493);
    end
endmodule
