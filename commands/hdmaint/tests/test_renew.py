"""Exercise HDMAINT's F5 writes and rollback with a faulting in-memory disk."""
from pathlib import Path
from test_check_capacity import Machine, symbols

ROOT = Path(__file__).resolve().parents[1]


def main():
    raw = (ROOT / 'hdmaint.cmd').read_bytes()
    n = int.from_bytes(raw[1:3], 'little') * 16
    m = int.from_bytes(raw[10:12], 'little') * 16
    code, data = raw[128:128+n], raw[128+n:128+n+m]
    names = symbols(ROOT / 'hdmaint.sym')
    original = bytes((i * 13 + i // 512) % 256 for i in range(8192))
    # ES:0 holds the snapshot, ES:2400 the simulated disk. Fail a write
    # after transferring its data, or corrupt just the verification read.
    disk = m + 0x2400
    writes = disk + len(original)
    h = Machine(code, data + original + bytes(0x400) + original + bytes(2), names)
    S = h.s
    for start, failure, fault, status in [
        (242, 0, 'none', 0), (0, 0, 'none', 0),
        (242, 1, 'write', 1), (242, 7, 'write', 1),
        (242, 14, 'readback', 1), (0, 13, 'readback', 1),
        (242, 8, 'rollback', 2), (242, 1, 'protected', 1),
    ]:
        sectors = list(range(16, 4, -1)) + [2] + ([1] if start else [])
        expected = bytearray(original)
        if not failure:
            for sector in sectors:
                i = (sector - 1) * 512
                src = S('default_boot_copy1') + i
                expected[i:i+512] = data[src:src+512]
        setup = f'''mov ax,ds
 add ax,{m//16}
 mov [{S('dma_segment')}],ax
 mov byte [{S('selected_disk')}],1
 mov word [{S('partition_start')}],{start}
'''
        io = f'''cmp word [bx+2],1
 jne bad
 cmp word [bx+4],{start}
 jne bad
 cmp byte [bx+7],1
 jne bad
 mov al,[bx+6]
 cmp al,{1 if start else 2}
 jb bad
 cmp al,16
 ja bad
 cmp al,3
 je bad
 cmp al,4
 je bad
 dec al
 xor ah,ah
 mov cl,9
 shl ax,cl
 add ax,2400h
 mov di,ax
 cmp byte [bx],3
 jne buffer
 mov al,{int(fault == 'protected')}
 or al,al
 jz buffer
 inc word [{writes}]
 jmp error
buffer:
 mov si,[bx+8]
 cmp byte [bx],3
 je transfer
 xchg di,si
transfer:
 push ds
 push es
 pop ds
 mov cx,256
 cld
 rep movsw
 pop ds
 cmp byte [bx],3
 jne readback
 inc word [{writes}]
 cmp word [{writes}],{failure}
 jne ok
 {'jmp ok' if fault == 'readback' else 'jmp error'}
readback:
 cmp word [{writes}],{failure if fault == 'readback' else -1}
 je corrupt
 cmp word [{writes}],{failure + 1 if fault == 'rollback' else -1}
 jne ok
corrupt:
 not byte [es:2000h]
ok:
 xor al,al
 ret
error:
 mov al,255
 ret
bad:
 mov ax,4c01h
 int 21h
'''
        checks = f'''cmp al,{status}
 jne failed
 cmp word [{writes}],{2*failure if failure else len(sectors)}
 jne failed
 mov bx,1
 mov dx,{disk}
 mov cx,8192
 mov ah,40h
 int 21h
'''
        result = h.run('refresh_install', setup, checks, {'disk_io': io})
        assert result == expected, (start, failure, fault)

    # The MBR scans the boot indicator even in unused partition slots.
    # Use the same entry in memory and on disk to isolate the flag check.
    for flag in (0, 128):
        setup = f'''mov ax,ds
 add ax,{m//16}
 mov es,ax
 mov word [{S('disk_cylinders')}],615
 mov word [{S('sectors_per_cylinder')}],68
 mov di,446
 mov si,{S('partition_table')}
 mov byte [si],{flag}
 mov cx,32
 cld
 rep movsw
'''
        h.run('refresh_entries', setup, 'jnc failed' if flag else 'jc failed')

    # A 373-cylinder partition has 372 * 68 / 4 physical 2 KiB blocks
    # after the boot cylinder. The first replacement must be within them.
    for last in (6323, 6324):
        fields = dict(last_head=3, head_count=4, sectors_per_track=17, physical_spt=17,
                      records_per_sector=4, dpb_bsh=5, dpb_blm=31)
        setup = ''.join(f'mov byte [{S(k)}],{v}\n' for k,v in fields.items())
        words = dict(sectors_per_cylinder=68, partition_start=242,
                     partition_cylinders_count=373, dpb_spt=68, dpb_off=972,
                     logical_block_records=16, bad_block_count=1, remap_table_entries=18,
                     last_spare_block=last, dpb_dsm=3151)
        setup += ''.join(f'mov word [{S(k)}],{v}\n' for k,v in words.items())
        h.run('refresh_label', setup, 'jnc failed' if last == 6324 else 'jc failed')

    # A failing INT 13h must return an error through the ordinary near call.
    bridge = f'''mov word [{S('disk_gateway')}],bios
 mov [{S('disk_gateway_segment')}],cs
 mov bx,{S('refresh_geometry')}
 call {S('get_geometry')}
 retf
bios:
 stc
 retf 2
'''
    h.run('get_geometry', 'mov bp,sp', 'cmp sp,bp\n jne failed\n or al,al\n jz failed', bridge=bridge)
    print(f'PASS: {h.count} boot refresh, rollback and geometry cases')


if __name__ == '__main__':
    main()
