// bt_pocket_sdram.sv ? 1.8 V Mobile SDR SDRAM controller for Analogue Pocket
// Part: AS4C32M16MSA-6BIN (64 MB = 32M x 16-bit, 4 banks, 13-bit row, 10-bit col)
//
// Power-up and access sequence:
//   - >= 200 us power-up wait (INIT_WAIT_CYCLES @ 80 MHz = 16,400)
//   - PRECHARGE ALL (A10=1)
//   - 2x AUTO REFRESH with tRFC >= 14 cycles
//   - MRS (BA=00, CL=3, sequential BL=1)
//   - EMRS (BA=10, full array self-refresh, full drive strength)
//   - No auto-precharge on reads/writes; explicit PRECHARGE with tRP/tWR margins
//   - 3 arbitrated clients:
//       1) IO (ROM download / fg_ddr_clear) ? 32-bit write
//       2) CPU (BT_EROM/BT_ERAM/BT_EFG/BT_ESPR) ? 32-bit read/write w/ byte enables
//       3) SPR (ESADDR) ? 64-bit read/write (4x 16-bit beats)

`default_nettype none

module bt_pocket_sdram #(
    parameter int INIT_WAIT_CYCLES = 16400, // ~205 us @ 80 MHz (override in sim)
    parameter int REFRESH_CYCLES   = 600,   // ~7.5 us @ 80 MHz
    parameter int TRP_CYCLES       = 3,     // tRP >= 18 ns -> 2..3 cycles
    parameter int TRCD_CYCLES      = 3,     // tRCD >= 18 ns -> 2..3 cycles
    parameter int TRFC_CYCLES      = 14,    // 14 cycles
    parameter int TWR_CYCLES       = 3,     // conservative write recovery
    parameter int CAS_LATENCY      = 3      // CL3 for mobile SDR stability
) (
    input  wire        clk,
    input  wire        rst_n,

    output reg         init_done,

    // Client 0: IO loader / FG clear (highest priority)
    input  wire        io_req,
    input  wire        io_we,
    input  wire [25:0] io_addr,     // 32-bit word? byte[25:0] -> [25:1] halfword addr
    input  wire [31:0] io_wdata,
    input  wire [ 3:0] io_be,
    output reg         io_ack,

    // Client 1: CPU 32-bit bus (BT_EROM / BT_ERAM / BT_EFG / BT_ESPR)
    input  wire        cpu_req,
    input  wire        cpu_we,
    input  wire [25:0] cpu_addr,    // byte address (aligned to 4 bytes -> [25:2])
    input  wire [31:0] cpu_wdata,
    input  wire [ 3:0] cpu_be,
    output reg  [31:0] cpu_rdata,
    output reg         cpu_ack,

    // Client 2: Sprite / FG 64-bit burst bus
    input  wire        spr_req,
    input  wire        spr_we,
    input  wire [25:0] spr_addr,    // byte address (aligned to 8 bytes -> [25:3])
    input  wire [63:0] spr_wdata,
    output reg  [63:0] spr_rdata,
    output reg         spr_ack,

    // Client 3 (R25): foreground upper-half write-transfer beats (FG_FAST).
    // 64-bit posted write, low byte of each halfword (lanes 0/2/4/6). The
    // row is kept open between beats of the same foreground row.
    input  wire        fg_req,
    input  wire [25:0] fg_addr,     // byte address (aligned to 8 bytes)
    input  wire [63:0] fg_wdata,
    output reg         fg_ack,

    // Physical SDRAM pins (connect dram_clk via altddio_out phase-shifted PLL output)
    output reg  [12:0] dram_a,
    output reg  [ 1:0] dram_ba,
    input  wire [15:0] dram_dq_in,
    input  wire [15:0] dram_dq_half,
    input  wire [2:0] read_tap,
    output reg  [15:0] dram_dq_out,
    output reg         dram_dq_oe,
    output reg  [ 1:0] dram_dqm,
    output reg         dram_cke,
    output reg         dram_ras_n,
    output reg         dram_cas_n,
    output reg         dram_we_n
);
    // SDRAM command encoding {ras_n, cas_n, we_n}
    localparam [2:0] CMD_NOP    = 3'b111;
    localparam [2:0] CMD_ACTIVE = 3'b011;
    localparam [2:0] CMD_READ   = 3'b101;
    localparam [2:0] CMD_WRITE  = 3'b100;
    localparam [2:0] CMD_PRE    = 3'b010;
    localparam [2:0] CMD_REF    = 3'b001;
    localparam [2:0] CMD_MRS    = 3'b000;

    // Mode register: CL=3 (3'b011), Sequential (1'b0), Burst Len=1 (3'b000)
    localparam [12:0] MRS_VAL  = 13'b000_0_00_011_0_000;
    // Extended Mode register: PASR=full array (000), TCSR=default (00), DS=full (00)
    localparam [12:0] EMRS_VAL = 13'b000_0_00_000_0_000;

    typedef enum logic [4:0] {
        ST_INIT_WAIT,
        ST_INIT_PRE,
        ST_INIT_REF1,
        ST_INIT_REF2,
        ST_INIT_MRS,
        ST_INIT_EMRS,
        ST_IDLE,
        ST_REF,
        ST_ACT,
        ST_RW_ISSUE,
        ST_RD_WAIT,
        ST_WR_REC,
        ST_PRE,
        ST_CACHE, ST_DONE,
        ST_FG_HOLD
    } state_t;

    state_t state;
    reg [15:0] timer;
    reg [10:0] ref_cnt;
    reg        ref_pending;

    // Active transaction latch
    typedef enum logic [1:0] { CL_IO = 2'd0, CL_CPU = 2'd1, CL_SPR = 2'd2, CL_FG = 2'd3 } client_t;
    client_t    cur_client;
    reg         cur_we;
    reg  [24:0] cur_hw_addr;  // 16-bit halfword address (32M x 16 = 25 bits)
    reg  [63:0] cur_wdata;
    reg  [ 7:0] cur_be;
    reg  [ 6:0] total_beats;  // 2 for 32-bit, 4 for 64-bit
    reg  [ 6:0] beat_idx;
    reg  [ 6:0] rd_idx;
    reg  [CAS_LATENCY+3:0] rd_pipe;
    wire take_read = (read_tap==1 || read_tap==4) ? rd_pipe[CAS_LATENCY+1] :
                     (read_tap==2 || read_tap==5) ? rd_pipe[CAS_LATENCY+3] :
                                                     rd_pipe[CAS_LATENCY+2];
    wire [15:0] read_data = read_tap >= 3 ? dram_dq_half : dram_dq_in;
    reg  [63:0] rd_accum;

    // AS4C32M16MSA address map from 25-bit halfword address:
    //   bank = [24:23] (2 bits, 4 banks)
    //   row  = [22:10] (13 bits, 8192 rows)
    //   col  = [9:0]   (10 bits, 1024 cols)
    wire [ 1:0] cur_bank = cur_hw_addr[24:23];
    wire [12:0] cur_row  = cur_hw_addr[22:10];
    wire [ 9:0] cur_col  = cur_hw_addr[9:0] + {3'd0, beat_idx};

    // Only the off-screen 256..511 columns are tracked. Two byte lanes
    // store real pixels. The other two are masked off by the board.
    // A set bit certifies both pixels are zero in external RAM.
    (* ramstyle="M10K" *) reg empty_pair [0:65535];
    reg known_blank;
    wire tracked = cur_hw_addr[24:19]==6'h0a && cur_hw_addr[9:8]==2'b01;
    wire [15:0] tracked_index = {cur_hw_addr[18:10],cur_hw_addr[7:1]};
    wire zero_write = !(|(cur_wdata[7:0] & {8{cur_be[0]}})) &&
                      !(|(cur_wdata[23:16] & {8{cur_be[2]}}));
    reg [16:0] sweep;
    always @(posedge clk or negedge rst_n) begin
        if(!rst_n) sweep <= 0;
        else if(!sweep[16]) sweep <= sweep+1'b1;
    end
    wire blank_hit = sweep[16] && tracked && known_blank && cur_client==CL_CPU && (!cur_we || zero_write);

    // R25: foreground write beats. Accepted from idle (after IO and CPU), or
    // while the same SDRAM row is still open from the previous beat.
    localparam [4:0] FG_HOLD_MAX = 5'd24;
    reg  [4:0] fg_hold_cnt;
    wire fg_same_row = fg_addr[25:11] == cur_hw_addr[24:10];
    wire fg_idle_accept = state==ST_IDLE && !ref_pending && !(io_req && !io_ack) &&
                          !(cpu_req && !cpu_ack) && fg_req && !fg_ack;
    wire fg_hold_accept = state==ST_FG_HOLD && !ref_pending && !io_req && !cpu_req && !spr_req &&
                          fg_hold_cnt != FG_HOLD_MAX && fg_req && !fg_ack && fg_same_row;
    wire fg_accept = fg_idle_accept || fg_hold_accept;
    // Each beat covers two tracked 32-bit words: certify or clear both.
    reg  [1:0] fg_trk_step;
    reg  [15:0] fg_trk_idx;
    reg  [1:0] fg_trk_zero;
    wire fg_tracked = fg_addr[25:20]==6'h0a && fg_addr[10:9]==2'b01;

    // Invalidate metadata on every memory reset.
    always @(posedge clk) begin
        known_blank <= empty_pair[{cpu_addr[19:11],cpu_addr[8:2]}];
        fg_trk_step <= {fg_trk_step[0], fg_accept && fg_tracked};
        if(fg_accept) begin
            fg_trk_idx <= {fg_addr[19:11],fg_addr[8:2]};
            fg_trk_zero <= {!(|fg_wdata[55:48]) && !(|fg_wdata[39:32]),
                            !(|fg_wdata[23:16]) && !(|fg_wdata[7:0])};
        end
        if(!sweep[16]) empty_pair[sweep[15:0]] <= 0;
        else if(state==ST_DONE && tracked && cur_client!=CL_FG) begin
            if(cur_we) empty_pair[tracked_index] <= zero_write && cur_be[0] && cur_be[2];
            else empty_pair[tracked_index] <= !(|{rd_accum[23:16],rd_accum[7:0]});
        end
        else if(fg_trk_step[0]) empty_pair[fg_trk_idx] <= fg_trk_zero[0];
        else if(fg_trk_step[1]) empty_pair[{fg_trk_idx[15:1],1'b1}] <= fg_trk_zero[1];
    end
    // R12: 16 KiB write-through cache for the CPU's 2 MiB work RAM.
    // IO loads ROM/FG only; sprite client is restricted to 0xc00000.
    // Index on request acceptance, check the full tag in ST_ACT.
    (* ramstyle="M10K" *) reg [39:0] work_cache[0:4095];
    reg [39:0] work_q;
    wire work_region = cur_hw_addr[24:20]==5'b00100;
    wire [11:0] work_index = cur_hw_addr[12:1];
    wire [6:0] work_tag = cur_hw_addr[19:13];
    wire work_hit = sweep[16] && work_q[39] && work_q[38:32]==work_tag;
    reg [31:0] work_merge;
    always_comb begin
        for(integer j=0;j<4;j=j+1)
            work_merge[8*j+:8]=cur_be[j] ? cur_wdata[8*j+:8] : work_q[8*j+:8];
    end
    always @(posedge clk) begin
        work_q <= work_cache[cpu_addr[13:2]];
        if(!sweep[16]) work_cache[sweep[11:0]] <= 40'd0;
        else if(work_region && state==ST_ACT && cur_we) begin
            if(cur_client==CL_CPU && (work_hit || (&cur_be[3:0])))
                work_cache[work_index] <= {1'b1,work_tag,work_merge};
            else work_cache[work_index] <= 40'd0;
        end else if(work_region && state==ST_DONE && cur_client==CL_CPU && !cur_we)
            work_cache[work_index] <= {1'b1,work_tag,rd_accum[31:0]};
    end

    // 32 KiB, 128-byte lines. Sprite transfers are aligned to a line.
    // CPU, loader and sprite stores invalidate the indexed line.
    (* ramstyle="M10K" *) reg [63:0] cache_data [0:4095];
    reg [255:0] cache_valid;
    reg [4:0] cache_tag[0:255];
    reg [63:0] cache_q;
    reg [4:0] cache_tag_q;
    reg cache_valid_q;
    wire [7:0] line_id={cur_hw_addr[14:10],cur_hw_addr[8:6]};
    wire [7:0] lookup_id={spr_addr[15:11],spr_addr[9:7]};
    wire [4:0] tag_id={cur_hw_addr[18:15],cur_hw_addr[9]};
    wire sprite_region=cur_hw_addr[24:19]==6'h0c;
    // R28: sprite cache on again. The R24 test cleared it of the HUD fault.
    localparam SPRITE_CACHE = 1;
    wire cache_hit=SPRITE_CACHE != 0 && cur_client==CL_SPR && !cur_we && sprite_region &&
        cache_valid_q && cache_tag_q==tag_id && !(|cur_hw_addr[5:0]);
    wire fill_word=take_read && (&rd_idx[1:0]) && cur_client==CL_SPR && sprite_region;
    always @(posedge clk) begin
        cache_valid_q<=cache_valid[lookup_id];
        cache_tag_q<=cache_tag[lookup_id];
        cache_q<=cache_data[{line_id,beat_idx[3:0]}];
        if(fill_word) begin
            cache_data[{line_id,rd_idx[5:2]}]<={read_data,rd_accum[47:0]};
            cache_tag[line_id]<=tag_id;
        end
    end
    always @(posedge clk or negedge rst_n) begin
        if(!rst_n) cache_valid<=0;
        else if(state==ST_ACT && sprite_region && cur_we) cache_valid[line_id]<=0;
        else if(fill_word) cache_valid[line_id]<=(&rd_idx[5:0]) && !(|cur_hw_addr[5:0]);
    end
    task automatic set_cmd(input [2:0] c);
        begin
            dram_ras_n <= c[2];
            dram_cas_n <= c[1];
            dram_we_n  <= c[0];
        end
    endtask

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state       <= ST_INIT_WAIT;
            init_done   <= 1'b0;
            timer       <= INIT_WAIT_CYCLES[15:0];
            ref_cnt     <= REFRESH_CYCLES[10:0];
            ref_pending <= 1'b0;
            io_ack      <= 1'b0;
            cpu_ack     <= 1'b0;
            spr_ack     <= 1'b0;
            fg_ack      <= 1'b0;
            fg_hold_cnt <= 5'd0;
            cpu_rdata   <= 32'd0;
            spr_rdata   <= 64'd0;
            cur_client  <= CL_IO;
            cur_we      <= 1'b0;
            cur_hw_addr <= 25'd0;
            cur_wdata   <= 64'd0;
            cur_be      <= 8'd0;
            total_beats <= 3'd0;
            beat_idx    <= 3'd0;
            rd_idx      <= 3'd0;
            rd_pipe     <= '0;
            rd_accum    <= 64'd0;
            dram_a      <= 13'd0;
            dram_ba     <= 2'd0;
            dram_dq_out <= 16'd0;
            dram_dq_oe  <= 1'b0;
            dram_dqm    <= 2'b11;
            dram_cke    <= 1'b0;
            dram_ras_n  <= 1'b1;
            dram_cas_n  <= 1'b1;
            dram_we_n   <= 1'b1;
        end else begin
            // Default pulse / bus values each clock
            set_cmd(CMD_NOP);
            dram_dq_oe <= 1'b0;
            dram_dqm   <= 2'b00;
            dram_cke   <= 1'b1;
            io_ack     <= 1'b0;
            cpu_ack    <= 1'b0;
            spr_ack    <= 1'b0;
            fg_ack     <= 1'b0;

            // Refresh timer once initialized
            if (init_done) begin
                if (ref_cnt == 11'd0) begin
                    ref_pending <= 1'b1;
                    ref_cnt     <= REFRESH_CYCLES[10:0];
                end else begin
                    ref_cnt <= ref_cnt - 11'd1;
                end
            end

            // Capture read data from CAS latency pipeline (+2 for registered cmd out + registered DQ in)
            rd_pipe <= {rd_pipe[CAS_LATENCY+2:0], 1'b0};
            // Choose one calibrated phase for the entire transaction.
            if (take_read) begin
                case (rd_idx[1:0])
                    2'd0: rd_accum[15: 0] <= read_data;
                    2'd1: rd_accum[31:16] <= read_data;
                    2'd2: rd_accum[47:32] <= read_data;
                    2'd3: rd_accum[63:48] <= read_data;
                endcase
                rd_idx <= rd_idx + 7'd1;
                // Sixteen contiguous sprite words per activation. Deliver
                // every fourth halfword, retaining the final ack until PRE.
                if(cur_client == CL_SPR && &rd_idx[1:0] && rd_idx+7'd1 != total_beats) begin
                    spr_rdata <= {read_data,rd_accum[47:0]};
                    spr_ack <= 1'b1;
                end
            end

            case (state)
                ST_INIT_WAIT: begin
                    dram_dqm <= 2'b11;
                    if (timer == 16'd0) begin
                        set_cmd(CMD_PRE);
                        dram_a <= 13'h0400; // A10=1: precharge all banks
                        timer  <= TRP_CYCLES[15:0];
                        state  <= ST_INIT_PRE;
                    end else begin
                        timer <= timer - 16'd1;
                    end
                end

                ST_INIT_PRE: begin
                    if (timer == 16'd0) begin
                        set_cmd(CMD_REF);
                        timer <= TRFC_CYCLES[15:0];
                        state <= ST_INIT_REF1;
                    end else begin
                        timer <= timer - 16'd1;
                    end
                end

                ST_INIT_REF1: begin
                    if (timer == 16'd0) begin
                        set_cmd(CMD_REF);
                        timer <= TRFC_CYCLES[15:0];
                        state <= ST_INIT_REF2;
                    end else begin
                        timer <= timer - 16'd1;
                    end
                end

                ST_INIT_REF2: begin
                    if (timer == 16'd0) begin
                        set_cmd(CMD_MRS);
                        dram_ba <= 2'b00;
                        dram_a  <= MRS_VAL;
                        timer   <= 16'd2;
                        state   <= ST_INIT_MRS;
                    end else begin
                        timer <= timer - 16'd1;
                    end
                end

                ST_INIT_MRS: begin
                    if (timer == 16'd0) begin
                        set_cmd(CMD_MRS);
                        dram_ba <= 2'b10; // EMRS
                        dram_a  <= EMRS_VAL;
                        timer   <= 16'd2;
                        state   <= ST_INIT_EMRS;
                    end else begin
                        timer <= timer - 16'd1;
                    end
                end

                ST_INIT_EMRS: begin
                    if (timer == 16'd0) begin
                        init_done <= 1'b1;
                        state     <= ST_IDLE;
                    end else begin
                        timer <= timer - 16'd1;
                    end
                end

                ST_IDLE: begin
                    if (ref_pending) begin
                        set_cmd(CMD_REF);
                        ref_pending <= 1'b0;
                        timer       <= TRFC_CYCLES[15:0];
                        state       <= ST_REF;
                    end else if (io_req && !io_ack) begin
                        cur_client  <= CL_IO;
                        cur_we      <= io_we;
                        cur_hw_addr <= io_addr[25:1];
                        cur_wdata   <= {32'd0, io_wdata};
                        cur_be      <= {4'd0, io_be};
                        total_beats <= 3'd2;
                        beat_idx    <= 3'd0;
                        rd_idx      <= 3'd0;
                        state       <= ST_ACT;
                    end else if (cpu_req && !cpu_ack) begin
                        cur_client  <= CL_CPU;
                        cur_we      <= cpu_we && (|cpu_addr[25:23]); // 0-8 MiB belongs exclusively to the ROM loader
                        cur_hw_addr <= cpu_addr[25:1];
                        cur_wdata   <= {32'd0, cpu_wdata};
                        cur_be      <= {4'd0, cpu_be};
                        total_beats <= 3'd2;
                        beat_idx    <= 3'd0;
                        rd_idx      <= 3'd0;
                        state       <= ST_ACT;
                    end else if (fg_idle_accept) begin
                        cur_client  <= CL_FG;
                        cur_we      <= 1'b1;
                        cur_hw_addr <= fg_addr[25:1];
                        cur_wdata   <= fg_wdata;
                        cur_be      <= 8'h55;
                        total_beats <= 7'd4;
                        beat_idx    <= 3'd0;
                        rd_idx      <= 3'd0;
                        state       <= ST_ACT;
                    end else if (spr_req && !spr_ack) begin
                        cur_client  <= CL_SPR;
                        cur_we      <= spr_we && (|spr_addr[25:23]);
                        cur_hw_addr <= spr_addr[25:1];
                        cur_wdata   <= spr_wdata;
                        cur_be      <= 8'hFF;
                        total_beats <= spr_we ? 7'd4 : 7'd64;
                        beat_idx    <= 3'd0;
                        rd_idx      <= 3'd0;
                        state       <= ST_ACT;
                    end
                end

                ST_REF: begin
                    if (timer == 16'd0) state <= ST_IDLE;
                    else                timer <= timer - 16'd1;
                end

                ST_CACHE: begin
                    spr_ack <= 1;
                    spr_rdata <= cache_q;
                    beat_idx <= beat_idx+7'd1;
                    if(beat_idx==7'd16) state<=ST_IDLE;
                end
                ST_ACT: if(cur_client==CL_CPU && work_region && !cur_we && work_hit) begin
                    cpu_ack <= 1;
                    cpu_rdata <= work_q[31:0];
                    state <= ST_IDLE;
                end else if(cache_hit) begin
                    beat_idx<=7'd1;
                    state<=ST_CACHE;
                end else if(blank_hit) begin
                    cpu_ack <= 1;
                    cpu_rdata <= 0;
                    state <= ST_IDLE;
                end else begin
                    set_cmd(CMD_ACTIVE);
                    // Posted CPU stores: address, mask and payload have been latched.
                    // The controller serializes all clients through ST_PRE and ST_DONE.
                    if(cur_client==CL_CPU && cur_we) cpu_ack <= 1;
                    if(cur_client==CL_FG) fg_ack <= 1;
                    dram_ba <= cur_bank;
                    dram_a  <= cur_row;
                    timer   <= TRCD_CYCLES[15:0] - 16'd1;
                    state   <= ST_RW_ISSUE;
                end

                ST_RW_ISSUE: begin
                    if (timer != 16'd0) begin
                        timer <= timer - 16'd1;
                    end else begin
                        dram_ba <= cur_bank;
                        dram_a  <= {3'b000, cur_col}; // A10=0: NO auto-precharge
                        if (cur_we) begin
                            set_cmd(CMD_WRITE);
                            dram_dq_oe <= 1'b1;
                            case (beat_idx[1:0])
                                2'd0: begin dram_dq_out <= cur_wdata[15: 0]; dram_dqm <= ~cur_be[1:0]; end
                                2'd1: begin dram_dq_out <= cur_wdata[31:16]; dram_dqm <= ~cur_be[3:2]; end
                                2'd2: begin dram_dq_out <= cur_wdata[47:32]; dram_dqm <= ~cur_be[5:4]; end
                                2'd3: begin dram_dq_out <= cur_wdata[63:48]; dram_dqm <= ~cur_be[7:6]; end
                            endcase
                        end else begin
                            set_cmd(CMD_READ);
                            dram_dqm   <= 2'b00;
                            rd_pipe[0] <= 1'b1;
                        end

                        if (beat_idx + 3'd1 == total_beats) begin
                            if (cur_we && cur_client==CL_FG) begin
                                // Keep the row open for the next beat of this row.
                                fg_hold_cnt <= 5'd0;
                                state <= ST_FG_HOLD;
                            end else if (cur_we) begin
                                timer <= TWR_CYCLES[15:0];
                                state <= ST_WR_REC;
                            end else begin
                                timer <= CAS_LATENCY[15:0] + 16'd1;
                                state <= ST_RD_WAIT;
                            end
                        end else begin
                            beat_idx <= beat_idx + 3'd1;
                        end
                    end
                end

                ST_RD_WAIT: begin
                    if (rd_idx == total_beats) begin
                        // Return complete reads in parallel with precharge.
                        if(cur_client==CL_CPU) begin
                            cpu_ack <= 1;
                            cpu_rdata <= rd_accum[31:0];
                        end
                        set_cmd(CMD_PRE);
                        dram_a <= 13'h0400;
                        timer  <= TRP_CYCLES[15:0];
                        state  <= ST_PRE;
                    end
                end

                ST_WR_REC: begin
                    if (timer == 16'd0) begin
                        set_cmd(CMD_PRE);
                        dram_a <= 13'h0400;
                        timer  <= TRP_CYCLES[15:0];
                        state  <= ST_PRE;
                    end else begin
                        timer <= timer - 16'd1;
                    end
                end

                ST_FG_HOLD: begin
                    fg_hold_cnt <= fg_hold_cnt + 5'd1;
                    if (fg_hold_accept) begin
                        // Same bank and row: write the next beat without a new ACTIVE.
                        cur_hw_addr <= fg_addr[25:1];
                        cur_wdata   <= fg_wdata;
                        beat_idx    <= 3'd0;
                        fg_ack      <= 1'b1;
                        timer       <= 16'd0;
                        state       <= ST_RW_ISSUE;
                    end else if (ref_pending || io_req || cpu_req || spr_req ||
                                 fg_hold_cnt == FG_HOLD_MAX || (fg_req && !fg_ack)) begin
                        // Another client, refresh, timeout or a different row: close it.
                        timer <= TWR_CYCLES[15:0];
                        state <= ST_WR_REC;
                    end
                end

                ST_PRE: begin
                    if (timer == 16'd0) begin
                        state <= ST_DONE;
                    end else begin
                        timer <= timer - 16'd1;
                    end
                end

                ST_DONE: begin
                    case (cur_client)
                        CL_IO:  io_ack  <= 1'b1;
                        CL_CPU: ; // already acknowledged
                        CL_SPR: begin
                            spr_rdata <= rd_accum;
                            spr_ack   <= 1'b1;
                        end
                        default: ;
                    endcase
                    state <= ST_IDLE;
                end

                default: state <= ST_IDLE;
            endcase
        end
    end
endmodule

`default_nettype wire







