"""Non-destructive build checks for maintained HDMAINT."""
from pathlib import Path
import struct

raw = Path("hdmaint.cmd").read_bytes()
assert [raw[i] for i in (0, 9, 18, 27)] == [1, 2, 3, 0], "Unexpected CMD groups"
code_size = struct.unpack_from("<H", raw, 1)[0] * 16
data_size = struct.unpack_from("<H", raw, 10)[0] * 16
assert struct.unpack_from("<H", raw, 19)[0] == 0, "EXTRA contains file data"
assert struct.unpack_from("<H", raw, 23)[0] == 0x800, "EXTRA allocation changed"
data = raw[128 + code_size:128 + code_size + data_size]
assert b"version 1.2N" in data, "Missing maintained version banner"
for name, offsets in (("mbr", (0xefe,)), ("btlarge", (0x10fe, 0x12fe)), ("ldlarge", (0x18fe,))):
    payload = Path(name + ".bin").read_bytes()
    for offset in offsets:
        assert data[offset:offset + len(payload)] == payload, f"Embedded {name} differs"
print("PASS: maintained version, CMD groups and boot images")
