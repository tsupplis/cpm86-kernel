# 320K disks store side 1 in reverse cylinder order (pcbios.a86 SETUP_INTREG),
# so cpmtools has to work on an untwisted copy that is twisted back at the end.
TWIST = python3 tools/pack_floppy_order.py

# Every distribution uses rebuilt tools wherever a commands/ counterpart exists.
CMDDIR   = commands
ASM86    = $(CMDDIR)/asm86/asm86.cmd
DDT86    = $(CMDDIR)/ddt86/ddt86.cmd
ED       = $(CMDDIR)/ed/ed.cmd
GENCMD   = $(CMDDIR)/gencmd/gencmd.cmd
GENDEF   = $(CMDDIR)/gendef/gendef.cmd
HELP     = $(CMDDIR)/help/help.cmd
HLP      = $(CMDDIR)/helphlp/help.hlp
PIP      = $(CMDDIR)/pip/pip.cmd
PRINT    = $(CMDDIR)/print/print.cmd
STAT     = $(CMDDIR)/stat/stat.cmd
SUBMIT   = $(CMDDIR)/submit/submit.cmd
TOD      = $(CMDDIR)/tod/tod.cmd
ASSIGN   = $(CMDDIR)/assign/assign.cmd
DSKMAINT = $(CMDDIR)/dskmaint/dskmaint.cmd
FUNCTION = $(CMDDIR)/function/function.cmd
HDMAINT  = $(CMDDIR)/hdmaint/hdmaint.cmd
CONFIG   = $(CMDDIR)/config/config.cmd
SETUP    = $(CMDDIR)/setup/setup.cmd
MFORM    = $(CMDDIR)/mform/mform.cmd
DFORM    = $(CMDDIR)/dform/dform.cmd
DCOPY    = $(CMDDIR)/disk/dcopy.cmd
DCOMP    = $(CMDDIR)/disk/dcomp.cmd
TESTSUB  = $(CMDDIR)/submit/testcpm.sub
DATPFK   = $(CMDDIR)/function/data.pfk

# The maintenance disk and 1.44M system disks carry the disk utilities.
ASMTOOLS   = $(ASM86) $(DDT86) $(GENCMD) $(GENDEF)
DRTOOLS    = dev/rasm86.cmd dev/link86.cmd dev/lib86.cmd dev/xref86.cmd \
             dev/sid86.cmd
BASICTOOLS = dev/pbasic.cmd dev/cbas86.cmd dev/crun86.cmd dev/mbasic86.cmd
DEVTOOLS   = $(DRTOOLS) $(BASICTOOLS)
MAINTTOOLS = $(DFORM) $(DCOPY) $(DCOMP) $(HDMAINT)
CHKCPMFS   = $(CMDDIR)/chkcpmfs/chkcpmfs.cmd
RUNZ80 = $(CMDDIR)/runz80/runz80.cmd
DREDIX = $(addprefix $(CMDDIR)/dredix/,dredix.cmd help.edx lsn.edx)
CPM80FILES = $(wildcard cpm80/*)

DIST_DISKS = cpm86-8080.img cpm86-320.img cpm86-320-at.img cpm86-exp-320-at.img cpm86-exp-320.img cpm86-320-dev.img \
    cpm86-chkcpmfs.img cpm86-1440-at.img cpm86-exp-1440-at.img \
    cpm86-720-at.img cpm86-exp-720-at.img

# Tools that are the same whichever kernel the image carries.
SHARED     = $(SETUP) $(CONFIG) $(PRINT) $(DREDIX)

CORETOOLS  = $(PIP) $(STAT) $(SUBMIT) $(ED) $(FUNCTION) \
             $(HELP) $(ASSIGN) $(MFORM) \
             $(HLP) $(DSKMAINT) $(DATPFK) \
             $(TOD) $(SHARED)
EXPCORE    = $(PIP) $(STAT) $(SUBMIT) $(ED) $(HELP) $(TOD) $(ASSIGN) \
             $(MFORM) $(FUNCTION) $(SHARED) $(DSKMAINT) $(HLP) $(TESTSUB) \
             $(DATPFK)
EXPASM     = $(ASM86) $(DDT86) $(GENCMD) $(GENDEF)

STOCKTOOLS = $(CORETOOLS) $(ASMTOOLS) $(DEVTOOLS)
EXPTOOLS   = $(EXPCORE) $(EXPASM) $(DEVTOOLS)
ALLTOOLS = $(STOCKTOOLS) $(CHKCPMFS) $(RUNZ80)
EXPALLTOOLS = $(EXPTOOLS) $(CHKCPMFS) $(RUNZ80)

# Build

all: cpm.sys mbc816.sys mbcv20.sys ad88.sys cpmexp.sys cpmorg.sys commands

.PHONY: all commands clean dist check test test-exp test-320

commands:
	$(MAKE) -C $(CMDDIR)

cpm.sys: cpm86.h86
	cpm86_gencmd cpm86.h86 8080 "CODE[A51,M0000]"
	mv cpm86.cmd cpm.sys


cpmorg.sys: cpm86org.h86
	cpm86_gencmd cpm86org.h86 8080 "CODE[A51,M0000]"
	mv cpm86org.cmd cpmorg.sys

cpmexp.sys: cpm86exp.h86
	cpm86_gencmd cpm86exp.h86 8080 "CODE[A51,M0000]"
	mv cpm86exp.cmd cpmexp.sys

# BIOS-only objects keep their source basenames. The *k intermediates contain
# CCP + BDOS + BIOS, and must never overwrite mbcv20.h86 or mbc816.h86.
mbcv20.sys: mbcv20k.h86
	cpm86_gencmd $< 8080 "CODE[A40]"
	mv mbcv20k.cmd $@

mbcv20.bin: mbcv20.sys
	dd bs=128 skip=1 if=$< of=$@

mbcv20k.h86: cpm.h86 mbcv20.h86
	doscat cpm.h86 > $@
	cat mbcv20.h86 >> $@

mbc816.sys: mbc816k.h86
	cpm86_gencmd $< 8080 "CODE[A40]"
	mv mbc816k.cmd $@

mbc816.bin: mbc816.sys
	dd bs=128 skip=1 if=$< of=$@

mbc816k.h86: cpm.h86 mbc816.h86
	doscat cpm.h86 > $@
	cat mbc816.h86 >> $@

# AD8088 Card for Apple II: upstream mksys.sub specifies segment 4000h.
ad88.sys: ad88.h86
	cpm86_gencmd $< 8080 "CODE[A4000]"
	mv ad88.cmd $@

ad88.h86: cpm.h86 ad88bios.h86
	doscat cpm.h86 > $@
	cat ad88bios.h86 >> $@

ad88bios.h86: apdisks.lib

apdisks.lib: apdisks.def tools/build_disk_tables.sh | commands
	sh tools/build_disk_tables.sh apdisks '$$C'

cpm86.h86: cpm.h86 pcbios.h86
	doscat cpm.h86 > cpm86.h86
	cat pcbios.h86 >> cpm86.h86

cpm86exp.h86: cpmexp.h86 pcbioexp.h86
	doscat cpmexp.h86 > cpm86exp.h86
	cat pcbioexp.h86 >> cpm86exp.h86

cpm86org.h86: cpmorg.h86 pcbioorg.h86
	doscat cpmorg.h86 > cpm86org.h86
	cat pcbioorg.h86 >> cpm86org.h86

cpm.h86: ccp.h86 bdos.h86
	doscat ccp.h86 > cpm.h86
	cat bdos.h86  >> cpm.h86

cpmorg.h86: ccporg.h86 bdosorg.h86
	doscat ccporg.h86 > cpmorg.h86
	cat bdosorg.h86  >> cpmorg.h86

cpmexp.h86: ccpexp.h86 bdosexp.h86
	doscat ccpexp.h86 > cpmexp.h86
	cat bdosexp.h86  >> cpmexp.h86

%.h86: %.a86
	cpm86_asm86 $<

# EXP-only 8080 bridge: bindings follow the assembled CCP; no runtime patches.
ifeq ($(wildcard ccpexp.sym),)
.PHONY: need-ccp-symbols
ccpexp.h86: need-ccp-symbols
endif
ccpexp.sym: ccpexp.h86
	@test -s $@

ccpexp.equ: ccpexp.sym tools/build_ccp_bindings.py
	python3 -B tools/build_ccp_bindings.py $< $@

# ASM86 emits the load image and symbol table together. Reassemble the
# image if its companion is missing, before either output is consumed.
ifeq ($(wildcard bdosexp.sym),)
.PHONY: need-bdos-symbols
bdosexp.h86: need-bdos-symbols
endif
bdosexp.sym: bdosexp.h86
	@test -s $@

bdosbind.equ: bdosexp.sym tools/build_bdos_bindings.py
	python3 -B tools/build_bdos_bindings.py $< $@

pcbioexp.h86: putexp.lib pc816.lib pc816x.lib ccpexp.equ bdosbind.equ lineedit.lib

# GENDEF supplies DPBs only. Symbolic ORGs in PCDISKS.DEF use placement
# constants defined by each BIOS; headers and buffers remain BIOS-owned.
pcdisks.lib: pcdisks.def tools/build_disk_tables.sh commands/gendef/gendef.plm commands/gendef/glit.plb commands/gendef/gtoken.plm | commands
	sh tools/build_disk_tables.sh pcdisks '$$BC'

pcbios.h86 pcbioexp.h86: pcfloppy.lib pcdisks.lib

# Images

cpm86-1440-at.img: commands cpm.sys Makefile diskdefs tools/pack_config_sector.py
	python3 -c "open('$@.wrk','wb').write(bytes([0xE5])*1474560)"
	mkfs.cpm -f cpm86-1440 $@.wrk
	dd if=commands/dskmaint/bootsect.bin of=$@.wrk bs=1 conv=notrunc
	printf '\001\220' | dd of=$@.wrk bs=1 seek=510 conv=notrunc
	dd if=commands/dskmaint/loader.bin of=$@.wrk bs=1 seek=2304 conv=notrunc
	python3 tools/pack_config_sector.py $@.wrk atinit
	cpmcp -T raw -f cpm86-1440 $@.wrk cpm.sys 0:CPM.SYS
	cpmcp -T raw -f cpm86-1440 $@.wrk extra/atinit.cmd 0:ATINIT.CMD
	cpmcp -T raw -f cpm86-1440 $@.wrk $(ALLTOOLS) $(MAINTTOOLS) 0:
	cpmls -T raw -F -f cpm86-1440 $@.wrk '0:*.*'
	mv $@.wrk $@

cpm86-720-at.img: commands cpm.sys Makefile diskdefs tools/pack_config_sector.py
	python3 -c "open('$@.wrk','wb').write(bytes([0xE5])*737280)"
	mkfs.cpm -f cpm86-720 $@.wrk
	dd if=commands/dskmaint/bootsect.bin of=$@.wrk bs=1 conv=notrunc
	printf '\001\110' | dd of=$@.wrk bs=1 seek=510 conv=notrunc
	dd if=commands/dskmaint/loader.bin of=$@.wrk bs=1 seek=2304 conv=notrunc
	python3 tools/pack_config_sector.py $@.wrk atinit
	cpmcp -T raw -f cpm86-720 $@.wrk cpm.sys 0:CPM.SYS
	cpmcp -T raw -f cpm86-720 $@.wrk extra/atinit.cmd 0:ATINIT.CMD
	cpmcp -T raw -f cpm86-720 $@.wrk $(ALLTOOLS) 0:
	cpmls -T raw -F -f cpm86-720 $@.wrk '0:*.*'
	mv $@.wrk $@

cpm86-exp-1440-at.img: commands cpmexp.sys Makefile diskdefs tools/pack_config_sector.py
	python3 -c "open('$@.wrk','wb').write(bytes([0xE5])*1474560)"
	mkfs.cpm -f cpm86-1440 $@.wrk
	dd if=commands/dskmaint/bootsect.bin of=$@.wrk bs=1 conv=notrunc
	printf '\001\220' | dd of=$@.wrk bs=1 seek=510 conv=notrunc
	dd if=commands/dskmaint/loader.bin of=$@.wrk bs=1 seek=2304 conv=notrunc
	python3 tools/pack_config_sector.py $@.wrk atinit
	cpmcp -T raw -f cpm86-1440 $@.wrk cpmexp.sys 0:CPM.SYS
	cpmcp -T raw -f cpm86-1440 $@.wrk extra/atinit.cmd 0:ATINIT.CMD
	cpmcp -T raw -f cpm86-1440 $@.wrk $(EXPALLTOOLS) $(MAINTTOOLS) 0:
	cpmls -T raw -F -f cpm86-1440 $@.wrk '0:*.*'
	mv $@.wrk $@

cpm86-exp-720-at.img: commands cpmexp.sys Makefile diskdefs tools/pack_config_sector.py
	python3 -c "open('$@.wrk','wb').write(bytes([0xE5])*737280)"
	mkfs.cpm -f cpm86-720 $@.wrk
	dd if=commands/dskmaint/bootsect.bin of=$@.wrk bs=1 conv=notrunc
	printf '\001\110' | dd of=$@.wrk bs=1 seek=510 conv=notrunc
	dd if=commands/dskmaint/loader.bin of=$@.wrk bs=1 seek=2304 conv=notrunc
	python3 tools/pack_config_sector.py $@.wrk atinit
	cpmcp -T raw -f cpm86-720 $@.wrk cpmexp.sys 0:CPM.SYS
	cpmcp -T raw -f cpm86-720 $@.wrk extra/atinit.cmd 0:ATINIT.CMD
	cpmcp -T raw -f cpm86-720 $@.wrk $(EXPALLTOOLS) 0:
	cpmls -T raw -F -f cpm86-720 $@.wrk '0:*.*'
	mv $@.wrk $@

cpm86-320-at.img: commands cpm.sys Makefile diskdefs tools/pack_floppy_320.py tools/pack_floppy_order.py \
    tools/pack_config_sector.py
	python3 tools/pack_floppy_320.py $@.wrk --format cpm86-320 \
	    --boot commands/dskmaint/bootsect.bin --loader commands/dskmaint/loader.bin
	python3 tools/pack_config_sector.py $@.wrk atinit
	cpmcp -f cpm86-320 $@.wrk cpm.sys 0:CPM.SYS
	cpmcp -f cpm86-320 $@.wrk extra/atinit.cmd 0:ATINIT.CMD
	cpmcp -f cpm86-320 $@.wrk $(CORETOOLS) $(ASMTOOLS) 0:
	cpmls -F -f cpm86-320 $@.wrk '0:*.*'
	$(TWIST) twist $@.wrk $@
	rm -f $@.wrk

cpm86-exp-320-at.img: commands cpmexp.sys Makefile diskdefs tools/pack_floppy_320.py tools/pack_floppy_order.py \
    tools/pack_config_sector.py
	python3 tools/pack_floppy_320.py $@.wrk --format cpm86-320 \
	    --boot commands/dskmaint/bootsect.bin --loader commands/dskmaint/loader.bin
	python3 tools/pack_config_sector.py $@.wrk atinit
	cpmcp -f cpm86-320 $@.wrk cpmexp.sys 0:CPM.SYS
	cpmcp -f cpm86-320 $@.wrk extra/atinit.cmd 0:ATINIT.CMD
	cpmcp -f cpm86-320 $@.wrk $(CORETOOLS) $(ASMTOOLS) 0:
	cpmls -F -f cpm86-320 $@.wrk '0:*.*'
	$(TWIST) twist $@.wrk $@
	rm -f $@.wrk

cpm86-320.img: commands cpm.sys Makefile diskdefs tools/pack_floppy_320.py tools/pack_floppy_order.py
	python3 tools/pack_floppy_320.py $@.wrk --format cpm86-320 \
	    --boot commands/dskmaint/bootsect.bin --loader commands/dskmaint/loader.bin
	cpmcp -f cpm86-320 $@.wrk cpm.sys 0:CPM.SYS
	cpmcp -f cpm86-320 $@.wrk $(CORETOOLS) $(ASMTOOLS) 0:
	cpmls -F -f cpm86-320 $@.wrk '0:*.*'
	$(TWIST) twist $@.wrk $@
	rm -f $@.wrk

cpm86-exp-320.img: commands cpmexp.sys Makefile diskdefs tools/pack_floppy_320.py tools/pack_floppy_order.py
	python3 tools/pack_floppy_320.py $@.wrk --format cpm86-320 \
	    --boot commands/dskmaint/bootsect.bin --loader commands/dskmaint/loader.bin
	cpmcp -f cpm86-320 $@.wrk cpmexp.sys 0:CPM.SYS
	cpmcp -f cpm86-320 $@.wrk $(CORETOOLS) $(ASMTOOLS) 0:
	cpmls -F -f cpm86-320 $@.wrk '0:*.*'
	$(TWIST) twist $@.wrk $@
	rm -f $@.wrk

cpm86-320-dev.img: commands Makefile diskdefs tools/pack_floppy_320.py tools/pack_floppy_order.py
	python3 tools/pack_floppy_320.py $@.wrk --format cpm86-320 \
	    --boot commands/dskmaint/bootsect.bin --loader commands/dskmaint/loader.bin
	cpmcp -f cpm86-320 $@.wrk $(PIP) $(SUBMIT) $(ED) $(DEVTOOLS) 0:
	cpmls -F -f cpm86-320 $@.wrk '0:*.*'
	$(TWIST) twist $@.wrk $@
	rm -f $@.wrk

cpm86-8080.img: commands $(CPM80FILES) Makefile diskdefs tools/pack_floppy_320.py tools/pack_floppy_order.py cpm80/
	python3 tools/pack_floppy_320.py $@.wrk --format cpm86-320 \
	    --boot commands/dskmaint/bootsect.bin --loader commands/dskmaint/loader.bin
	cpmcp -f cpm86-320 $@.wrk $(CPM80FILES) $(RUNZ80) 0:
	cpmls -F -f cpm86-320 $@.wrk '0:*.*'
	$(TWIST) twist $@.wrk $@
	rm -f $@.wrk

cpm86-chkcpmfs.img: commands cpm.sys Makefile diskdefs tools/pack_floppy_320.py tools/pack_floppy_order.py
	python3 tools/pack_floppy_320.py $@.wrk --format cpm86-320 \
	    --boot commands/dskmaint/bootsect.bin --loader commands/dskmaint/loader.bin
	cpmcp -f cpm86-320 $@.wrk cpm.sys 0:CPM.SYS
	cpmcp -f cpm86-320 $@.wrk $(PIP) $(STAT) $(CHKCPMFS) $(MAINTTOOLS) 0:
	cpmls -F -f cpm86-320 $@.wrk '0:*.*'
	$(TWIST) twist $@.wrk $@
	rm -f $@.wrk

.PHONY: chkcpmfs-live-images
chkcpmfs-live-images: cpm86-chkcpmfs.img

dist: disks.zip

disks.zip: Makefile $(DIST_DISKS) README.md LICENSE.md LICENSE-bis.md diskdefs tools/pack_floppy_order.py
	$(RM) $@.tmp.zip
	zip -j $@.tmp.zip $(DIST_DISKS) README.md LICENSE.md LICENSE-bis.md diskdefs tools/pack_floppy_order.py
	mv $@.tmp.zip $@

# Test

test: dist
	./cpm86-320

test-exp: dist
	./cpm86-exp-320

# Check

# Frozen references and pinned hashes guard source cleanup against code drift.
.PHONY: check
check: cpm.sys cpmorg.sys cpmexp.sys commands tools/test_kernel_baseline.py tools/test_kernel_guards.py \
    tools/kernel-baseline.json
	$(MAKE) -C commands/disk check
	python3 tools/test_kernel_baseline.py
	python3 tools/test_bios_layout.py
	python3 tools/test_floppy_mapping.py
	python3 tools/test_cpm86_rtc_date.py
	python3 tools/test_exp_loader_errors.py
	python3 -B tools/test_century_display.py
	python3 -B tools/test_editor.py
	python3 tools/test_kernel_guards.py
	$(MAKE) -C commands/chkcpmfs check-bdos

# Raw floppy maintenance checks; live tests use disposable images only.
.PHONY: check-disk check-disk-live
check-disk:
	$(MAKE) -C commands/disk check

check-disk-live: all
	python3 tools/test_cpm86_disk_commands_live.py

# Native floppy boot/read/write tests on both BIOS variants.
.PHONY: check-floppy-live
check-floppy-live: cpm.sys cpmexp.sys commands
	python3 tools/test_cpm86_floppy_boot.py

# Execute built hard-disk capacity/addressing routines; no physical disks.
.PHONY: check-hd-capacity
check-hd-capacity: cpm.sys cpmexp.sys
	$(MAKE) -C commands/hdmaint check
	python3 tools/test_hd_capacity.py

# EXP execution and command-line editing use disposable PCE images.
.PHONY: check-exp-live check-reconstruction
check-exp-live: cpmexp.sys commands
	python3 tools/test_exp_bridge.py --editor

# Manual reconstruction tooling is independent of the production build.
check-reconstruction:
	python3 tools/test_asm_reconstruction.py

# Clean

clean:
	$(MAKE) -C $(CMDDIR) clean
	rm -rf *.h86 *.lst *.sym *.log
	rm -f bdosbind.equ ccpexp.equ
	rm -rf cpm86.cmd cpm.sys
	rm -rf cpm86exp.cmd cpmexp.sys
	rm -rf cpm86org.cmd cpmorg.sys
	rm -rf cpm86-720-at.img cpm86-exp-720-at.img
	rm -rf cpm86-1440-at.img cpm86-exp-1440-at.img
	rm -rf cpm86-exp-320.img cpm86-exp-320-at.img cpm86-320-at.img cpm86-320.img cpm86-320-dev.img cpm86-chkcpmfs.img cpm86-8080.img
	rm -rf *.img.wrk
	rm -f mbc816.sys mbcv20.sys mbc816.bin mbcv20.bin ad88.sys apdisks.lib pcdisks.lib
	rm -f mbc816k.cmd mbcv20k.cmd ad88.cmd
	# Remove outputs left by the former MBC target names.
	rm -f cpm816.sys cpmv20.sys cpm816.bin cpmv20.bin
	rm -rf *.xxd

clean-images:
	rm -rf cpm86-720-at.img cpm86-exp-720-at.img
	rm -rf cpm86-1440-at.img cpm86-exp-1440-at.img
	rm -rf cpm86-exp-320.img cpm86-exp-320-at.img cpm86-320-at.img cpm86-320.img cpm86-320-dev.img cpm86-chkcpmfs.img cpm86-8080.img
