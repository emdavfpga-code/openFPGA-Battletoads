// Rebuilds MiSTer-style status[63:0] from Pocket interact.json writes (R21 release menu).
// Each option has its own 32-bit register (see interact.json addresses). Actions pulse their status bit
// for ACTION_CYCLES clk_sys cycles. status is quasi-static: it is double-registered and only updated when
// two consecutive samples agree, so constrain with: set_false_path -to [get_registers {*pocket_status*|st_s1[*]}]
//   status[0]      Reset (action)
//   status[20:19]  Stereo Mix
//   status[32]     Service Menu (action)
//   status[43]     Pause while the Pocket menu is open
//   status[57:51]  DIP switch SW1 bits 0..6, 1 = changed from the factory setting
module pocket_status #(
    parameter integer ACTION_CYCLES = 40000000    // 0.5 s at 80 MHz: long enough for the game to see it
)(
    input  wire        clk_74a,
    input  wire        bridge_wr,
    input  wire [31:0] bridge_addr,
    input  wire [31:0] bridge_wr_data,
    input  wire        clk_sys,
    output reg  [63:0] status = 64'd0
);
    reg [63:0] st74 = 64'd0;
    reg [1:0] act_tgl = 2'd0;
    always @(posedge clk_74a) begin
        if (bridge_wr) begin
            case (bridge_addr)
            32'h00000404: st74[20:19] <= bridge_wr_data[1:0]; // Stereo Mix
            32'h00000408: st74[43:43] <= bridge_wr_data[0:0]; // Pause in menu
            32'h00000410: act_tgl[0] <= ~act_tgl[0];          // Service Menu
            32'h00000414: act_tgl[1] <= ~act_tgl[1];          // Reset
            32'h00000418: st74[51] <= bridge_wr_data[0];      // Demo Sounds
            32'h0000041C: st74[52] <= bridge_wr_data[0];      // Stereo
            32'h00000420: st74[53] <= bridge_wr_data[0];      // Common Coin Mech
            32'h00000424: st74[54] <= bridge_wr_data[0];      // Three Players
            32'h00000428: st74[55] <= bridge_wr_data[0];      // Free Play
            32'h0000042C: st74[56] <= bridge_wr_data[0];      // Blood Free Mode
            32'h00000430: st74[57] <= bridge_wr_data[0];      // Credit Retention
            default: ;
            endcase
        end
    end

    (* altera_attribute = "-name SYNCHRONIZER_IDENTIFICATION FORCED" *) reg [63:0] st_s1 = 64'd0;
    reg [63:0] st_s2 = 64'd0, st_s3 = 64'd0;
    (* altera_attribute = "-name SYNCHRONIZER_IDENTIFICATION FORCED" *) reg [1:0] at_s1 = 2'd0;
    reg [1:0] at_s2 = 2'd0, at_s3 = 2'd0;
    reg [25:0] act_hold [0:1];
    integer i;
    initial for (i = 0; i < 2; i = i + 1) act_hold[i] = 0;
    reg [63:0] st_out;
    always @(posedge clk_sys) begin
        st_s1 <= st74; st_s2 <= st_s1; st_s3 <= st_s2;
        at_s1 <= act_tgl; at_s2 <= at_s1; at_s3 <= at_s2;
        for (i = 0; i < 2; i = i + 1) begin
            if (at_s2[i] != at_s3[i]) act_hold[i] <= ACTION_CYCLES;
            else if (act_hold[i] != 0) act_hold[i] <= act_hold[i] - 1'b1;
        end
        st_out = (st_s2 == st_s3) ? st_s3 : status;
        st_out[32] = (act_hold[0] != 0);
        st_out[0] = (act_hold[1] != 0);
        status <= st_out;
    end
endmodule
