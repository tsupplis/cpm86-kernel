#!/usr/bin/env python3
"""Create an empty, bootable 320K CP/M image in logical track order.

Run beside the project's diskdefs. Boot inputs are explicit; this helper has
no OS detection, configuration policy, payload installation or track twisting.
"""

import argparse
from pathlib import Path
from pack_media import ERASED, TRACK_BYTES, boot_track

IMAGE_SIZE = 320 * 1024


def initialize_directory(image, label):
    """Reserve CP/M Plus timestamp entries and install a disabled-date label.

    The 64-entry directory starts after the boot track. Every fourth entry
    holds timestamps for the preceding three. Zero label flags preserve the
    original distribution's default: recording dates is initially disabled.
    """
    directory = bytearray(ERASED * (64 * 32))
    for entry in range(3, 64, 4):
        offset = entry * 32
        directory[offset:offset + 32] = bytes(32)
        directory[offset] = 0x21
    directory[:32] = bytes(32)
    directory[0] = 0x20
    directory[1:12] = label.ljust(11, b' ')
    image.seek(TRACK_BYTES)
    image.write(directory)


def create_image(output, boot_file, loader_file, disk_format, label=None, *, formatted=False):
    """Use a freshly formatted image or create the equivalent empty logical disk."""
    if disk_format not in ('cpm86-320', 'ccpm86-320'):
        raise ValueError(f'Unsupported disk format: {disk_format}')
    if label is not None:
        label = label.encode('ascii')
        if not 1 <= len(label) <= 11:
            raise ValueError('Volume label must contain 1 to 11 ASCII characters')
    track = boot_track(320, boot_file.read_bytes(), loader_file.read_bytes())
    blank = ERASED * IMAGE_SIZE
    if formatted:
        if output.read_bytes() != blank:
            raise ValueError(f'{output}: expected an empty 320 KiB disk')
    else:
        # Standalone fixture callers use the same erased 64-entry directory.
        output.write_bytes(blank)
    with output.open('r+b') as image:
        image.write(track)
        if label is not None:
            initialize_directory(image, label)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('output', type=Path)
    parser.add_argument('--boot', type=Path, required=True)
    parser.add_argument('--loader', type=Path, required=True)
    parser.add_argument('--format', choices=('cpm86-320', 'ccpm86-320'),
                        required=True)
    parser.add_argument('--formatted', action='store_true', help='require an existing erased image')
    parser.add_argument('--label', help='CP/M Plus volume label; reserves timestamp slots')
    args = parser.parse_args()
    create_image(args.output, args.boot, args.loader, args.format, args.label, formatted=args.formatted)


if __name__ == '__main__':
    main()
