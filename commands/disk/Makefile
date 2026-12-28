# DISK — local command build.
# all builds the declared tools; test validates them; clean removes generated files.

CMDINFO=cmdinfo
RASM86=pcdev_rasm86
LINK86=pcdev_linkcmd

TOOLS=dcopy.cmd dcomp.cmd

.PHONY: all test clean
.DELETE_ON_ERROR:
all: $(TOOLS)

dcopy.obj: dcopy.a86 ccpmio.a86 geom.a86 Makefile

dcomp.obj: dcomp.a86 ccpmio.a86 geom.a86 Makefile

# Both utilities use an 8080-model CMD: one CODE group holding code, data and stack,
# with the base page at 0-0FFh.  Collapsing the data group keeps it that way.
# ADD takes hexadecimal paragraphs. Reserve DMA space after the last
# linked byte without including the uninitialized buffers in CODE LEN.
dcopy.cmd: DMA_PARAS=800
dcomp.cmd: DMA_PARAS=c00

%.cmd: %.obj Makefile
	$(LINK86) $* '[$$sz, cod[ori[0],add[$(DMA_PARAS)]], dat[ori[0],max[0]]]'
	$(CMDINFO) $@

# RASM-86 exits 0 and still writes an .obj when it reports errors, so neither
# the exit status nor the file's existence can be trusted; check the count.
%.obj: %.a86 Makefile
	unix2dos $<
	rm -f $@
	@$(RASM86) $< $$ pz sz > $*.log 2>&1; cat $*.log
	@grep -qE 'Number of errors: +0\.' $*.log || \
	  { echo "*** $<: assembly errors"; rm -f $@; exit 1; }

# Keep temporary files and interpreter caches out of the source tree.
test: all
	mkdir -p tests/work
	@set -e; trap '$(RM) -r tests/work' EXIT; \
	export TMPDIR="$(CURDIR)/tests/work" PYTHONDONTWRITEBYTECODE=1 PYTHONOPTIMIZE=0; \
	python3 -B tests/test_disk_commands.py

clean:
	$(RM) -r tests/work
	rm -f *.sys *.loc *.cmd *.obj *.h86 *.sym *.lin *.lst *.prn
	rm -f *.loc *.mp? *.lnk *.log
