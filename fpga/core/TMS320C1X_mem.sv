module TMS320C1X_RAM (
	input          CLK,
	input  [ 7: 0] WADDR,
	input  [15: 0] DATA,
	input          WREN,
	input  [ 7: 0] RADDR,
	output [15: 0] Q
);

// synopsys translate_off
`define SIM
// synopsys translate_on
	
`ifdef SIM

	reg [15:0] MEM [256];
		
	always @(posedge CLK) begin
		if (WREN) MEM[WADDR] <= DATA;
	end
	
	assign Q = MEM[RADDR];

`else

	wire [15:0] sub_wire0;
		
	altdpram	altdpram_component (
				.data (DATA),
				.inclock (CLK),
				.outclock (CLK),
				.rdaddress (RADDR),
				.wraddress (WADDR),
				.wren (WREN),
				.q (sub_wire0),
				.aclr (1'b0),
				.byteena (1'b1),
				.inclocken (1'b1),
				.outclocken (1'b1),
				.rdaddressstall (1'b0),
				.rden (1'b1),
//				.sclr (1'b0),
				.wraddressstall (1'b0));
	defparam
		altdpram_component.indata_aclr = "OFF",
		altdpram_component.indata_reg = "INCLOCK",
		altdpram_component.intended_device_family = "Cyclone V",
		altdpram_component.lpm_type = "altdpram",
		altdpram_component.outdata_aclr = "OFF",
		altdpram_component.outdata_reg = "UNREGISTERED",
		altdpram_component.ram_block_type = "MLAB",
		altdpram_component.rdaddress_aclr = "OFF",
		altdpram_component.rdaddress_reg = "UNREGISTERED",
		altdpram_component.rdcontrol_aclr = "OFF",
		altdpram_component.rdcontrol_reg = "UNREGISTERED",
		altdpram_component.read_during_write_mode_mixed_ports = "CONSTRAINED_DONT_CARE",
		altdpram_component.width = 16,
		altdpram_component.widthad = 8,
		altdpram_component.width_byteena = 1,
		altdpram_component.wraddress_aclr = "OFF",
		altdpram_component.wraddress_reg = "INCLOCK",
		altdpram_component.wrcontrol_aclr = "OFF",
		altdpram_component.wrcontrol_reg = "INCLOCK";
		
	assign Q = sub_wire0;
	
`endif

endmodule 

// 4Kx16 BSMT2000 program memory, filled by the ROM loader while the sound
// board is in reset. Three 4Kx5 slices and one 4Kx1 slice use seven M10Ks.
// Registered read address, unregistered output. No initial contents.
module TMS320C1X_ROM (
	input          CLK,
	input  [11: 0] WADDR,
	input  [15: 0] DATA,
	input          WREN,
	input  [11: 0] ADDR,
	output [15: 0] Q
);
	genvar part;
	generate for (part=0; part<4; part=part+1) begin : limbs
		localparam integer K = part == 3 ? 1 : 5;
		BT_BSMT_PROG_SLICE #(.K(K)) prog (
			.CLK(CLK), .WADDR(WADDR), .DATA(DATA[part*5 +: K]), .WREN(WREN),
			.ADDR(ADDR), .Q(Q[part*5 +: K]));
	end endgenerate
endmodule

module BT_BSMT_PROG_SLICE #(parameter integer K = 5) (
	input          CLK,
	input  [11: 0] WADDR,
	input  [K-1:0] DATA,
	input          WREN,
	input  [11: 0] ADDR,
	output [K-1:0] Q
);
// synopsys translate_off
`define SIM
// synopsys translate_on
`ifdef SIM
	reg [K-1:0] MEM [4096];
	reg [K-1:0] Q_R;
	always @(posedge CLK) begin
		if (WREN) MEM[WADDR] <= DATA;
		Q_R <= MEM[ADDR];
	end
	assign Q = Q_R;
`else
	altsyncram ram (
		.clock0(CLK), .address_a(WADDR), .data_a(DATA), .wren_a(WREN), .address_b(ADDR), .q_b(Q),
		.q_a(), .data_b({K{1'b1}}), .wren_b(1'b0), .byteena_a(1'b1), .byteena_b(1'b1),
		.aclr0(1'b0), .aclr1(1'b0), .addressstall_a(1'b0), .addressstall_b(1'b0), .clock1(1'b1),
		.clocken0(1'b1), .clocken1(1'b1), .clocken2(1'b1), .clocken3(1'b1), .eccstatus(),
		.rden_a(1'b1), .rden_b(1'b1));
	defparam
		ram.operation_mode = "DUAL_PORT",
		ram.width_a = K, ram.widthad_a = 12, ram.numwords_a = 4096,
		ram.width_b = K, ram.widthad_b = 12, ram.numwords_b = 4096,
		ram.address_reg_b = "CLOCK0", ram.outdata_reg_b = "UNREGISTERED",
		ram.rdcontrol_reg_b = "CLOCK0",
		ram.read_during_write_mode_mixed_ports = "OLD_DATA",
		ram.maximum_depth = (K == 5 ? 2048 : 0), ram.ram_block_type = "M10K",
		ram.clock_enable_input_a = "BYPASS", ram.clock_enable_input_b = "BYPASS",
		ram.clock_enable_output_b = "BYPASS", ram.power_up_uninitialized = "FALSE",
		ram.intended_device_family = "Cyclone V", ram.lpm_type = "altsyncram";
`endif
endmodule
