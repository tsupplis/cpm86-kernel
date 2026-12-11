.PHONY: all clean
.DELETE_ON_ERROR:
DIST_DISKS = cpm86-8080.img cpm86-320.img cpm86-320-at.img cpm86-exp-320-at.img cpm86-exp-320.img cpm86-320-dev.img \
    cpm86-chkcpmfs.img cpm86-1440-at.img cpm86-exp-1440-at.img \
    cpm86-720-at.img cpm86-exp-720-at.img
all: $(DIST_DISKS)

# 320K disks store side 1 in reverse cylinder order (pcbios.a86 SETUP_INTREG),
# so cpmtools has to work on an untwisted copy that is twisted back at the end.
TWIST = python3 ../tools/pack_floppy_order.py

# Every distribution uses rebuilt tools wherever a ../commands/ counterpart exists.
CMDDIR   = ../commands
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
DRTOOLS    = ../dev/rasm86.cmd ../dev/link86.cmd ../dev/lib86.cmd ../dev/xref86.cmd \
             ../dev/sid86.cmd
BASICTOOLS = ../dev/pbasic.cmd ../dev/cbas86.cmd ../dev/crun86.cmd ../dev/mbasic86.cmd
DEVTOOLS   = $(DRTOOLS) $(BASICTOOLS)
MAINTTOOLS = $(DFORM) $(DCOPY) $(DCOMP) $(HDMAINT)
CHKCPMFS   = $(CMDDIR)/chkcpmfs/chkcpmfs.cmd
RUNZ80 = $(CMDDIR)/runz80/runz80.cmd
DREDIX = $(addprefix $(CMDDIR)/dredix/,dredix.cmd help.edx lsn.edx)
CPM80FILES = $(wildcard ../cpm80/*)



# Tools that are the same whichever kernel the image carries.
SHARED     = $(CMDDIR)/ver/ver.cmd $(SETUP) $(CONFIG) $(PRINT) $(DREDIX)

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

BOOT_FILES = ../commands/dskmaint/bootsect.bin ../commands/dskmaint/loader.bin

# Images

cpm86-1440-at.img: $(BOOT_FILES) ../extra/atinit.cmd $(ALLTOOLS) $(MAINTTOOLS) ../kernel/cpm.sys Makefile diskdefs ../tools/pack_config_sector.py
	python3 -c "open('$@.wrk','wb').write(bytes([0xE5])*1474560)"
	mkfs.cpm -f cpm86-1440 $@.wrk
	dd if=../commands/dskmaint/bootsect.bin of=$@.wrk bs=1 conv=notrunc
	printf '\001\220' | dd of=$@.wrk bs=1 seek=510 conv=notrunc
	dd if=../commands/dskmaint/loader.bin of=$@.wrk bs=1 seek=2304 conv=notrunc
	python3 ../tools/pack_config_sector.py $@.wrk atinit
	cpmcp -T raw -f cpm86-1440 $@.wrk ../kernel/cpm.sys 0:CPM.SYS
	cpmcp -T raw -f cpm86-1440 $@.wrk ../extra/atinit.cmd 0:ATINIT.CMD
	cpmcp -T raw -f cpm86-1440 $@.wrk $(ALLTOOLS) $(MAINTTOOLS) 0:
	cpmls -T raw -F -f cpm86-1440 $@.wrk '0:*.*'
	mv $@.wrk $@

cpm86-720-at.img: $(BOOT_FILES) ../extra/atinit.cmd $(ALLTOOLS) ../kernel/cpm.sys Makefile diskdefs ../tools/pack_config_sector.py
	python3 -c "open('$@.wrk','wb').write(bytes([0xE5])*737280)"
	mkfs.cpm -f cpm86-720 $@.wrk
	dd if=../commands/dskmaint/bootsect.bin of=$@.wrk bs=1 conv=notrunc
	printf '\001\110' | dd of=$@.wrk bs=1 seek=510 conv=notrunc
	dd if=../commands/dskmaint/loader.bin of=$@.wrk bs=1 seek=2304 conv=notrunc
	python3 ../tools/pack_config_sector.py $@.wrk atinit
	cpmcp -T raw -f cpm86-720 $@.wrk ../kernel/cpm.sys 0:CPM.SYS
	cpmcp -T raw -f cpm86-720 $@.wrk ../extra/atinit.cmd 0:ATINIT.CMD
	cpmcp -T raw -f cpm86-720 $@.wrk $(ALLTOOLS) 0:
	cpmls -T raw -F -f cpm86-720 $@.wrk '0:*.*'
	mv $@.wrk $@

cpm86-exp-1440-at.img: $(BOOT_FILES) ../extra/atinit.cmd $(EXPALLTOOLS) $(MAINTTOOLS) ../kernel/cpmexp.sys Makefile diskdefs ../tools/pack_config_sector.py
	python3 -c "open('$@.wrk','wb').write(bytes([0xE5])*1474560)"
	mkfs.cpm -f cpm86-1440 $@.wrk
	dd if=../commands/dskmaint/bootsect.bin of=$@.wrk bs=1 conv=notrunc
	printf '\001\220' | dd of=$@.wrk bs=1 seek=510 conv=notrunc
	dd if=../commands/dskmaint/loader.bin of=$@.wrk bs=1 seek=2304 conv=notrunc
	python3 ../tools/pack_config_sector.py $@.wrk atinit
	cpmcp -T raw -f cpm86-1440 $@.wrk ../kernel/cpmexp.sys 0:CPM.SYS
	cpmcp -T raw -f cpm86-1440 $@.wrk ../extra/atinit.cmd 0:ATINIT.CMD
	cpmcp -T raw -f cpm86-1440 $@.wrk $(EXPALLTOOLS) $(MAINTTOOLS) 0:
	cpmls -T raw -F -f cpm86-1440 $@.wrk '0:*.*'
	mv $@.wrk $@

cpm86-exp-720-at.img: $(BOOT_FILES) ../extra/atinit.cmd $(EXPALLTOOLS) ../kernel/cpmexp.sys Makefile diskdefs ../tools/pack_config_sector.py
	python3 -c "open('$@.wrk','wb').write(bytes([0xE5])*737280)"
	mkfs.cpm -f cpm86-720 $@.wrk
	dd if=../commands/dskmaint/bootsect.bin of=$@.wrk bs=1 conv=notrunc
	printf '\001\110' | dd of=$@.wrk bs=1 seek=510 conv=notrunc
	dd if=../commands/dskmaint/loader.bin of=$@.wrk bs=1 seek=2304 conv=notrunc
	python3 ../tools/pack_config_sector.py $@.wrk atinit
	cpmcp -T raw -f cpm86-720 $@.wrk ../kernel/cpmexp.sys 0:CPM.SYS
	cpmcp -T raw -f cpm86-720 $@.wrk ../extra/atinit.cmd 0:ATINIT.CMD
	cpmcp -T raw -f cpm86-720 $@.wrk $(EXPALLTOOLS) 0:
	cpmls -T raw -F -f cpm86-720 $@.wrk '0:*.*'
	mv $@.wrk $@

cpm86-320-at.img: $(BOOT_FILES) ../extra/atinit.cmd $(CORETOOLS) $(ASMTOOLS) ../kernel/cpm.sys Makefile diskdefs ../tools/pack_floppy_320.py ../tools/pack_floppy_order.py \
    ../tools/pack_config_sector.py
	python3 ../tools/pack_floppy_320.py $@.wrk --format cpm86-320 \
	    --boot ../commands/dskmaint/bootsect.bin --loader ../commands/dskmaint/loader.bin
	python3 ../tools/pack_config_sector.py $@.wrk atinit
	cpmcp -f cpm86-320 $@.wrk ../kernel/cpm.sys 0:CPM.SYS
	cpmcp -f cpm86-320 $@.wrk ../extra/atinit.cmd 0:ATINIT.CMD
	cpmcp -f cpm86-320 $@.wrk $(CORETOOLS) $(ASMTOOLS) 0:
	cpmls -F -f cpm86-320 $@.wrk '0:*.*'
	$(TWIST) twist $@.wrk $@
	rm -f $@.wrk

cpm86-exp-320-at.img: $(BOOT_FILES) ../extra/atinit.cmd $(CORETOOLS) $(ASMTOOLS) ../kernel/cpmexp.sys Makefile diskdefs ../tools/pack_floppy_320.py ../tools/pack_floppy_order.py \
    ../tools/pack_config_sector.py
	python3 ../tools/pack_floppy_320.py $@.wrk --format cpm86-320 \
	    --boot ../commands/dskmaint/bootsect.bin --loader ../commands/dskmaint/loader.bin
	python3 ../tools/pack_config_sector.py $@.wrk atinit
	cpmcp -f cpm86-320 $@.wrk ../kernel/cpmexp.sys 0:CPM.SYS
	cpmcp -f cpm86-320 $@.wrk ../extra/atinit.cmd 0:ATINIT.CMD
	cpmcp -f cpm86-320 $@.wrk $(CORETOOLS) $(ASMTOOLS) 0:
	cpmls -F -f cpm86-320 $@.wrk '0:*.*'
	$(TWIST) twist $@.wrk $@
	rm -f $@.wrk

cpm86-320.img: $(BOOT_FILES) $(CORETOOLS) $(ASMTOOLS) ../kernel/cpm.sys Makefile diskdefs ../tools/pack_floppy_320.py ../tools/pack_floppy_order.py
	python3 ../tools/pack_floppy_320.py $@.wrk --format cpm86-320 \
	    --boot ../commands/dskmaint/bootsect.bin --loader ../commands/dskmaint/loader.bin
	cpmcp -f cpm86-320 $@.wrk ../kernel/cpm.sys 0:CPM.SYS
	cpmcp -f cpm86-320 $@.wrk $(CORETOOLS) $(ASMTOOLS) 0:
	cpmls -F -f cpm86-320 $@.wrk '0:*.*'
	$(TWIST) twist $@.wrk $@
	rm -f $@.wrk

cpm86-exp-320.img: $(BOOT_FILES) $(CORETOOLS) $(ASMTOOLS) ../kernel/cpmexp.sys Makefile diskdefs ../tools/pack_floppy_320.py ../tools/pack_floppy_order.py
	python3 ../tools/pack_floppy_320.py $@.wrk --format cpm86-320 \
	    --boot ../commands/dskmaint/bootsect.bin --loader ../commands/dskmaint/loader.bin
	cpmcp -f cpm86-320 $@.wrk ../kernel/cpmexp.sys 0:CPM.SYS
	cpmcp -f cpm86-320 $@.wrk $(CORETOOLS) $(ASMTOOLS) 0:
	cpmls -F -f cpm86-320 $@.wrk '0:*.*'
	$(TWIST) twist $@.wrk $@
	rm -f $@.wrk

cpm86-320-dev.img: $(BOOT_FILES) $(PIP) $(SUBMIT) $(ED) $(DEVTOOLS) Makefile diskdefs ../tools/pack_floppy_320.py ../tools/pack_floppy_order.py
	python3 ../tools/pack_floppy_320.py $@.wrk --format cpm86-320 \
	    --boot ../commands/dskmaint/bootsect.bin --loader ../commands/dskmaint/loader.bin
	cpmcp -f cpm86-320 $@.wrk $(PIP) $(SUBMIT) $(ED) $(DEVTOOLS) 0:
	cpmls -F -f cpm86-320 $@.wrk '0:*.*'
	$(TWIST) twist $@.wrk $@
	rm -f $@.wrk

cpm86-8080.img: $(BOOT_FILES) $(CPM80FILES) $(RUNZ80) Makefile diskdefs ../tools/pack_floppy_320.py ../tools/pack_floppy_order.py ../cpm80/
	python3 ../tools/pack_floppy_320.py $@.wrk --format cpm86-320 \
	    --boot ../commands/dskmaint/bootsect.bin --loader ../commands/dskmaint/loader.bin
	cpmcp -f cpm86-320 $@.wrk $(CPM80FILES) $(RUNZ80) 0:
	cpmls -F -f cpm86-320 $@.wrk '0:*.*'
	$(TWIST) twist $@.wrk $@
	rm -f $@.wrk

cpm86-chkcpmfs.img: $(BOOT_FILES) $(PIP) $(STAT) $(CHKCPMFS) $(MAINTTOOLS) ../kernel/cpm.sys Makefile diskdefs ../tools/pack_floppy_320.py ../tools/pack_floppy_order.py
	python3 ../tools/pack_floppy_320.py $@.wrk --format cpm86-320 \
	    --boot ../commands/dskmaint/bootsect.bin --loader ../commands/dskmaint/loader.bin
	cpmcp -f cpm86-320 $@.wrk ../kernel/cpm.sys 0:CPM.SYS
	cpmcp -f cpm86-320 $@.wrk $(PIP) $(STAT) $(CHKCPMFS) $(MAINTTOOLS) 0:
	cpmls -F -f cpm86-320 $@.wrk '0:*.*'
	$(TWIST) twist $@.wrk $@
	rm -f $@.wrk

clean:
	$(RM) $(DIST_DISKS) *.img.wrk
