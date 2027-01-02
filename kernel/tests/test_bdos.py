#!/usr/bin/env python3
"""Exercise the built BDOS dispatcher, allocation tables, attribute checks and Function 10."""
from test_floppy_mapping import ROOT, Machine, symbols


def memory(machine):
    s = machine.s
    # One BIOS region. Each five-byte request and the BIOS table are in
    # scratch space above the resident image. Drive calls through BDOSB so
    # parameter copying, status in AX/BX and caller MCB updates are exercised.
    start = f'''cld
 mov [{s("INDSEG")}],ds
 mov byte [7000h],1
 mov word [7001h],1000h
 mov word [7003h],1000h
 mov cl,58
 call {s("BDOSB")}
'''
    def request(fn, addr, status=0):
        return f'''mov dx,{addr}
 mov cl,{fn}
 call {s("BDOSB")}
 cmp ax,{status}
 jne bad
 cmp bx,ax
 jne bad
'''

    def run(label, code, checks):
        machine.run(label, checks=checks, patches={'VGTMRT': 'mov bx,7000h\nret'},
                    bridge=start + code + 'retf\nbad: mov ax,4c01h\n int 21h')

    empty = f'''cmp byte [{s("CNTREG")}],0
 jne failed
 cmp word [{s("PNUMCB")}],{s("TBUMCB")+40}
 jne failed
 cmp byte [{s("SIZREG")}],1
 jne failed
 cmp word [{s("TBLREG")}],1000h
 jne failed
 cmp word [{s("TBLREG")+2}],1000h
 jne failed'''
    release = 'mov byte [7054h],255\n' + request(57, '7050h')
    for sizes, index in [([16, 32], 0), ([32, 16], 0), ([16, 16], 0),
                         ([32, 16], 1), ([12, 24, 36, 48], 1)]:
        code = ''
        for i, size in enumerate(sizes):
            addr = 0x7010 + i*5
            code += f'mov word [{addr+2}],{size}\n' + request(55, addr)
        code += request(57, 0x7010 + index*5)
        code += f'''cmp byte [{s("CNTREG")}],{len(sizes)-1}
 jne bad
 mov si,[{s("PNUMCB")}]
'''
        for i in reversed(range(len(sizes))):
            if i != index:
                code += f'''cmp word [si],{0x2000-sum(sizes[:i+1])}
 jne bad
 cmp word [si+2],{sizes[i]}
 jne bad
 cmp byte [si+4],0
 jne bad
 add si,5
'''
        run((sizes, index), code + release, empty)

    # Release both ends of a Function 56 block before freeing the remainder.
    code = 'mov word [7010h],1800h\n mov word [7012h],48\n' + request(56, '7010h')
    for base in (0x1800, 0x1820):
        code += f'mov word [7020h],{base}\n mov word [7022h],16\n' + request(57, '7020h')
    run('partial release', code + release, empty)

    # Recreate an overlap as seen after the old compaction bug. A failed
    # release must return FF once and leave the outstanding entry intact.
    code = 'mov word [7012h],16\n' + request(55, '7010h')
    code += f'mov word [{s("TBLREG")+2}],1000h\n mov byte [7054h],255\n'
    run('failed cleanup', code + request(57, '7050h', 255),
        f'''cmp byte [{s("CNTREG")}],1
 jne failed
 cmp word [{s("PNUMCB")}],{s("TBUMCB")+35}
 jne failed
 cmp word [{s("TBUMCB")+35}],1ff0h
 jne failed''')

    # Two loaded programs. Warm boot must release the child's allocations
    # and program MCB only. A failed release must not decrement CNUMCB.
    programs = ''
    for addr in (0x7010, 0x7020):
        programs += f'mov word [{addr+2}],16\n' + request(55, addr)
        programs += f'''mov si,[{s("PNUMCB")}]
 mov byte [si+4],1
 inc byte [{s("CNUMCB")}]
'''
    for fault in ('none', 'allocation', 'program'):
        code = programs
        if fault != 'program':
            code += 'mov word [7032h],32\n' + request(55, '7030h')
        if fault != 'none':
            code += f'mov word [{s("TBLREG")+2}],1000h\n'
        count = {'none': 1, 'allocation': 3, 'program': 2}[fault]
        checks = f'''cmp bx,{s("VWBOOT")}
 jne failed
 cmp byte [{s("CNUMCB")}],{1 if fault == "none" else 2}
 jne failed
 cmp byte [{s("CNTREG")}],{count}
 jne failed
 cmp word [{s("PNUMCB")}],{s("TBUMCB")+40-5*count}
 jne failed
 cmp word [{s("TBUMCB")+35}],1ff0h
 jne failed
 cmp byte [{s("TBUMCB")+39}],1
 jne failed'''
        machine.run('nested exit ' + fault, checks=checks,
                    patches={'VGTMRT': 'mov bx,7000h\nret', 'BIOSCL': 'retf'},
                    bridge=start + code + f'jmp {s("MSYRSC")}\nbad: mov ax,4c01h\n int 21h')


def attributes(machine):
    s = machine.s
    # Stop at the disk error vector or the actual attribute update.
    # Both record the drive at the time of the decision.
    for drive, mask, protected in [(0, 1, True), (2, 2, True), (2, 1, False), (0, 0, False)]:
        save = f'mov al,[{s("CURDSK")}]\n mov [7002h],al\n'
        patches = {'SELDSK': 'ret',
                   'ERODSK': save + 'mov byte [7003h],1\n mov sp,[7000h]\n retf',
                   'STFATR': save + 'mov byte [7003h],2\n ret'}
        bridge = f'''mov [7000h],sp
 mov [{s("INDSEG")}],ds
 mov byte [{s("CURDSK")}],0
 mov word [{s("RODSKV")}],{mask}
 mov byte [7010h],{drive}
 mov dx,7010h
 mov cl,30
 call {s("BDOSB")}
 retf'''
        checks = f'''cmp byte [7002h],{1 if drive else 0}
 jne failed
 cmp byte [7003h],{1 if protected else 2}
 jne failed'''
        if not protected:
            checks += f'''
 cmp byte [{s("CURDSK")}],0
 jne failed
 cmp byte [7010h],{drive}
 jne failed'''
        machine.run('attribute check', checks=checks, patches=patches, bridge=bridge)


def console(machine):
    """Function 10 through the built reader, with scripted keys and a logged screen."""
    s = machine.s
    keys, out, state = 0x7400, 0x7500, 0x7300   # sp, buffer segment, abort flag, ES at abort
    patches = {
        'CONINC': f'mov si,[{state+8}]\nmov al,[si]\ninc word [{state+8}]\nret',
        'CONSTS': 'xor ax,ax\nret',
        'BCONOT': f'push si\nmov si,[{state+10}]\nmov [si],cl\ninc word [{state+10}]\npop si\nret',
        'BLIST': 'ret',
        # Abort ends in the disk reset. Record it and unwind to the test.
        'MRSDSY': f'mov byte [{state+4}],1\nmov ax,es\nmov [{state+6}],ax\nmov sp,[{state}]\nretf',
    }
    bridge = f'mov [{state}],sp\nmov es,[{state+2}]\ncall {s("RDCNBF")}\nretf'

    def run(name, typed, maximum=20, ccp=True, abort=False, stored=None, shown=None, count=0xee):
        setup = f"""mov ax,ds
mov [{s('INDSEG')}],ax
{'' if ccp else 'add ax,0720h'}
mov [{state+2}],ax
mov es,ax
mov word [{s('INPARA')}],9
mov byte [es:9],{maximum}
mov byte [es:10],{count}
mov byte [{s('PCARIG')}],2
mov byte [{s('ECHKIL')}],0
mov byte [{s('LSTTGL')}],0
mov byte [{s('BFCONC')}],0
mov byte [{state+4}],0
mov word [{state+8}],{keys}
mov word [{state+10}],{out}
"""
        for offset, value in enumerate(typed + b'\r\r'):
            setup += f'mov byte [{keys+offset}],{value}\n'
        checks = f'cmp byte [{state+4}],{int(abort)}\njne failed\n'
        checks += f'cmp word [{state+8}],{keys+len(typed)}\njne failed\n'
        if abort:
            # The reset runs with ES on the kernel segment.
            checks += f'mov ax,ds\ncmp [{state+6}],ax\njne failed\n'
        else:
            checks += f'mov es,[{state+2}]\ncmp byte [es:10],{len(stored)}\njne failed\n'
            for offset, value in enumerate(stored):
                checks += f'cmp byte [es:{11+offset}],{value}\njne failed\n'
        if shown is not None:
            checks += f'cmp word [{state+10}],{out+len(shown)}\njne failed\n'
            for offset, value in enumerate(shown):
                checks += f'cmp byte [{out+offset}],{value}\njne failed\n'
        machine.run(name, setup, checks, patches, bridge)

    # Ctrl-C: the CCP prompt cancels from any position, an application
    # keeps the original first-position rule. Both show ^C.
    run('ccp ^C with text', b'abc\x03', abort=True, shown=b'abc^C')
    run('ccp ^C after control', b'a\x10b\x03', abort=True)
    run('ccp ^C empty', b'\x03', abort=True, shown=b'^C')
    run('app ^C empty', b'\x03', ccp=False, abort=True, shown=b'^C')
    run('app ^C with text', b'abc\x03\r', ccp=False, stored=b'abc\x03', shown=b'abc^C\r')
    # The rest of the reader is unchanged.
    for ccp in (True, False):
        # Rubout to an empty line leaves the length of the previous line
        # under the pointer. Three is also the code of Ctrl-C.
        run('rubout to empty', b'x\x7fy\r', ccp=ccp, count=3, stored=b'y', shown=b'xxy\r')
        run('plain', b'hello\r', ccp=ccp, stored=b'hello', shown=b'hello\r')
        run('backspace', b'ab\x08c\r', ccp=ccp, stored=b'ac')
        run('rubout', b'ab\x7fc\r', ccp=ccp, stored=b'ac', shown=b'abbc\r')
        run('ctrl X', b'ab\x18c\r', ccp=ccp, stored=b'c', shown=b'ab\x08 \x08\x08 \x08c\r')
        run('ctrl U', b'ab\x15c\r', ccp=ccp, stored=b'c')
        run('ctrl R', b'ab\x12c\r', ccp=ccp, stored=b'abc')
        run('ctrl E', b'ab\x05c\r', ccp=ccp, stored=b'abc')
        run('line feed', b'ab\n', ccp=ccp, stored=b'ab')
        run('full', b'abc', maximum=3, ccp=ccp, stored=b'abc', shown=b'abc\r')


if __name__ == '__main__':
    for image, module in [('cpm', 'bdos'), ('cpmexp', 'bdosexp')]:
        raw = (ROOT / 'kernel' / (image + '.sys')).read_bytes()[128:]
        machine = Machine(raw, raw.ljust(0x7100, b'\0'), symbols(ROOT / 'kernel' / (module + '.sym')))
        memory(machine)
        attributes(machine)
        console(machine)
        print(f'PASS: {module}: {machine.count} memory release, disk attribute and console read cases')
