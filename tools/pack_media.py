#!/usr/bin/env python3
"""Create erased floppy images and install the two boot stages. Sizes are KiB."""
import argparse
from pathlib import Path

SIZES = (320, 720, 1440)
TRACK_BYTES = 4096
LOADER_OFFSET = 0x900
ERASED = b'\xe5'


def boot_track(size, boot, loader):
    """Build the reserved 4 KiB prefix. On 320 KiB media byte 510 is boot code."""
    if size not in SIZES:
        raise ValueError(f'Unsupported floppy size: {size} KiB')
    marker = b'\x01' if size == 320 else bytes((1, size // 10))
    limit = 512 - len(marker)
    if not 0 < len(boot) <= limit:
        raise ValueError(f'Boot code must occupy 1..{limit} bytes')
    if not 0 < len(loader) <= TRACK_BYTES - LOADER_OFFSET:
        raise ValueError('Loader must occupy 1..1792 bytes')
    track = bytearray(ERASED * TRACK_BYTES)
    track[:len(boot)] = boot
    track[limit:512] = marker
    track[LOADER_OFFSET:LOADER_OFFSET + len(loader)] = loader
    return track


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    actions = parser.add_subparsers(dest='action', required=True)
    for name in ('blank', 'track', 'install'):
        action = actions.add_parser(name)
        action.add_argument('output', type=Path)
        action.add_argument('--size', type=int, choices=SIZES, required=True)
        if name != 'blank':
            action.add_argument('--boot', type=Path, required=True)
            action.add_argument('--loader', type=Path, required=True)
    args = parser.parse_args()
    size = args.size * 1024
    if args.action == 'blank':
        args.output.write_bytes(ERASED * size)
        return
    track = boot_track(args.size, args.boot.read_bytes(), args.loader.read_bytes())
    if args.action == 'track':
        args.output.write_bytes(track)
        return
    if args.output.stat().st_size != size:
        parser.error(f'{args.output}: expected {size} bytes')
    with args.output.open('r+b') as image:
        if image.read(TRACK_BYTES) != ERASED * TRACK_BYTES:
            parser.error(f'{args.output}: reserved track is not blank')
        image.seek(0)
        image.write(track)


if __name__ == '__main__':
    main()
