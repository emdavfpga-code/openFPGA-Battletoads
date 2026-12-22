// bt_pocket_psram_rom.sv ? CellularRAM (CRAM0) controller for BSMT2000 Sample ROM (2 MB)
// Part: AS1C8M16PL-70BIN (two 8 MB dies; we use CE0# ONLY and never assert CE1# low).
//
// Async read/write mode (CRE=0, no 0x3FFFFF config alias risk):
//   - Load writes 16-bit words during APF ROM download (slot 1).
//   - BSMT2000 reads 8-bit bytes at ~6 MHz (SCE_R) with zero contention on SDRAM.

`default_nettype none

module bt_pocket_psram_rom #(
    parameter int READ_WAIT_CYCLES  = 6, // >= 70 ns @ 80 MHz = 6 cycles
    parameter int WRITE_WAIT_CYCLES = 6  // >= 70 ns @ 80 MHz = 6 cycles
) (
    input  wire        clk,
    input  wire        rst_n,

    // ROM download write port (16-bit)
    input  wire        wr_req,
    input  wire [20:0] wr_addr,     // byte address (2 MB = 21 bits; uses [20:1] halfword)
    input  wire [15:0] wr_data,
    output reg         wr_ack,

    // BSMT2000 read port (8-bit)
    input  wire        rd_req,
    input  wire [20:0] rd_addr,     // byte address
    output reg  [ 7:0] rd_data,
    output reg         rd_ack,

    // Physical CRAM0 pins
    output reg  [21:16] cram_a,
    input  wire [15:0]  cram_dq_in,
    output reg  [15:0]  cram_dq_out,
    output reg          cram_dq_oe,
    output wire         cram_clk,
    output reg          cram_adv_n,
    output wire         cram_cre,
    output reg          cram_ce0_n,
    output wire         cram_ce1_n,
    output reg          cram_oe_n,
    output reg          cram_we_n,
    output reg          cram_ub_n,
    output reg          cram_lb_n
);
    // Async mode: keep clk low, CRE low, CE1# high (single die 0 only)
    assign cram_clk   = 1'b0;
    assign cram_cre   = 1'b0;
    assign cram_ce1_n = 1'b1;

    typedef enum logic [2:0] {
        ST_IDLE,
        ST_WR_ADDR, ST_WR_HOLD, ST_WR_END,
        ST_WR_PULSE,
        ST_RD_ADDR, ST_RD_HOLD,
        ST_RD_WAIT
    } state_t;

    state_t state;
    reg [3:0]  timer;
    reg        rd_byte_sel;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state       <= ST_IDLE;
            timer       <= 4'd0;
            rd_byte_sel <= 1'b0;
            wr_ack      <= 1'b0;
            rd_ack      <= 1'b0;
            rd_data     <= 8'd0;
            cram_a      <= 6'd0;
            cram_dq_out <= 16'd0;
            cram_dq_oe  <= 1'b0;
            cram_adv_n  <= 1'b1;
            cram_ce0_n  <= 1'b1;
            cram_oe_n   <= 1'b1;
            cram_we_n   <= 1'b1;
            cram_ub_n   <= 1'b1;
            cram_lb_n   <= 1'b1;
        end else begin
            wr_ack <= 1'b0;
            rd_ack <= 1'b0;

            case (state)
                ST_IDLE: begin
                    cram_ce0_n <= 1'b1;
                    cram_oe_n  <= 1'b1;
                    cram_we_n  <= 1'b1;
                    cram_adv_n <= 1'b1;
                    cram_dq_oe <= 1'b0;
                    cram_ub_n  <= 1'b1;
                    cram_lb_n  <= 1'b1;

                    if (wr_req && !wr_ack) begin
                        // Present 22-bit halfword address (A[21:16] on cram_a, A[15:0] on cram_dq)
                        cram_a      <= {2'b00, wr_addr[20:17]};
                        cram_dq_out <= wr_addr[16:1];
                        cram_dq_oe  <= 1'b1;
                        cram_ce0_n  <= 1'b0;
                        cram_adv_n  <= 1'b0;
                        cram_ub_n   <= 1'b0;
                        cram_lb_n   <= 1'b0;
                        state       <= ST_WR_ADDR;
                    end else if (rd_req && !rd_ack) begin
                        cram_a      <= {2'b00, rd_addr[20:17]};
                        cram_dq_out <= rd_addr[16:1];
                        cram_dq_oe  <= 1'b1;
                        cram_ce0_n  <= 1'b0;
                        cram_adv_n  <= 1'b0;
                        cram_ub_n   <= 1'b0;
                        cram_lb_n   <= 1'b0;
                        rd_byte_sel <= rd_addr[0];
                        state       <= ST_RD_ADDR;
                    end
                end

                ST_WR_ADDR: begin
                    // Latch address with ADV# rising, then drive write data
                    cram_adv_n  <= 1'b1;
                    state <= ST_WR_HOLD;
                end
                ST_WR_HOLD: begin
                    cram_dq_out <= wr_data;
                    cram_we_n   <= 1'b0;
                    timer       <= WRITE_WAIT_CYCLES[3:0];
                    state       <= ST_WR_PULSE;
                end

                ST_WR_PULSE: begin
                    if (timer == 4'd0) begin
                        cram_we_n  <= 1'b1;
                        cram_ce0_n <= 1'b1;
                        state <= ST_WR_END;


                    end else begin
                        timer <= timer - 4'd1;
                    end
                end

                ST_WR_END: begin
                    cram_dq_oe<=0; wr_ack<=1; state<=ST_IDLE;
                end
                ST_RD_ADDR: begin
                    cram_adv_n <= 1;
                    state <= ST_RD_HOLD;
                end
                ST_RD_HOLD: begin
                    cram_adv_n <= 1'b1;
                    cram_dq_oe <= 1'b0;
                    cram_oe_n  <= 1'b0;
                    timer      <= READ_WAIT_CYCLES[3:0];
                    state      <= ST_RD_WAIT;
                end

                ST_RD_WAIT: begin
                    if (timer == 4'd0) begin
                        rd_data    <= rd_byte_sel ? cram_dq_in[15:8] : cram_dq_in[7:0];
                        cram_oe_n  <= 1'b1;
                        cram_ce0_n <= 1'b1;
                        rd_ack     <= 1'b1; state <= ST_IDLE;

                    end else begin
                        timer <= timer - 4'd1;
                    end
                end

                default: state <= ST_IDLE;
            endcase
        end
    end
endmodule

`default_nettype wire


