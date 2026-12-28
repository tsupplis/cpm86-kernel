# CHKCPMFS — CP/M allocation checks and confirmed metadata repairs.

CMDINFO=cmdinfo
PYTHON=python3 -B
INTEL_PLM86=intel_plm86
INTEL_ASM86=intel_asm86
INTEL_LOC86=intel_loc86
INTEL_LINK86=intel_link86
INTEL_OH86=intel_oh86
GENCMD=cpm86_gencmd

TOOLS=chkcpmfs.cmd

.PHONY: all test clean
.DELETE_ON_ERROR:

all: $(TOOLS)

PARA = sub(/H$$/,"",s); sub(/.$$/,"",s); sub(/^0+/,"",s); print tolower(s); exit
GENCMD_BASE = $(shell awk '/DATS +DATA/{s=$$1; $(PARA)}' chkcpmfs.mp2)
GENCMD_MEM  = $(shell awk '/MEMORY +MEMORY/{s=$$1; $(PARA)}' chkcpmfs.mp2)
GENCMD_MIN  = $(shell printf '%x' $$((0x$(GENCMD_MEM)-0x$(GENCMD_BASE))))

chkcpmfs.cmd: chkcpmfs.h86 chkcpmfs.mp2 Makefile
	@test -n "$(GENCMD_BASE)" -a -n "$(GENCMD_MEM)" || \
	  { echo "chkcpmfs: cannot derive DATS/MEMORY from chkcpmfs.mp2"; exit 1; }
	$(GENCMD) $< 'data[b$(GENCMD_BASE) m$(GENCMD_MIN) xfff]'
	$(CMDINFO) $@

chkcpmfs.lnk: chkcpmfs.obj scd.obj rawio.obj Makefile
	$(INTEL_LINK86) scd.obj, rawio.obj, chkcpmfs.obj to $@

%.loc %.mp2: %.lnk Makefile
	$(INTEL_LOC86) $< 'od(sm(code,dats,data,stack,const))' \
		'ad(sm(code(0),dats(10000h)))' 'ss(stack(+512))' to $*.loc

$(TOOLS:.cmd=.h86): %.h86: %.loc %.mp2 Makefile
	$(INTEL_OH86) $<
	mv $*.hex $@

%.obj: %.a86 Makefile
	$(INTEL_ASM86) $<

%.obj: %.plm Makefile
	$(INTEL_PLM86) $< debug 'optimize(3)' xref

clean:
	$(RM) -r tests/work
	rm -f *.sys *.loc *.cmd *.obj *.h86 *.sym *.lin *.lst *.prn
	rm -f *.mp? *.lnk

KERNEL ?= ../../kernel/tests/work
IMAGES = $(KERNEL)/os.img $(wildcard $(KERNEL)/os-native.img)
# The component providing STAT handles both protection and status. Otherwise
# the kernel's command set provides SET and SHOW separately.
ifneq ($(wildcard ../stat),)
STATUS = ../stat/stat.cmd
STATUS_ARGS = --stat
else
STATUS = ../set/set.cmd ../show/show.cmd
endif
# Only a guest that recognises FAT supplies a command-level diagnostic.
FAT = $(wildcard ../../tests/fat-refusal.txt)
test: all $(IMAGES) $(KERNEL)/blank.img $(KERNEL)/pce.cfg $(STATUS) $(FAT)
	mkdir -p tests/work
	@set -e; trap '$(RM) -r tests/work' EXIT; \
	export TMPDIR="$(CURDIR)/tests/work" PYTHONDONTWRITEBYTECODE=1 PYTHONOPTIMIZE=0; \
	$(PYTHON) tests/test_parameters.py; \
	for file in $(TOOLS); do $(CMDINFO) $$file; done; \
	$(PYTHON) tests/test_check.py; \
	$(PYTHON) tests/test_repairs.py; \
	$(PYTHON) tests/test_saturation.py; \
	$(PYTHON) tests/test_cache.py; \
	for image in $(IMAGES); do \
	    echo "CHKCPMFS: $$image"; \
	    $(PYTHON) tests/test_live.py "$$image" $(STATUS_ARGS) $(addprefix --fat ,$(FAT)); \
	    $(PYTHON) tests/test_live_repair.py "$$image" $(STATUS_ARGS); \
	done
