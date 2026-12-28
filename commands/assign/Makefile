RASM86 = pcdev_rasm86
LINK86 = pcdev_linkcmd

.PHONY: all test clean
.DELETE_ON_ERROR:

all: assign.cmd

# RASM-86 can return success and leave an object after an assembly error.
assign.obj: assign.a86 Makefile
	unix2dos $<
	$(RM) $@
	@$(RASM86) $< $$ pz sz > assign.log 2>&1 || { cat assign.log; exit 1; }
	cat assign.log
	grep -qE 'Number of errors: +0\.' assign.log

# The 8080 model combines code, data and stack in one CODE group.
assign.cmd: assign.obj Makefile
	$(LINK86) assign '[$$sz, cod[ori[0]], dat[ori[0],max[0]]]'
	cmdinfo $@

test: assign.cmd tests/groups.txt
	@report=$$(cmdinfo $<) || exit 1; \
	printf '%s\n' "$$report" | sed -n 's/.*TYPE(\([^)]*\)).*/\1/p' | diff tests/groups.txt -

clean:
	$(RM) assign.cmd assign.obj assign.log assign.sym assign.lst assign.prn
