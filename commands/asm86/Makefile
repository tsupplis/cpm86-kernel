# ASM86 — Intel PL/M compilation, link/locate, then GENCMD packaging.
# all builds the declared tools; test validates them; clean removes generated files.

CMDINFO=cmdinfo
INTEL_PLM86=intel_plm86
INTEL_ASM86=intel_asm86
INTEL_LOC86=intel_loc86
INTEL_LINK86=intel_link86
INTEL_OH86=intel_oh86
GENCMD=cpm86_gencmd

TOOLS=asm86.cmd

.PHONY: all test clean
.DELETE_ON_ERROR:
all: $(TOOLS)

# BBB and MMM for gencmd's data[bBBB,mMMM,xfff], derived from asm86.mp2:
#   BBB = start of const segment / 16
#   MMM = (start of memory segment - start of const segment) / 16 + symbol table
# Both segments are paragraph-aligned, so /16 is just dropping the last hex
# digit.  DRI's note gave 100h (4K) of symbol table; this build has long used
# 490h (~18K) instead - keep it, 4K is very tight for a macro assembler.
ASM86_SYMTAB = 490
PARA = sub(/H$$/,"",s); sub(/.$$/,"",s); sub(/^0+/,"",s); print tolower(s); exit
ASM86_BASE = $(shell awk '/CONST +CONST/{s=$$1; $(PARA)}' asm86.mp2)
ASM86_MEM  = $(shell awk '/MEMORY +MEMORY/{s=$$1; $(PARA)}' asm86.mp2)
ASM86_MIN  = $(shell printf '%x' $$((0x$(ASM86_MEM)-0x$(ASM86_BASE)+0x$(ASM86_SYMTAB))))

asm86.cmd: asm86.h86 asm86.mp2 Makefile
	@test -n "$(ASM86_BASE)" -a -n "$(ASM86_MEM)" || \
	  { echo "asm86: cannot derive CONST/MEMORY from asm86.mp2"; exit 1; }
	$(GENCMD) $< 'data[b$(ASM86_BASE), m$(ASM86_MIN), xfff]'
	$(CMDINFO) $@

asm86.h86: asm86.loc asm86.mp2 Makefile
	$(INTEL_OH86) asm86.loc to asm86.hex
	mv asm86.hex $@

%.loc %.mp2: %.mod Makefile
	$(INTEL_LOC86) $< nopublics 'ad(sm(code(0))) od(sm(code,const,stack))' to $*.loc

asm86.mod: c86lnk.obj mainp.obj f21.mod f22.mod Makefile
	$(INTEL_LINK86) c86lnk.obj,mainp.obj,f21.mod,f22.mod to $@

f21.mod: f11.mod f12.mod f13.mod Makefile
	$(INTEL_LINK86) f11.mod,f12.mod,f13.mod to $@

f22.mod: f14.mod f15.mod f16.mod Makefile
	$(INTEL_LINK86) f14.mod,f15.mod,f16.mod to $@

f11.mod: cmac1.obj cmac2.obj cmac3.obj cmac4.obj cmac5.obj Makefile
	$(INTEL_LINK86) cmac1.obj, cmac2.obj, cmac3.obj, cmac4.obj, cmac5.obj to $@

f12.mod: mnem1.obj mnem2.obj mnem3.obj mnem4.obj symb.obj Makefile
	$(INTEL_LINK86) mnem1.obj,mnem2.obj,mnem3.obj,mnem4.obj,symb.obj to $@

f13.mod: io.obj subr1.obj subr2.obj files.obj scan.obj Makefile
	$(INTEL_LINK86) io.obj,subr1.obj,subr2.obj,files.obj,scan.obj to $@

f14.mod: print.obj predef.obj ermod.obj text.obj outp.obj Makefile
	$(INTEL_LINK86) print.obj,predef.obj,ermod.obj,text.obj,outp.obj to $@

f15.mod: expr.obj brexpr.obj pseud1.obj pseud2.obj cmsubr.obj Makefile
	$(INTEL_LINK86) expr.obj,brexpr.obj,pseud1.obj,pseud2.obj,cmsubr.obj to $@

f16.mod: instr.obj dline.obj global.obj cm.obj cm2.obj Makefile
	$(INTEL_LINK86) instr.obj,dline.obj,global.obj,cm.obj,cm2.obj to $@

%.obj: %.a86 Makefile
	$(INTEL_ASM86) $<

# Explicit PL/M includes also make a removed input a build error.
brexpr.obj: macro.lit brexpr.x86 ermod.ext exglob.ext
cm.obj: macro.lit equals.lit struc.lit cmacd.lit ermod.lit scan.ext ermod.ext cm2.ext \
    cm.lit global.ext
cm2.obj: macro.lit equals.lit struc.lit cmacd.lit cm.lit symb.ext subr1.ext subr2.ext \
    scan.ext files.ext exglob.ext
cmac1.obj cmac2.obj cmac3.obj cmac4.obj cmac5.obj: macro.lit cmacd.lit equals.lit \
    cmac.lit
cmsubr.obj: macro.lit equals.lit cmacd.lit outp.lit scan.ext subr1.ext subr2.ext outp.ext \
    ermod.ext cmsubr.x86
dline.obj: macro.lit struc.lit equals.lit ermod.lit subr1.ext subr2.ext scan.ext \
    print.ext instr.ext pseud1.ext pseud2.ext ermod.ext symb.ext exglob.ext dline.x86 \
    cm.ext
ermod.obj: macro.lit struc.lit ermod.lit subr1.ext subr2.ext print.ext global.ext
expr.obj: macro.lit expr.x86 ermod.ext exglob.ext subr2.ext bnf.tex
files.obj: macro.lit struc.lit dev.lit io.ext subr1.ext subr2.ext text.ext global.ext
global.obj: macro.lit struc.lit subr2.ext
instr.obj: macro.lit struc.lit cmacd.lit equals.lit ermod.lit subr1.ext expr.ext symb.ext \
    scan.ext ermod.ext cmsubr.ext instr.x86
mainp.obj: macro.lit struc.lit equals.lit dev.lit ermod.lit subr2.ext io.ext files.ext \
    outp.ext scan.ext print.ext symb.ext ermod.ext mglob.ext text.ext dline.ext
mnem1.obj mnem2.obj mnem3.obj mnem4.obj: mnem.lit cmlink.ext
outp.obj: macro.lit struc.lit outp.lit subr2.ext files.ext global.ext
predef.obj: macro.lit equals.lit
print.obj: macro.lit struc.lit dev.lit files.ext subr2.ext global.ext text.ext
pseud1.obj: macro.lit struc.lit equals.lit pseud1.x86 outp.lit subr2.ext print.ext \
    scan.ext symb.ext expr.ext ermod.ext outp.ext global.ext
pseud2.obj: macro.lit struc.lit equals.lit ermod.lit files.ext subr1.ext subr2.ext \
    scan.ext print.ext expr.ext ermod.ext pseud2.x86
scan.obj: macro.lit struc.lit equals.lit files.ext predef.ext subr2.ext print.ext \
    global.ext
subr1.obj text.obj: macro.lit
subr2.obj: macro.lit struc.lit io.ext
symb.obj: macro.lit equals.lit struc.lit dev.lit mnem.ext subr1.ext subr2.ext files.ext \
    text.ext io.ext

%.obj: %.plm Makefile
	$(INTEL_PLM86) $< debug 'optimize(2)' xref

clean:
	rm -f *.sys *.cmd *.obj *.sym *.lin *.lst *.mod *.mp1 *.mp2 *.loc *.h86

# Compare the ordered group types with the command’s expected memory layout.
test: all tests/groups.txt
	@set -e; for file in $(TOOLS); do \
	    echo "Checking $$file"; \
	    report=$$($(CMDINFO) "$$file"); \
	    printf '%s\n' "$$report" | sed -n 's/.*TYPE(\([^)]*\)).*/\1/p' | diff tests/groups.txt -; \
	done
