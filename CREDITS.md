# Credits

- **srg320 (Sergiy Dvodnenko)**: the [Battletoads core for MiSTer](https://github.com/srg320/Arcade-Battletoads_MiSTer), including the TMS34020 CPU, TMS320C1x DSP and the arcade board. GPL-3.0. This port starts from commit `256e31b`.
- **meathax**: improvements to that core, merged upstream.
- **Daniel Wallner, MikeJ, Sorgelig and contributors**: the T80 Z80 CPU. See the notices in `fpga/rtl/T80`.
- **Analogue**: the APF framework files in `fpga/apf` and `core_bridge_cmd.v`, under their original notices.
- **MAME**: ROM set names and checksums (0.289).
- **EmDav**: the Analogue Pocket port and hardware testing.

## Changes from the MiSTer core

Modified in December 2026 for the Pocket:

- Pocket framework, ROM loading, video, audio, controls, settings and saves.
- New controllers for the Pocket's SDRAM, PSRAM and SRAM, and a sprite data cache.
- CPU and video logic reworked to meet timing at 80 MHz.
- The BSMT2000 sound program loads from the user's own ROM file. It is not in the bitstream or this repository.

`fpga/core/pocket_ioctl_shim.sv` is available under the MIT licence. Everything else is GPL-3.0 unless its header says otherwise.
