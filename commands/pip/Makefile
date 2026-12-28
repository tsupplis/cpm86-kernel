INTEL_PLM86=intel_plm86
INTEL_ASM86=intel_asm86
INTEL_LOC86=intel_loc86
INTEL_LINK86=intel_link86
INTEL_OH86=intel_oh86
GENCMD=cpm86_gencmd
CPM_ASM86=cpm86_asm86

TOOLS=pip.cmd 

SNIPPETS=

all: $(TOOLS) $(SNIPPETS)

# BBB and MMM for gencmd's data[bBBB,mMMM,xfff], derived from pip.mp2:
#   BBB = start of dats segment / 16 (e.g. 1000)
#   MMM = static paragraphs + two buffers of two 128-byte records each.
# MAXB is the last byte, so MAXB - .MEMORY needs one extra paragraph.
PIP_WORK = 21
PARA = sub(/H$$/,"",s); sub(/.$$/,"",s); sub(/^0+/,"",s); print tolower(s); exit
PIP_BASE = $(shell awk '/DATS +DATA/{s=$$1; $(PARA)}' pip.mp2)
PIP_MEM  = $(shell awk '/MEMORY +MEMORY/{s=$$1; $(PARA)}' pip.mp2)
PIP_MIN  = $(shell printf '%x' $$((0x$(PIP_MEM)-0x$(PIP_BASE)+0x$(PIP_WORK))))

pip.cmd: pip.h86 pip.mp2 Makefile
	@test -n "$(PIP_BASE)" -a -n "$(PIP_MEM)" || \
	  { echo "pip: cannot derive DATS/MEMORY from pip.mp2"; exit 1; }
	$(GENCMD) $< 'data[b$(PIP_BASE) m$(PIP_MIN) xfff]'
	cmdinfo $@

pip.lnk: pip.obj inpout.obj scd1.obj Makefile
	$(INTEL_LINK86) scd1.obj, inpout.obj, pip.obj to $@

%.loc %.mp2: %.lnk Makefile
	$(INTEL_LOC86) $< 'od(sm(code,dats,data,stack,const))' \
		'ad(sm(code(0),dats(10000h)))' 'ss(stack(+32))'  to $*.loc

# Optional base-page and BDOS diagnostic. Keep its listing and binary
# separate from the shipped PIP command and the automatic copy checks.
.PHONY: bptest.cmd
bptest.cmd: tests/work/bptest.cmd

tests/work/bptest.cmd: tests/bptest.a86 Makefile
	mkdir -p tests/work
	cp $< tests/work/
	cd tests/work && unix2dos bptest.a86 && $(CPM_ASM86) bptest.a86
	cd tests/work && $(GENCMD) bptest.h86 8080
	cmdinfo $@

$(TOOLS:.cmd=.h86): %.h86: %.loc %.mp2 Makefile
	$(INTEL_OH86) $<
	mv $*.hex $@

%.obj: %.a86
	$(INTEL_ASM86) $^

%.obj: %.plm
	$(INTEL_PLM86) $^ debug 'optimize(3)' xref

clean:
	$(RM) -r tests/work
	rm -f *.sys *.loc *.cmd *.obj *.h86 *.sym *.lin *.lst *.prn
	rm -f *.loc *.mp? *.lnk

# PIP pads the last 128-byte record with zeros. Compare the entire output.
.PHONY: all test clean
test: all scd1.a86
	@set -e; mkdir -p tests/work; trap '$(RM) -r tests/work' EXIT; \
	cp pip.cmd scd1.a86 tests/work/; \
	(cd tests/work && \
	    dd if=scd1.a86 of=expected bs=128 conv=sync && \
	    emu2 pip.cmd t1.prn=scd1.a86 && cmp expected t1.prn && \
	    EMU2_DRIVE_A="$$PWD" emu2 pip.cmd a:t2.prn=scd1.a86 && cmp expected t2.prn && \
	    emu2 pip.cmd t3.prn=scd1.a86,scd1.a86 && cat expected expected | cmp - t3.prn && \
	    emu2 pip.cmd 't4.prn=scd1.a86[V]' && cmp expected t4.prn)
