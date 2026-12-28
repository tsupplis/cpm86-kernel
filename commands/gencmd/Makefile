# GENCMD — Intel PL/M compilation, link/locate, then GENCMD packaging.
# all builds the declared tools; test validates them; clean removes generated files.

CMDINFO=cmdinfo
INTEL_PLM86=intel_plm86
INTEL_ASM86=intel_asm86
INTEL_LOC86=intel_loc86
INTEL_LINK86=intel_link86
INTEL_OH86=intel_oh86
GENCMD=cpm86_gencmd

TOOLS=gencmd.cmd

.PHONY: all test clean
.DELETE_ON_ERROR:
all: $(TOOLS)

# BBB and MMM for gencmd's data[bBBB,mMMM,xfff], derived from gencmd.mp2:
#   BBB = start of dats segment / 16 (e.g. 1000)
#   MMM = static paragraphs + one 128-byte output record.
GENCMD_WORK = 8
PARA = sub(/H$$/,"",s); sub(/.$$/,"",s); sub(/^0+/,"",s); print tolower(s); exit
GENCMD_BASE = $(shell awk '/DATS +DATA/{s=$$1; $(PARA)}' gencmd.mp2)
GENCMD_MEM  = $(shell awk '/MEMORY +MEMORY/{s=$$1; $(PARA)}' gencmd.mp2)
GENCMD_MIN  = $(shell printf '%x' $$((0x$(GENCMD_MEM)-0x$(GENCMD_BASE)+0x$(GENCMD_WORK))))

gencmd.cmd: gencmd.h86 gencmd.mp2 Makefile
	@test -n "$(GENCMD_BASE)" -a -n "$(GENCMD_MEM)" || \
	  { echo "gencmd: cannot derive DATS/MEMORY from gencmd.mp2"; exit 1; }
	$(GENCMD) $< 'data[b$(GENCMD_BASE) m$(GENCMD_MIN) xfff]'
	$(CMDINFO) $@

%.cmd: %.h86 gencmd.mp2 Makefile
	@test -n "$(GENCMD_BASE)" -a -n "$(GENCMD_MEM)" || \
	  { echo "gencmd: cannot derive DATS/MEMORY from gencmd.mp2"; exit 1; }
	$(GENCMD) $< 'data[b$(GENCMD_BASE) m$(GENCMD_MIN) xfff]'
	$(CMDINFO) $@

gencmd.lnk: gencmd.obj scd.obj Makefile
	$(INTEL_LINK86) scd.obj, gencmd.obj to $@

%.loc %.mp2: %.lnk Makefile
	$(INTEL_LOC86) $< 'od(sm(code,dats,data,stack,const))' \
		'ad(sm(code(0),dats(10000h)))' 'ss(stack(+32))' to $*.loc

$(TOOLS:.cmd=.h86): %.h86: %.loc %.mp2 Makefile
	$(INTEL_OH86) $<
	mv $*.hex $@

%.obj: %.a86 Makefile
	$(INTEL_ASM86) $<

%.obj: %.plm Makefile $(wildcard *.lit *.def *.equ *.lib *.h *.dcl *.inc)
	$(INTEL_PLM86) $< debug 'optimize(3)' xref

clean:
	$(MAKE) -C tests clean
	rm -f *.sys *.loc *.cmd *.obj *.h86 *.sym *.lin *.lst *.prn ccpmtest.img
	rm -f *.loc *.mp? *.lnk

test: all
	@result=0; \
	$(MAKE) -C tests && $(MAKE) -C tests test OPTIONS='data[b$(GENCMD_BASE) m$(GENCMD_MIN) xfff]' || result=$$?; \
	$(MAKE) -C tests clean || exit 1; \
	exit $$result
