# HELP — Intel PL/M compilation, link/locate, then GENCMD packaging.
# The indexed database (help.hlp) is built by ../helphlp.
# all builds the declared tools; test validates them; clean removes generated files.

CMDINFO=cmdinfo
INTEL_PLM86=intel_plm86
INTEL_ASM86=intel_asm86
INTEL_LOC86=intel_loc86
INTEL_LINK86=intel_link86
INTEL_OH86=intel_oh86
GENCMD=cpm86_gencmd

TOOLS=help.cmd

.PHONY: all test clean
.DELETE_ON_ERROR:
all: $(TOOLS)

# BBB and MMM for gencmd's data[bBBB,mMMM,xfff], derived from help.mp2:
#   BBB = start of dats segment / 16 (e.g. 1000)
#   MMM = static DATA plus the larger shipped index (14 records on CCP/M,
#   7 on CP/M). Each record takes 8 paragraphs. Add one for inclusive MAXB
#   and round the total up to a multiple of 200h paragraphs (8 KiB).
HELP_INDEX_RECORDS = 14
PARA = sub(/H$$/,"",s); sub(/.$$/,"",s); sub(/^0+/,"",s); print tolower(s); exit
HELP_BASE = $(shell awk '/DATS +DATA/{s=$$1; $(PARA)}' help.mp2)
HELP_MEM  = $(shell awk '/MEMORY +MEMORY/{s=$$1; $(PARA)}' help.mp2)
HELP_MIN  = $(shell need=$$((0x$(HELP_MEM) - 0x$(HELP_BASE) + 8 * $(HELP_INDEX_RECORDS) + 1)); \
                    printf '%x' $$(((need + 0x1ff) / 0x200 * 0x200)))

help.cmd: help.h86 help.mp2 Makefile
	@test -n "$(HELP_BASE)" -a -n "$(HELP_MEM)" || \
	  { echo "help: cannot derive DATS/MEMORY from help.mp2"; exit 1; }
	$(GENCMD) $< 'data[b$(HELP_BASE) m$(HELP_MIN) xfff]'
	$(CMDINFO) $@

help.lnk: help.obj scd.obj Makefile
	$(INTEL_LINK86) scd.obj, help.obj to $@

%.loc %.mp2: %.lnk Makefile
	$(INTEL_LOC86) $< 'od(sm(code,dats,data,stack,const))' \
		'ad(sm(code(0),dats(10000h)))' 'ss(stack(+32))'  to $*.loc

$(TOOLS:.cmd=.h86): %.h86: %.loc %.mp2 Makefile
	$(INTEL_OH86) $<
	mv $*.hex $@

%.obj: %.a86 Makefile $(wildcard *.lib *.equ *.def *.inc)
	$(INTEL_ASM86) $<

%.obj: %.plm Makefile $(wildcard *.lit *.def *.equ *.lib *.h *.dcl *.inc *.ext)
	$(INTEL_PLM86) $< debug 'optimize(3)' xref

clean:
	rm -f *.sys *.loc *.cmd *.obj *.h86 *.sym *.lin *.lst *.prn
	rm -f *.loc *.mp? *.lnk

# Compare the ordered group types with the command’s expected memory layout.
test: all tests/groups.txt
	@set -e; for file in $(TOOLS); do \
	    echo "Checking $$file"; \
	    report=$$($(CMDINFO) "$$file"); \
	    printf '%s\n' "$$report" | sed -n 's/.*TYPE(\([^)]*\)).*/\1/p' | diff tests/groups.txt -; \
	done
	@$(CMDINFO) help.cmd | grep -q 'TYPE(02,DATA).*MIN([^)]*=8192)' || \
	  { echo "help.cmd: expected 8 KiB DATA minimum"; exit 1; }
