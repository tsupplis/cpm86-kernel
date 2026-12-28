# HELPHLP — indexed HELP database. Builds help.hlp from help.dat with the
# native HELP [C] indexer of ../help/help.cmd (run under emu2).

HELPCMD=../help/help.cmd

.PHONY: all test clean
.DELETE_ON_ERROR:

all: help.hlp

# Approved exception B12. HELPHLP may ask HELP to build a missing
# HELP.CMD for the native [C] indexer. HELP owns the executable.
$(HELPCMD):
	$(MAKE) -C ../help help.cmd

# HELP's native indexer requires CRLF. Convert a temporary copy so the
# repository's text remains editable without rebuilding a malformed index.
# Tabs compact space runs in that copy only; displayed columns are asserted
# identical, preserving space on the 320 KB system disk.
help.hlp: $(HELPCMD) help.dat Makefile
	mkdir -p helpwrk
	cp $(HELPCMD) helpwrk/help.cmd
	LC_ALL=C unexpand -a help.dat > helpwrk/help.dat
	LC_ALL=C expand helpwrk/help.dat | cmp - help.dat
	unix2dos helpwrk/help.dat
	$(RM) helpwrk/help.hlp
	cd helpwrk && emu2 help.cmd '[C]'
	test -s helpwrk/help.hlp
	mv helpwrk/help.hlp $@

clean:
	$(RM) -r tests/work
	$(RM) help.hlp helpwrk/help.cmd helpwrk/help.dat helpwrk/help.hlp
	@test ! -d helpwrk || rmdir helpwrk

test: all tests/test_help_style.py help.dat
	@set -e; mkdir -p tests/work; trap '$(RM) -r tests/work' EXIT; \
	TMPDIR="$(CURDIR)/tests/work" python3 -B tests/test_help_style.py help.dat
