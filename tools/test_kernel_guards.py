#!/usr/bin/env python3
"""Prove that the kernel guards reject drift without modifying real outputs."""
import contextlib
import io
import json
from pathlib import Path
import shutil
import tempfile
import unittest

import build_bindings
import test_kernel_baseline

ROOT = Path(__file__).resolve().parents[1]


def changed_hex(data, address=None):
    lines = data.splitlines(keepends=True)
    for i, line in enumerate(lines):
        if line.startswith(b':'):
            record = bytearray.fromhex(line[1:].decode().strip())
            start = int.from_bytes(record[1:3], 'big')
            index = 0 if address is None else address-start
            if record[3] == 0x81 and 0 <= index < record[0]:
                record[4+index] ^= 1
                record[-1] = -sum(record[:-1]) & 255
                lines[i] = b':' + record.hex().upper().encode() + b'\r\n'
                return b''.join(lines)
    raise AssertionError('No CODE load record')


class BindingTests(unittest.TestCase):
    """Use a synthetic ASM86 map so the expected offsets are independent."""

    def setUp(self):
        temp = tempfile.TemporaryDirectory(prefix='binding-')
        self.addCleanup(temp.cleanup)
        root = Path(temp.name)
        self.symbols = root / 'unit.sym'
        self.bindings = root / 'unit.bnd'
        self.output = root / 'unit.equ'
        self.symbols.write_bytes(b'\f0000 VARIABLES\r\n0012 PTR1\t00AC FLAG\r\n'
                                 b'0000 LABELS\r\nABCD OPEN\r\n\x1aFFFF OLD')

    def test_typed_bindings_in_list_order(self):
        self.bindings.write_text('; imports\ncode start OPEN\nbyte flag FLAG\nword ptr_1 PTR1\n')
        build_bindings.generate(self.symbols, self.bindings, self.output)
        self.assertEqual(self.output.read_text().splitlines()[1:], [
            'cseg', ' org 0ABCDh', 'start:',
            'dseg', ' org 000ACh', 'flag rb 0',
            'dseg', ' org 00012h', 'ptr_1 rw 0',
        ])

    def test_bad_input_preserves_previous_include(self):
        self.output.write_text('previous\n')
        for row, error in [
                ('byte bad OLD', 'OLD missing'),
                ('code ST_ART OPEN', 'duplicate alias'),
                ('long bad FLAG', 'expected'),
                ('word bad', 'expected'),
                ('byte bad-name FLAG', 'invalid alias')]:
            with self.subTest(row=row):
                self.bindings.write_text('code start OPEN\n' + row + '\n')
                with self.assertRaisesRegex(SystemExit, 'unit.bnd:2: ' + error):
                    build_bindings.generate(self.symbols, self.bindings, self.output)
                self.assertEqual(self.output.read_text(), 'previous\n')

    def test_ambiguous_symbol_fails(self):
        self.symbols.write_text('0001 OPEN\n0002 OPEN\n')
        self.bindings.write_text('code start OPEN\n')
        with self.assertRaisesRegex(SystemExit, 'unit.sym:2: duplicate symbol OPEN'):
            build_bindings.generate(self.symbols, self.bindings, self.output)


class KernelGuardTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix='kernel-guard-')
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        (self.root / 'tools').mkdir()
        manifest = ROOT / 'tools/kernel-baseline.json'
        shutil.copyfile(manifest, self.root / 'tools/kernel-baseline.json')
        m = json.loads(manifest.read_text())
        files = set(m['images']) | set(m['frozen_sources']) | set(m['module_hashes'])
        files.update(name for pair in m['module_pairs'] for name in pair)
        (self.root / 'kernel').mkdir()
        for name in files:
            shutil.copyfile(ROOT / 'kernel' / name, self.root / 'kernel' / name)

    def verify(self):
        with contextlib.redirect_stdout(io.StringIO()):
            test_kernel_baseline.check(self.root)

    def mutate(self, name):
        path = self.root / 'kernel' / name
        data = bytearray(path.read_bytes())
        data[128] ^= 1
        path.write_bytes(data)

    def test_unchanged_build_passes(self):
        self.verify()

    def test_standard_image_drift_fails(self):
        self.mutate('cpm.sys')
        with self.assertRaisesRegex(ValueError, 'pinned kernel baseline'):
            self.verify()

    def test_expanded_image_drift_fails(self):
        self.mutate('cpmexp.sys')
        with self.assertRaisesRegex(ValueError, 'pinned kernel baseline'):
            self.verify()

    def test_frozen_reference_edit_fails(self):
        path = self.root / 'kernel' / 'ccporg.a86'
        path.write_bytes(path.read_bytes() + b'\r\n; changed reference\r\n')
        with self.assertRaisesRegex(ValueError, 'frozen reference source'):
            self.verify()

    def test_reference_line_endings_are_portable(self):
        for name in ['ccporg.a86', 'bdosorg.a86', 'pcbioorg.a86']:
            path = self.root / 'kernel' / name
            path.write_bytes(path.read_bytes().replace(b'\r\n', b'\n'))
        self.verify()

    def test_standard_module_drift_fails(self):
        path = self.root / 'kernel' / 'ccp.h86'
        path.write_bytes(changed_hex(path.read_bytes()))
        with self.assertRaisesRegex(ValueError, 'ccp.h86: differs'):
            self.verify()

    def test_ccp_patch_drift_fails_on_either_side(self):
        for name in ('ccp.h86', 'ccporg.h86'):
            with self.subTest(module=name):
                path = self.root / 'kernel' / name
                original = path.read_bytes()
                path.write_bytes(changed_hex(original, 0x062A))  # RENAMP
                with self.assertRaisesRegex(ValueError, name):
                    self.verify()
                path.write_bytes(original)

    def test_expanded_module_drift_fails(self):
        path = self.root / 'kernel' / 'bdosexp.h86'
        path.write_bytes(changed_hex(path.read_bytes()))
        with self.assertRaisesRegex(ValueError, 'EXP baseline'):
            self.verify()


if __name__ == '__main__':
    unittest.main()
