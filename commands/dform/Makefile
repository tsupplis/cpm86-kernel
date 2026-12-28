# DFORM — local command build, using DSKMAINT's maintained boot images.
RASM86=pcdev_rasm86
LINK86=pcdev_linkcmd
CMDINFO=cmdinfo
BIN2ASM=bin2asm

TOOLS=dform.cmd
INCS=bootsect.inc loader.inc

.PHONY: all test clean
.DELETE_ON_ERROR:
all: $(TOOLS)

dform.obj: dform.a86 ccpmio.a86 $(INCS) Makefile

# Approved exception B13. DFORM may invoke DSKMAINT to refresh
# bootsect.bin and loader.bin for the formatter.
# DSKMAINT owns these files. DFORM tracks their timestamps.
.PHONY: FORCE
FORCE:

../dskmaint/bootsect.bin ../dskmaint/loader.bin: FORCE
	$(MAKE) -C ../dskmaint $(@F)

%.inc: ../dskmaint/%.bin Makefile
	$(BIN2ASM) -m -f $@ $<
	unix2dos $@

dform.cmd: dform.obj Makefile
	$(LINK86) dform '[$$sz,cod[ori[0]],dat[ori[0],max[0]]]'
	$(CMDINFO) $@

# RASM-86 can return success after reporting errors; check its error count.
%.obj: %.a86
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
	python3 -B tests/test_check.py

clean:
	$(RM) -r tests/work
	rm -f *.cmd *.obj *.sym *.lst *.prn *.log *.mp? *.loc *.lnk $(INCS)
