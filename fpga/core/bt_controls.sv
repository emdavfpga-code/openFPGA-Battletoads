
// Two raster periods at 80 MHz. A held button generates one coin only.
// Keep a release interval between queued presses so the game sees both edges.
module bt_coin_pulse #(parameter integer PERIOD=2631680) (
    input wire clk, reset, button, output reg pulse
);
    localparam integer W=$clog2(PERIOD+1);
    reg [W-1:0] left;
    reg [2:0] queued;
    reg previous;
    wire tap=button && !previous;
    always @(posedge clk) begin
        previous <= button;
        if(reset) begin
            queued<=0; pulse<=0; left<=0; previous<=0;
        end else if(!pulse && left==0 && (tap || queued!=0)) begin
            pulse<=1;
            left<=W'(PERIOD-1);
            if(!tap) queued<=queued-1'b1;
        end else begin
            if(tap && !(&queued)) queued<=queued+1'b1;
            if(left!=0) left<=left-1'b1;
            else if(pulse) begin pulse<=0; left<=W'(PERIOD-1); end
        end
    end
endmodule

// CPU and blitter see writes immediately. Only scanout holds the control bits.
module bt_scan_control(
    input wire clk, reset, active, input wire [2:0] control,
    output reg [2:0] visible
);
    always @(posedge clk) begin
        if(reset) visible<=0;
        else if(!active) visible<=control;
    end
endmodule



// Pause starts and ends only at the start of vertical blanking. The game clears the visible
// foreground page just before it swaps pages early in blanking, so a CPU stopped at any other
// moment could freeze a picture with no sprites.
module bt_pause_gate(
    input wire clk, reset, vbl_n, want,
    output reg pause
);
    reg vbl_n_d;
    always @(posedge clk) begin
        vbl_n_d <= vbl_n;
        if(reset) begin pause<=0; vbl_n_d<=0; end
        else if(vbl_n_d && !vbl_n) pause<=want;
    end
endmodule

// The game rewrites the scroll and priority registers during the picture. Record the values
// each line used, and repeat them while the CPU is halted.
module bt_raster_hold(
    input wire clk, reset, vbl_n, raster_req, held,
    input wire [1:0] mode, input wire [15:0] scroll0, scroll1,
    output wire [1:0] mode_o, output reg [15:0] scroll0_o, scroll1_o
);
    (* ramstyle = "M10K, no_rw_check" *) reg [33:0] lines [0:255];
    reg [33:0] q;
    reg [7:0] line;
    reg [1:0] mode_held;
    reg req_d, vbl_n_d;
    wire start = raster_req && !req_d;
    always @(posedge clk) begin
        if(start && !held) lines[line] <= {mode,scroll0,scroll1};
        q <= lines[line];
    end
    always @(posedge clk) begin
        req_d <= raster_req; vbl_n_d <= vbl_n;
        {scroll0_o,scroll1_o} <= held ? q[31:0] : {scroll0,scroll1};
        if(reset) begin line<=0; mode_held<=0; req_d<=0; vbl_n_d<=0; end
        else begin
            if(!held) mode_held <= mode;
            else if(start) mode_held <= q[33:32];
            if(vbl_n_d && !vbl_n) line<=0;
            else if(start) line<=line+8'd1;
        end
    end
    assign mode_o = held ? mode_held : mode;
endmodule
