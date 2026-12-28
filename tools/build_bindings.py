#!/usr/bin/env python3
"""Generate typed ASM86 labels from a symbol map and an ordered binding list."""
import argparse
from pathlib import Path
import re


# ORG selects a byte offset within the segment. RB 0 and RW 0 give
# aliases a type without reserving any additional storage.
TYPES = {
    "code": ("cseg", ":"),
    "byte": ("dseg", " rb 0"),
    "word": ("dseg", " rw 0"),
}


def read_symbols(path):
    """Read ASM86 offset/name pairs up to DOS EOF, ignoring record padding."""
    data = path.read_bytes().partition(b"\x1a")[0].decode("ascii")
    symbols = {}
    for number, line in enumerate(data.splitlines(), 1):
        # Section headings resemble symbols. Each following line may
        # contain several pairs separated by tabs or spaces.
        if line.strip() in ("0000 VARIABLES", "0000 NUMBERS", "0000 LABELS"):
            continue
        for offset, name in re.findall(r"(?<!\S)([0-9A-F]{4})\s+([A-Z][A-Z0-9_]*)(?!\S)", line):
            if name in symbols:
                raise SystemExit(f"{path}:{number}: duplicate symbol {name}")
            symbols[name] = offset
    return symbols


def generate(symbol_map, bindings, output):
    symbols = read_symbols(symbol_map)
    lines = [f"; Generated from {symbol_map.name} and {bindings.name}."]
    aliases = set()
    for number, line in enumerate(bindings.read_text(encoding="ascii").splitlines(), 1):
        fields = line.partition(";")[0].split()
        if not fields:
            continue
        where = f"{bindings}:{number}"
        if len(fields) != 3 or fields[0] not in TYPES:
            raise SystemExit(f"{where}: expected (code|byte|word) alias symbol")
        kind, alias, name = fields
        if not re.fullmatch(r"[A-Za-z][A-Za-z0-9_]*", alias):
            raise SystemExit(f"{where}: invalid alias {alias}")
        # ASM86 ignores case and underscores when comparing identifiers.
        key = alias.upper().replace("_", "")
        if key in aliases:
            raise SystemExit(f"{where}: duplicate alias {alias}")
        aliases.add(key)
        if name not in symbols:
            raise SystemExit(f"{where}: {name} missing from {symbol_map}")

        # Preserve declaration order. The leading zero keeps offsets
        # beginning with A..F numeric in ASM86 source.
        segment, suffix = TYPES[kind]
        lines.extend((segment, f" org 0{symbols[name]}h", alias + suffix))

    # Resolve the entire list before opening the destination.
    if not aliases:
        raise SystemExit(f"{bindings}: empty binding list")
    output.write_bytes(("\n".join(lines) + "\n").encode("ascii"))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("symbols", type=Path, help="ASM86 .sym file")
    parser.add_argument("bindings", type=Path, help="ordered type, alias and symbol rows")
    parser.add_argument("output", type=Path, help="ASM86 include to write")
    args = parser.parse_args()
    generate(args.symbols, args.bindings, args.output)
