ASM86=cpm86_asm86
GENCMD=cpm86_gencmd

.PHONY: all check clean
.DELETE_ON_ERROR:
all: ver.cmd

ver.cmd: ver.h86 Makefile
	$(GENCMD) $<
	cmdinfo $@

ver.h86: ver.a86 Makefile
	$(ASM86) $<

check: ver.cmd
	cmdinfo $<

clean:
	$(RM) ver.cmd ver.h86 ver.lst ver.sym
