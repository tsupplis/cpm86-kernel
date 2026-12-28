INTEL_PLM86=intel_plm86
INTEL_ASM86=intel_asm86
INTEL_LOC86=intel_loc86
INTEL_LINK86=intel_link86
INTEL_OH86=intel_oh86
ASM86=cpm86_asm86
GENCMD=cpm86_gencmd

TOOLS=submit.cmd

SNIPPETS=

all: $(TOOLS) $(SNIPPETS)

# BBB and MMM for gencmd's data[bBBB,mMMM,xfff], derived from submit.mp2:
#   BBB = start of dats segment / 16 (e.g. 1000)
#   MMM = (start of memory segment - start of dats segment) / 16
PARA = sub(/H$$/,"",s); sub(/.$$/,"",s); sub(/^0+/,"",s); print tolower(s); exit
SUBMIT_BASE = $(shell awk '/DATS +DATA/{s=$$1; $(PARA)}' submit.mp2)
SUBMIT_MEM  = $(shell awk '/MEMORY +MEMORY/{s=$$1; $(PARA)}' submit.mp2)
SUBMIT_MIN  = $(shell printf '%x' $$((0x$(SUBMIT_MEM)-0x$(SUBMIT_BASE))))

submit.cmd: submit.h86 submit.mp2 Makefile
	@test -n "$(SUBMIT_BASE)" -a -n "$(SUBMIT_MEM)" || \
	  { echo "submit: cannot derive DATS/MEMORY from submit.mp2"; exit 1; }
	$(GENCMD) $< 'data[b$(SUBMIT_BASE) m$(SUBMIT_MIN) xfff]'
	cmdinfo $@

# scd links first so its entry stub lands at code offset 0.
# Unlike pip, the stack sits between dats and the PL/M data: the shipped binary
# has SP=0130h with PL/M data starting just above it.  PL/M-86 contributes its
# own stack to the group, so +16 (not +46) is what lands stack_base on 0130h.
submit.lnk: submit.obj scd.obj Makefile
	$(INTEL_LINK86) scd.obj, submit.obj to $@

%.loc %.mp2: %.lnk Makefile
	$(INTEL_LOC86) $< 'od(sm(code,dats,stack,data,const))' \
		'ad(sm(code(0),dats(10000h),const(109f0h)))' 'ss(stack(+16))'  to $*.loc

$(TOOLS:.cmd=.h86): %.h86: %.loc %.mp2 Makefile
	$(INTEL_OH86) $<
	mv $*.hex $@

%.obj: %.a86 Makefile
	$(INTEL_ASM86) $<

%.h86: %.a86 Makefile
	$(ASM86) $<

%.obj: %.plm Makefile
	$(INTEL_PLM86) $< debug 'optimize(3)' xref

clean:
	$(RM) -r tests/work
	rm -f *.sys *.loc *.cmd *.obj *.h86 *.sym *.lin *.lst *.prn
	rm -f *.loc *.mp? *.lnk *.hex '$$$$$$.sub'

# The CCP consumes two 128-byte records in reverse order. Only the length,
# command, NUL and dollar terminator are defined in each record.
.PHONY: all test clean
FIXTURES = tests/testa.sub tests/testb.sub tests/testc.sub
test: all $(FIXTURES)
	@set -e; mkdir -p tests/work; trap '$(RM) -r tests/work' EXIT; \
	cp submit.cmd $(FIXTURES) tests/work/; \
	(set -e; cd tests/work; \
	    printf '\004STAT\000$$' > stat.ref; printf '\003DIR\000$$' > dir.ref; \
	    for f in $(notdir $(FIXTURES)); do \
	        $(RM) '$$$$$$.sub'; emu2 submit.cmd "$$f"; \
	        test "$$(wc -c < '$$$$$$.sub')" -eq 256; \
	        dd if='$$$$$$.sub' bs=1 count=7 | cmp - stat.ref; \
	        dd if='$$$$$$.sub' bs=1 skip=128 count=6 | cmp - dir.ref; \
	        echo "PASS: $$f"; \
	    done)
