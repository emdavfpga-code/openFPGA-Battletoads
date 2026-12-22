#!/usr/bin/env python3
"""Build btoads.rom for the Battletoads Analogue Pocket core from your own MAME ROM sets.

  build_rom.py btoads.zip bsmt2000.zip [-o btoads.rom]

Chips are found by size and CRC32 in the ZIP files given. Python 3, no extra packages.
"""
import argparse
import hashlib
import pathlib
import sys
import zipfile

CHIPS = {
    "btc0-p0.u120": (0x0DFD1E35, 4194304),
    "btc0-p1.u121": (0xDF7487E1, 4194304),
    "btc0-s.u109": (0xD9612DDB, 2097152),
    "bt.u102": (0xA90B911A, 32768),
    "bsmt2000.bin": (0xC2A265AF, 8192),
}
MD5 = "89991d5e6f3cd07c2e85843785c4921b"
DEFAULT_OUT = pathlib.Path(__file__).resolve().parents[2] / "Assets" / "battletoads" / "common" / "btoads.rom"


def main():
    ap = argparse.ArgumentParser(description="Build btoads.rom from MAME ROM sets")
    ap.add_argument("zips", nargs="+", help="btoads.zip and bsmt2000.zip")
    ap.add_argument("-o", "--output", type=pathlib.Path, default=DEFAULT_OUT)
    args = ap.parse_args()

    found = {}
    for path in args.zips:
        try:
            with zipfile.ZipFile(path) as z:
                for info in z.infolist():
                    for name, key in CHIPS.items():
                        if name not in found and (info.CRC, info.file_size) == key:
                            found[name] = z.read(info)
        except (OSError, zipfile.BadZipFile) as e:
            sys.exit(f"Cannot read {path}: {e}")
    missing = [f"  {n} (CRC32 {c:08x}, {s:,} bytes)" for n, (c, s) in CHIPS.items() if n not in found]
    if missing:
        sys.exit("Missing chips:\n" + "\n".join(missing))

    # Program: 32-bit words, low half from u120, high half from u121.
    program = bytearray(8 << 20)
    for k in (0, 1):
        program[k::4] = found["btc0-p0.u120"][k::2]
        program[k + 2::4] = found["btc0-p1.u121"][k::2]
    rom = bytes(program) + found["btc0-s.u109"] + found["bt.u102"] + found["bsmt2000.bin"]
    if hashlib.md5(rom).hexdigest() != MD5:
        sys.exit("The finished file does not match the tested one; nothing was written.")
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_bytes(rom)
    print(f"Wrote {args.output} ({len(rom):,} bytes), checksum OK")


if __name__ == "__main__":
    main()
