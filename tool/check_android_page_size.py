"""Check 16 KiB ELF segment alignment in an Android APK."""

import argparse
from pathlib import Path
import struct
from zipfile import ZipFile


PAGE_SIZE = 16 * 1024
ABIS = frozenset({"arm64-v8a", "x86_64"})
PT_LOAD = 1


def minimum_load_alignment(data: bytes) -> int:
    if len(data) < 64 or data[:4] != b"\x7fELF" or data[4] != 2:
        raise ValueError("expected a 64-bit ELF library")
    if data[5] not in (1, 2):
        raise ValueError("unknown ELF byte order")
    order = "<" if data[5] == 1 else ">"
    header = struct.Struct(f"{order}HHIQQQIHHHHHH")
    segment = struct.Struct(f"{order}IIQQQQQQ")
    fields = header.unpack_from(data, 16)
    offset, entry_size, count = fields[4], fields[8], fields[9]
    if entry_size < segment.size or offset + entry_size * count > len(data):
        raise ValueError("invalid ELF program header table")
    alignments = []
    for index in range(count):
        kind, _, _, _, _, _, _, alignment = segment.unpack_from(
            data, offset + index * entry_size
        )
        if kind == PT_LOAD:
            alignments.append(alignment)
    if not alignments:
        raise ValueError("no loadable segments")
    return min(alignments)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("apk", type=Path)
    apk = parser.parse_args().apk
    checked = 0
    failures = 0
    with ZipFile(apk) as archive:
        for name in sorted(archive.namelist()):
            parts = name.split("/")
            if len(parts) != 3 or parts[0] != "lib" or parts[1] not in ABIS:
                continue
            if not name.endswith(".so"):
                continue
            checked += 1
            try:
                alignment = minimum_load_alignment(archive.read(name))
            except ValueError as error:
                print(f"{name}: {error}")
                failures += 1
                continue
            if alignment < PAGE_SIZE:
                print(f"{name}: load alignment {alignment:#x}, expected at least {PAGE_SIZE:#x}")
                failures += 1
    if not checked:
        print("No 64-bit Android libraries found.")
        return 1
    print(f"Checked {checked} libraries. {failures} failed.")
    return int(failures > 0)


if __name__ == "__main__":
    raise SystemExit(main())
