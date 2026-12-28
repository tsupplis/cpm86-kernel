ASM86=cpm86_asm86
GENCMD=cpm86_gencmd

TOOLS=print.cmd

.PHONY: all test clean
.DELETE_ON_ERROR:
all: $(TOOLS)

# Separate CODE/DATA groups; GENCMD retains the original record padding.
%.cmd: %.h86 Makefile
	$(GENCMD) $<
	@cmdinfo $@

%.h86: %.a86 Makefile
	$(ASM86) $<


clean:
	$(RM) -r tests/work
	rm -f *.cmd *.obj *.h86 *.sym *.lst *.prn *.log

# Verify the ordered groups of the built command.
test: all tests/groups.txt
	@report=$$(cmdinfo print.cmd) || exit 1; \
	printf '%s\n' "$$report" | sed -n 's/.*TYPE(\([^)]*\)).*/\1/p' | diff tests/groups.txt -
