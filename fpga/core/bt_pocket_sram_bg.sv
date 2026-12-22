// R7: 4 x 32K halfwords in the Pocket's dedicated asynchronous SRAM.
// 80 MHz. Read for six clocks, write with two setup, five active and one hold.
// One idle bus cycle between reads and writes. Separate 17-bit address bus.
module bt_pocket_sram_bg (
    input  wire        clk,
    input  wire        rst_n,

    // 4 banks (0=BG0_0, 1=BG0_1, 2=BG1_0, 3=BG1_1), each 32K x 16-bit (addr[14:0])
    input  wire [ 3:0]        req,
    input  wire [ 3:0]        we,
    input  wire [ 3:0][14:0]  addr,
    input  wire [ 3:0][15:0]  wdata,
    input  wire [ 3:0][ 1:0]  be,      // active-high byte enables
    output reg  [ 3:0][15:0]  rdata,
    output reg  [ 3:0]        ack,

    output reg [16:0] a,
    input wire [15:0] dq_in,
    output reg [15:0] dq_out,
    output reg drive, oe_n, we_n, ub_n, lb_n
);
    typedef enum logic [2:0] {IDLE, READ_DATA, SETUP, WRITE_DATA, HOLD_DATA} state_t;
    state_t state;
    reg [1:0] cur_bank, rr_ptr;
    reg [2:0] timer;
    // Round-robin bank pick
    reg        any_req;
    reg [1:0]  pick_bank;
    always_comb begin
        any_req   = 1'b0;
        pick_bank = rr_ptr;
        for (int i = 0; i < 4; i++) begin
            logic [1:0] idx;
            idx = rr_ptr + i[1:0];
            if (!any_req && req[idx] && !ack[idx]) begin
                any_req   = 1'b1;
                pick_bank = idx;
            end
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state<=IDLE; rr_ptr<=0; cur_bank<=0; timer<=0;
            ack<=0; rdata<='0; a<=0; dq_out<=0; drive<=0;
            oe_n<=1; we_n<=1; ub_n<=1; lb_n<=1;
        end else begin
            ack<=0;
            case(state)
                IDLE: if(any_req) begin
                    cur_bank<=pick_bank; rr_ptr<=pick_bank+2'd1;
                    a<={pick_bank,addr[pick_bank]};
                    dq_out<=wdata[pick_bank];
                    oe_n<=we[pick_bank];
                    {ub_n,lb_n}<=we[pick_bank] ? ~be[pick_bank] : 2'b00;
                    timer<=we[pick_bank] ? 3'd1 : 3'd5;
                    state<=we[pick_bank] ? SETUP : READ_DATA;
                end
                READ_DATA: if(timer!=0) timer<=timer-1'b1;
                else begin
                    rdata[cur_bank]<=dq_in; ack[cur_bank]<=1;
                    oe_n<=1; ub_n<=1; lb_n<=1; state<=IDLE;
                end
                // R33: drive one clock later. The SRAM may take 20 ns to release the bus after a read.
                SETUP: if(timer!=0) begin drive<=1; timer<=timer-1'b1; end
                else begin we_n<=0; timer<=4; state<=WRITE_DATA; end
                WRITE_DATA: if(timer!=0) timer<=timer-1'b1;
                else begin we_n<=1; state<=HOLD_DATA; end
                HOLD_DATA: begin
                    drive<=0; ub_n<=1; lb_n<=1; ack[cur_bank]<=1; state<=IDLE;
                end
                default: begin
                    drive<=0; oe_n<=1; we_n<=1; ub_n<=1; lb_n<=1; state<=IDLE;
                end
            endcase
        end
    end
endmodule
