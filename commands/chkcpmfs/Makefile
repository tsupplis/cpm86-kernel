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

.PHONY: all check check-bdos check-live clean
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
	rm -rf test/__pycache__
	rm -f *.sys *.loc *.cmd *.obj *.h86 *.sym *.lin *.lst *.prn
	rm -f *.mp? *.lnk

check: all check-bdos
	$(PYTHON) test/parameters.py
	@set -e; for file in $(TOOLS); do $(CMDINFO) $$file; done

check-bdos: all
	$(PYTHON) test/check.py
	$(PYTHON) test/repairs.py
	$(PYTHON) test/saturation.py
	$(PYTHON) test/cache.py

check-live: all
	$(MAKE) -C ../.. chkcpmfs-live-images
	$(PYTHON) test/live.py
	$(PYTHON) test/live_repair.py
