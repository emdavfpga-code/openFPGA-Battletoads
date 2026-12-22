# bt_pocket_phase.sdc - clock-enable (multicycle) rules, ported from the MiSTer core's
# bt_cpu_phase.sdc, bt_cpu_read_phase.sdc and bt_audio_dsp_phase.sdc.
# Basis on the Pocket: bt_clock_enables.sv is the same file and issues F,R,F,R,idle on the
# 80 MHz clock, so CE_R to CE_R and CE_F to CE_F are at least 2 clocks. F to R can be 1 clock
# and is NOT relaxed here. The CPU sources equal MiSTer's except TMS34020_IO's display timer.
# Not ported: bt_ddr_phase.sdc (MiSTer DDR controller only) and bt_fg_copy_phase.sdc
# (relies on MiSTer's double-rate memory clock; the Pocket uses clk_sys for both).
# Qualified CE_R -> CE_R paths only. bt_clock_enables produces R at slots
# 2 and 4 of each five-system-clock group: minimum separation is two cycles.
# The explicit source/target list is the CE_R-only state in TMS34020.sv.
# RF write ports commit only under CE_R (REG_WE & EN & CE). Opposite-phase
# memory, cache, bus and video-counter registers are absent from this list.
# The selected CPU-writable IO parameters below have a CE_R-only owner.
# Native runs with MISTER_CPU_PHASE_CHECK assert source-register stability.
# OPSEL_ALU_FSI_OH follows OPSEL on the same EN && CE_R instruction/state
# update edges; its identity and R-phase stability are asserted in the CPU.
set bt_cpu_r_registers [get_registers {
    *|CPU|IC[*]* *|CPU|IC_MATCHES[*]* *|CPU|IC_RS_STATIC[*]* *|CPU|IC_RF_ADDR[*]* *|CPU|IC_RF_ADDR_POS[*]* *|CPU|RF_RA_PH[*]* *|CPU|RF_RB_PH[*]* *|CPU|OPSEL[*]* *|CPU|OPSEL.* *|CPU|IW[*]* *|CPU|PC[*]*
    *|CPU|OPSEL_ALU_FSI_OH[*]*
    *|CPU|STATE[*]* *|CPU|STATE_OH[*]* *|CPU|MD_ACC[*]*
    *|CPU|RST_EXEC *|CPU|WORD_MASK[*]* *|CPU|LIST[*]* *|CPU|MM_RN[*]*
    *|CPU|MD_SHIFT[*]* *|CPU|MD_Q[*]* *|CPU|MD_STEP[*]*
    *|CPU|MD_COND *|CPU|MD_NEG *|CPU|MD_DIVIDEND_NEG *|CPU|DIV_V *|CPU|DS_Z *|CPU|ST.*
    *|CPU|WSTART[*]* *|CPU|WEND[*]* *|CPU|COLOR0[*]*
    *|CPU|COLOR1[*]* *|CPU|PATTERN[*]* *|CPU|RP_COND
    *|CPU|PIX_XEND *|CPU|PIX_YEND *|CPU|PIX_BL
    *|CPU|PIXBLT_PPW[*]* *|CPU|PIXBLT_X[*]* *|CPU|PIX_POS.*
    *|CPU|PIX_BIT[*]* *|CPU|PIX_BITV[*]* *|CPU|PIX_NE[*]* *|CPU|LINE_GZ *|CPU|LINE_COND
    *|CPU|PIX_DOFFS[*]* *|CPU|PIX_SOFFS[*]* *|CPU|PIX_MOFFS[*]*
    *|CPU|PIX_DYDX.* *|CPU|PIX_WINCC[*]*
    *|CPU|CACHE|SSA[*]* *|CPU|MC|DBUS_BE[*]* *|CPU|MC|MC_WMASK_EXT[*]*
    *|CPU|MC|READ_WORD_E[*]* *|CPU|MC|READ_PREVIOUS_E[*]* *|CPU|MC|READ_ALIGN_E[*]* *|CPU|MC|READ_SIZE_E[*]* *|CPU|MC|READ_OLD_SIZE_E[*]* *|CPU|MC|READ_EXTENDED_E
}]
# MC READ_*_E (the early read-capture group) load in the clocks between a
# READ_LATCH-setting CE_F and the next CE_F; the CPU consumes them at the CE_R
# after that CE_F, always >= 2 clocks after their last load (TMS34020_MC.sv
# asserts this in simulation). They are sources here, never targets of R logic.
# The cache segment start addresses commit only under EN && CE_R (CACHE_WR),
# TMS34020_CACHE.sv. DBUS_BE loads only in the CE_R after a launch
# (TMS34020_MC.sv BE_PEND). Both are part of the native R-phase stability view.
if {[get_collection_size [get_registers {*|CPU|CACHE|SSA[*]*}]] == 0} {
    error {Instruction cache segment start registers did not resolve}
}
set bt_cpu_rf_r_targets [get_registers {
    *|CPU|RF|regram*|*OBSERVABLEPORTADATAINREGOUT*
}]
set bt_cpu_rf_r_memory [get_registers {
    *|CPU|RF|regram*|*MEMORYREGOUT*
}]
set bt_cpu_io_r_parameters [get_registers {
    *|CPU|IO|IO_REGS.PSIZE* *|CPU|IO|IO_REGS.CONTROL.*
    *|CPU|IO|IO_REGS.CONVSP* *|CPU|IO|IO_REGS.CONVDP* *|CPU|IO|IO_REGS.CONVMP*
}]
# The RF's MLAB read address and output are unregistered. Its data input
# commits only under REG_WE & EN & CE_R. TimeQuest represents the stored
# MLAB data separately as MEMORYREGOUT; both the write input and stored data
# are R sources. Read addresses derive from the R-only instruction/state.
set bt_cpu_r_sources [add_to_collection $bt_cpu_r_registers $bt_cpu_rf_r_targets]
set bt_cpu_r_sources [add_to_collection $bt_cpu_r_sources $bt_cpu_rf_r_memory]
set bt_cpu_r_sources [add_to_collection $bt_cpu_r_sources $bt_cpu_io_r_parameters]
set bt_cpu_r_targets [add_to_collection $bt_cpu_r_registers $bt_cpu_rf_r_targets]
set bt_cpu_r_targets [add_to_collection $bt_cpu_r_targets $bt_cpu_io_r_parameters]
if {[get_collection_size $bt_cpu_r_sources] == 0 ||
    [get_collection_size $bt_cpu_r_targets] == 0} {
    error {Battletoads CPU phase endpoints did not resolve}
}
set_multicycle_path -setup -end 2 -from $bt_cpu_r_sources -to $bt_cpu_r_targets
set_multicycle_path -hold -end 1 -from $bt_cpu_r_sources -to $bt_cpu_r_targets
# MEMORYREGOUT exists in the fitted timing netlist. The fitter's early netlist
# can omit those physical node names; the final audit requires them to resolve.
# The MC read-capture registers (READ_WORD and its alignment metadata) load
# only under CE_F (READ_LATCH). The byte-enable mask registers also load only
# under CE_F (launch, TMS34020_MC.sv BE_PIXMASK). Consecutive CE_F edges are
# >= 2 system clocks apart (bt_clock_enables: slots 1 and 3 of 5), so a CE_F
# target sees the capture registers at least two clocks old.
set bt_cpu_read_sources [get_registers {*|CPU|MC|READ_WORD[*] *|CPU|MC|READ_PREVIOUS[*] *|CPU|MC|READ_ALIGN[*] *|CPU|MC|READ_SIZE[*] *|CPU|MC|READ_OLD_SIZE[*] *|CPU|MC|READ_EXTENDED}]
set bt_cpu_read_f_targets [get_registers {*|CPU|MC|BE_PIXMASK[*]}]
if {[get_collection_size $bt_cpu_read_sources] == 0 || [get_collection_size $bt_cpu_read_f_targets] == 0} {
    error {CPU read-capture phase endpoints did not resolve}
}
set_multicycle_path -setup -end 2 -from $bt_cpu_read_sources -to $bt_cpu_read_f_targets
set_multicycle_path -hold -end 1 -from $bt_cpu_read_sources -to $bt_cpu_read_f_targets
# BSMT TMS320C1X uses alternating 6 MHz F/R enables on the 80 MHz clock.
# IC/IW update in F; architectural arithmetic/control registers update in R.
# Consecutive opposite phases are >=6 sys clocks apart; same R phases >=13.
# Qualify actual enable spacing and ownership in native_sim.sv. Use only a
# conservative two-clock allowance between these explicitly owned registers;
# external bus inputs, asynchronous RAM and free-running registers retain
# their single-clock requirements.
# ST is a packed struct: its members are netlist registers named ST.<field>.
set bt_dsp_r_registers [get_registers {*|BSMT|ACC* *|BSMT|AR[*]* *|BSMT|T[*]* *|BSMT|P[*]* *|BSMT|ST.* *|BSMT|PC[*]* *|BSMT|STATE[*]* *|BSMT|STACK[*]*}]
if {[get_collection_size [get_registers {*|BSMT|ST.*}]] == 0} {
    error {BSMT status-register members did not resolve}
}
set bt_dsp_f_registers [get_registers {*|BSMT|IC[*]* *|BSMT|IW[*]*}]
if {[get_collection_size $bt_dsp_r_registers] == 0 ||
    [get_collection_size $bt_dsp_f_registers] == 0} {
    error {BSMT phase-owned register endpoints did not resolve}
}
set_multicycle_path -setup -end 2 -from $bt_dsp_r_registers -to $bt_dsp_r_registers
set_multicycle_path -hold -end 1 -from $bt_dsp_r_registers -to $bt_dsp_r_registers
set_multicycle_path -setup -end 2 -from $bt_dsp_f_registers -to $bt_dsp_r_registers
set_multicycle_path -hold -end 1 -from $bt_dsp_f_registers -to $bt_dsp_r_registers
# The DSP data RAM (MLAB, unregistered read) is written only under
# DECI.RAMW & EN & CE_R: its stored data is an R-phase source like the R
# registers. Its read address comes from IC (F) and ST.DP/AR (R).
set bt_dsp_ram_stored [get_registers {*|BSMT|RAM|*MEMORYREGOUT*}]
# MEMORYREGOUT exists only in the fitted timing netlist (see bt_cpu_phase.sdc);
# the final audit requires ram_stored to be non-zero.
if {[get_collection_size $bt_dsp_ram_stored] != 0} {
    set_multicycle_path -setup -end 2 -from $bt_dsp_ram_stored -to $bt_dsp_r_registers
    set_multicycle_path -hold -end 1 -from $bt_dsp_ram_stored -to $bt_dsp_r_registers
}

# Sound Z80: T80pa:Z80|T80:u0. Every register inside the T80 core (T80.vhd
# main/register/control processes, T80_Reg) updates only under ClkEn = CEN and
# not BusAck, or under the DIRSet save-state load that is tied off; BUSRQ_n
# and NMI_n are tied inactive so BusAck/NMI_s never change. T80pa drives CEN
# from CEN_p = SCE_R, the same 6 MHz R phase the BSMT uses: consecutive core
# enables are >= 13 system clocks apart (native_sim.sv qualifies that spacing).
# Conservative two-clock allowance between core registers only; T80pa's own
# pseudo-asynchronous bus registers, the sound-port handshake and every input
# from the system clock keep their single-clock requirements.
set bt_z80_core_registers [get_registers {*|Z80|u0|*}]
if {[get_collection_size $bt_z80_core_registers] == 0} {
    error {T80 core register endpoints did not resolve}
}
set_multicycle_path -setup -end 2 -from $bt_z80_core_registers -to $bt_z80_core_registers
set_multicycle_path -hold -end 1 -from $bt_z80_core_registers -to $bt_z80_core_registers

# SDRAM read data. dram_clk leaves the pin about 7.6 ns after its PLL edge and data follows up to
# 5.4 ns later, so a word is captured on the second clk_sys edge, not the first. The controller
# counts whole clocks to that edge (read_tap, chosen at boot by reading the ROM back). Setup gets
# the second edge; hold stays strict against the edge before it, so the full eye is checked.
set bt_dq_capture [get_registers {*|dram_dq_in[*]}]
if {[get_collection_size $bt_dq_capture] < 16} { error {SDRAM read capture registers did not resolve} }
set_multicycle_path -setup -end 2 -from [get_ports {dram_dq[*]}] -to $bt_dq_capture
# dq_fall feeds read_tap 3..5 only. Boot training tries taps 0..2 (dram_dq_in) first, and that path is
# fully checked above, so the half-clock fallback is not timed. If it is ever made a primary path, time it.
set_false_path -from [get_ports {dram_dq[*]}] -to [get_registers {*|dq_fall[*]}]

# R30/R32: CPU write data into the captured display-interrupt line. DOUT_BUF loads only under CE_R
# (TMS34020_MC.sv, MC_STATE 0) and DPY_NEW_R only under EN && CE_R (DPY_WR, TMS34020_IO.sv), so this
# is an R to R path, >= 2 clocks. DOUT_FS, DOUT_BA_OLD and DATA_OLD load under CE_F: not relaxed.
# DPY_NEW_R -> IO_REGS.DPYINT is the very next clock and stays a one-clock path.
set bt_dout_buf [get_registers {*|CPU|MC|DOUT_BUF[*]}]
set bt_dpy_new [get_registers {*|CPU|IO|DPY_NEW_R[*]*}]
if {[get_collection_size $bt_dout_buf] == 0 || [get_collection_size $bt_dpy_new] == 0} {
    error {DPYINT write-data phase endpoints did not resolve}
}
set_multicycle_path -setup -end 2 -from $bt_dout_buf -to $bt_dpy_new
set_multicycle_path -hold -end 1 -from $bt_dout_buf -to $bt_dpy_new

# R32: DBUS_ANY_BE and DBUS_ANY_BE_FG load in the same CE_R statement as DBUS_BE (TMS34020_MC.sv,
# BE_PEND), which is already an R target above. The CE_F-loaded BE_* selects are not R sources.
set bt_any_be [get_registers {*|CPU|MC|DBUS_ANY_BE*}]
if {[get_collection_size $bt_any_be] == 0} { error {DBUS_ANY_BE did not resolve} }
set_multicycle_path -setup -end 2 -from $bt_cpu_r_sources -to $bt_any_be
set_multicycle_path -hold -end 1 -from $bt_cpu_r_sources -to $bt_any_be

# R31: instruction cache RAM contents into the CPU's CE_R registers. A miss fetches four words starting
# with the one at PC (TMS34020_CACHE.sv: RAM_WADDR = PC[6:5]+LWORD_POS) and CACHE_WAIT holds the CPU
# until the CE_F that writes the fourth, so the word a CE_R loads was stored many clocks earlier. The
# word written on the CE_F just before is another address. Checked in the R31 whole-game simulation.
set bt_cache_stored [get_registers -nowarn {*|CPU|CACHE|CACHE_RAM|*MEMORYREGOUT*}]
if {[get_collection_size $bt_cache_stored] != 0} {
    set_multicycle_path -setup -end 2 -from $bt_cache_stored -to $bt_cpu_r_registers
    set_multicycle_path -hold -end 1 -from $bt_cache_stored -to $bt_cpu_r_registers
}

# R33: the early register-file read addresses must be in the R list above.
if {[get_collection_size [get_registers {*|CPU|RF_RA_PH[*]*}]] == 0 || [get_collection_size [get_registers {*|CPU|RF_RB_PH[*]*}]] == 0} {
    error {Early register-file addresses did not resolve}
}
