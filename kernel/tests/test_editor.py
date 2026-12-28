#!/usr/bin/env python3
"""Execute the built EXP Function 10 editor with scripted console boundaries.

The production editor and BDOS echo logic run unchanged. Only device input,
output and status are replaced; no real disk or console is used.
"""
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'commands/hdmaint/tests'))
from test_check_capacity import Machine, symbols


def check():
    raw = (ROOT / 'kernel' / 'cpmexp.sys').read_bytes()[128:]
    names = symbols(ROOT / 'kernel' / 'bdosexp.sym')
    names.update(symbols(ROOT / 'kernel' / 'pcbioexp.sym'))
    # Reserved recall bytes are not necessarily emitted in the CMD file.
    # Keep test trampolines beyond all resident storage.
    raw = raw.ljust(names["ENDEDIT"], b"\0")
    m = Machine(raw, raw, names)
    s = m.s
    buf, seq, cursor = 0x7000, 0x7200, 0x7400
    patches = {
        'CONINC': f'mov si,[{cursor}]\nmov al,[si]\ninc si\nmov [{cursor}],si\nret',
        'CONSTS': 'xor ax,ax\nret',
        'BCONOT': f"""cmp byte [cs:{s('le_hidden')}],0
je done
mov byte [{cursor+2}],1
mov ax,[{s('CURCUR')}]
cmp ax,[{s('CURLOFF')}]
je done
mov ax,4c01h
int 21h
done: ret""",
        'BLIST': 'ret',
        'VSETCUR2': 'ret',
    }
    # Machine enters routines directly, bypassing BIOS cold start.
    # Exercise the shipped defaults first, then use the real PC installer.
    m.run('MRDCBF', checks='cmp ax,1234h\njne failed',
          patches={'RDCNBF': 'mov ax,1234h\nret'})
    m.run('ABTRST', checks='cmp ax,1234h\njne failed',
          patches={'MRSDSY': 'mov ax,1234h\nret'})
    m.run('DSRST', 'xor bx,bx', f'cmp word [{s("LGDSKV")}],0\njne failed')

    def installed(entry, setup='', checks='', patches=None, bridge=None):
        body = bridge or f'call {s(entry)}\nretf'
        m.run(entry, setup, checks, patches, f'call {s("INITHOOK")}\n' + body)

    cases = [
        ('append', b'hello\r', b'hello', 20),
        ('insert', b'ac\x01b\r', b'abc', 20),
        ('suffix acceptance', b'abcd\x01\x01\r', b'abcd', 20),
        ('backspace', b'abc\x08\r', b'ab', 20),
        ('delete', b'abc\x01\x07\r', b'ab', 20),
        ('home/end', b'bc\x80a\x81d\r', b'abcd', 20),
        ('ctrl B', b'bc\x02a\x02\x02d\r', b'abcd', 20),
        ('kill suffix', b'abcd\x01\x01\x0b\r', b'ab', 20),
        ('kill prefix', b'abcd\x01\x01\x18\r', b'cd', 20),
        ('cancel', b'abc\x15z\r', b'z', 20),
        ('retype', b'ab\x12c\r', b'abc', 20),
        ('continue', b'ab\x05c\r', b'abc', 20),
        ('tabs', b'a\tb\x01x\r', b'a\txb', 20),
        ('printer toggle', b'a\x10b\x10\r', b'ab', 20),
        ('empty', b'\r', b'', 20),
        ('zero capacity', b'', b'', 0),
        ('full append', b'abc', b'abc', 3),
        ('full middle', b'ac\x01b', b'abc', 3),
        ('four-byte append', b'abcd', b'abcd', 4),
        ('four-byte insert', b'abd\x01c', b'abcd', 4),
        ('four-byte prepend', b'bcd\x80a', b'abcd', 4),
        ('left boundary', b'\x01\x08a\r', b'a', 20),
        ('right boundary', b'a\x06\x07\r', b'a', 20),
        ('255 bytes', b'x'*255, b'x'*255, 255),
    ]
    for name, keys, expected, maximum in cases:
        setup = f"""mov word [{s('SYS_CONI')}],1
mov word [{s('SYS_CONO')}],2
mov byte [{s('WRAPFLAG')}],255
mov word [{s('STATE')}],{s('VIDNORM')}
mov word [{s('CURCUR')}],0607h
mov word [{s('INPARA')}],{buf}
mov [{s('INDSEG')}],ds
mov byte [{buf}],{maximum}
mov byte [{buf+maximum+2}],0a5h
mov word [{cursor}],{seq}
mov byte [{cursor+2}],0
"""
        # Queue another field. The first call must leave it untouched,
        # even when an insertion fills the last available byte.
        for offset, value in enumerate(keys + b'Z\r'):
            setup += f'mov byte [{seq+offset}],{value}\n'
        checks = f'cmp byte [{buf+1}],{len(expected)}\njne failed\n'
        checks += f'cmp word [{cursor}],{seq+len(keys)}\njne failed\n'
        checks += f'cmp word [{s("CURCUR")}],0607h\njne failed\n'
        checks += f'cmp byte [{buf+maximum+2}],0a5h\njne failed\n'
        checks += f'push es\nmov ax,[cs:target+2]\nmov es,ax\ncmp byte [es:{s("le_active")}],0\njne failed\npop es\n'
        for offset, value in enumerate(expected):
            checks += f'cmp byte [{buf+2+offset}],{value}\njne failed\n'
        if name == 'insert':
            checks += f'cmp byte [{cursor+2}],1\njne failed\n'
        installed('MRDCBF', setup, checks, patches=patches)
        print('PASS:', name)
    # Run both BDOS outputs through the real BIOS vectors. Count the typed
    # character separately from the closing CR and a subsequent direct LIST.
    def counter(at):
        return f"cmp cl,'a'\njne done\ninc byte [{at}]\ndone: ret"

    video, printer, serial = cursor+4, cursor+5, cursor+6
    def check_list(wrap, console, route, counts):
        setup = f"""mov ax,[cs:target+2]
mov [{s('JPBIOS')+2}],ax
mov word [{s('SYS_CONI')}],1
mov word [{s('SYS_CONO')}],{console}
mov word [{s('SYS_LST')}],{route}
mov byte [{s('WRAPFLAG')}],{wrap}
mov word [{s('STATE')}],{s('VIDNORM')}
mov word [{s('INPARA')}],{buf}
mov [{s('INDSEG')}],ds
mov byte [{buf}],20
mov word [{cursor}],{seq}
mov word [{seq}],6110h
mov word [{seq+2}],0d10h
mov word [{video}],0
mov byte [{serial}],0
"""
        bridge = f"""call {s('MRDCBF')}
mov cl,'a'
call {s('BLIST')}
retf"""
        checks = f"""cmp word [{buf+1}],6101h
jne failed
cmp word [{s('SYS_LST')}],{route}
jne failed
cmp byte [{video}],{counts[0]}
jne failed
cmp byte [{printer}],{counts[1]}
jne failed
cmp byte [{serial}],{counts[2]}
jne failed"""
        installed('MRDCBF', setup, checks, bridge=bridge, patches={
            'CONINC': patches['CONINC'], 'CONSTS': patches['CONSTS'],
            'VIDOUT': counter(video), 'PRNOUT0': counter(printer),
            'SPOUT0': counter(serial)})
        print(f'PASS: Ctrl-P wrap {wrap}, CON {console:04x}, LIST {route:04x}')

    for wrap in (255, 0):
        for route, counts in ((2, (2, 0, 0)), (0x10, (1, 2, 0)),
                              (0x16, (2, 2, 2)), (0x81, (3, 0, 0))):
            check_list(wrap, 2, route, counts)
    # A serial-only console still needs both LIST copies on video.
    check_list(255, 4, 2, (2, 0, 1))
    check_list(255, 6, 2, (2, 0, 1))

    # Real save followed by recall, including truncation and blank/cancel policy.
    for name, first, second, limit, expected in (
        ('recall', b'hello\r', b'\x17\r', 20, b'hello'),
        ('recall truncation', b'hello\r', b'\x17Z\r', 3, b'hel'),
        ('recall cancel', b'hello\r', b'x\x15\x17\r', 20, b'hello'),
        ('recall cap', b'x'*200, b'\x17\r', 255, b'x'*127),
    ):
        keys = first + second
        setup = f"""mov word [{s('SYS_CONI')}],1
mov word [{s('SYS_CONO')}],2
mov byte [{s('WRAPFLAG')}],255
mov word [{s('STATE')}],{s('VIDNORM')}
mov word [{s('CURCUR')}],0607h
mov word [{s('INPARA')}],{buf}
mov [{s('INDSEG')}],ds
mov byte [{buf}],{200 if name == 'recall cap' else 20}
mov word [{cursor}],{seq}
mov byte [{cursor+2}],0
"""
        for offset, value in enumerate(keys):
            setup += f'mov byte [{seq+offset}],{value}\n'
        bridge = f'call {s("MRDCBF")}\nmov byte [{buf}],{limit}\ncall {s("MRDCBF")}\nretf'
        checks = f'cmp byte [{buf+1}],{len(expected)}\njne failed\n'
        for offset, value in enumerate(expected):
            checks += f'cmp byte [{buf+2+offset}],{value}\njne failed\n'
        installed('MRDCBF', setup, checks, patches=patches, bridge=bridge)
        print('PASS:', name)
    # Unsupported output routing must delegate without activating the editor.
    for output in (4, 6):
        installed('MRDCBF', f'mov word [{s("SYS_CONI")}],1\nmov word [{s("SYS_CONO")}],{output}',
              'cmp ax,1234h\njne failed', patches={'RDCNBF': 'mov ax,1234h\nret'})
    # Abort cleanup must still invoke the original disk-reset routine.
    installed('ABTRST', patches={'MRSDSY': 'mov ax,1234h\nret'},
          bridge=f"""mov byte [cs:{s('le_active')}],1
call {s('ABTRST')}
cmp byte [cs:{s('le_active')}],0
jne bad
cmp ax,1234h
jne bad
retf
bad: mov ax,4c01h
int 21h
""")
    # Cursor shape and visibility survive repaint and interrupted repaint.
    for shape in (0x0607, 0x2000):
        for abort in (False, True):
            installed('LE_HIDE', f'mov word [{s("CURCUR")}],{shape}',
                  patches={'VSETCUR2': 'ret', 'MRSDSY': 'ret'},
                  bridge=f"""call {s('LE_HIDE')}
cmp byte [cs:{s('le_hidden')}],1
jne bad
mov ax,[{s('CURLOFF')}]
cmp [{s('CURCUR')}],ax
jne bad
call {s('ABTRST') if abort else s('LE_SHOW')}
cmp byte [cs:{s('le_hidden')}],0
jne bad
cmp word [{s('CURCUR')}],{shape}
jne bad
retf
bad: mov ax,4c01h
int 21h
""")
    print(f'PASS: {m.count} built-editor cases')


if __name__ == '__main__':
    check()
