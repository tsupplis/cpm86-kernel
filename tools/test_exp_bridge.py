#!/usr/bin/env python3
"""EXP bridge regression on disposable PCE disks; no host clock/disk writes."""
from pathlib import Path
import argparse
import hashlib
import re
import subprocess
import tempfile
import time

ROOT = Path(__file__).resolve().parents[1]
NATIVE_CPUS = ('8088', '8086')


def check(cpu, media, editor=False, kernel=ROOT / 'kernel' / 'cpmexp.sys'):
    folder = Path(tempfile.mkdtemp(prefix='live-'))
    print(f'{cpu}/{media}: {folder}', flush=True)
    kernel_bytes = kernel.read_bytes()
    (folder / 'kernel.sys').write_bytes(kernel_bytes)
    print('Kernel SHA256:', hashlib.sha256(kernel_bytes).hexdigest(), flush=True)

    def run(*args):
        return subprocess.run(args, cwd=folder, check=True, capture_output=True)

    (folder / 'diskdefs').write_bytes((ROOT / 'media/diskdefs').read_bytes())
    fmt = {'320': 'cpm86-320', '720': 'cpm86-720', '1440': 'cpm86-1440'}[media]
    if media == '320':
        run('python3', str(ROOT/'tools/pack_floppy_320.py'), 'work.img', '--format', 'cpm86-320', '--boot',
            str(ROOT/'commands/dskmaint/bootsect.bin'), '--loader',
            str(ROOT/'commands/dskmaint/loader.bin'))
    else:
        # Same blank-media recipe as Makefile, isolated from repository clean.
        image = folder / 'work.img'
        image.write_bytes(bytes([0xe5]) * int(media) * 1024)
        run('mkfs.cpm', '-f', fmt, 'work.img')
        data = bytearray(image.read_bytes())
        boot = (ROOT/'commands/dskmaint/bootsect.bin').read_bytes()
        loader = (ROOT/'commands/dskmaint/loader.bin').read_bytes()
        data[:len(boot)] = boot
        data[510:512] = bytes([1, int(media)//10])
        data[0x900:0x900+len(loader)] = loader
        image.write_bytes(data)
    run('cpmcp', '-T', 'raw', '-f', fmt, 'work.img', 'kernel.sys', '0:CPM.SYS')
    # 8080: print through BDOS, then RET through the bridge's return address.
    hello = bytes.fromhex('11 09 01 0e 09 cd 05 00 c9') + b'CPM816 HELLO PASS\r\n$'
    (folder / 'hello.com').write_bytes(hello)
    # Small 8080 test programs, with explicit opcode/fixup construction.
    # This avoids making the production build depend on an 8080 assembler.
    def probe(kind):
        code = bytearray()
        labels = {}
        fixups = []

        def emit(*values):
            code.extend(values)

        def address(opcode, label):
            emit(opcode, 0, 0)
            fixups.append((len(code) - 2, label))

        def bdos(number, label):
            address(0x11, label)              # LXI D,label
            emit(0x0e, number, 0xcd, 5, 0)    # MVI C,n / CALL 5

        if kind == 'args':
            expected = [(0x5c, bytes([1]) + b'ONE     TXT'),
                        (0x6c, bytes([2]) + b'TWO     COM')]
            tail = b'A:ONE.TXT B:TWO.COM'
            expected.append((0x80, bytes([len(tail)]) + tail))
            for base, data in expected:
                for offset, byte in enumerate(data):
                    at = base + offset
                    emit(0x3a, at & 255, at >> 8, 0xfe, byte)  # LDA / CPI
                    address(0xc2, 'fail')                     # JNZ
        else:
            bdos(22, 'fcb')                   # Make
            emit(0xfe, 255)
            address(0xca, 'fail')
            bdos(26, 'data')                  # Set DMA
            bdos(21, 'fcb')                   # Write one record
            emit(0xb7)
            address(0xc2, 'fail')
            bdos(16, 'fcb')                   # Close
            emit(0xfe, 255)
            address(0xca, 'fail')
        bdos(9, 'pass')
        emit(0xc9)
        labels['fail'] = len(code) + 0x100
        bdos(9, 'error')
        emit(0xc9)
        for label, data in [('pass', (kind.upper() + ' PASS\r\n$').encode()),
                            ('error', b'BRIDGE TEST FAILED\r\n$'),
                            ('fcb', bytes([0]) + b'BRIDGE  DAT' + bytes(24)),
                            ('data', b'8080 FILE WRITE VERIFIED'.ljust(128, b'.'))]:
            labels[label] = len(code) + 0x100
            code.extend(data)
        for at, label in fixups:
            code[at:at+2] = labels[label].to_bytes(2, 'little')
        return code

    for name in ('args', 'write'):
        (folder / (name + '.com')).write_bytes(probe(name))
        run('cpmcp', '-T', 'raw', '-f', fmt, 'work.img', name + '.com', '0:' + name.upper() + '.COM')
    # Native 8086 command verifies that normal launching still works afterwards.
    (folder / 'native.asm').write_text('''bits 16
cpu 8086
org 0
 times 100h db 0
 push cs
 pop ds
 mov dx,message
 mov cl,9
 int 224
 xor dx,dx
 xor cx,cx
 int 224
message db 'NATIVE PASS',13,10,'$'
''')
    run('nasm', '-f', 'bin', 'native.asm', '-o', 'native.bin')
    payload = (folder / 'native.bin').read_bytes()
    paras = (len(payload) + 15) // 16
    header = bytearray(128)
    header[0] = 1
    header[1:3] = paras.to_bytes(2, 'little')
    header[5:7] = (paras + 32).to_bytes(2, 'little')
    (folder / 'native.cmd').write_bytes(header + payload.ljust(paras * 16, b'\0'))
    clear_source = (folder / 'native.asm').read_text().replace("message db 'NATIVE PASS',13,10,'$'", "message times 24 db 13,10\n db 'CLEARED',13,10,'$'")
    (folder / 'clear.asm').write_text(clear_source)
    run('nasm', '-f', 'bin', 'clear.asm', '-o', 'clear.bin')
    clear = (folder / 'clear.bin').read_bytes()
    count = (len(clear) + 15) // 16
    clear_header = bytearray(header)
    clear_header[1:3] = count.to_bytes(2, 'little')
    clear_header[5:7] = (count + 32).to_bytes(2, 'little')
    (folder / 'clear.cmd').write_bytes(clear_header + clear.ljust(count * 16, b'\0'))
    # Protect the disposable current drive, then force a PUT record write.
    fault = (folder / 'native.asm').read_text().replace(
        ' mov dx,message', ' mov cl,28\n int 224\n mov dx,message').replace(
        "message db 'NATIVE PASS',13,10,'$'", "message times 128 db 'X'\n db '$'")
    (folder / 'putfail.asm').write_text(fault)
    run('nasm', '-f', 'bin', 'putfail.asm', '-o', 'putfail.bin')
    payload = (folder / 'putfail.bin').read_bytes()
    count = (len(payload) + 15) // 16
    fault_header = bytearray(header)
    fault_header[1:3] = count.to_bytes(2, 'little')
    fault_header[5:7] = (count + 32).to_bytes(2, 'little')
    (folder / 'putfail.cmd').write_bytes(fault_header + payload.ljust(count * 16, b'\0'))
    run('cpmcp', '-T', 'raw', '-f', fmt, 'work.img', 'putfail.cmd', '0:PUTFAIL.CMD')
    # Directory search across an intercepted console write. Reserve guarded
    # caller memory so a wild Search Next FCB offset cannot hit another bank.
    (folder / 'search.asm').write_text("""bits 16
cpu 8086
org 0
 times 100h db 0
 push cs
 pop ds
 push cs
 pop es
 cld
 mov di,guard
 mov cx,guard_end-guard
 mov al,0a5h
 rep stosb
 mov dx,fcb
 mov cl,17
 int 224
 cmp al,0ffh
 je failed
 call result
 cmp byte [bx+5],'A'
 jne failed
 mov dx,record
 mov cl,9
 int 224
 mov cl,18
 int 224
 cmp al,0ffh
 je failed
 call result
 cmp byte [bx+5],'B'
 jne failed
 mov cl,18
 int 224
 cmp al,0ffh
 jne failed
 push ds
 pop es
 mov di,guard
 mov cx,guard_end-guard
 mov al,0a5h
 repe scasb
 jne failed
 mov dx,passmsg
 jmp report
failed: mov dx,failmsg
report: mov cl,9
 int 224
 xor cx,cx
 xor dx,dx
 int 224
result: xor ah,ah
 mov cl,5
 shl ax,cl
 mov bx,80h
 add bx,ax
 ret
fcb db 0,'SRCH?   TST'
 times 24 db 0
record times 128 db 'S'
 db '$'
passmsg db 'SEARCH PASS$'
failmsg db 'SEARCH FAIL$'
guard:
guard_end equ 7000h
""")
    run('nasm', '-f', 'bin', 'search.asm', '-o', 'search.bin')
    search = (folder / 'search.bin').read_bytes()
    count = (len(search) + 15) // 16
    search_header = bytearray(header)
    search_header[1:3] = count.to_bytes(2, 'little')
    search_header[5:7] = (0x720).to_bytes(2, 'little')
    (folder / 'search.cmd').write_bytes(search_header + search.ljust(count * 16, b'\0'))
    run('cpmcp', '-f', fmt, 'work.img', 'search.cmd', '0:SEARCH.CMD')
    for name in ('SRCHA.TST', 'SRCHB.TST', 'ATTR.LOG'):
        (folder / 'seed').write_bytes(b'old'.ljust(128, b'\x1a'))
        run('cpmcp', '-f', fmt, 'work.img', 'seed', '0:' + name)
    run('cpmchattr', '-f', fmt, 'work.img', 's', '0:ATTR.LOG')
    (folder / 'seed').write_bytes(b'Z' * 16384)
    run('cpmcp', '-f', fmt, 'work.img', 'seed', '0:SEARCH.LOG')
    # B: has one 2 KiB allocation block free. The first 16 PUT writes fit.
    run('python3', str(ROOT/'tools/pack_floppy_320.py'), 'short.img', '--format', 'cpm86-320',
        '--boot', str(ROOT/'commands/dskmaint/bootsect.bin'),
        '--loader', str(ROOT/'commands/dskmaint/loader.bin'))
    (folder / 'filler').write_bytes(bytes(156 * 2048))
    run('cpmcp', '-f', 'cpm86-320', 'short.img', 'filler', '0:FILLER')
    run('python3', str(ROOT/'tools/pack_floppy_order.py'), 'twist', 'short.img', 'b.img')
    # One BDOS string call ends at the first returned write failure.
    full = bytearray((folder / 'native.cmd').read_bytes())
    at = full.index(b'NATIVE PASS')
    full[at:] = b'X' * (2048 + 128) + b'$'
    count = (len(full) - 128 + 15) // 16
    full[1:3] = count.to_bytes(2, 'little')
    full[5:7] = (count + 32).to_bytes(2, 'little')
    (folder / 'fill.cmd').write_bytes(full.ljust(128 + count * 16, b'\0'))
    run('cpmcp', '-f', fmt, 'work.img', 'fill.cmd', '0:FILL.CMD')
    # Read a line through BDOS 10; Ctrl-C must abort back to the CCP.
    abort = bytes.fromhex('11 0f 01 0e 09 cd 05 00 11 30 01 0e 0a cd 05 00 c9')
    abort = bytearray(abort)
    abort[1:3] = (0x111).to_bytes(2, 'little')
    abort.extend(b'ABORT READY$')
    abort.extend(bytes(0x30-len(abort)))
    abort.extend(bytes([20,0])+bytes(22))
    (folder / 'abort.com').write_bytes(abort)
    for name in ('hello.com', 'native.cmd', 'clear.cmd', 'abort.com'):
        run('cpmcp', '-T', 'raw', '-f', fmt, 'work.img', name, '0:' + name.upper())
    # End marker is a native command, reached only after the submitted sequence.
    done = (folder / 'native.cmd').read_bytes().replace(b'NATIVE PASS', b'SUBMIT PASS')
    (folder / 'done.cmd').write_bytes(done)
    run('cpmcp', '-T', 'raw', '-f', fmt, 'work.img', 'done.cmd', '0:DONE.CMD')
    run('cpmcp', '-T', 'raw', '-f', fmt, 'work.img', str(ROOT / 'commands/submit/submit.cmd'), '0:SUBMIT.CMD')
    (folder / 'check.txt').write_bytes(b'NATIVE TYPE PASS\r\n\x1a')
    run('cpmcp', '-T', 'raw', '-f', fmt, 'work.img', 'check.txt', '0:CHECK.TXT')
    script = ('DIR\r\nTYPE CHECK.TXT\r\nNATIVE\r\nDONE\r\n'
              if cpu in NATIVE_CPUS else
              'WRITE\r\nHELLO\r\nSAVE 1 FIRST.COM\r\nSAVE 2 SECOND.COM\r\nSAVE 2 FIRST.COM\r\nSAVE 251 BAD.COM\r\nARGS $1 $2\r\nDONE\r\n')
    (folder / 'bridge.sub').write_bytes(script.encode() + b'\x1a')
    run('cpmcp', '-T', 'raw', '-f', fmt, 'work.img', 'bridge.sub', '0:BRIDGE.SUB')
    # Put the success string in the second extent. The program prints it only
    # when launched in user 2, so the test also checks the guest's user area.
    sysprobe = bytes.fromhex('1e ff 0e 20 cd 05 00 fe 02 c0 11 00 41 0e 09 cd 05 00 c9')
    (folder / 'shared.com').write_bytes(sysprobe.ljust(16384, b'\0') + b'SHARED USER TWO PASS$')
    run('cpmcp', '-T', 'raw', '-f', fmt, 'work.img', 'shared.com', '0:SHARED.COM')
    run('cpmchattr', '-f', fmt, 'work.img', 's', '0:SHARED.COM')
    # Same basename proves CMD takes precedence over COM.
    run('cpmcp', '-T', 'raw', '-f', fmt, 'work.img', 'hello.com', '0:NATIVE.COM')
    (folder / 'empty.com').write_bytes(b'')
    run('cpmcp', '-T', 'raw', '-f', fmt, 'work.img', 'empty.com', '0:EMPTY.COM')
    (folder / 'large.com').write_bytes(bytes(502 * 128))
    (folder / 'maximum.com').write_bytes(hello.ljust(501 * 128, b'\0'))
    run('cpmcp', '-T', 'raw', '-f', fmt, 'work.img', 'maximum.com', '0:MAXIMUM.COM')
    run('cpmcp', '-T', 'raw', '-f', fmt, 'work.img', 'large.com', '0:LARGE.COM')
    if media == '320':
        run('python3', str(ROOT / 'tools/pack_floppy_order.py'), 'twist', 'work.img', 'boot.img')
    else:
        (folder/'boot.img').write_bytes((folder/'work.img').read_bytes())
    cfg = (ROOT / 'media/cpm86-exp-320.cfg').read_text()
    cfg = re.sub(r'(?m)^path\s*=.*', 'path = "' + str(ROOT / 'media/rom') + '"', cfg)
    cfg = re.sub(r'disk\s*\{.*?\}', '', cfg, flags=re.S)
    cfg = cfg.replace('model = "8088"', f'model = "{cpu}"')
    cfg = cfg.replace('driver = "sdl"', 'driver = "null"').replace('sdl:lowpass=5000', 'null')
    cfg += '\ndisk { drive=0 type="auto" file="boot.img" }\n'
    cfg += '\ndisk { drive=1 type="auto" file="b.img" }\n'
    (folder / 'test.cfg').write_text(cfg)
    with (folder / 'pce.log').open('wb') as log:
        process = subprocess.Popen(['pce-ibmpc', '-c', 'test.cfg', '-t', 'null', '-g', 'vga'],
                                   cwd=folder, stdin=subprocess.PIPE, stdout=log, stderr=log)
        sequence = 0

        def send(text):
            process.stdin.write((text + '\n').encode())
            process.stdin.flush()

        def screen():
            nonlocal sequence
            sequence += 1
            path = folder / f'screen{sequence}.bin'
            send(f'c 200000\nsave "{path}" bin b800:0 fa0')
            deadline = time.monotonic() + 15
            while not path.exists() or path.stat().st_size != 4000:
                assert process.poll() is None, 'PCE exited before screen capture'
                assert time.monotonic() < deadline, 'PCE capture timeout'
                time.sleep(.02)
            data = path.read_bytes()
            text = '\n'.join(data[i:i+160:2].decode('cp437') for i in range(0,4000,160))
            path.with_suffix('.txt').write_text(text)
            return text

        def wait(expected):
            deadline = time.monotonic() + 30
            last = ''
            while time.monotonic() < deadline:
                last = screen()
                if expected in last and (expected == 'ABORT READY' or any(line.strip() == 'A>' for line in last.splitlines()) or expected == 'HELLO?'):
                    return last
                if 'BRIDGE TEST FAILED' in last:
                    send('save "failure.bin" bin 0:0 20000')
                    screen()
                    raise AssertionError((expected, '8080 assertion failed', last))
            raise AssertionError((expected, last))

        def command(text):
            for char in text:
                keys = '+Shift Semicolon -Shift' if char == ':' else {' ': 'Space', '[': 'LeftBracket', ']': 'RightBracket'}.get(char, char)
                send('key ' + keys + '\nc 10000')
            send('key Return')

        try:
            boot = wait('A>')
            assert ('CP/M-816' in boot) == (cpu not in NATIVE_CPUS), boot
            assert ('8080 Emulation : V20/V30' in boot) == (cpu not in NATIVE_CPUS), boot
            if editor:
                from test_editor_live import check as check_editor
                check_editor(send, screen)
                editor = False
            if cpu not in NATIVE_CPUS:
                command('user 2')
                screen()
                for invocation in ('shared', 'a:shared'):
                    if ':' in invocation:
                        command('b:')
                        screen()
                    command(invocation)
                    deadline = time.monotonic() + 30
                    while True:
                        output = screen()
                        if 'SHARED USER TWO PASS' in output:
                            break
                        assert 'E/EMPTY' not in output and time.monotonic() < deadline, output
                    # Clear the success marker before the next invocation.
                    command('a:')
                    screen()
                    command('user 0')
                    screen()
                    command('clear')
                    wait('CLEARED')
                    if ':' not in invocation:
                        command('user 2')
                        screen()
            # A typed name cannot impersonate the resident prompt token.
            command('[putoff]')
            wait('[PUTOFF]?')
            for invalid in ('put', 'put [end]', 'put log.txt native',
                            'put abcdefghi.log', 'put file.abcd', 'put end extra', 'put [a]', 'put file [e]'):
                command('clear')
                wait('CLEARED')
                command(invalid)
                usage = wait('Usage: PUT filename')
                assert '       PUT [E]' in usage, (invalid, usage)
            # Capture multiple commands across warm returns and a record boundary.
            for line in ['put log.txt'] + ['native'] * 11 + ['put end', 'done', 'put [e', 'put log.txt [a]', 'native', 'put log.txt [a', 'put end', 'native', 'put [e]', 'put [e]']:
                command(line)
                screen()
            command('type log.txt')
            wait('NATIVE PASS')  # Full records are compared after shutdown.
            command('native')
            wait('NATIVE PASS')
            if cpu in NATIVE_CPUS:
                command('hello')
                rejected = wait('HELLO?')
                assert 'CPM816 HELLO PASS' not in rejected
            else:
                command('hello')
                hello_screen = wait('CPM816 HELLO PASS')
                # A carriage return alone lets short COM output overwrite the command.
                lines = [line.rstrip() for line in hello_screen.splitlines()]
                assert any(a.lower() == 'a>hello' and b == 'CPM816 HELLO PASS'
                           for a, b in zip(lines, lines[1:])), hello_screen
                command('clear')
                wait('CLEARED')
                command('abort')
                wait('ABORT READY')
                send('key +Ctrl c -Ctrl')
                wait('A>')
                command('native')
                wait('NATIVE PASS')
                # Clear display before each assertion, so old output cannot pass.
                for text, expected in [('hello', 'CPM816 HELLO PASS'),
                                       ('args a:one.txt b:two.com', 'ARGS PASS'),
                                       ('maximum', 'CPM816 HELLO PASS'),
                                       ('empty', 'E/EMPTY'),
                                       ('large', 'E/TOOBIG'),
                                       ('native', 'NATIVE PASS')]:
                    command('clear')
                    wait('CLEARED')
                    command(text)
                    wait(expected)
            command('clear')
            wait('CLEARED')
            command('submit bridge' + ('' if cpu in NATIVE_CPUS else ' a:one.txt b:two.com'))
            submitted = wait('SUBMIT PASS')
            required = ('NATIVE TYPE PASS', 'NATIVE PASS') if cpu in NATIVE_CPUS else ('CPM816 HELLO PASS', 'ARGS PASS', 'WRITE PASS', 'SAVE complete', 'E/FEXIST', 'E/SAVEARGS')
            assert all(marker in submitted for marker in required), submitted
            assert 'BRIDGE TEST FAILED' not in submitted, submitted
            if cpu not in NATIVE_CPUS:
                command('save 1 gone.com')
                wait('E/NOSAVE')
                command('abort')
                wait('ABORT READY')
                send('key +Ctrl c -Ctrl')
                wait('A>')
                command('save 1 abort.com')
                wait('E/NOSAVE')
            for line in ('put attr.log [a]', 'native', 'put attr.log [a]',
                         'done', 'put [e]', 'put search.log [a]', 'search', 'put [e]'):
                command(line)
                screen()
            def vector():
                path = folder / f'vector{time.monotonic_ns()}.bin'
                send(f'save "{path}" bin 0:380 4')
                screen()
                return path.read_bytes()

            command('put b:prefix.log')
            screen()
            command('fill')
            wait('PUT: write failed, log incomplete')
            # Append a partial record to the full file. This write fails
            # during PUT [E], rather than inside the output interrupt.
            command('clear')
            wait('CLEARED')
            command('put b:prefix.log [a]')
            screen()
            command('native')
            screen()
            command('put [e]')
            wait('PUT: write failed, log incomplete')
            command('put b:prefix.log [a]')
            screen()
            command('native')
            screen()
            command('put attr.log [a]')
            wait('PUT: write failed, log incomplete')
            command('put b:prefix.log [a]')
            screen()
            command('native')
            screen()
            command('put retry.log')
            wait('PUT: write failed, log incomplete')
            command('put retry.log')
            screen()
            command('native')
            screen()
            command('put [e]')
            screen()
            command('put missing.log')
            screen()
            command('nosuch')
            wait('NOSUCH?')
            if cpu not in NATIVE_CPUS:
                command('empty')
                wait('E/EMPTY')
                command('hello')
                screen()
            command('native')
            screen()
            command('put [e]')
            screen()

            # Run last because BDOS 28 leaves A: read-only for this session.
            command('clear')
            wait('CLEARED')
            original = vector()
            assert len(original) == 4
            command('put fault.log')
            screen()
            command('putfail')
            deadline = time.monotonic() + 10
            while 'R/O' not in screen():
                assert time.monotonic() < deadline, 'missing BDOS write protection error'
            send('key Space')
            screen()
            assert vector() == original, 'PUT vector still active after fatal write'
            command('native')
            recovered = wait('NATIVE PASS')
            assert 'E/A:,R/O' in recovered and 'A>native' in recovered, recovered
            print(f'PASS: {cpu}/{media}: fatal PUT write, restored INT E0h and native output', flush=True)
            print(f'PASS: {cpu}/{media}: SUBMIT sequence and parameters', flush=True)
            print(f'PASS: {cpu}/{media}: boot/banner, native CMD precedence, '
                  + ('unsupported COM rejection' if cpu in NATIVE_CPUS else 'Ctrl-C/native/COM recovery, 8080 return/repeat, arguments/FCBs, file write, empty/large rejection, native recovery'), flush=True)
        finally:
            if process.poll() is None:
                send('q')
                try:
                    process.wait(timeout=5)
                except subprocess.TimeoutExpired:
                    process.kill()
                    process.wait()

    if media == '320':
            run('python3', str(ROOT / 'tools/pack_floppy_order.py'), 'untwist', 'boot.img', 'result.img')
    else:
        (folder / 'result.img').write_bytes((folder / 'boot.img').read_bytes())
    run('python3', str(ROOT/'tools/pack_floppy_order.py'), 'untwist', 'b.img', 'short.img')
    run('cpmcp', '-f', 'cpm86-320', 'short.img', '0:PREFIX.LOG', 'prefix.log')
    assert (folder / 'prefix.log').read_bytes() == b'X' * 2048
    for name, body in [('RETRY.LOG', b'NATIVE PASS\r\n'), ('ATTR.LOG', b'oldNATIVE PASS\r\nSUBMIT PASS\r\n'), ('SEARCH.LOG', b'Z' * 16384 + b'S' * 128 + b'SEARCH PASS'), ('LOG.TXT', b'NATIVE PASS\r\n' * 13), ('END', b'SUBMIT PASS\r\n'), ('MISSING.LOG', (b'' if cpu in NATIVE_CPUS else b'CPM816 HELLO PASS\r\n') + b'NATIVE PASS\r\n')]:
        run('cpmcp', '-T', 'raw', '-f', fmt, 'result.img', '0:' + name, name)
        expected = body.ljust((len(body) + 127) // 128 * 128, b'\x1a')
        assert (folder / name).read_bytes() == expected, name
    if cpu not in NATIVE_CPUS:
        run('cpmcp', '-T', 'raw', '-f', fmt, 'result.img', '0:BRIDGE.DAT', 'readback.dat')
        assert (folder / 'readback.dat').read_bytes() == b'8080 FILE WRITE VERIFIED'.ljust(128, b'.')
        for filename, size in (('FIRST.COM', 256), ('SECOND.COM', 512)):
            run('cpmcp', '-T', 'raw', '-f', fmt, 'result.img', '0:' + filename, filename)
            assert (folder / filename).read_bytes() == hello.ljust(size, b'\0'), filename
        listing = run('cpmls', '-f', fmt, 'result.img').stdout.upper()
        assert b'BAD.COM' not in listing
        print(f'PASS: {cpu}/{media}: host verified BDOS write and SAVE bytes, repeat, bounds and overwrite refusal', flush=True)

    # Keep logs/screens for review; remove disposable media after success.
    for image in folder.glob('*.img'):
        image.unlink()


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--cpu', choices=['8088', '8086', 'v20', 'v30'], default='v20')
    parser.add_argument('--media', choices=['320', '720', '1440'], default='320')
    parser.add_argument('--editor', action='store_true')
    parser.add_argument('--kernel', type=Path, default=ROOT / 'kernel' / 'cpmexp.sys')
    args = parser.parse_args()
    check(args.cpu, args.media, args.editor, args.kernel)
