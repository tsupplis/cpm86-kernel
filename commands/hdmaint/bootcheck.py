"""Validate boot images and remove only known absolute-segment declarations."""
from pathlib import Path
import sys


def normalize(source, destination):
    # ASM86 emits these declaration-only AUX records for symbolic JMPF targets.
    # No executable data is removed. Unexpected declarations fail the build.
    expected = {
        "mbr": [b":02000085006019", b":02000085000079"],
        "bootsect": [b":0200008507C0B2", b":02000085302029"],
        "loader": [],
        "ldlarge": [],
        "btlarge": [b":0200008507C0B2", b":02000085302029"],
    }[source.stem]
    lines = source.read_bytes().splitlines()
    declarations = [line for line in lines if len(line) >= 9 and line.startswith(b":")
                    and int(line[7:9], 16) >= 0x85]
    if declarations != expected:
        raise SystemExit(f"Unexpected absolute-segment records: {declarations!r}")
    destination.write_bytes(b"\r\n".join(line for line in lines
                                         if line not in expected) + b"\r\n")


if __name__ == "__main__":
    if len(sys.argv) != 4 or sys.argv[1] != "normalize":
        raise SystemExit("Expected normalize source destination")
    normalize(Path(sys.argv[2]), Path(sys.argv[3]))
