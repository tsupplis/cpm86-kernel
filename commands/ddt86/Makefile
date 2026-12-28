# DDT86 — Intel PL/M compilation, link/locate, then GENCMD packaging.
# all builds the declared tools; test validates them; clean removes generated files.

CMDINFO=cmdinfo
INTEL_PLM86=intel_plm86
INTEL_ASM86=intel_asm86
INTEL_LINK86=intel_link86
INTEL_LOC86=intel_loc86
INTEL_OH86=intel_oh86
ASM86=cpm86_asm86
GENCMD=cpm86_gencmd
RASM86=pcdev_rasm86
PLI86=drplicpm_pc
PLILINK86=drplicpm_link
EMU2=emu2

TOOLS=gentab.cmd ddt86.cmd

.PHONY: all test clean
.DELETE_ON_ERROR:
all: $(TOOLS)

#  Minimum code group gencmd must record, in paragraphs: the start of ??SEG as
#  listed in ass86.mp2.  Dividing a hex address by 16 is just dropping its last
#  digit, and ??SEG is paragraph-aligned, so no arithmetic is needed.
DDTMIN = $(shell awk '/\?\?SEG/{s=$$1; sub(/H$$/,"",s); sub(/.$$/,"",s); sub(/^0+/,"",s); print tolower(s); exit}' ass86.mp2)

ddt86.cmd: ddt86m.h86 ass86.mp2 Makefile
	@test -n "$(DDTMIN)" || { echo "ddt86: cannot derive ??SEG from ass86.mp2"; exit 1; }
	$(GENCMD) $< 8080 'code[m$(DDTMIN)]'
	mv ddt86m.cmd ddt86.cmd

ddt86m.h86: ddt86.h86 dis86.h86 ass86.h86 Makefile
	doscat $(filter %.h86,$^) > $@

ddt86.h86: ddt86.a86 Makefile
	$(ASM86) ddt86 '$$fi'

dis86.h86: dis86.abs Makefile
	$(INTEL_OH86) $< to $@

dis86.abs: dislnk86.obj dis86.obj ins86.obj Makefile
	$(INTEL_LINK86) dislnk86.obj, dis86.obj, ins86.obj to $(basename $@).lnk
	$(INTEL_LOC86) $(basename $@).lnk to $@ \
        'ad(sm(dats(0),code(0h)))' 'od(sm(dats,code,const,data))'

ass86.h86: ass86.abs ass86.mp2 Makefile
	$(INTEL_OH86) $< to $@

ass86.lnk: asslnk86.obj asmtab.obj ass86.obj dis86.abs Makefile
	$(INTEL_LINK86) asslnk86.obj, asmtab.obj, ass86.obj, 'po(dis86.abs)' \
        to $@

%.abs %.mp2: %.lnk Makefile
	$(INTEL_LOC86) $< to $*.abs \
        'ad(sm(dats(0),code(0h)))' 'od(sm(dats,code,const,data))'

# DDT86 consumes the checked-in tables. GENTAB regeneration is separate
# so a failed run cannot overwrite the bootstrap inputs (ccpm86-kernel #37).
dis86.obj: optab.dat | validate-opcodes
asmtab.obj ins86.obj: optab.lit | validate-opcodes

# Check bootstrap inputs before compiling any table consumer. OPTAB.LIT
# preserves input order and OPTAB.DAT groups the same names by length.
.PHONY: validate-opcodes
validate-opcodes: op86.dat optab.lit optab.dat
	@awk -F"'" ' \
	  FILENAME == "op86.dat" { \
	    sub(/\r$$/, ""); if ($$0 == "$$") done = 1; \
	    if (done) next; \
	    names[++n] = $$0; sub(/:$$/, "", names[n]); \
	    len = length($$0); ops[len] = ops[len] " " $$0; next \
	  } \
	  FILENAME == "optab.lit" && /^[[:space:]]*[A-Z]/ { \
	    sub(/^[[:space:]]*/, ""); sub(/\$$.*/, ""); \
	    if ($$0 != names[++i]) bad = 1 \
	  } \
	  FILENAME == "optab.dat" { \
	    for (j = 2; j <= NF; j += 2) actual = actual " " $$j \
	  } \
	  END { \
	    for (j = 2; j <= 6; j++) expected = expected ops[j]; \
	    exit (!done || !n || bad || i != n || actual != expected) \
	  }' $^ || { echo "op86.dat disagrees with optab.lit or optab.dat"; exit 1; }

.PHONY: tables
tables: build/optab.dat build/optab.lit

build/%.dat build/%.lit: gentab.cmd op86.dat Makefile
	mkdir -p build
	@set -e; tmp=$$(mktemp -d); \
	trap 'rm -rf "$$tmp"' EXIT HUP INT TERM; \
	cp gentab.cmd op86.dat "$$tmp/"; \
	(cd "$$tmp" && $(EMU2) gentab.cmd); \
	for file in optab.dat optab.lit; do \
	  test -s "$$tmp/$$file" || { echo "gentab.cmd did not produce $$file"; exit 1; }; \
	done; \
	mv "$$tmp/optab.dat" "$$tmp/optab.lit" build/

# Leave the first 100h DATA bytes for the CP/M base page. An origin of
# zero puts the file titles there. PL/I needs another 41h paragraphs at
# startup. Round the minimum to 8 KiB (DFh loaded + 121h = 200h paragraphs).
gentab.cmd: gentab.obj Makefile
	$(PLILINK86) gentab=gentab '[data[add[121]]]'

cpmif.obj: cpmif.a86 Makefile
	$(RASM86) $<

%.obj: %.asm Makefile
	$(INTEL_ASM86) $<

%.obj: %.pli Makefile
	$(PLI86) $< \$$d

%.obj: %.plm Makefile
	$(INTEL_PLM86) $< debug 'optimize(2)' 'pagewidth(100)' xref

clean:
	$(RM) -r tests/work
	$(RM) build/optab.dat build/optab.lit
	rm -f *.sys *.cmd *.obj *.exe *.map *.h86 *.sym
	rm -f *.lin *.lst *.prn ddt86m.h86 *.abs *.lnk *.mp?

test: all tests/groups.txt
	@report=$$($(CMDINFO) ddt86.cmd) && \
	    printf '%s\n' "$$report" | sed -n 's/.*TYPE(\([^)]*\)).*/\1/p' | diff tests/groups.txt -
	@set -e; mkdir -p tests/work; trap '$(RM) -r tests/work' EXIT; \
	cp gentab.cmd op86.dat tests/work/; \
	(cd tests/work && $(EMU2) gentab.cmd); \
	cmp optab.dat tests/work/optab.dat; \
	cmp optab.lit tests/work/optab.lit
	@set -e; for file in $(TOOLS); do $(CMDINFO) $$file; done
	@$(CMDINFO) gentab.cmd | grep -q 'TYPE(02,DATA).*MIN([^)]*=8192)' || \
	  { echo "gentab.cmd: expected 8 KiB DATA minimum"; exit 1; }
