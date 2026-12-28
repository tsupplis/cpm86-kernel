# ASM80 — local command build.
# all builds the declared tools; test validates them; clean removes generated files.

CMDINFO=cmdinfo
TOOLS=asm80.cmd

ASM86=cpm86_asm86
GENCMD=cpm86_gencmd

.PHONY: all test clean
.DELETE_ON_ERROR:
all: $(TOOLS)

# ENDA follows the stack. The use factor needs at least one full 256-byte
# symbol block between ENDA and the last available byte.
ASM80_SYMTAB = 10
ASM80_END = $(shell awk -F '[[:space:]]+' '{for (i=2; i<=NF; i++) if ($$i=="ENDA") {print $$(i-1); exit}}' asm80.sym)
ASM80_MIN = $(shell printf '%x' $$((0x$(ASM80_END)/16+1+0x$(ASM80_SYMTAB))))

asm80.cmd: asm80.h86 asm80.sym Makefile
	@test -n "$(ASM80_END)" || \
	  { echo "asm80: cannot derive ENDA from asm80.sym"; exit 1; }
	$(GENCMD) $< 8080 'code[m$(ASM80_MIN) xfff]'

%.h86 %.sym: %.a86 Makefile
	$(ASM86) $<
	[ -s $*.h86 ] && [ -s $*.sym ]

clean:
	$(RM) *.prn *.lst *.h86 *.sym *.cmd

# Compare the ordered group types with the command’s expected memory layout.
test: all tests/groups.txt
	@set -e; for file in $(TOOLS); do \
	    echo "Checking $$file"; \
	    report=$$($(CMDINFO) "$$file"); \
	    printf '%s\n' "$$report" | sed -n 's/.*TYPE(\([^)]*\)).*/\1/p' | diff tests/groups.txt -; \
	done
