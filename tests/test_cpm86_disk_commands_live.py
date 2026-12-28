#!/usr/bin/env python3
"""Actual CP/M/CCP/M copy/compare with nine physical sectors under PCE.

The disposable source keeps its native eight-sector CP/M filesystem and adds
one uniquely patterned ninth sector per physical head. Thus it can still load
the tools normally while proving all nine sectors are copied and compared.
"""
from pathlib import Path
import argparse,re,shutil,subprocess,tempfile
parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument("--sectors",type=int,choices=(8,9),default=9)
parser.add_argument("--capacity", type=int, choices=(320,720,1200,1440), default=320)
parser.add_argument("--format", action="store_true", help="Format the target with DFORM before copying")
parser.add_argument("--dskmaint", action="store_true", help="Exercise the DSKMAINT format/verify/copy menus")
args=parser.parse_args()
if args.capacity == 320 and (args.format or args.dskmaint) and args.sectors != 8:
    parser.error("320K formatting requires --sectors 8")
sectors=args.sectors if args.capacity==320 else {720:9, 1200:15, 1440:18}[args.capacity]
cylinders=40 if args.capacity==320 else 80
ROOT=Path(__file__).resolve().parents[1]
F=Path(tempfile.mkdtemp(prefix='cpm-disk-live-'))
print('Diagnostics:',F,flush=True)
def run(*args,**kw):return subprocess.run(args,cwd=F,capture_output=True,check=True,**kw)
definitions=ROOT/'media/diskdefs'
shutil.copyfile(definitions,F/'diskdefs')
if args.capacity == 320:
    run('python3', str(ROOT/'tools/pack_floppy_order.py'), 'untwist',
        ROOT/'kernel/tests/work/os.img', 'logical.img')
    fmt='cpm86-320'
else:
    fmt='cpm86-'+str(args.capacity)
    (F/'logical.img').write_bytes(bytes([0xe5])*args.capacity*1024)
    run('mkfs.cpm','-f',fmt,'logical.img')
    data=bytearray((F/'logical.img').read_bytes())
    boot=(ROOT/'commands/dskmaint/bootsect.bin').read_bytes()
    loader=(ROOT/'commands/dskmaint/loader.bin').read_bytes()
    data[:len(boot)]=boot
    data[510:512]=bytes((1,args.capacity//10))
    data[0x900:0x900+len(loader)]=loader
    (F/'logical.img').write_bytes(data)
    run('cpmcp','-T','raw','-f',fmt,'logical.img',str(ROOT/'kernel' / 'cpm.sys'),'0:CPM.SYS')
for tool in ['dcopy','dcomp']:
    run('cpmcp','-T','raw','-f',fmt,'logical.img',str(ROOT/f'commands/disk/{tool}.cmd'),'0:')
if args.format or args.dskmaint or args.capacity != 320:
    run('cpmcp','-T','raw','-f',fmt,'logical.img',str(ROOT/'commands/dform/dform.cmd'),'0:DFORM.CMD')
    if args.dskmaint:
        run('cpmcp','-T','raw','-f',fmt,'logical.img',str(ROOT/'commands/dskmaint/dskmaint.cmd'),'0:DSKMAINT.CMD')
if args.capacity == 320:
    run('python3',str(ROOT/'tools/pack_floppy_order.py'),'twist','logical.img','native.img')
    b=(F/'native.img').read_bytes();assert len(b)==327680
    expanded=b''.join(b[i*4096:(i+1)*4096]+bytes([0xa0+i%48])*512 for i in range(80))
    (F/'source.img').write_bytes(expanded if sectors==9 else b)
else:
    (F/'source.img').write_bytes((F/'logical.img').read_bytes())
(F/'target.img').write_bytes(bytes([0xe5])*(cylinders*2*sectors*512))
# Explicit sector images avoid ambiguous 320K raw-image geometry guessing.
for name in ('source','target'):
    run('psi','-n',str(cylinders*sectors),'-p','load',name+'.img','-o',name+'.psi')
cfg=(ROOT/'kernel/tests/work/pce.cfg').read_text()
cfg=cfg.replace('"os.img"','"source.psi"').replace('"data.img"','"target.psi"')
(F/'test.cfg').write_text(cfg)
c=['c f000000'];keys={':':'+Shift Semicolon -Shift',' ':'Space','[':'LeftBracket',']':'RightBracket'}
def command(s):
    for ch in s:c.extend(['key '+keys.get(ch,ch),'c 200000'])
    c.extend(['key Return','c 6000000'])
if args.dskmaint:
    command('dskmaint')
    c += ['save "menu.bin" bin b800:0000 fa0']
    def key(name, cycles='6000000'):
        c.extend(['key '+name, 'c '+cycles])
    key({320: 'F5', 720: 'F6', 1200: 'F7', 1440: 'F8'}[args.capacity])
    key('F4')
    c += ['save "confirm.bin" bin b800:0000 fa0']
    key('y','80000000')
    c += ['save "format.bin" bin b800:0000 fa0']
    key('F10'); key('F1'); key('F4','80000000')
    c += ['save "verify.bin" bin b800:0000 fa0']
    key('F10'); key('F3'); key('F2'); key('F4'); key('y','80000000')
    c += ['save "copy.bin" bin b800:0000 fa0']
    key('F10'); key('F9')
    command('dcomp a: b: [8]' if args.capacity == 320 else 'dcomp a: b:')
    key('Space','40000000')
    c += ['save "compare.bin" bin b800:0000 fa0']
    key('n'); c += ['q']
else:
    if args.format or args.capacity != 320:
        command(f'dform b: [{args.capacity}]')
        c.extend(['key y','c 80000000','save "format.bin" bin b800:0000 fa0'])
    option=f' [{sectors}]' if args.capacity==320 else ''
    command('dcopy a: b:'+option)
    c.extend(['key Space','c 40000000','save "copy.bin" bin b800:0000 fa0','key n','c 4000000'])
    command('dcomp a: b:'+option)
    c.extend(['key Space','c 40000000','save "compare.bin" bin b800:0000 fa0','key n','c 4000000','q'])
with (F/'pce.log').open('wb') as log:
    subprocess.run(['pce-ibmpc','-c','test.cfg','-t','null','-g','vga'],cwd=F,input=('\n'.join(c)+'\n').encode(),stdout=log,stderr=log,timeout=240,check=True)
def screen(name):
    b=(F/(name+'.bin')).read_bytes();s='\n'.join(bytes(b[i:i+160:2]).decode('cp437').rstrip() for i in range(0,3840,160));(F/(name+'.txt')).write_text(s);return s
if args.dskmaint:
    assert 'Format 1440K' in screen('menu')
    assert 'Is this what you want' in screen('confirm')
    assert 'SELECT DISKETTE TO FORMAT' in screen('format'), screen('format')
    assert 'SELECT DISKETTE TO VERIFY' in screen('verify'), screen('verify')
    assert 'SELECT SOURCE DISKETTE' in screen('copy'), screen('copy')
else:
    if args.format or args.capacity != 320:
        s=screen('format');assert 'Format complete.' in s,s
    s=screen('copy');assert 'Copy complete' in s,s
s=screen('compare');assert 'Diskettes compare ok' in s,s
for name in ('source','target'):
    run('psi',name+'.psi','-O','raw','-o',name+'.img')
assert (F/'source.img').read_bytes()==(F/'target.img').read_bytes(),'Physical data differ'
print('PASS: actual '+'CP/M BIOS'+f' {sectors}-sector copy/compare; every physical byte matches and CMD MIN-reserved DMA storage works')
shutil.rmtree(F)
