.PHONY: all test clean
.DELETE_ON_ERROR:
DIST_DISKS = cpm86-8080.img cpm86-320.img cpm86-320-at.img cpm86-exp-320-at.img cpm86-exp-320.img cpm86-320-dev.img \
    cpm86-chkcpmfs.img cpm86-1440-at.img cpm86-exp-1440-at.img \
    cpm86-720-at.img cpm86-exp-720-at.img
all: $(DIST_DISKS)

# 320K disks store side 1 in reverse cylinder order (pcbios.a86 SETUP_INTREG),
# so cpmtools has to work on an untwisted copy that is twisted back at the end.
PYTHON ?= python3
TWIST = $(PYTHON) ../tools/pack_floppy_order.py

# Every distribution uses rebuilt tools wherever a ../commands/ counterpart exists.
CMDDIR   = ../commands
ASM80    = $(CMDDIR)/asm80/asm80.cmd
HEXCOM   = $(CMDDIR)/hexcom/hexcom.cmd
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
DEVTOOLS   = $(DRTOOLS) $(BASICTOOLS) $(ASM80) $(HEXCOM)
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

# Format one empty image per geometry. Each disk recipe populates its own copy.
BOOT = ../commands/dskmaint/bootsect.bin
LOADER = ../commands/dskmaint/loader.bin
PACK = $(PYTHON) -B ../tools/pack_media.py
MEDIA_INPUTS = Makefile diskdefs ../tools/pack_media.py $(BOOT) $(LOADER)

blank320.tmp: $(MEDIA_INPUTS) ../tools/pack_floppy_320.py
	$(PACK) blank $@ --size 320
	mkfs.cpm -f cpm86-320 $@
	$(PYTHON) -B ../tools/pack_floppy_320.py $@ --formatted --format cpm86-320 \
	    --boot $(BOOT) --loader $(LOADER)

blank720.tmp blank1440.tmp: blank%.tmp: $(MEDIA_INPUTS)
	$(PACK) blank $@ --size $*
	mkfs.cpm -f cpm86-$* $@
	$(PACK) install $@ --size $* --boot $(BOOT) --loader $(LOADER)

# Images

cpm86-1440-at.img: blank1440.tmp ../extra/atinit.cmd $(ALLTOOLS) $(MAINTTOOLS) ../kernel/cpm.sys Makefile ../tools/pack_config_sector.py
	cp blank1440.tmp $@.wrk
	$(PYTHON) ../tools/pack_config_sector.py $@.wrk atinit
	cpmcp -T raw -f cpm86-1440 $@.wrk ../kernel/cpm.sys 0:CPM.SYS
	cpmcp -T raw -f cpm86-1440 $@.wrk ../extra/atinit.cmd 0:ATINIT.CMD
	cpmcp -T raw -f cpm86-1440 $@.wrk $(ALLTOOLS) $(MAINTTOOLS) 0:
	cpmls -T raw -F -f cpm86-1440 $@.wrk '0:*.*'
	mv $@.wrk $@

cpm86-720-at.img: blank720.tmp ../extra/atinit.cmd $(ALLTOOLS) ../kernel/cpm.sys Makefile ../tools/pack_config_sector.py
	cp blank720.tmp $@.wrk
	$(PYTHON) ../tools/pack_config_sector.py $@.wrk atinit
	cpmcp -T raw -f cpm86-720 $@.wrk ../kernel/cpm.sys 0:CPM.SYS
	cpmcp -T raw -f cpm86-720 $@.wrk ../extra/atinit.cmd 0:ATINIT.CMD
	cpmcp -T raw -f cpm86-720 $@.wrk $(ALLTOOLS) 0:
	cpmls -T raw -F -f cpm86-720 $@.wrk '0:*.*'
	mv $@.wrk $@

cpm86-exp-1440-at.img: blank1440.tmp ../extra/atinit.cmd $(EXPALLTOOLS) $(MAINTTOOLS) ../kernel/cpmexp.sys Makefile ../tools/pack_config_sector.py
	cp blank1440.tmp $@.wrk
	$(PYTHON) ../tools/pack_config_sector.py $@.wrk atinit
	cpmcp -T raw -f cpm86-1440 $@.wrk ../kernel/cpmexp.sys 0:CPM.SYS
	cpmcp -T raw -f cpm86-1440 $@.wrk ../extra/atinit.cmd 0:ATINIT.CMD
	cpmcp -T raw -f cpm86-1440 $@.wrk $(EXPALLTOOLS) $(MAINTTOOLS) 0:
	cpmls -T raw -F -f cpm86-1440 $@.wrk '0:*.*'
	mv $@.wrk $@

cpm86-exp-720-at.img: blank720.tmp ../extra/atinit.cmd $(EXPALLTOOLS) ../kernel/cpmexp.sys Makefile ../tools/pack_config_sector.py
	cp blank720.tmp $@.wrk
	$(PYTHON) ../tools/pack_config_sector.py $@.wrk atinit
	cpmcp -T raw -f cpm86-720 $@.wrk ../kernel/cpmexp.sys 0:CPM.SYS
	cpmcp -T raw -f cpm86-720 $@.wrk ../extra/atinit.cmd 0:ATINIT.CMD
	cpmcp -T raw -f cpm86-720 $@.wrk $(EXPALLTOOLS) 0:
	cpmls -T raw -F -f cpm86-720 $@.wrk '0:*.*'
	mv $@.wrk $@

cpm86-320-at.img: blank320.tmp ../extra/atinit.cmd $(CORETOOLS) $(ASMTOOLS) ../kernel/cpm.sys Makefile ../tools/pack_floppy_order.py \
    ../tools/pack_config_sector.py
	cp blank320.tmp $@.wrk
	$(PYTHON) ../tools/pack_config_sector.py $@.wrk atinit
	cpmcp -f cpm86-320 $@.wrk ../kernel/cpm.sys 0:CPM.SYS
	cpmcp -f cpm86-320 $@.wrk ../extra/atinit.cmd 0:ATINIT.CMD
	cpmcp -f cpm86-320 $@.wrk $(CORETOOLS) $(ASMTOOLS) 0:
	cpmls -F -f cpm86-320 $@.wrk '0:*.*'
	$(TWIST) twist $@.wrk $@
	rm -f $@.wrk

cpm86-exp-320-at.img: blank320.tmp ../extra/atinit.cmd $(CORETOOLS) $(ASMTOOLS) ../kernel/cpmexp.sys Makefile ../tools/pack_floppy_order.py \
    ../tools/pack_config_sector.py
	cp blank320.tmp $@.wrk
	$(PYTHON) ../tools/pack_config_sector.py $@.wrk atinit
	cpmcp -f cpm86-320 $@.wrk ../kernel/cpmexp.sys 0:CPM.SYS
	cpmcp -f cpm86-320 $@.wrk ../extra/atinit.cmd 0:ATINIT.CMD
	cpmcp -f cpm86-320 $@.wrk $(CORETOOLS) $(ASMTOOLS) 0:
	cpmls -F -f cpm86-320 $@.wrk '0:*.*'
	$(TWIST) twist $@.wrk $@
	rm -f $@.wrk

cpm86-320.img: blank320.tmp $(CORETOOLS) $(ASMTOOLS) ../kernel/cpm.sys Makefile ../tools/pack_floppy_order.py
	cp blank320.tmp $@.wrk
	cpmcp -f cpm86-320 $@.wrk ../kernel/cpm.sys 0:CPM.SYS
	cpmcp -f cpm86-320 $@.wrk $(CORETOOLS) $(ASMTOOLS) 0:
	cpmls -F -f cpm86-320 $@.wrk '0:*.*'
	$(TWIST) twist $@.wrk $@
	rm -f $@.wrk

cpm86-exp-320.img: blank320.tmp $(CORETOOLS) $(ASMTOOLS) ../kernel/cpmexp.sys Makefile ../tools/pack_floppy_order.py
	cp blank320.tmp $@.wrk
	cpmcp -f cpm86-320 $@.wrk ../kernel/cpmexp.sys 0:CPM.SYS
	cpmcp -f cpm86-320 $@.wrk $(CORETOOLS) $(ASMTOOLS) 0:
	cpmls -F -f cpm86-320 $@.wrk '0:*.*'
	$(TWIST) twist $@.wrk $@
	rm -f $@.wrk

cpm86-320-dev.img: blank320.tmp $(PIP) $(SUBMIT) $(ED) $(DEVTOOLS) Makefile ../tools/pack_floppy_order.py
	cp blank320.tmp $@.wrk
	cpmcp -f cpm86-320 $@.wrk $(PIP) $(SUBMIT) $(ED) $(DEVTOOLS) 0:
	cpmls -F -f cpm86-320 $@.wrk '0:*.*'
	$(TWIST) twist $@.wrk $@
	rm -f $@.wrk

cpm86-8080.img: blank320.tmp $(CPM80FILES) $(RUNZ80) Makefile ../tools/pack_floppy_order.py ../cpm80/
	cp blank320.tmp $@.wrk
	cpmcp -f cpm86-320 $@.wrk $(CPM80FILES) $(RUNZ80) 0:
	cpmls -F -f cpm86-320 $@.wrk '0:*.*'
	$(TWIST) twist $@.wrk $@
	rm -f $@.wrk

cpm86-chkcpmfs.img: blank320.tmp $(PIP) $(STAT) $(CHKCPMFS) $(MAINTTOOLS) ../kernel/cpm.sys Makefile ../tools/pack_floppy_order.py
	cp blank320.tmp $@.wrk
	cpmcp -f cpm86-320 $@.wrk ../kernel/cpm.sys 0:CPM.SYS
	cpmcp -f cpm86-320 $@.wrk $(PIP) $(STAT) $(CHKCPMFS) $(MAINTTOOLS) 0:
	cpmls -F -f cpm86-320 $@.wrk '0:*.*'
	$(TWIST) twist $@.wrk $@
	rm -f $@.wrk

# Read native 8080 tools back from each development disk.
test: all
	@set -e; tmp=tests/work; mkdir -p "$$tmp"; \
	trap 'rm -rf "$$tmp"' EXIT HUP INT TERM; \
	for image in cpm86-320-dev.img cpm86-720-at.img cpm86-exp-720-at.img \
	             cpm86-1440-at.img cpm86-exp-1440-at.img; do \
	    disk=$$image; \
	    case $$image in \
	        *320*) disk=$$tmp/dev.img; $(TWIST) untwist $$image "$$disk"; format='-f cpm86-320' ;; \
	        *720*) format='-T raw -f cpm86-720' ;; \
	        *1440*) format='-T raw -f cpm86-1440' ;; \
	    esac; \
	    for source in $(ASM80) $(HEXCOM); do \
	        cpmcp $$format "$$disk" 0:$${source##*/} "$$tmp/tool.cmd" && \
	        cmp $$source "$$tmp/tool.cmd" || { echo "$$image: missing or incorrect $$source"; exit 1; }; \
	    done; \
	done

clean:
	$(RM) -r tests/work
	$(RM) blank320.tmp blank720.tmp blank1440.tmp
	$(RM) $(DIST_DISKS) *.img.wrk
