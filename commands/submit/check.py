"""Verify the on-disk CCP queue for the DIR/STAT SUBMIT fixtures."""
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile


def check(queue):
    if len(queue) != 256:
        raise ValueError(f"expected two 128-byte records, got {len(queue)} bytes")
    # The CCP consumes records from the end of the file.
    for index, command in enumerate((b"STAT", b"DIR")):
        expected = bytes([len(command)]) + command + b"\x00$"
        offset = index * 128
        actual = queue[offset:offset + len(expected)]
        if actual != expected:
            raise ValueError(f"record {index}: expected {expected!r}, got {actual!r}")


if __name__ == "__main__":
    fixture = Path(sys.argv[1])
    with tempfile.TemporaryDirectory() as temp:
        folder = Path(temp)
        shutil.copyfile("submit.cmd", folder / "submit.cmd")
        shutil.copyfile(fixture, folder / fixture.name)
        subprocess.run(["emu2", "submit.cmd", fixture.name], cwd=folder,
                       check=True, timeout=15)
        check((folder / "$$$.sub").read_bytes())
    print(f"PASS {fixture.name}")
