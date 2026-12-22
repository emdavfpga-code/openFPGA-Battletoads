# bt_pocket.sdc — Timing constraints for Battletoads Arcade on Analogue Pocket (5CEBA4F23C8)

# Base APF clocks (74.25 MHz, asynchronous to each other)
create_clock -name clk_74a -period 13.468 [get_ports {clk_74a}]
create_clock -name clk_74b -period 13.468 [get_ports {clk_74b}]

# Derive all PLL output clocks (clk_sys 80 MHz, clk_sdram_out 80 MHz -3125 ps, clk_vid 10 MHz, clk_vid_90 10 MHz +90 deg)
derive_pll_clocks
derive_clock_uncertainty

# Forwarded SDRAM clock via DDIO
set sdram_pll_pin [get_pins -compatibility_mode {*u_pll*general[1]*divclk}]
if {[get_collection_size $sdram_pll_pin] > 0} {
    create_generated_clock -name dram_clk_ext -source $sdram_pll_pin [get_ports {dram_clk}]
    set_input_delay  -clock dram_clk_ext -max 5.4 [get_ports {dram_dq[*]}]
    set_input_delay  -clock dram_clk_ext -min 2.5 [get_ports {dram_dq[*]}]
    set_output_delay -clock dram_clk_ext -max 1.5 [get_ports {dram_a[*] dram_ba[*] dram_dq[*] dram_dqm[*] dram_cke dram_ras_n dram_cas_n dram_we_n}]
    set_output_delay -clock dram_clk_ext -min -0.8 [get_ports {dram_a[*] dram_ba[*] dram_dq[*] dram_dqm[*] dram_cke dram_ras_n dram_cas_n dram_we_n}]
}

# Asynchronous clock domains: APF bridge (clk_74a) vs core PLL clocks
set_clock_groups -asynchronous \
    -group [get_clocks {clk_74a}] \
    -group [get_clocks {clk_74b}] \
    -group [get_clocks {*u_pll*}]

# Async CellularRAM (CRAM0 / CRAM1) — multi-cycle controlled by FSM wait states
set_false_path -to   [get_ports {cram0_* cram1_*}]
set_false_path -from [get_ports {cram0_dq[*] cram1_dq[*]}]

# Static / slow APF & audio pins
set_false_path -to   [get_ports {scal_audmclk scal_auddac scal_audlrck}]

# R33: background SRAM, AS6C2016-55 (55 ns), bt_pocket_sram_bg.sv on clk_sys (12.5 ns).
# Read: address, OE and byte lanes leave on edge 0 and data is taken on edge 6 (75 ns).
#   leave by 12.5 ns (output delay 0) + 55 ns access + 1 ns board = 68.5 ns = edge 5 + 6.0 ns.
# Write: two clocks of address setup, five of WE low, one of hold; the same limits keep every
# signal inside its own clock, so those counts hold at the chip.
set bt_sys_clk [get_clocks {*u_pll*general[0]*divclk}]
if {[get_collection_size $bt_sys_clk] != 1} { error {clk_sys did not resolve} }
set bt_sram_out [get_ports {sram_a[*] sram_dq[*] sram_oe_n sram_we_n sram_ub_n sram_lb_n}]
set_output_delay -clock $bt_sys_clk -max 0.0 $bt_sram_out
set_output_delay -clock $bt_sys_clk -min 0.0 $bt_sram_out
set_input_delay  -clock $bt_sys_clk -max 6.0 [get_ports {sram_dq[*]}]
set_input_delay  -clock $bt_sys_clk -min 2.0 [get_ports {sram_dq[*]}]

# R33: video to the Pocket's scaler. Data changes on clk_vid, both edges; scal_clk is clk_vid + 90 degrees
# (25 ns). Analogue publishes no setup or hold figure: 5 ns each way is an assumed limit.
create_generated_clock -name scal_clk_ext -source [get_pins -compatibility_mode {*u_pll*general[3]*divclk}] [get_ports {scal_clk}]
set bt_scal_out [get_ports {scal_vid[*] scal_de scal_hs scal_vs scal_skip}]
foreach e {{} -clock_fall} {
    eval set_output_delay -add_delay -clock scal_clk_ext $e -max 5.0 {$bt_scal_out}
    eval set_output_delay -add_delay -clock scal_clk_ext $e -min -5.0 {$bt_scal_out}
}
