"""Native directory-repair checks on disposable images; no user disks."""
from pathlib import Path
import argparse
import tempfile
from test_live import (MEDIA,prepare_system,prepare_data,convert,
                  directory_entries,boot,read_screen,prepare_empty,directory_slots)

def main(image, stat):
    cwd = MEDIA
    fmt = "cpm86-320" if stat else "ccpm86-320"
    with tempfile.TemporaryDirectory(prefix='chkcpmfs-repair-') as tmp:
        folder = Path(tmp)
        sysimage, _ = prepare_system(folder, image, fmt, cwd, stat)
        for size in (320, 720, 1200, 1440):
            empty = prepare_empty(folder, image, cwd, size)
            clean,_,_,_,_=prepare_data(folder,empty,fmt if size==320 else f'cpm86-{size}',cwd)
            logical=folder/'dirty.logical';convert(clean,logical,'untwist',cwd)
            data=bytearray(logical.read_bytes())
            first=next(at for at,e in directory_entries(logical) if e[1:12]==b'FIRST   DAT')
            duplicate=next(at for at in list(directory_slots(logical))[40:] if data[at]==0xe5)
            data[first+12]|=0xe0;data[first+14]|=0xc0
            data[duplicate:duplicate+32]=data[first:first+32]
            first_stamp=(first//128)*128+97+(first//32%4)*10
            duplicate_stamp=(duplicate//128)*128+97+(duplicate//32%4)*10
            if data[(first//128)*128+96]==33 and data[(duplicate//128)*128+96]==33:
                data[duplicate_stamp:duplicate_stamp+10]=data[first_stamp:first_stamp+10]
            logical.write_bytes(data);dirty=folder/'dirty.img';convert(logical,dirty,'twist',cwd)
            expected=bytearray(data);expected[first+12]&=31;expected[first+14]&=63;expected[duplicate]=0xe5
            logical.write_bytes(expected);fixed=folder/'fixed.img';convert(logical,fixed,'twist',cwd)
            screen,status=boot(folder,image,sysimage,dirty,stat=stat,repair=True,expected_target=fixed.read_bytes())
            assert 'Metadata repairs written and verified.' in read_screen(folder/'repair-result.bin'),read_screen(folder/'repair-result.bin')
            assert 'Consistency errors: 0' in screen,screen
            assert 'B: RW' in status,status
            boot(folder,image,sysimage,dirty,stat=stat,repair=True,answer='n')
            assert 'Repair cancelled; no changes written.' in read_screen(folder/'repair-result.bin')
            # A conflicting duplicate must prevent even the otherwise safe bit repair.
            conflict=bytearray(data);conflict[duplicate+16]+=1
            logical.write_bytes(conflict);bad=folder/'conflict.img';convert(logical,bad,'twist',cwd)
            boot(folder,image,sysimage,bad,stat=stat,repair=True)
            assert 'ambiguous or unsafe findings prevent all repairs' in read_screen(folder/'repair-result.bin')
            print(f'PASS: {image.name} {size}K: 3 repair cases; exact images', flush=True)
    print('PASS: '+image.name+' combined metadata repair, clean rescan, cancellation and conflicting-duplicate refusal; exact images')

if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("image", type=Path)
    parser.add_argument("--stat", action="store_true", help="use STAT for protection and status")
    args = parser.parse_args()
    main(args.image.resolve(), args.stat)
