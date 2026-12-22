// sound_i2s.sv ? Minimal 48 kHz I2S serializer for Analogue Pocket audio DAC
`default_nettype none

module bt_sound_i2s #(
    parameter int CLK_HZ = 80000000,
    parameter int FS_HZ  = 48000
) (
    input  wire        clk,
    input  wire        rst_n,
    input  wire [15:0] left,
    input  wire [15:0] right,
    output reg         audio_mclk,
    output reg         audio_lrck,
    output reg         audio_dac
);
    // MCLK = 256 * Fs = 12.288 MHz (fractional phase accumulator from clk)
    localparam longint unsigned MCLK_INC = (64'd1 << 32) * (FS_HZ * 256) / CLK_HZ;
    reg [31:0] mclk_acc;
    reg        mclk_prev;
    reg [ 7:0] bit_div;
    reg [63:0] shift_reg;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            mclk_acc   <= 32'd0;
            mclk_prev  <= 1'b0;
            audio_mclk <= 1'b0;
            audio_lrck <= 1'b0;
            audio_dac  <= 1'b0;
            bit_div    <= 8'd0;
            shift_reg  <= 64'd0;
        end else begin
            mclk_acc   <= mclk_acc + MCLK_INC[31:0];
            audio_mclk <= mclk_acc[31];
            mclk_prev  <= mclk_acc[31];

            if (mclk_acc[31] && !mclk_prev) begin
                bit_div <= bit_div + 8'd1;
                if (bit_div[1:0] == 2'b11) begin
                    if (bit_div[7:2] == 6'd63) begin
                        shift_reg  <= {left, 16'd0, right, 16'd0};
                        audio_lrck <= 1'b0;
                    end else begin
                        shift_reg  <= {shift_reg[62:0], 1'b0};
                        audio_lrck <= bit_div[7:2] >= 6'd31;
                    end
                    audio_dac <= shift_reg[63];
                end
            end
        end
    end
endmodule

`default_nettype wire

