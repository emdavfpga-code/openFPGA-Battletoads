// bg_vram_pocket.sv ? Off-chip CRAM1-backed BG_VRAM drop-in for Analogue Pocket.
// Replaces each 64Kx8 M10K bank (4x = 208 M10K saved) with a 256-byte MLAB row cache
// backed by the shared SRAM arbiter (CRAM1, 256 KB used of 16 MB).

`default_nettype none

module bt_bg_vram_adapter #(parameter MEM_SCROLL_ADDER = 0) (
    input  wire        CLK,
    input wire CAPTURE_R, input wire CPU_CLK,
    input  wire        RST_N,

    input  wire [15:0] A,
    input  wire [14:0] CPU_A,
    input  wire [15:0] D,
    output reg  [15:0] Q,
    input  wire        RAS_N,
    input  wire [ 1:0] CAS_N,
    input  wire        WE_N,
    input  wire        OE_N,
    input  wire        TRANSFER,
    output wire        RDY,

    input  wire        SC,
    input  wire        SE_N,
    output reg  [ 7:0] SQ,

    output reg         GRID,
    output reg         SQ_NZ,
    output reg         SQ_HIGH,
    input  wire [15:0] SCROLL_BASE,
    input  wire [15:0] SCROLL_OFFSET,
    input  wire        SCROLL_TRANSFER,

    // Shared CRAM1 arbiter interface (bt_pocket_psram_bg)
    output reg         psram_req,
    output reg         psram_we,
    output reg  [14:0] psram_addr,
    output reg  [15:0] psram_wdata,
    output reg  [ 1:0] psram_be,
    input  wire [15:0] psram_rdata,
    input  wire        psram_ack
);
    // Full 256-byte serial row cache (128 x 16-bit = 2,048 bits -> 1 M10K per bank, 0 FF spill!)
    (* ramstyle = "M10K" *) reg [15:0] row_cache [0:127];
    reg [15:0] row_cache_q; reg lane_q;
    reg [6:0] first_word;
    reg stale;
    wire row_cache_we;

    always @(posedge CLK) begin
        if (row_cache_we) row_cache[psram_addr[6:0]] <= psram_rdata;
        row_cache_q <= row_cache[scan_byte[7:1]]; lane_q <= scan_byte[0];
    end

    reg        we_d, oe_d, sc_d, xfer_d;
    reg [ 7:0] scan_byte;    // byte index 0..255 into current row
    reg [ 6:0] refill_idx;   // word index 0..127 during CRAM1 row refill
    reg        refilling;
    reg [14:0] refill_base;  // {row[7:0], 7'd0}
    reg        psram_is_cpu;
    reg        cpu_pending, await_data;
    reg        cpu_pend_we;
    reg [14:0] cpu_pend_addr;
    reg [15:0] cpu_pend_wdata;
    reg [ 1:0] cpu_pend_be;

    wire wr_edge   = !WE_N && we_d && OE_N && !RAS_N && !TRANSFER;
    wire rd_edge   = !OE_N && oe_d && WE_N && !RAS_N && !TRANSFER;
    assign RDY = !(cpu_pending || wr_edge || rd_edge);
    wire sc_edge   =  !SC && sc_d && !SE_N;
    wire xfer_edge = SCROLL_TRANSFER && !xfer_d;
    assign row_cache_we = psram_req && psram_ack && !psram_is_cpu && refilling && !xfer_edge && !stale;

    wire [7:0] row_d = MEM_SCROLL_ADDER ? (SCROLL_BASE[15:8] + SCROLL_OFFSET[15:8]) : A[15:8];
    wire [7:0] col_d = MEM_SCROLL_ADDER ? (SCROLL_BASE[ 7:0] + SCROLL_OFFSET[ 7:0]) : A[ 7:0];

    always @(posedge CLK or negedge RST_N) begin
        if (!RST_N) begin
            we_d           <= 1'b1;
            oe_d           <= 1'b1;
            sc_d           <= 1'b0;
            xfer_d         <= 1'b0;
            Q              <= 16'd0;
            stale <= 0; first_word <= 0;
            SQ             <= 8'd0;
            GRID           <= 1'b0;
            SQ_NZ          <= 1'b0;
            SQ_HIGH        <= 1'b0;
            scan_byte      <= 8'd0;
            refill_idx     <= 7'd0;
            refilling      <= 1'b0;
            refill_base    <= 15'd0;
            cpu_pending    <= 1'b0; await_data <= 0;
            psram_is_cpu   <= 1'b0;
            cpu_pend_we    <= 1'b0;
            cpu_pend_addr  <= 15'd0;
            cpu_pend_wdata <= 16'd0;
            cpu_pend_be    <= 2'b00;
            psram_req      <= 1'b0;
            psram_we       <= 1'b0;
            psram_addr     <= 15'd0;
            psram_wdata    <= 16'd0;
            psram_be       <= 2'b00;
        end else begin
            we_d   <= WE_N;
            oe_d   <= OE_N;
            sc_d   <= SC;
            xfer_d <= SCROLL_TRANSFER;

            // Present the first pair before SC. Advance on its trailing edge.
            begin
                reg [7:0] bval;
                bval = lane_q ? row_cache_q[15:8] : row_cache_q[7:0];
                SQ <= bval;
                SQ_NZ <= |bval;
                SQ_HIGH <= bval[7];
                GRID <= 0;
                if (sc_edge) scan_byte <= scan_byte + 8'd1;
            end
            // Capture CPU write/read edge even if a refill is currently in flight
            if (await_data && CAPTURE_R) begin
                cpu_pend_wdata <= D;
                await_data <= 0;
            end
            if (wr_edge) begin
                cpu_pending    <= 1'b1;
                cpu_pend_we    <= 1'b1;
                cpu_pend_addr  <= CPU_A;
                await_data <= 1;
                cpu_pend_be    <= ~CAS_N;

            end else if (rd_edge) begin
                cpu_pending    <= 1'b1;
                cpu_pend_we    <= 1'b0;
                cpu_pend_addr  <= CPU_A;
                cpu_pend_be    <= 2'b11;

            end

            // Trigger full 256-byte row refill on TRANSFER rising edge
            if (xfer_edge) begin
                refill_base <= {row_d, 7'd0};
                first_word <= col_d[7:1];
                stale <= psram_req && !psram_is_cpu && !psram_ack;
                scan_byte   <= col_d;
                refill_idx  <= 7'd0;
                refilling   <= 1'b1;
            end

            // Arbitrate local CPU access (higher priority) vs. row refill over CRAM1
            if (psram_req) begin
                if (psram_ack) begin
                    psram_req <= 1'b0;
                    if (psram_is_cpu) begin
                        if (!psram_we) Q <= psram_rdata;
                        if (!wr_edge && !rd_edge) begin
                            cpu_pending <= 1'b0;

                        end
                    end else if (stale || xfer_edge) begin
                        stale <= 0;
                    end else if (refilling) begin
                        if (refill_idx == 7'd127) begin
                            refilling  <= 1'b0;
                            refill_idx <= 7'd0;
                        end else begin
                            refill_idx <= refill_idx + 7'd1;
                        end
                    end
                end
            end else if (cpu_pending && !await_data && !psram_ack) begin
                psram_req    <= 1'b1;
                psram_is_cpu <= 1'b1;
                psram_we     <= cpu_pend_we;
                psram_addr   <= cpu_pend_addr;
                psram_wdata  <= cpu_pend_wdata;
                psram_be     <= cpu_pend_be;
            end else if (refilling && !psram_ack && !xfer_edge && !wr_edge && !rd_edge) begin
                psram_req    <= 1'b1;
                psram_is_cpu <= 1'b0;
                psram_we     <= 1'b0;
                psram_addr   <= {refill_base[14:7], (first_word + refill_idx)};
                psram_be     <= 2'b11;
            end
        end
    end
endmodule

`default_nettype wire


