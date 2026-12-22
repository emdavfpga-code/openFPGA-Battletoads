How to make btoads.rom for the Battletoads core
===============================================

The core loads one file from this folder: btoads.rom, 10,526,720 bytes,
MD5 89991d5e6f3cd07c2e85843785c4921b. Build it from your own MAME sets:

  btoads.zip     btc0-p0.u120, btc0-p1.u121, btc0-s.u109, bt.u102
  bsmt2000.zip   bsmt2000.bin (the sound chip's program; some collections
                 keep this file inside btoads.zip, which also works)

1. Install Python 3 from python.org if you don't have it.
2. On your computer, open a terminal in the extracted release folder and run
   (use python3 on macOS and Linux):

     py -3 Tools/Battletoads/build_rom.py C:\Roms\btoads.zip C:\Roms\bsmt2000.zip

   It finds each chip by checksum, checks the finished file and writes
   Assets/battletoads/common/btoads.rom in the release folder.
3. Copy the release's Assets, Cores and Platforms folders to your microSD.

Any MRA tool can also build it from
Assets/battletoads/EmDav.Battletoads/Battletoads.mra.

No ROM data is included with this core.
