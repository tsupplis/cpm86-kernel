RASM86=pcdev_rasm86
LINK86=pcdev_linkcmd

TOOLS=tod.cmd

SNIPPETS=

all: $(TOOLS) $(SNIPPETS)

tod.obj: tod.a86 baselib.a86 tinylib.a86

%.cmd: %.obj Makefile
	$(LINK86) $* '[$$sz]'
	cmdinfo $@

%.obj: %.a86 Makefile
	$(RASM86) $< $$ pz sz
	[ -f "$@" ]


clean:
	$(RM) -r tests/work
	rm -f *.sys *.loc *.cmd *.obj *.h86 *.sym *.lin *.lst *.prn ccpmtest.img
	rm -f *.loc *.mp? *.lnk


.PHONY: all test clean

test: all tests/test_check.py
	@set -e; mkdir -p tests/work; trap '$(RM) -r tests/work' EXIT; \
	TMPDIR="$(CURDIR)/tests/work" python3 -B tests/test_check.py
