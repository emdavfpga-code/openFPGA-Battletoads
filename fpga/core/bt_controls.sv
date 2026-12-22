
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


