// core_top.v ? Analogue Pocket openFPGA top-level for Battletoads (1994 Arcade)
// Matches apf_top.v port-for-port.

`default_nettype none

module core_top (
    input   wire            clk_74a,
    input   wire            clk_74b,

    inout   wire    [7:0]   cart_tran_bank2,
    output  wire            cart_tran_bank2_dir,
    inout   wire    [7:0]   cart_tran_bank3,
    output  wire            cart_tran_bank3_dir,
    inout   wire    [7:0]   cart_tran_bank1,
    output  wire            cart_tran_bank1_dir,
    inout   wire    [7:4]   cart_tran_bank0,
    output  wire            cart_tran_bank0_dir,
    inout   wire            cart_tran_pin30,
    output  wire            cart_tran_pin30_dir,
    output  wire            cart_pin30_pwroff_reset,
    inout   wire            cart_tran_pin31,
    output  wire            cart_tran_pin31_dir,

    input   wire            port_ir_rx,
    output  wire            port_ir_tx,
    output  wire            port_ir_rx_disable,

    inout   wire            port_tran_si,
    output  wire            port_tran_si_dir,
    inout   wire            port_tran_so,
    output  wire            port_tran_so_dir,
    inout   wire            port_tran_sck,
    output  wire            port_tran_sck_dir,
    inout   wire            port_tran_sd,
    output  wire            port_tran_sd_dir,

    output  wire    [21:16] cram0_a,
    inout   wire    [15:0]  cram0_dq,
    input   wire            cram0_wait,
    output  wire            cram0_clk,
    output  wire            cram0_adv_n,
    output  wire            cram0_cre,
    output  wire            cram0_ce0_n,
    output  wire            cram0_ce1_n,
    output  wire            cram0_oe_n,
    output  wire            cram0_we_n,
    output  wire            cram0_ub_n,
    output  wire            cram0_lb_n,

    output  wire    [21:16] cram1_a,
    inout   wire    [15:0]  cram1_dq,
    input   wire            cram1_wait,
    output  wire            cram1_clk,
    output  wire            cram1_adv_n,
    output  wire            cram1_cre,
    output  wire            cram1_ce0_n,
    output  wire            cram1_ce1_n,
    output  wire            cram1_oe_n,
    output  wire            cram1_we_n,
    output  wire            cram1_ub_n,
    output  wire            cram1_lb_n,

    output  wire    [12:0]  dram_a,
    output  wire    [1:0]   dram_ba,
    inout   wire    [15:0]  dram_dq,
    output  wire    [1:0]   dram_dqm,
    output  wire            dram_clk,
    output  wire            dram_cke,
    output  wire            dram_ras_n,
    output  wire            dram_cas_n,
    output  wire            dram_we_n,

    output  wire    [16:0]  sram_a,
    inout   wire    [15:0]  sram_dq,
    output  wire            sram_oe_n,
    output  wire            sram_we_n,
    output  wire            sram_ub_n,
    output  wire            sram_lb_n,

    input   wire            vblank,

    output  wire            dbg_tx,
    input   wire            dbg_rx,
    output  wire            user1,
    input   wire            user2,

    inout   wire            aux_sda,
    output  wire            aux_scl,
    output  wire            vpll_feed,

    output  wire    [23:0]  video_rgb,
    output  wire            video_rgb_clock,
    output  wire            video_rgb_clock_90,
    output  wire            video_de,
    output  wire            video_skip,
    output  wire            video_vs,
    output  wire            video_hs,

    output  wire            audio_mclk,
    input   wire            audio_adc,
    output  wire            audio_dac,
    output  wire            audio_lrck,

    input   wire            bridge_endian_little,
    input   wire    [31:0]  bridge_addr,
    input   wire            bridge_rd,
    output  reg     [31:0]  bridge_rd_data,
    input   wire            bridge_wr,
    input   wire    [31:0]  bridge_wr_data,

    input   wire    [31:0]  cont1_key,
    input   wire    [31:0]  cont2_key,
    input   wire    [31:0]  cont3_key,
    input   wire    [31:0]  cont4_key,
    input   wire    [31:0]  cont1_joy,
    input   wire    [31:0]  cont2_joy,
    input   wire    [31:0]  cont3_joy,
    input   wire    [31:0]  cont4_joy,
    input   wire    [15:0]  cont1_trig,
    input   wire    [15:0]  cont2_trig,
    input   wire    [15:0]  cont3_trig,
    input   wire    [15:0]  cont4_trig
);

    // Unused external I/O safely parked
    assign cart_tran_bank2_dir     = 1'b0;
    assign cart_tran_bank3_dir     = 1'b0;
    assign cart_tran_bank1_dir     = 1'b0;
    assign cart_tran_bank0_dir     = 1'b0;
    assign cart_tran_pin30_dir     = 1'b0;
    assign cart_pin30_pwroff_reset = 1'b0;
    assign cart_tran_pin31_dir     = 1'b0;
    assign port_ir_tx              = 1'b0;
    assign port_ir_rx_disable      = 1'b0;
    assign port_tran_si_dir        = 1'b0;
    assign port_tran_so_dir        = 1'b0;
    assign port_tran_sck_dir       = 1'b0;
    assign port_tran_sd_dir        = 1'b0;






    assign dbg_tx                  = 1'b0;
    assign user1                   = 1'b0;
    assign aux_scl                 = 1'b0;
    assign vpll_feed               = 1'b0;

    // ------------------------------------------------------------------
    // APF Bridge Command Handler
    // ------------------------------------------------------------------
    wire        reset_n;
    wire [31:0] cmd_bridge_rd_data;
    wire        status_boot_done  = pll_locked_s;
    wire        status_setup_done = pll_locked_s;
    wire        status_running    = reset_n;

    wire        dataslot_requestread;
    wire [15:0] dataslot_requestread_id;
    wire        dataslot_requestwrite;
    wire [15:0] dataslot_requestwrite_id;
    wire [31:0] dataslot_requestwrite_size;
    wire        dataslot_update;
    wire [15:0] dataslot_update_id;
    wire [31:0] dataslot_update_size;
    wire        dataslot_allcomplete;
    wire        osnotify_inmenu;

    wire        target_dataslot_read       = 1'b0;
    wire        target_dataslot_write      = 1'b0;
    wire        target_dataslot_getfile    = 1'b0;
    wire        target_dataslot_openfile   = 1'b0;
    wire        target_dataslot_ack;
    wire        target_dataslot_done;
    wire [ 2:0] target_dataslot_err;
    wire [15:0] target_dataslot_id         = 16'd0;
    wire [31:0] target_dataslot_slotoffset = 32'd0;
    wire [31:0] target_dataslot_bridgeaddr = 32'd0;
    wire [31:0] target_dataslot_length     = 32'd0;
    wire [31:0] target_buffer_param_struct = 32'd0;
    wire [31:0] target_buffer_resp_struct  = 32'd0;

    wire [9:0] datatable_addr;
    wire datatable_wren;
    wire [31:0] datatable_data;
    wire [31:0] datatable_q;

    // Bridge reads: the NVRAM save window (data slot 2 at 0x20000000) and the APF command space.
    // The NVRAM word is registered on the bridge_rd strobe (bt_nvram_pocket), as the debug
    // earlier read-back did; nv_hit is registered with it.
    wire [31:0] nv_br_q;
    reg         nv_hit = 1'b0;
    always @(posedge clk_74a) if (bridge_rd) nv_hit <= bridge_addr[31:28] == 4'h2;
    always @(*) begin
        bridge_rd_data = nv_hit ? nv_br_q : 32'd0;
        if (bridge_addr[31:24] == 8'hF8)
            bridge_rd_data = cmd_bridge_rd_data;
    end

    // Data slot size table: tell the Pocket to save the 8 KiB NVRAM file (slot id 2) when the
    // core is quit, also when no save file existed yet (APF only fills the size of a loaded file).
    // Same sequence the earlier test build used for its trace slot, which saved correctly on hardware.
    reg [11:0] dt_wait = 12'd0;
    reg  [2:0] dt_s = 3'd0;
    reg  [4:0] dt_pos = 5'd0;
    reg        dt_allc_d = 1'b0;
    always @(posedge clk_74a) begin
        dt_allc_d <= dataslot_allcomplete;
        dt_wait <= dt_wait + 12'd1;
        if (dataslot_allcomplete && !dt_allc_d) begin dt_s <= 3'd1; dt_wait <= 12'd0; end
        else case (dt_s)
            3'd1: if (&dt_wait) begin dt_s <= 3'd2; dt_pos <= 5'd0; end
            3'd2: if (dt_wait[2:0] == 3'd7) begin                     // 8 clocks per entry
                      if (datatable_q == 32'd2) dt_s <= 3'd3;
                      else if (&dt_pos) dt_s <= 3'd0;
                      else dt_pos <= dt_pos + 5'd1;
                  end
            default: dt_s <= 3'd0;
        endcase
    end
    assign datatable_addr = {4'd0, dt_pos, dt_s[0]};
    assign datatable_wren = dt_s == 3'd3;
    assign datatable_data = 32'd8192;

    core_bridge_cmd icb (
        .clk                        ( clk_74a ),
        .reset_n                    ( reset_n ),
        .bridge_endian_little       ( bridge_endian_little ),
        .bridge_addr                ( bridge_addr ),
        .bridge_rd                  ( bridge_rd ),
        .bridge_rd_data             ( cmd_bridge_rd_data ),
        .bridge_wr                  ( bridge_wr ),
        .bridge_wr_data             ( bridge_wr_data ),
        .status_boot_done           ( status_boot_done ),
        .status_setup_done          ( status_setup_done ),
        .status_running             ( status_running ),
        .dataslot_requestread       ( dataslot_requestread ),
        .dataslot_requestread_id    ( dataslot_requestread_id ),
        .dataslot_requestread_ack   ( 1'b1 ),
        .dataslot_requestread_ok    ( 1'b1 ),
        .dataslot_requestwrite      ( dataslot_requestwrite ),
        .dataslot_requestwrite_id   ( dataslot_requestwrite_id ),
        .dataslot_requestwrite_size ( dataslot_requestwrite_size ),
        .dataslot_requestwrite_ack  ( 1'b1 ),
        .dataslot_requestwrite_ok   ( 1'b1 ),
        .dataslot_update            ( dataslot_update ),
        .dataslot_update_id         ( dataslot_update_id ),
        .dataslot_update_size       ( dataslot_update_size ),
        .dataslot_allcomplete       ( dataslot_allcomplete ),
        .savestate_supported        ( 1'b0 ),
        .savestate_addr             ( 32'd0 ),
        .savestate_size             ( 32'd0 ),
        .savestate_maxloadsize      ( 32'd0 ),
        .savestate_start            ( ),
        .savestate_start_ack        ( 1'b0 ),
        .savestate_start_busy       ( 1'b0 ),
        .savestate_start_ok         ( 1'b0 ),
        .savestate_start_err        ( 1'b0 ),
        .savestate_load             ( ),
        .savestate_load_ack         ( 1'b0 ),
        .savestate_load_busy        ( 1'b0 ),
        .savestate_load_ok          ( 1'b0 ),
        .savestate_load_err         ( 1'b0 ),
        .osnotify_inmenu            ( osnotify_inmenu ),
        .target_dataslot_read       ( target_dataslot_read ),
        .target_dataslot_write      ( target_dataslot_write ),
        .target_dataslot_getfile    ( target_dataslot_getfile ),
        .target_dataslot_openfile   ( target_dataslot_openfile ),
        .target_dataslot_ack        ( target_dataslot_ack ),
        .target_dataslot_done       ( target_dataslot_done ),
        .target_dataslot_err        ( target_dataslot_err ),
        .target_dataslot_id         ( target_dataslot_id ),
        .target_dataslot_slotoffset ( target_dataslot_slotoffset ),
        .target_dataslot_bridgeaddr ( target_dataslot_bridgeaddr ),
        .target_dataslot_length     ( target_dataslot_length ),
        .target_buffer_param_struct ( target_buffer_param_struct ),
        .target_buffer_resp_struct  ( target_buffer_resp_struct ),
        .datatable_addr             ( datatable_addr ),
        .datatable_wren             ( datatable_wren ),
        .datatable_data             ( datatable_data ),
        .datatable_q                ( datatable_q )
    );

    // ------------------------------------------------------------------
    // PLL: clk_74a (74.25 MHz) -> clk_sys (80 MHz), clk_sdram_out (80 MHz -90 deg),
    //                              clk_vid (10 MHz), clk_vid_90 (10 MHz +90 deg)
    // ------------------------------------------------------------------
    wire clk_sys, clk_sdram_out, clk_vid, clk_vid_90, pll_locked, pll_locked_s;
    synch_3 s_pll_locked (pll_locked, pll_locked_s, clk_74a);

    altera_pll #(
        .fractional_vco_multiplier("true"),
        .reference_clock_frequency("74.25 MHz"),
        .operation_mode("normal"),
        .number_of_clocks(4),
        .output_clock_frequency0("80.000000 MHz"),
        .phase_shift0("0 ps"),
        .duty_cycle0(50),
        .output_clock_frequency1("80.000000 MHz"),
        .phase_shift1("-3125 ps"),
        .duty_cycle1(50),
        .output_clock_frequency2("10.000000 MHz"),
        .phase_shift2("0 ps"),
        .duty_cycle2(50),
        .output_clock_frequency3("10.000000 MHz"),
        .phase_shift3("25000 ps"),
        .duty_cycle3(50),
        .pll_type("General"),
        .pll_subtype("General")
    ) u_pll (
        .refclk   ( clk_74a ),
        .rst      ( 1'b0 ),
        .outclk   ( {clk_vid_90, clk_vid, clk_sdram_out, clk_sys} ),
        .locked   ( pll_locked ),
        .fbclk    ( 1'b0 ),
        .fboutclk ( )
    );

    // Forward dram_clk via DDIO
    pin_ddio_clk u_dram_clk_ddio (
        .outclock ( clk_sdram_out ),
        .datain_h ( 1'b1 ),
        .datain_l ( 1'b0 ),
        .dataout  ( dram_clk )
    );

    // ------------------------------------------------------------------
    // APF Bridge -> ioctl / status / 3-player controls
    // ------------------------------------------------------------------
    wire        ioctl_download, ioctl_wr, ioctl_overflow;
    wire [15:0] ioctl_index, ioctl_dout;
    wire [26:0] ioctl_addr;
    wire        loader_wait;

    pocket_ioctl_shim #(.WIDE(1), .GAP(1)) u_ioctl_shim (
        .clk_74a              ( clk_74a ),
        .reset_n              ( pll_locked_s ),
        .bridge_wr            ( bridge_wr ),
        .bridge_addr          ( bridge_addr ),
        .bridge_wr_data       ( bridge_wr_data ),
        .dataslot_allcomplete ( dataslot_allcomplete ),
        .clk_sys              ( clk_sys ),
        .ioctl_download       ( ioctl_download ),
        .ioctl_index          ( ioctl_index ),
        .ioctl_wr             ( ioctl_wr ),
        .ioctl_addr           ( ioctl_addr ),
        .ioctl_dout           ( ioctl_dout ),
        .ioctl_wait           ( loader_wait ),
        .overflow             ( ioctl_overflow )
    );

    wire [63:0] status;
    pocket_status u_status_regs (
        .clk_74a        ( clk_74a ),
        .bridge_wr      ( bridge_wr ),
        .bridge_addr    ( bridge_addr ),
        .bridge_wr_data ( bridge_wr_data ),
        .clk_sys        ( clk_sys ),
        .status         ( status )
    );

    wire [31:0] joy0, joy1, joy2;
    pocket_joystick u_joy0 (.clk_sys(clk_sys), .cont_key(cont1_key), .joystick(joy0));
    pocket_joystick u_joy1 (.clk_sys(clk_sys), .cont_key(cont2_key), .joystick(joy1));
    pocket_joystick u_joy2 (.clk_sys(clk_sys), .cont_key(cont3_key), .joystick(joy2));

    reg core_reset = 1'b1; wire [2:0] coin_pulse;
    bt_coin_pulse coin1(clk_sys,core_reset,joy0[6],coin_pulse[0]);
    bt_coin_pulse coin2(clk_sys,core_reset,joy1[6],coin_pulse[1]);
    bt_coin_pulse coin3(clk_sys,core_reset,joy2[6],coin_pulse[2]);
    wire [7:0] p1 = {~joy0[7],~coin_pulse[0],~joy0[5],~joy0[4],~joy0[1],~joy0[2],~joy0[0],~joy0[3]};
    wire [7:0] p2 = {~joy1[7],~coin_pulse[1],~joy1[5],~joy1[4],~joy1[1],~joy1[2],~joy1[0],~joy1[3]};
    wire [7:0] p3 = {~joy2[7],~coin_pulse[2],~joy2[5],~joy2[4],~joy2[1],~joy2[2],~joy2[0],~joy2[3]};

    // ------------------------------------------------------------------
    // Clocks & Enables
    // ------------------------------------------------------------------
    // Memory & ROM loader stay alive on pll_locked even while APF holds reset_n=0 during Prerun ROM load!
    wire mem_rst_n  = pll_locked;
    wire raw_run_n = reset_n & pll_locked;
    reg [1:0] run_sync = 0;
    always @(posedge clk_sys or negedge raw_run_n)
        if (!raw_run_n) run_sync <= 0;
        else run_sync <= {run_sync[0],1'b1};
    wire sys_rst_n = run_sync[1];
    reg trained = 0;
    // R30: registered, so the reset sources are not in the CPU clock-enable path (and cannot glitch).
    always @(posedge clk_sys)
        core_reset <= !trained | ~sys_rst_n | status[0] | rom_downloading | ~rom_ready | ~fg_ddr_ready | ~sd_init_done;

    wire ce_f, ce_r, vce_r;
    bt_clock_enables u_ce (
        .clk   ( clk_sys ),
        .reset ( core_reset ),
        .ce_f  ( ce_f ),
        .ce_r  ( ce_r ),
        .vce   ( vce_r )
    );

    // Pause (R21): the Y button toggles it; "Pause in Menu" also pauses while the Pocket menu
    // is open. Same CPU gate as the MiSTer core: the CPU halts only once its memory controller
    // is idle, and display refresh keeps running (BT DISPLAY_SERVICE_PAUSE = 1).
    reg [1:0] inmenu_s = 2'd0;
    reg user_pause = 1'b0, old_pause_btn = 1'b0;
    wire pause_cpu, pause_vbl_n;
    wire pause_btn = joy0[9] | joy1[9] | joy2[9];
    always @(posedge clk_sys) begin
        inmenu_s <= {inmenu_s[0], osnotify_inmenu};
        old_pause_btn <= pause_btn;
        if (core_reset) user_pause <= 1'b0;
        else if (pause_btn && !old_pause_btn) user_pause <= ~user_pause;
    end
    bt_pause_gate u_pause_gate (.clk(clk_sys), .reset(core_reset), .vbl_n(pause_vbl_n),
        .want(user_pause | (inmenu_s[1] & status[43])), .pause(pause_cpu));
    wire ce_f_cpu, ce_r_cpu, cpu_halted, cpu_pause_ready;
    bt_pause_bridge #(.DISPLAY_SERVICE_PAUSE(1)) u_pause (
        .clk(clk_sys), .reset(core_reset), .pause_req(pause_cpu),
        .raw_ce_f(ce_f), .raw_ce_r(ce_r),
        .ce_f(ce_f_cpu), .ce_r(ce_r_cpu), .halted(cpu_halted),
        .pause_ready(cpu_pause_ready));

    // DIP switch SW1 from the menu (status bit = changed from the factory setting F8:
    // demo sounds on, stereo on, common coin mech on, three players off, free play off,
    // blood free off, credit retention off, bit 7 unused).
    wire [7:0] dips_sw1 = 8'hF8 ^ {1'b0, status[57:51]};

    wire sclk_x2;
    CEGen u_sclk_ce (
        .CLK     ( clk_sys ),
        .RST_N   ( mem_rst_n ),
        .IN_CLK  ( 80000000 ),
        .OUT_CLK ( 6000000 * 2 ),
        .CE      ( sclk_x2 )
    );
    reg sce_div = 1'b0;
    always @(posedge clk_sys) begin
        if (core_reset)   sce_div <= 1'b0;
        else if (sclk_x2) sce_div <= ~sce_div;
    end
    wire sce_f = sclk_x2 & ~sce_div;
    wire sce_r = sclk_x2 &  sce_div;

    // ------------------------------------------------------------------
    // ROM Loader (Slot 1 -> SDRAM ROM, CRAM0 BSMT samples, bt_audio_ram)
    // ------------------------------------------------------------------
    wire        rom_downloading, rom_ready;
    wire [27:1] rom_ddr_addr;
    wire [ 3:0] rom_ddr_we;
    wire [24:0] rom_sample_addr;
    wire        rom_sample_we;
    wire [14:0] rom_audio_addr;
    wire        rom_audio_we;
    wire        rom_bsmt_we;
    wire [15:0] rom_data;

    bt_rom_loader u_rom_loader (
        .clk            ( clk_sys ),
        .ioctl_download ( ioctl_download ),
        .ioctl_index    ( ioctl_index ),
        .ioctl_addr     ( ioctl_addr ),
        .ioctl_dout     ( ioctl_dout ),
        .ioctl_wr       ( ioctl_wr ),
        .ioctl_wait     ( loader_wait ),
        .ddr_busy       ( sd_io_busy ),
        .sdr_busy       ( cram0_wr_busy ),
        .downloading    ( rom_downloading ),
        .ready          ( rom_ready ),
        .ddr_addr       ( rom_ddr_addr ),
        .ddr_we         ( rom_ddr_we ),
        .sample_addr    ( rom_sample_addr ),
        .sample_we      ( rom_sample_we ),
        .audio_addr     ( rom_audio_addr ),
        .audio_we       ( rom_audio_we ),
        .bsmt_we        ( rom_bsmt_we ),
        .data           ( rom_data )
    );

    // ------------------------------------------------------------------
    // Foreground SDRAM Clear before releasing CPU reset
    // ------------------------------------------------------------------
    wire        fg_ddr_ready;
    wire [27:1] fg_ddr_clear_addr;
    wire [ 3:0] fg_ddr_clear_we;
    wire        fg_ddr_clear_active = rom_ready && !rom_downloading && !fg_ddr_ready;

    bt_fg_ddr_clear u_fg_clear (
        .clk     ( clk_sys ),
        .init_n  ( mem_rst_n && sd_init_done && rom_ready && !rom_downloading ),
        .io_busy ( sd_io_busy ),
        .io_addr ( fg_ddr_clear_addr ),
        .io_we   ( fg_ddr_clear_we ),
        .ready   ( fg_ddr_ready )
    );

    // ------------------------------------------------------------------
    // 1. Mobile SDRAM Controller (64 MB): BT_EROM / BT_ERAM / BT_EFG / BT_ESPR
    // ------------------------------------------------------------------
    wire        sd_init_done;
    wire        sd_io_we_any = fg_ddr_clear_active ? (|fg_ddr_clear_we) : (|rom_ddr_we);
    reg         sd_io_busy = 1'b0;
    wire        sd_io_ack;
    wire [15:0] dram_dq_out;
    wire        dram_dq_oe;
    reg  [15:0] dram_dq_in;
    always @(posedge clk_sys) dram_dq_in <= dram_dq;
    assign dram_dq = dram_dq_oe ? dram_dq_out : 16'hZZZZ;

    reg [15:0] dq_fall, dq_half;
    always @(negedge clk_sys) dq_fall <= dram_dq;
    always @(posedge clk_sys) dq_half <= dq_fall;

    // The loader enforces contiguous aligned halfwords. Buffer the first
    // and commit both together. Retain payload and mask across refresh.
    reg [15:0] low_word;
    reg [25:0] io_addr_q;
    reg [31:0] io_data_q;
    reg [3:0] io_mask_q;
    reg io_pending = 0;
    reg [31:0] loaded_vector = 0;
    // Rotate-add each normalized 32-bit loader word in address order.
    reg [31:0] load_sum = 0;
    wire [31:0] load_prev = (rom_ddr_addr[25:2]==0) ? 32'd0 : load_sum;
    always @(posedge clk_sys) begin
        if (!mem_rst_n) begin
            sd_io_busy <= 0;
            io_pending <= 0;
            loaded_vector <= 0;
        end else if (sd_io_we_any) begin
            sd_io_busy <= 1;
            if (fg_ddr_clear_active) begin
                io_pending <= 1;
                io_addr_q <= {6'b001010,fg_ddr_clear_addr[19:2],2'b00};
                io_mask_q <= fg_ddr_clear_we;
                io_data_q <= 0;
            end else if (!rom_ddr_addr[1]) begin
                low_word <= rom_data;
                io_pending <= 0;
            end else begin
                io_pending <= 1;
                io_addr_q <= {rom_ddr_addr[25:2],2'b00};
                io_mask_q <= 4'hf;
                io_data_q <= {rom_data,low_word};
                load_sum <= {load_prev[26:0],load_prev[31:27]} + {rom_data,low_word};
                if (rom_ddr_addr[25:2] == 24'h1fffff)
                    loaded_vector <= {rom_data,low_word};
            end
        end else if (sd_io_ack || !io_pending) begin
            sd_io_busy <= 0;
            io_pending <= 0;
        end
    end
    wire [22:0]      bt_eaddr;
    wire [4:0][22:0] bt_eaddr_cand;
    wire [4:0]       bt_eaddr_sel;
    wire [12:0]      bt_nvram_addr;
    wire [31:0]      bt_edata;
    wire [ 3:0]      bt_ewe;
    wire             bt_ewe_any, bt_erd;
    wire             bt_eram, bt_erom, bt_efg, bt_efg_rdy, bt_envram, bt_espr;
    wire [ 7:0]      bt_nvram_data;
    wire             bt_nvram_we;
    wire [17:0]      bt_esaddr;
    wire [63:0]      bt_esdata;
    wire             bt_eswr, bt_esrd;
    wire [63:0]      bt_esq, spr_raw;
    // MiSTer presents the even word in the upper half. Our x16 SDRAM streams low first.
    assign bt_esq = {spr_raw[31:0],spr_raw[63:32]};
    wire [31:0]      sd_cpu_rdata;
    wire             sd_cpu_ack, sd_spr_ack;
    wire [3:0][31:0] bt_edata_cand;
    wire [3:0]       bt_edata_sel;
    wire             bt_fast_we;
    wire [27:1]      bt_fast_addr;
    wire [63:0]      bt_fast_data;

    // SDRAM address mapping (per MEMORY_PLAN.md, 4-byte aligned for 32b CPU, 8-byte aligned for 64b SPR)
    wire [25:0] bt_sd_addr = (bt_erom && !bt_efg) ? {3'b000, bt_eaddr[22:2], 2'b00} :
                             (bt_eram && !bt_efg) ? {5'b00100, bt_eaddr[20:2], 2'b00} :
                             bt_efg  ? {6'b001010, bt_eaddr[19:2], 2'b00} :
                                       {5'b00110, bt_eaddr[20:2], 2'b00};

    wire bt_sd_req = (bt_erom && bt_erd && !bt_ewe_any) ||
                     ((bt_eram || bt_efg || bt_espr) && (bt_erd || bt_ewe_any));

     // The CPU samples ready only on enabled phases. Retain a completion
    // until its strobe drops or the next address/direction is presented.
    reg cpu_pending = 0, cpu_done = 0;
    reg [25:0] req_addr;
    reg req_we;
    reg [31:0] req_data;
    reg [3:0] req_mask;
    // ESADDR is a row base. The original burst controller advances
    // through 128 64-bit words, with one ESTE per completed transfer.
    reg [6:0] spr_word = 0;
    reg spr_gap = 0;
    always @(posedge clk_sys) begin
        spr_gap <= sd_spr_ack;
        if (core_reset || !(bt_esrd || bt_eswr)) spr_word <= 0;
        else if (sd_spr_ack) spr_word <= spr_word + 1'b1;
    end
    // R25: foreground fast write beats (FG_FAST). fg_vram holds EFAST_WE high
    // until EFAST_DONE; latch each rising edge as one posted 64-bit SDRAM write.
    // Word W (lower address) is in EFAST_DATA[63:32]; the SDRAM streams low first.
    wire        sd_fg_ack;
    reg         fg_fast_pending = 0, fg_fast_done = 0, fg_fast_we_d = 0;
    reg  [25:0] fg_fast_addr_q;
    reg  [63:0] fg_fast_data_q;
    reg         fg_fast_dirty = 0;
    reg  [ 8:0] fg_fast_dirty_row;
    wire        fg_fast_nonzero = |{fg_fast_data_q[55:48], fg_fast_data_q[39:32],
                                    fg_fast_data_q[23:16], fg_fast_data_q[7:0]};
    always @(posedge clk_sys) begin
        fg_fast_we_d <= bt_fast_we;
        fg_fast_done <= 0;
        if (core_reset) begin
            fg_fast_pending <= 0;
        end else begin
            if (bt_fast_we && !fg_fast_we_d && !fg_fast_pending) begin
                fg_fast_pending <= 1;
                fg_fast_addr_q  <= {6'b001010, bt_fast_addr[19:2], 2'b00};
                fg_fast_data_q  <= {bt_fast_data[31:0], bt_fast_data[63:32]};
            end
            if (sd_fg_ack) begin
                fg_fast_pending <= 0;
                fg_fast_done    <= 1;
            end
        end
    end
    // Rows whose DDR-backed offscreen columns received non-zero data. Fast beats
    // report through the same port, one clock later if a CPU store reports too.
    wire cpu_fg_dirty = sd_cpu_ack && req_we && req_addr[25:20]==6'h0a && req_addr[10:9]==2'b01 &&
        ((req_mask[0] && |req_data[7:0]) || (req_mask[2] && |req_data[23:16]));
    always @(posedge clk_sys) begin
        if (core_reset) fg_fast_dirty <= 0;
        else if (sd_fg_ack && fg_fast_nonzero && fg_fast_addr_q[10:9]==2'b01) begin
            fg_fast_dirty <= 1;
            fg_fast_dirty_row <= fg_fast_addr_q[19:11];
        end else if (!cpu_fg_dirty) fg_fast_dirty <= 0;
    end
    wire       bt_fg_dirty = cpu_fg_dirty || fg_fast_dirty;
    wire [8:0] bt_fg_dirty_addr = cpu_fg_dirty ? req_addr[19:11] : fg_fast_dirty_row;
    wire match_req = (bt_sd_addr == req_addr) && (bt_ewe_any == req_we);
    wire cpu_complete = (cpu_done || sd_cpu_ack) && match_req;
    wire defer_cpu_write = bt_ewe_any && (|bt_eaddr_sel[4:3]) && !ce_r_cpu;
    // R26: sprite-to-foreground writes and foreground hole copies (EADDR_SELECT[2:0]) share
    // this port with the CPU. Such a request counts as complete only if it is exactly the one
    // launched (same address, direction, data and byte mask). Before R26 a back-to-back write
    // to the same word with other byte lanes was skipped, and SRDY could report a request done
    // on the acknowledge of the CPU access before it, so the request was never issued.
    wire ext_now  = |bt_eaddr_sel[2:0];
    // R32: only used with ext_now, when the CPU bus cannot be the source.
    wire [31:0] bt_edata_ext; wire [3:0] bt_ewe_ext;
    wire ext_same = match_req && (!req_we || (req_data == bt_edata_ext && req_mask == bt_ewe_ext));
    wire ext_complete = (cpu_done || sd_cpu_ack) && ext_same;
    wire ext_unlaunched = ext_now && bt_sd_req && !(ext_same && (cpu_pending || cpu_done || sd_cpu_ack));
    // During a read-modify-write, DATA_OLD is captured on CE_F after WE asserts.
    // Keep ERDY low until the next R-phase samples the merged data. DMA has its own timing.
    wire launch_cpu = bt_sd_req && !cpu_pending && !(ext_now ? ext_complete : cpu_complete) &&
                      !defer_cpu_write;   // R33: no core_reset term. The latch below has its own, and everything else fed by this is in reset too
    reg vector_seen=0, vector_good=0, code_seen=0, ram_seen=0;
    always @(posedge clk_sys) begin
        if (core_reset) begin
            cpu_pending <= 0;
            cpu_done <= 0;
            vector_seen <= 0; vector_good <= 0; code_seen <= 0; ram_seen <= 0;
        end else begin
            if (launch_cpu) begin
                req_addr <= bt_sd_addr;
                req_we <= bt_ewe_any; req_data <= bt_edata; req_mask <= bt_ewe;
                cpu_pending <= 1;
            end
            if (!bt_sd_req || !match_req) cpu_done <= 0;
            if (sd_cpu_ack) begin
                cpu_pending <= 0;
                cpu_done <= bt_sd_req && match_req;
                if (!req_we && req_addr == 26'h7ffffc) begin
                    vector_seen <= 1;
                    vector_good <= sd_cpu_rdata == 32'hffd48182;
                end
                if (!req_we && req_addr == 26'h7a9030) code_seen <= 1;
                if (req_addr[25:21] == 5'b00100) ram_seen <= 1;
            end
        end
    end
    // Read real ROM data through the CPU port before letting the CPU run.
    // Each candidate must pass all three addresses twice. Never substitute
    // the expected values for the CPU's memory data.
    reg [2:0] tap = 0;
    reg [2:0] probe = 0;
    reg cal_ok = 0;
    reg [31:0] sampled_vector = 0;
    wire probing = !trained && fg_ddr_ready && sd_init_done && rom_ready && !rom_downloading;
    reg checking = 0;
    reg [20:0] check_index = 0;
    reg [31:0] read_sum = 0, final_sum = 0;
    reg [2:0] first_candidate = 0;
    reg candidate_seen = 0;
    wire [31:0] sum_next = {read_sum[26:0],read_sum[31:27]} + sd_cpu_rdata;
    wire [25:0] probe_addr = checking ? {3'b000,check_index,2'b00} :
                             probe[1:0]==0 ? 26'h7ffffc :
                             probe[1:0]==1 ? 26'h7a9030 : 26'h000000;
    wire [31:0] probe_expected = probe[1:0]==0 ? 32'hffd48182 :
                                 probe[1:0]==1 ? 32'hc0005600 : 32'hfc000400;
    always @(posedge clk_sys) begin
        if (!mem_rst_n || rom_downloading || !rom_ready || !fg_ddr_ready) begin
            trained <= 0; tap <= 0; probe <= 0; cal_ok <= 0;
            checking <= 0; check_index <= 0; read_sum <= 0; final_sum <= 0;
            first_candidate <= 0; candidate_seen <= 0;
        end else if (probing && sd_cpu_ack && checking) begin
            read_sum <= sum_next;
            check_index <= check_index + 1'b1;
            if (&check_index) begin
                final_sum <= sum_next;
                checking <= 0;
                if (sum_next==load_sum) begin
                    cal_ok <= 1; trained <= 1;
                end else begin
                    probe <= 0;
                    if (tap==5) begin trained<=1; tap<=first_candidate; end
                    else tap<=tap+1'b1;
                end
            end
        end else if (probing && sd_cpu_ack) begin
            if (probe==0 && tap==0) sampled_vector <= sd_cpu_rdata;
            if (sd_cpu_rdata != probe_expected) begin
                probe <= 0;
                if (tap==5) begin tap <= first_candidate; trained <= 1; end
                else tap <= tap + 1'b1;
            end else if (probe==6) begin
                if (!candidate_seen) first_candidate <= tap;
                candidate_seen <= 1; checking <= 1; check_index <= 0; read_sum <= 0;
            end
            else if (probe==2) probe <= 4;
            else probe <= probe + 1'b1;
        end
    end
    bt_pocket_sdram u_sdram (
        .clk         ( clk_sys ),
        .rst_n       ( mem_rst_n ),
        .init_done   ( sd_init_done ),
        .io_req      ( io_pending && !sd_io_ack ),
        .io_we       ( 1'b1 ),
        .io_addr     ( io_addr_q ),
        .io_wdata    ( io_data_q ),
        .io_be       ( io_mask_q ),
        .io_ack      ( sd_io_ack ),
        .cpu_req     ( (probing || cpu_pending) && !sd_cpu_ack ),
        .cpu_we      ( !probing && req_we ),
        .cpu_addr    ( probing ? probe_addr : req_addr ),
        .cpu_wdata   ( req_data ),
        .cpu_be      ( req_mask ),
        .cpu_rdata   ( sd_cpu_rdata ),
        .cpu_ack     ( sd_cpu_ack ),
        .spr_req     ( (bt_esrd | bt_eswr) && !spr_gap && !core_reset ),
        .spr_we      ( bt_eswr ),
        .spr_addr    ( {6'b001100, bt_esaddr[17:9], 1'b0, spr_word, 3'b000} ),
        .spr_wdata   ( {bt_esdata[31:0],bt_esdata[63:32]} ),
        .spr_rdata   ( spr_raw ),
        .spr_ack     ( sd_spr_ack ),
        .fg_req      ( fg_fast_pending && !sd_fg_ack ),
        .fg_addr     ( fg_fast_addr_q ),
        .fg_wdata    ( fg_fast_data_q ),
        .fg_ack      ( sd_fg_ack ),
        .dram_a      ( dram_a ),
        .dram_ba     ( dram_ba ),
        .dram_dq_in  ( dram_dq_in ),
        .dram_dq_half( dq_half ),
        .read_tap    ( tap ),
        .dram_dq_out ( dram_dq_out ),
        .dram_dq_oe  ( dram_dq_oe ),
        .dram_dqm    ( dram_dqm ),
        .dram_cke    ( dram_cke ),
        .dram_ras_n  ( dram_ras_n ),
        .dram_cas_n  ( dram_cas_n ),
        .dram_we_n   ( dram_we_n )
    );

    // ------------------------------------------------------------------
    // 2. PSRAM0 (CRAM0): BSMT2000 Sample ROM (2 MB)
    // ------------------------------------------------------------------
    wire [20:0] bsmt_rom_a;
    wire [ 7:0] bsmt_rom_di;
    wire        bsmt_rom_rd;
    wire        cram0_wr_ack, cram0_rd_ack;
    reg         cram0_wr_busy = 1'b0;
    wire [15:0] cram0_dq_out;
    wire        cram0_dq_oe;
    assign cram0_dq = cram0_dq_oe ? cram0_dq_out : 16'hZZZZ;

    always @(posedge clk_sys) begin
        if (!mem_rst_n)        cram0_wr_busy <= 1'b0;
        else if (rom_sample_we) cram0_wr_busy <= 1'b1;
        else if (cram0_wr_ack) cram0_wr_busy <= 1'b0;
    end

    bt_pocket_psram_rom u_psram0_bsmt (
        .clk         ( clk_sys ),
        .rst_n       ( mem_rst_n ),
        .wr_req      ( rom_sample_we | cram0_wr_busy ),
        .wr_addr     ( rom_sample_addr[20:0] ),
        .wr_data     ( rom_data ),
        .wr_ack      ( cram0_wr_ack ),
        .rd_req      ( rom_ready && !rom_downloading && bsmt_rom_rd ),
        .rd_addr     ( bsmt_rom_a ),
        .rd_data     ( bsmt_rom_di ),
        .rd_ack      ( cram0_rd_ack ),
        .cram_a      ( cram0_a ),
        .cram_dq_in  ( cram0_dq ),
        .cram_dq_out ( cram0_dq_out ),
        .cram_dq_oe  ( cram0_dq_oe ),
        .cram_clk    ( cram0_clk ),
        .cram_adv_n  ( cram0_adv_n ),
        .cram_cre    ( cram0_cre ),
        .cram_ce0_n  ( cram0_ce0_n ),
        .cram_ce1_n  ( cram0_ce1_n ),
        .cram_oe_n   ( cram0_oe_n ),
        .cram_we_n   ( cram0_we_n ),
        .cram_ub_n   ( cram0_ub_n ),
        .cram_lb_n   ( cram0_lb_n )
    );

    // ------------------------------------------------------------------
    // R7 dedicated SRAM for all four background banks. Park CRAM1.
    assign cram1_dq=16'hzzzz;
    assign cram1_a=6'd0;
    assign {cram1_clk,cram1_cre}=2'b00;
    assign {cram1_adv_n,cram1_ce0_n,cram1_ce1_n,cram1_oe_n,cram1_we_n,cram1_ub_n,cram1_lb_n}=7'h7f;
    wire [15:0] sram_out;
    wire sram_drive;
    assign sram_dq=sram_drive ? sram_out : 16'hzzzz;
    wire [ 3:0]       bg_psram_req;
    wire [ 3:0]       bg_psram_we;
    wire [ 3:0][14:0] bg_psram_addr;
    wire [ 3:0][15:0] bg_psram_wdata;
    wire [ 3:0][ 1:0] bg_psram_be;
    wire [ 3:0][15:0] bg_psram_rdata;
    wire [ 3:0]       bg_psram_ack;

    bt_pocket_sram_bg u_sram_bg (
        .clk         ( clk_sys ),
        .rst_n       ( mem_rst_n ),
        .req         ( bg_psram_req ),
        .we          ( bg_psram_we ),
        .addr        ( bg_psram_addr ),
        .wdata       ( bg_psram_wdata ),
        .be          ( bg_psram_be ),
        .rdata       ( bg_psram_rdata ),
        .ack         ( bg_psram_ack ),
        .a(sram_a), .dq_in(sram_dq), .dq_out(sram_out), .drive(sram_drive),
        .oe_n(sram_oe_n), .we_n(sram_we_n), .ub_n(sram_ub_n), .lb_n(sram_lb_n)
    );

    // ------------------------------------------------------------------
    // NVRAM
    // ------------------------------------------------------------------
    wire [7:0] nvram_q;
    wire       nvram_ready;
    // Loaded from data slot 2 (ioctl index 1) at boot; the Pocket reads it back on quit.
    bt_nvram_pocket #(.INDEX(16'd1)) u_nvram (
        .clk            ( clk_sys ),
        .new_game       ( rom_downloading ),
        .cpu_addr       ( bt_nvram_addr ),
        .cpu_data       ( bt_nvram_data ),
        .cpu_we         ( bt_nvram_we && ce_r_cpu ),
        .cpu_q          ( nvram_q ),
        .cpu_ready      ( nvram_ready ),
        .ioctl_download ( ioctl_download ),
        .ioctl_wr       ( ioctl_wr ),
        .ioctl_index    ( ioctl_index ),
        .ioctl_addr     ( ioctl_addr ),
        .ioctl_dout     ( ioctl_dout ),
        .clk_br         ( clk_74a ),
        .br_rd          ( bridge_rd ),
        .br_word        ( bridge_addr[12:2] ),
        .br_q           ( nv_br_q )
    );

    // ------------------------------------------------------------------
    // Battletoads Arcade Core
    // ------------------------------------------------------------------
    wire [ 7:0] bt_r, bt_g, bt_b;
    wire        bt_hs_n, bt_vs_n, bt_hbl_n, bt_vbl_n;
    assign      pause_vbl_n = bt_vbl_n;
    wire [15:0] audio_l, audio_r;

    BT #(.DISPLAY_SERVICE_PAUSE(1), .FG_FAST(1)) u_bt (
        .CLK              ( clk_sys ),
        .CLK2X            ( clk_sys ),
        .RST_N            ( ~core_reset ),
        .EN               ( 1'b1 ),
        .CE_F             ( ce_f_cpu ),
        .CE_R             ( ce_r_cpu ),
        .VCE_R            ( vce_r ),
        .SCE_F            ( sce_f ),
        .SCE_R            ( sce_r ),
        .SERVICE          ( ~status[32] ),
        .EADDR            ( bt_eaddr ),
        .EADDR_CANDIDATES ( bt_eaddr_cand ),
        .EADDR_SELECT     ( bt_eaddr_sel ),
        .NVRAM_ADDR       ( bt_nvram_addr ),
        .EDATA            ( bt_edata ),
        .EDATA_EXT        ( bt_edata_ext ),
        .EWE_EXT          ( bt_ewe_ext ),
        .EWE              ( bt_ewe ),
        .EWE_ANY          ( bt_ewe_any ),
        .ERD              ( bt_erd ),
        .EQ               ( bt_envram ? {24'd0, nvram_q} : sd_cpu_rdata ),
        .FG_DDR_Q         ( sd_cpu_rdata ),
        .fg_dirty(bt_fg_dirty),
        .fg_dirty_addr(bt_fg_dirty_addr),
        .NVRAM_Q          ( {24'd0, nvram_q} ),
        .ERAM             ( bt_eram ),
        .EROM             ( bt_erom ),
        .EFG              ( bt_efg ),
        .EFG_RDY          ( bt_efg_rdy ),
        .ENVRAM           ( bt_envram ),
        .NVRAM_DATA       ( bt_nvram_data ),
        .NVRAM_WE         ( bt_nvram_we ),
        .ESPR             ( bt_espr ),
        .ERDY             ( bt_envram ? nvram_ready : (bt_sd_req ? cpu_complete : !cpu_pending) ),
        .ESADDR           ( bt_esaddr ),
        .ESDATA           ( bt_esdata ),
        .ESWR             ( bt_eswr ),
        .ESRD             ( bt_esrd ),
        .ESQ              ( bt_esq ),
        .ESTE             ( sd_spr_ack ),
        .SRDY             ( !(bt_esrd || bt_eswr) && !launch_cpu && (!cpu_pending || sd_cpu_ack) && !ext_unlaunched ),
        .EXT_ACCEPT       ( launch_cpu && bt_eaddr_sel[0] ),
        .BSMT_ROM_A       ( bsmt_rom_a ),
        .BSMT_ROM_DI      ( bsmt_rom_di ),
        .BSMT_ROM_RD      ( bsmt_rom_rd ), .sound_debug(),
        .AUDIO_ROM_A      ( rom_audio_addr ),
        .AUDIO_ROM_D      ( rom_data ),
        .AUDIO_ROM_WR     ( rom_audio_we ),
        .BSMT_PROG_WR     ( rom_bsmt_we ),
        .SW1              ( dips_sw1 ),
        .P1               ( p1 ),
        .P2               ( p2 ),
        .P3               ( p3 ),
        .R                ( bt_r ),
        .G                ( bt_g ),
        .B                ( bt_b ),
        .HS_N             ( bt_hs_n ),
        .VS_N             ( bt_vs_n ),
        .HBL_N            ( bt_hbl_n ),
        .VBL_N            ( bt_vbl_n ),
        .SL               ( audio_l ),
        .SR               ( audio_r ),
        .BG_EN            ( 3'b111 ),
        .GRID_EN          ( 3'b000 ),
        .EDATA_CANDIDATES ( bt_edata_cand ),
        .EDATA_SELECT     ( bt_edata_sel ),
        .PAUSE_REQUEST    ( pause_cpu ),
        .CPU_HALTED       ( cpu_halted ),
        .RAW_CE_F         ( ce_f ),
        .RAW_CE_R         ( ce_r ),
        .PAUSE_READY      ( cpu_pause_ready ),
        .EFAST_WE         ( bt_fast_we ),
        .EFAST_ADDR       ( bt_fast_addr ),
        .EFAST_DATA       ( bt_fast_data ),
        .EFAST_DONE       ( fg_fast_done ),
        .BG_PSRAM_REQ     ( bg_psram_req ),
        .BG_PSRAM_WE      ( bg_psram_we ),
        .BG_PSRAM_ADDR    ( bg_psram_addr ),
        .BG_PSRAM_WDATA   ( bg_psram_wdata ),
        .BG_PSRAM_BE      ( bg_psram_be ),
        .BG_PSRAM_RDATA   ( bg_psram_rdata ),
        .BG_PSRAM_ACK     ( bg_psram_ack )
    );

    // ------------------------------------------------------------------
    // Native Video Output (512x224 -> Pocket scaler via video.json), R21 release:
    // no debug overlay. Until the game drives sync, a black 512x224 raster keeps
    // the Pocket's video locked. HS/VS are single-cycle pulses.
    // ------------------------------------------------------------------
    reg [1:0] bt_hs_sync = 2'b11;
    reg       bt_hs_seen = 1'b0;
    always @(posedge clk_sys) begin
        if (!sys_rst_n) begin
            bt_hs_sync <= 2'b11;
            bt_hs_seen <= 1'b0;
        end else begin
            bt_hs_sync <= {bt_hs_sync[0], bt_hs_n};
            if (bt_hs_sync[1] != bt_hs_sync[0]) bt_hs_seen <= 1'b1;
        end
    end

    // Fallback 512x224 timing generator (640 x 262 @ 10 MHz ~ 59.6 Hz)
    reg [9:0] fb_x = 10'd0;
    reg [8:0] fb_y = 9'd0;
    always @(posedge clk_vid) begin
        if (fb_x == 10'd639) begin
            fb_x <= 10'd0;
            fb_y <= (fb_y == 9'd261) ? 9'd0 : fb_y + 9'd1;
        end else begin
            fb_x <= fb_x + 10'd1;
        end
    end
    wire fb_de = (fb_x < 10'd512) && (fb_y < 9'd224);
    wire fb_hs = (fb_x == 10'd520);
    wire fb_vs = (fb_y == 9'd230) && (fb_x == 10'd512);

    // Sample BT syncs cleanly in clk_vid domain as single-cycle pulses
    reg bt_hs_d = 1'b0, bt_vs_d = 1'b0;
    always @(posedge clk_vid) begin
        bt_hs_d <= ~bt_hs_n;
        bt_vs_d <= ~bt_vs_n;
    end
    wire bt_hs_pulse = (~bt_hs_n) & ~bt_hs_d;
    wire bt_vs_pulse = (~bt_vs_n) & ~bt_vs_d;
    wire bt_de       = bt_hbl_n & bt_vbl_n;

    // Registered output stage in clk_vid (the earlier test build used to provide this register).
    reg  [1:0] fb_sel_s = 2'b11;
    always @(posedge clk_vid) fb_sel_s <= {fb_sel_s[0], core_reset || !bt_hs_seen};
    wire use_fallback = fb_sel_s[1];
    reg [23:0] vid_rgb = 24'd0;
    reg vid_de = 1'b0, vid_hs = 1'b0, vid_vs = 1'b0;
    always @(posedge clk_vid) begin
        vid_de  <= use_fallback ? fb_de : bt_de;
        vid_hs  <= use_fallback ? fb_hs : bt_hs_pulse;
        vid_vs  <= use_fallback ? fb_vs : bt_vs_pulse;
        vid_rgb <= (!use_fallback && bt_de) ? {bt_r, bt_g, bt_b} : 24'd0;
    end
    assign video_rgb_clock    = clk_vid;
    assign video_rgb_clock_90 = clk_vid_90;
    assign video_rgb  = vid_rgb;
    assign video_de   = vid_de;
    assign video_skip = 1'b0;
    assign video_hs   = vid_hs;
    assign video_vs   = vid_vs;

    // ------------------------------------------------------------------
    // Stereo Mix (menu): blend each channel toward the other, as MiSTer's AUDIO_MIX.
    //   0 none, 1 25%, 2 50%, 3 100% (mono)
    // ------------------------------------------------------------------
    reg [1:0] mix_s = 2'd0;
    reg [15:0] mix_l = 16'd0, mix_r = 16'd0;
    wire signed [16:0] sl = {audio_l[15], audio_l};
    wire signed [16:0] sr = {audio_r[15], audio_r};
    wire signed [16:0] mono = (sl + sr) >>> 1;
    wire signed [16:0] l25 = sl - (sl >>> 3) + (sr >>> 3), r25 = sr - (sr >>> 3) + (sl >>> 3);
    wire signed [16:0] l50 = sl - (sl >>> 2) + (sr >>> 2), r50 = sr - (sr >>> 2) + (sl >>> 2);
    always @(posedge clk_sys) begin
        mix_s <= status[20:19];
        case (mix_s)
            2'd0:    begin mix_l <= audio_l;    mix_r <= audio_r;    end
            2'd1:    begin mix_l <= l25[15:0];  mix_r <= r25[15:0];  end
            2'd2:    begin mix_l <= l50[15:0];  mix_r <= r50[15:0];  end
            default: begin mix_l <= mono[15:0]; mix_r <= mono[15:0]; end
        endcase
    end

    // I2S Audio (48 kHz)
    // ------------------------------------------------------------------
    bt_sound_i2s #(.CLK_HZ(80000000), .FS_HZ(48000)) u_i2s (
        .clk        ( clk_sys ),
        .rst_n      ( sys_rst_n ),
        .left       ( mix_l ),
        .right      ( mix_r ),
        .audio_mclk ( audio_mclk ),
        .audio_lrck ( audio_lrck ),
        .audio_dac  ( audio_dac )
    );

endmodule

`default_nettype wire













