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

all: kernel commands

.PHONY: all kernel commands clean dist check test test-exp test-320

commands: | kernel
	$(MAKE) -C $(CMDDIR)

kernel:
	$(MAKE) -C kernel all

$(addprefix kernel/,cpm.sys cpmorg.sys cpmexp.sys mbc816.sys mbcv20.sys ad88.sys): | kernel
	@test -s $@

# Images

cpm86-1440-at.img: commands kernel/cpm.sys Makefile diskdefs tools/pack_config_sector.py
	python3 -c "open('$@.wrk','wb').write(bytes([0xE5])*1474560)"
	mkfs.cpm -f cpm86-1440 $@.wrk
	dd if=commands/dskmaint/bootsect.bin of=$@.wrk bs=1 conv=notrunc
	printf '\001\220' | dd of=$@.wrk bs=1 seek=510 conv=notrunc
	dd if=commands/dskmaint/loader.bin of=$@.wrk bs=1 seek=2304 conv=notrunc
	python3 tools/pack_config_sector.py $@.wrk atinit
	cpmcp -T raw -f cpm86-1440 $@.wrk kernel/cpm.sys 0:CPM.SYS
	cpmcp -T raw -f cpm86-1440 $@.wrk extra/atinit.cmd 0:ATINIT.CMD
	cpmcp -T raw -f cpm86-1440 $@.wrk $(ALLTOOLS) $(MAINTTOOLS) 0:
	cpmls -T raw -F -f cpm86-1440 $@.wrk '0:*.*'
	mv $@.wrk $@

cpm86-720-at.img: commands kernel/cpm.sys Makefile diskdefs tools/pack_config_sector.py
	python3 -c "open('$@.wrk','wb').write(bytes([0xE5])*737280)"
	mkfs.cpm -f cpm86-720 $@.wrk
	dd if=commands/dskmaint/bootsect.bin of=$@.wrk bs=1 conv=notrunc
	printf '\001\110' | dd of=$@.wrk bs=1 seek=510 conv=notrunc
	dd if=commands/dskmaint/loader.bin of=$@.wrk bs=1 seek=2304 conv=notrunc
	python3 tools/pack_config_sector.py $@.wrk atinit
	cpmcp -T raw -f cpm86-720 $@.wrk kernel/cpm.sys 0:CPM.SYS
	cpmcp -T raw -f cpm86-720 $@.wrk extra/atinit.cmd 0:ATINIT.CMD
	cpmcp -T raw -f cpm86-720 $@.wrk $(ALLTOOLS) 0:
	cpmls -T raw -F -f cpm86-720 $@.wrk '0:*.*'
	mv $@.wrk $@

cpm86-exp-1440-at.img: commands kernel/cpmexp.sys Makefile diskdefs tools/pack_config_sector.py
	python3 -c "open('$@.wrk','wb').write(bytes([0xE5])*1474560)"
	mkfs.cpm -f cpm86-1440 $@.wrk
	dd if=commands/dskmaint/bootsect.bin of=$@.wrk bs=1 conv=notrunc
	printf '\001\220' | dd of=$@.wrk bs=1 seek=510 conv=notrunc
	dd if=commands/dskmaint/loader.bin of=$@.wrk bs=1 seek=2304 conv=notrunc
	python3 tools/pack_config_sector.py $@.wrk atinit
	cpmcp -T raw -f cpm86-1440 $@.wrk kernel/cpmexp.sys 0:CPM.SYS
	cpmcp -T raw -f cpm86-1440 $@.wrk extra/atinit.cmd 0:ATINIT.CMD
	cpmcp -T raw -f cpm86-1440 $@.wrk $(EXPALLTOOLS) $(MAINTTOOLS) 0:
	cpmls -T raw -F -f cpm86-1440 $@.wrk '0:*.*'
	mv $@.wrk $@

cpm86-exp-720-at.img: commands kernel/cpmexp.sys Makefile diskdefs tools/pack_config_sector.py
	python3 -c "open('$@.wrk','wb').write(bytes([0xE5])*737280)"
	mkfs.cpm -f cpm86-720 $@.wrk
	dd if=commands/dskmaint/bootsect.bin of=$@.wrk bs=1 conv=notrunc
	printf '\001\110' | dd of=$@.wrk bs=1 seek=510 conv=notrunc
	dd if=commands/dskmaint/loader.bin of=$@.wrk bs=1 seek=2304 conv=notrunc
	python3 tools/pack_config_sector.py $@.wrk atinit
	cpmcp -T raw -f cpm86-720 $@.wrk kernel/cpmexp.sys 0:CPM.SYS
	cpmcp -T raw -f cpm86-720 $@.wrk extra/atinit.cmd 0:ATINIT.CMD
	cpmcp -T raw -f cpm86-720 $@.wrk $(EXPALLTOOLS) 0:
	cpmls -T raw -F -f cpm86-720 $@.wrk '0:*.*'
	mv $@.wrk $@

cpm86-320-at.img: commands kernel/cpm.sys Makefile diskdefs tools/pack_floppy_320.py tools/pack_floppy_order.py \
    tools/pack_config_sector.py
	python3 tools/pack_floppy_320.py $@.wrk --format cpm86-320 \
	    --boot commands/dskmaint/bootsect.bin --loader commands/dskmaint/loader.bin
	python3 tools/pack_config_sector.py $@.wrk atinit
	cpmcp -f cpm86-320 $@.wrk kernel/cpm.sys 0:CPM.SYS
	cpmcp -f cpm86-320 $@.wrk extra/atinit.cmd 0:ATINIT.CMD
	cpmcp -f cpm86-320 $@.wrk $(CORETOOLS) $(ASMTOOLS) 0:
	cpmls -F -f cpm86-320 $@.wrk '0:*.*'
	$(TWIST) twist $@.wrk $@
	rm -f $@.wrk

cpm86-exp-320-at.img: commands kernel/cpmexp.sys Makefile diskdefs tools/pack_floppy_320.py tools/pack_floppy_order.py \
    tools/pack_config_sector.py
	python3 tools/pack_floppy_320.py $@.wrk --format cpm86-320 \
	    --boot commands/dskmaint/bootsect.bin --loader commands/dskmaint/loader.bin
	python3 tools/pack_config_sector.py $@.wrk atinit
	cpmcp -f cpm86-320 $@.wrk kernel/cpmexp.sys 0:CPM.SYS
	cpmcp -f cpm86-320 $@.wrk extra/atinit.cmd 0:ATINIT.CMD
	cpmcp -f cpm86-320 $@.wrk $(CORETOOLS) $(ASMTOOLS) 0:
	cpmls -F -f cpm86-320 $@.wrk '0:*.*'
	$(TWIST) twist $@.wrk $@
	rm -f $@.wrk

cpm86-320.img: commands kernel/cpm.sys Makefile diskdefs tools/pack_floppy_320.py tools/pack_floppy_order.py
	python3 tools/pack_floppy_320.py $@.wrk --format cpm86-320 \
	    --boot commands/dskmaint/bootsect.bin --loader commands/dskmaint/loader.bin
	cpmcp -f cpm86-320 $@.wrk kernel/cpm.sys 0:CPM.SYS
	cpmcp -f cpm86-320 $@.wrk $(CORETOOLS) $(ASMTOOLS) 0:
	cpmls -F -f cpm86-320 $@.wrk '0:*.*'
	$(TWIST) twist $@.wrk $@
	rm -f $@.wrk

cpm86-exp-320.img: commands kernel/cpmexp.sys Makefile diskdefs tools/pack_floppy_320.py tools/pack_floppy_order.py
	python3 tools/pack_floppy_320.py $@.wrk --format cpm86-320 \
	    --boot commands/dskmaint/bootsect.bin --loader commands/dskmaint/loader.bin
	cpmcp -f cpm86-320 $@.wrk kernel/cpmexp.sys 0:CPM.SYS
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

cpm86-chkcpmfs.img: commands kernel/cpm.sys Makefile diskdefs tools/pack_floppy_320.py tools/pack_floppy_order.py
	python3 tools/pack_floppy_320.py $@.wrk --format cpm86-320 \
	    --boot commands/dskmaint/bootsect.bin --loader commands/dskmaint/loader.bin
	cpmcp -f cpm86-320 $@.wrk kernel/cpm.sys 0:CPM.SYS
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
check: all
	$(MAKE) -C kernel check
	$(MAKE) -C commands/disk check
	$(MAKE) -C commands/chkcpmfs check-bdos

# Raw floppy maintenance checks; live tests use disposable images only.
.PHONY: check-disk check-disk-live
check-disk:
	$(MAKE) -C commands/disk check

check-disk-live: all
	python3 tools/test_cpm86_disk_commands_live.py

# Native floppy boot/read/write tests on both BIOS variants.
.PHONY: check-floppy-live
check-floppy-live: kernel/cpm.sys kernel/cpmexp.sys commands
	python3 tools/test_cpm86_floppy_boot.py

# Execute built hard-disk capacity/addressing routines; no physical disks.
.PHONY: check-hd-capacity
check-hd-capacity: kernel/cpm.sys kernel/cpmexp.sys
	$(MAKE) -C commands/hdmaint check
	python3 tools/test_hd_capacity.py

# EXP execution and command-line editing use disposable PCE images.
.PHONY: check-exp-live check-reconstruction
check-exp-live: kernel/cpmexp.sys commands
	python3 tools/test_exp_bridge.py --editor

# Manual reconstruction tooling is independent of the production build.
check-reconstruction:
	python3 tools/test_asm_reconstruction.py

# Clean

clean: clean-images
	$(MAKE) -C $(CMDDIR) clean
	$(MAKE) -C kernel clean
	$(RM) disks.zip disks.zip.tmp.zip *.img.wrk

clean-images:
	rm -rf cpm86-720-at.img cpm86-exp-720-at.img
	rm -rf cpm86-1440-at.img cpm86-exp-1440-at.img
	rm -rf cpm86-exp-320.img cpm86-exp-320-at.img cpm86-320-at.img cpm86-320.img cpm86-320-dev.img cpm86-chkcpmfs.img cpm86-8080.img
