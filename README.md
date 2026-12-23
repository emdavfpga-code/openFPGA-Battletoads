# Battletoads for Analogue Pocket

**v1.0.0 · Pocket port by EmDav**

![Battletoads](docs/images/battletoads.png)

The 1994 Battletoads arcade game by Rare and Electronic Arts, under **Arcade → Battletoads**. Based on [srg320's Battletoads core for MiSTer](https://github.com/srg320/Arcade-Battletoads_MiSTer).

[Download the latest release](https://github.com/emdavfpga-code/openFPGA-Battletoads/releases/latest)

## Install

1. Download the ZIP from [Releases](https://github.com/emdavfpga-code/openFPGA-Battletoads/releases) and extract it on your computer.
2. Build `btoads.rom` from your own MAME sets (below). The release contains no game ROMs.
3. Merge the **Assets**, **Cores** and **Platforms** folders into the root of your Pocket microSD. Keep **Tools** on your computer.
4. Eject the card safely, start the Pocket, open **openFPGA → Arcade → Battletoads** and pick `btoads.rom`.

## Build the ROM

You need Python 3 and two MAME sets: `btoads.zip` and `bsmt2000.zip` (the sound chip's own program, `bsmt2000.bin`). From the extracted release folder on Windows:

```powershell
py -3 Tools\Battletoads\build_rom.py C:\Roms\btoads.zip C:\Roms\bsmt2000.zip
```

On macOS or Linux, use `python3 Tools/Battletoads/build_rom.py` with your own paths. The builder finds each chip by checksum, checks the finished file and writes it to `Assets/battletoads/common/`.

| File | Size | MD5 |
| --- | --- | --- |
| `Assets/battletoads/common/btoads.rom` | 10,526,720 bytes | `89991d5e6f3cd07c2e85843785c4921b` |

The matching MRA is `Assets/battletoads/EmDav.Battletoads/Battletoads.mra`.

## Controls

| Pocket | Function |
| --- | --- |
| D-pad | Move |
| A / B | Attack / jump |
| Select / Start | Insert credit / start |
| X | Service menu |
| Y | Pause |

Buttons can be remapped in the Pocket's controls menu.

## Core Settings

- **Stereo Mix** and **Pause in Menu**
- **Cabinet switches:** demo sounds, stereo sound, common coin mech, three players, free play, blood free mode and credit retention
- **Service Menu** and **Reset**

The game's own settings and scores are kept in a save file.

## Screenshots

Taken on an Analogue Pocket.

<p>
  <img src="docs/images/screenshots/title.png" width="400" height="300" alt="Title screen">
  <img src="docs/images/screenshots/gameplay.png" width="400" height="300" alt="First level">
  <img src="docs/images/screenshots/intro.png" width="400" height="300" alt="Level intro">
</p>

## Known limits

- **Sleep is not supported.**
- **Tested on one Pocket.** Two- and three-player games on the Dock have not been checked.

If you report a problem, please include the Pocket OS version, the core version and where in the game it happens.

## Support

This core is free and always will be. If you'd like to support my Pocket porting work, you can [buy me a coffee](https://buymeacoffee.com/emdavfpgav).

<a href="https://buymeacoffee.com/emdavfpgav"><img src="https://raw.githubusercontent.com/emdavfpga-code/openFPGA-Battletoads/1a2ee0d9f5565688d263b91995d32ef1c2679331/docs/images/buy-me-a-coffee-qr.png" alt="Buy Me a Coffee QR code" width="180"></a>

Please also consider supporting srg320, who made the original MiSTer core.

## Source and credits

The complete source is in [`fpga`](fpga), with a [build guide](docs/BUILD.md). See [CREDITS.md](CREDITS.md) for everyone whose work this builds on. Developed with help from Claude, an AI assistant.

Licensed under [GPL-3.0](LICENSE). The game and its artwork belong to their respective rights holders.
