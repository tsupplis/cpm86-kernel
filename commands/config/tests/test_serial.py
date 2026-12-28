"""Drive one CONFIG session in PCE and record the BIOS port bytes."""
from pathlib import Path
import subprocess
import sys

image = Path('kernel.sys').read_bytes()
segment = int.from_bytes(image[3:5], 'little')
pointer = int.from_bytes(image[128 + 0x2552:128 + 0x2554], 'little')
if pointer != 0x3a2b or image[128 + pointer:130 + pointer] != b'CC':
    raise ValueError('kernel.sys: unexpected serial parameter table')

# Include the bytes around P0 and P1 to catch writes outside the selected port.
steps = ['c f000000']


def capture(name):
    Path(name).unlink(missing_ok=True)
    steps.append(f'save "{name}" bin {segment:x}:{pointer-1:x} 4')


capture('before')
for command, name in [('config p0 1200 7 odd 2', 'port0'),
                      ('config p1 9600 8 even 1', 'port1')]:
    for char in command:
        steps.extend(['key ' + ('Space' if char == ' ' else char), 'c 200000'])
    steps.extend(['key Return', 'c 1000000'])
    capture(name)
subprocess.run([sys.argv[1], '-c', 'pce.cfg', '-t', 'null', '-g', 'vga'],
               input='\n'.join(steps + ['q', '']), text=True,
               stdout=subprocess.PIPE, stderr=subprocess.STDOUT, check=True, timeout=90)

before = Path('before').read_bytes()
if len(before) != 4:
    raise ValueError('PCE: incomplete serial parameter capture')
# Expected 8250 settings for 1200/7/O/2 and 9600/8/E/1, respectively.
first = before[:1] + bytes([0x8e]) + before[2:]
Path('port0.expected').write_bytes(first)
Path('port1.expected').write_bytes(first[:2] + bytes([0xfb]) + first[3:])
