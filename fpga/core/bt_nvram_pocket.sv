// Battletoads NVRAM for the Analogue Pocket (R21).
// Pocket copy of the MiSTer rtl/bt_nvram.sv: 8 KiB, one byte per TMS34020 32-bit word (MAME btoads.cpp).
// Differences from MiSTer:
//   * the save file arrives through data slot 2, which the ioctl shim reports as index INDEX (1);
//   * there is no MiSTer upload path. The Pocket reads the save back over the bridge when the
//     core is quit, so every write is mirrored into a second RAM with a clk_74a read port,
//     laid out as the file: bridge word w holds file bytes 4w..4w+3, byte 4w on bits [31:24].
module bt_nvram_pocket #(parameter [15:0] INDEX = 16'd1) (
    input clk, new_game,
    input [12:0] cpu_addr,
    input [7:0] cpu_data,
    input cpu_we,
    output [7:0] cpu_q,
    output cpu_ready,
    input ioctl_download, ioctl_wr,
    input [15:0] ioctl_index,
    input [26:0] ioctl_addr,
    input [15:0] ioctl_dout,
    // clk_74a bridge read-back: register br_q on the bridge_rd strobe
    input clk_br,
    input br_rd,
    input [10:0] br_word,
    output reg [31:0] br_q = 32'd0
);
    (* ramstyle = "M10K" *) reg [15:0] ram [0:4095];
    reg [15:0] read_word_q;
    reg cpu_lane;
    reg initializing = 1;
    reg [11:0] clear_addr = 0;
    reg old_game = 0;
    wire selected = ioctl_index == INDEX;
    wire restoring = selected && ioctl_download;
    wire cpu_write = cpu_we && !initializing && !restoring;
    // CPU writes, restore and initialization share one physical write port.
    wire [11:0] write_addr = initializing ? clear_addr :
                              restoring ? ioctl_addr[12:1] : cpu_addr[12:1];
    wire [15:0] write_data = initializing ? 16'd0 :
                              restoring ? ioctl_dout : {2{cpu_data}};
    wire [1:0] write_be = initializing ? 2'b11 :
                         restoring ? ((ioctl_wr && ioctl_addr < 8192) ? 2'b11 : 2'b00) :
                         cpu_write ? (cpu_addr[0] ? 2'b10 : 2'b01) : 2'b00;
    reg [12:0] read_addr = 0;
    reg read_valid = 0;
    assign cpu_ready = read_valid && read_addr == cpu_addr && !initializing && !restoring;
    assign cpu_q = cpu_lane ? read_word_q[15:8] : read_word_q[7:0];

    // Read a complete word before selecting its byte. A dynamic byte select
    // on the memory read prevents Quartus from recognizing the RAM port.
    always @(posedge clk) begin
        read_word_q <= ram[cpu_addr[12:1]];
        cpu_lane <= cpu_addr[0];
    end

    always @(posedge clk) begin
        if (write_be[0]) ram[write_addr][7:0] <= write_data[7:0];
        if (write_be[1]) ram[write_addr][15:8] <= write_data[15:8];
    end

    // Mirror for the bridge. RAM word k = {file byte 2k+1, file byte 2k}.
    // Even k fills bridge bits [31:16] as {byte 2k, byte 2k+1}; odd k fills [15:0].
    wire [3:0] mirror_be = write_addr[0] ? {2'b00, write_be[0], write_be[1]}
                                         : {write_be[0], write_be[1], 2'b00};
    wire [7:0] lo = write_data[7:0], hi = write_data[15:8];
    (* ramstyle = "M10K, no_rw_check" *) reg [3:0][7:0] mirror [0:2047];
    always @(posedge clk) begin
        if (mirror_be[3]) mirror[write_addr[11:1]][3] <= lo;
        if (mirror_be[2]) mirror[write_addr[11:1]][2] <= hi;
        if (mirror_be[1]) mirror[write_addr[11:1]][1] <= lo;
        if (mirror_be[0]) mirror[write_addr[11:1]][0] <= hi;
    end
    always @(posedge clk_br) if (br_rd) br_q <= mirror[br_word];

    always @(posedge clk) begin
        read_addr <= cpu_addr;
        read_valid <= !initializing && !restoring;
        old_game <= new_game;
        if (new_game && !old_game) begin
            initializing <= 1;
            clear_addr <= 0;
        end else if (initializing) begin
            clear_addr <= clear_addr + 12'd1;
            if (&clear_addr) initializing <= 0;
        end
    end
endmodule
