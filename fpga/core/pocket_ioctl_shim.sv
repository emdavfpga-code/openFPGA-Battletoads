// pocket_ioctl_shim.sv (MIT licence for this file).
// Replaces MiSTer hps_io's ROM download path with the Analogue Pocket APF bridge.
//
// Address scheme (matches data.json):
//   data slot for ioctl index N is loaded at bridge address (N + 1) << 28, N = 0..13
//   bridge_addr[27:0] is the byte offset inside the file.
// The first file byte arrives on bridge_wr_data[31:24] (bridge_endian_little = 0).
//
// clk_74a side: every bridge write inside a slot window is pushed into a 16-entry async FIFO.
// clk_sys side: each 32-bit word is replayed as 4 byte writes (WIDE=0) or 2 halfword writes
// (WIDE=1, ioctl_dout = {odd byte, even byte}, even ioctl_addr), honouring ioctl_wait and a
// minimum GAP between writes. ioctl_download stays high from the first write until
// dataslot_allcomplete has been seen and the FIFO is empty, then drops: many cores hold their
// CPU in reset while ioctl_download is high.
//
// The APF bridge cannot be stalled. Size GAP so that 4 (or 2) writes finish faster than the
// bridge delivers words (about one word per 75 clk_74a cycles); `overflow` latches if not.
module pocket_ioctl_shim #(
    parameter integer WIDE = 0,       // 1: 16-bit ioctl_dout like hps_io WIDE=1
    parameter integer GAP  = 3        // idle clk_sys cycles after each ioctl_wr
)(
    input  wire        clk_74a,
    input  wire        reset_n,               // APF reset_n (clk_74a domain)
    input  wire        bridge_wr,
    input  wire [31:0] bridge_addr,
    input  wire [31:0] bridge_wr_data,
    input  wire        dataslot_allcomplete,  // from core_bridge_cmd (clk_74a)

    input  wire        clk_sys,
    output reg         ioctl_download = 1'b0,
    output reg  [15:0] ioctl_index = 16'd0,
    output reg         ioctl_wr = 1'b0,
    output reg  [26:0] ioctl_addr = 27'd0,
    output reg  [15:0] ioctl_dout = 16'd0,
    input  wire        ioctl_wait,
    output reg         overflow = 1'b0
);
    // ---------------- clk_74a: capture writes ----------------
    wire [3:0] win = bridge_addr[31:28];
    wire in_slot = bridge_wr && (win >= 4'd1) && (win <= 4'd14);

    localparam AW = 6;
    reg [63:0] mem [0:(1<<AW)-1];
    reg [AW:0] wptr_bin = 0, wptr_gray = 0;
    reg [AW:0] rptr_bin = 0, rptr_gray = 0;
    (* altera_attribute = "-name SYNCHRONIZER_IDENTIFICATION FORCED" *) reg [AW:0] rg_s1 = 0;
    reg [AW:0] rg_s2 = 0;
    (* altera_attribute = "-name SYNCHRONIZER_IDENTIFICATION FORCED" *) reg [AW:0] wg_s1 = 0;
    reg [AW:0] wg_s2 = 0;

    function [AW:0] bin2gray(input [AW:0] b); bin2gray = b ^ (b >> 1); endfunction

    wire [AW:0] wptr_bin_n = wptr_bin + 1'b1;

    // Recognize the four byte-lane permutations of the first ROM word.
    // Keep the normal APF order for other images and other file slots.
    reg [1:0] lane_mode = 0;
    wire [1:0] first_mode = bridge_wr_data == 32'hfc000400 ? 2'd1 :
                            bridge_wr_data == 32'h0400fc00 ? 2'd2 :
                            bridge_wr_data == 32'h00fc0004 ? 2'd3 : 2'd0;
    wire [1:0] mode = bridge_addr == 32'h10000000 ? first_mode : lane_mode;
    wire [31:0] normal_word = mode == 1 ? {bridge_wr_data[7:0],bridge_wr_data[15:8],bridge_wr_data[23:16],bridge_wr_data[31:24]} :
                              mode == 2 ? {bridge_wr_data[23:16],bridge_wr_data[31:24],bridge_wr_data[7:0],bridge_wr_data[15:8]} :
                              mode == 3 ? {bridge_wr_data[15:0],bridge_wr_data[31:16]} : bridge_wr_data;
    reg dl74 = 1'b0, ovf74 = 1'b0, allc_q = 1'b0;
    always @(posedge clk_74a) begin
        rg_s1 <= rptr_gray; rg_s2 <= rg_s1;
        allc_q <= dataslot_allcomplete;
        if (!reset_n) begin
            dl74 <= 1'b0;
        end else begin
            if (in_slot) begin
                dl74 <= 1'b1;
                if (wptr_gray == {~rg_s2[AW:AW-1], rg_s2[AW-2:0]}) begin
                    ovf74 <= 1'b1;
                end else begin
                    if (bridge_addr == 32'h10000000) lane_mode <= first_mode;
                    mem[wptr_bin[AW-1:0]] <= {win - 4'd1, bridge_addr[27:0], win == 1 ? normal_word : bridge_wr_data};
                    wptr_bin  <= wptr_bin_n;
                    wptr_gray <= bin2gray(wptr_bin_n);
                end
            end
            if (dataslot_allcomplete && !allc_q) dl74 <= 1'b0;
        end
    end

    // ---------------- clk_sys: replay as ioctl writes ----------------
    (* altera_attribute = "-name SYNCHRONIZER_IDENTIFICATION FORCED" *) reg dl_s1 = 1'b0;
    reg dl_s2 = 1'b0;
    (* altera_attribute = "-name SYNCHRONIZER_IDENTIFICATION FORCED" *) reg ov_s1 = 1'b0;
    reg ov_s2 = 1'b0;
    wire empty = (rptr_gray == wg_s2);

    localparam S_IDLE = 2'd0, S_READ = 2'd1, S_EMIT = 2'd2, S_GAP = 2'd3;
    reg [1:0]  st = S_IDLE;
    reg [63:0] cur = 64'd0;
    reg [1:0]  part = 2'd0;
    reg [7:0]  gap_cnt = 8'd0;
    localparam [1:0] LAST = WIDE ? 2'd1 : 2'd3;

    always @(posedge clk_sys) begin
        wg_s1 <= wptr_gray; wg_s2 <= wg_s1;
        dl_s1 <= dl74;      dl_s2 <= dl_s1;
        ov_s1 <= ovf74;     ov_s2 <= ov_s1;
        overflow <= ov_s2;
        ioctl_wr <= 1'b0;
        case (st)
            S_IDLE: if (!empty) st <= S_READ;
            S_READ: begin
                cur <= mem[rptr_bin[AW-1:0]];
                rptr_bin  <= rptr_bin + 1'b1;
                rptr_gray <= bin2gray(rptr_bin + 1'b1);
                part <= 2'd0;
                st <= S_EMIT;
            end
            S_EMIT: if (!ioctl_wait) begin
                ioctl_index <= {12'd0, cur[63:60]};
                if (WIDE) begin
                    ioctl_addr <= {cur[58:32] & 27'h7FFFFFC} + {part[0], 1'b0};
                    ioctl_dout <= part[0] ? {cur[7:0], cur[15:8]} : {cur[23:16], cur[31:24]};
                end else begin
                    ioctl_addr <= {cur[58:32] & 27'h7FFFFFC} + part;
                    ioctl_dout <= {8'd0, cur[31 - 8*part -: 8]};
                end
                ioctl_wr <= 1'b1;
                gap_cnt <= GAP[7:0];
                st <= S_GAP;
            end
            S_GAP: begin
                if (gap_cnt != 0) gap_cnt <= gap_cnt - 1'b1;
                else if (part == LAST) st <= S_IDLE;
                else begin part <= part + 1'b1; st <= S_EMIT; end
            end
        endcase
        ioctl_download <= dl_s2 || !empty || (st != S_IDLE);
    end
endmodule

