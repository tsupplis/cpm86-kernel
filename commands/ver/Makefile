ASM86=cpm86_asm86
GENCMD=cpm86_gencmd

.PHONY: all test clean
.DELETE_ON_ERROR:
all: ver.cmd

ver.cmd: ver.h86 Makefile
	$(GENCMD) $<
	cmdinfo $@

ver.h86: ver.a86 Makefile
	$(ASM86) $<

test: all tests/groups.txt
	@set -e; for file in ver.cmd; do \
	    echo "Checking $$file"; \
	    report=$$(cmdinfo "$$file"); \
	    printf '%s\n' "$$report" | sed -n 's/.*TYPE(\([^)]*\)).*/\1/p' | diff tests/groups.txt -; \
	done

clean:
	$(RM) ver.cmd ver.h86 ver.lst ver.sym
