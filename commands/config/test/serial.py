"""Verify CONFIG's BIOS pointer and both port writes on disposable PC boot disks."""
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'tools'))
from test_recovery import media

for kernel in ('cpmorg.sys', 'cpm.sys', 'cpmexp.sys'):
    image = (ROOT / "kernel" / kernel).read_bytes()
    segment = int.from_bytes(image[3:5], 'little')
    pointer = int.from_bytes(image[128 + 0x2552:128 + 0x2554], 'little')
    assert pointer == 0x3a2b and image[128 + pointer:130 + pointer] == b'CC', kernel
    with tempfile.TemporaryDirectory() as tmp:
        work = Path(tmp)
        shutil.copy(ROOT / 'media/diskdefs', work)
        media(work, 'boot', 320, [(ROOT / "kernel" / kernel, 'cpm.sys'),
                                  (ROOT / 'commands/config/config.cmd', 'config.cmd')])
        cfg = (ROOT / 'media/cpm86-exp-320.cfg').read_text()
        cfg = re.sub(r'disk\s*\{[^}]*\}', '', cfg)
        cfg = cfg.replace('"rom"', f'"{ROOT / "media/rom"}"')
        cfg += '\ndisk { drive=0 type="auto" file="boot.img" }\n'
        cfg += '\nserial { uart="8250" address=0x2f8 irq=3 driver="null" }\n'
        (work / 'test.cfg').write_text(cfg.replace('sdl:lowpass=5000', 'null'))
        steps = ['c f000000']
        def capture(name):
            steps.append(f'save "{name}" bin {segment:x}:{pointer-1:x} 4')
        capture('before')
        for command, name in [('config p0 1200 7 odd 2', 'port0'),
                              ('config p1 9600 8 even 1', 'port1')]:
            for char in command:
                key = 'Space' if char == ' ' else char
                steps.extend([f'key {key}', 'c 200000'])
            steps.extend(['key Return', 'c 1000000'])
            capture(name)
        subprocess.run(['pce-ibmpc', '-c', 'test.cfg', '-t', 'null', '-g', 'vga'],
                       cwd=work, input='\n'.join(steps + ['q', '']), text=True,
                       stdout=subprocess.PIPE, stderr=subprocess.STDOUT, check=True, timeout=90)
        before = (work / 'before').read_bytes()
        first = before[:1] + bytes([0x8e]) + before[2:]
        second = first[:2] + bytes([0xfb]) + first[3:]
        for name, expected in [('port0', first), ('port1', second)]:
            actual = (work / name).read_bytes()
            assert actual == expected, (kernel, name, actual.hex(), expected.hex())
        print(f'PASS {kernel}: CONFIG updated P0 and P1 independently', flush=True)
