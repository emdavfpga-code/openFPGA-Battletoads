// Pocket cont*_key (clk_74a) -> MiSTer joystick_N layout (clk_sys).
// MiSTer: [0]=right [1]=left [2]=down [3]=up [4..]=buttons in CONF_STR J1 order.
module pocket_joystick (
    input  wire        clk_sys,
    input  wire [31:0] cont_key,   // clk_74a domain, quasi-static
    output wire [31:0] joystick
);
    (* altera_attribute = "-name SYNCHRONIZER_IDENTIFICATION FORCED" *) reg [15:0] k_s1 = 16'd0;
    reg [15:0] k = 16'd0;
    always @(posedge clk_sys) begin k_s1 <= cont_key[15:0]; k <= k_s1; end
    assign joystick[0] = k[3];
    assign joystick[1] = k[2];
    assign joystick[2] = k[1];
    assign joystick[3] = k[0];
    assign joystick[4] = k[4]; // Attack
    assign joystick[5] = k[5]; // Jump
    assign joystick[6] = k[14]; // Coin
    assign joystick[7] = k[15]; // Start
    assign joystick[8] = 1'b0; // X is unused: the service menu opens only from Core Settings
    assign joystick[9] = k[7]; // Pause
    assign joystick[31:10] = 0;
endmodule
