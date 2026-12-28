.PHONY: all test clean
RASM86=pcdev_rasm86
LINK86=pcdev_linkcmd

TOOLS=config.cmd

SNIPPETS=

all: $(TOOLS) $(SNIPPETS)

config.obj: config.a86

# config is an 8080-model CMD: one CODE group holding code, data and stack,
# with the base page at 0-0FFh.  Collapsing the data group keeps it that way.
%.cmd: %.obj Makefile
	$(LINK86) $* '[$$sz, cod[ori[0]], dat[ori[0],max[0]]]'
	cmdinfo $@

# RASM-86 exits 0 and still writes an .obj when it reports errors, so neither
# the exit status nor the file's existence can be trusted; check the count.
%.obj: %.a86 Makefile
	unix2dos $<
	rm -f $@
	@$(RASM86) $< $$ pz sz > $*.log 2>&1; cat $*.log
	@grep -qE 'Number of errors: +0\.' $*.log || \
	  { echo "*** $<: assembly errors"; rm -f $@; exit 1; }

clean:
	$(RM) -r tests/work
	rm -f *.sys *.loc *.cmd *.obj *.h86 *.sym *.lin *.lst *.prn
	rm -f *.loc *.mp? *.lnk *.log

# Test both current BIOSes and the original BIOS on private disks.
KERNEL ?= ../../kernel/tests/work
ORIGINAL ?= ../../kernel/cpmorg.sys
ORDER ?= ../../tools/pack_floppy_order.py
DISKDEFS ?= ../../media/diskdefs
PCE ?= pce-ibmpc

test: all tests/groups.txt tests/test_serial.py $(ORDER) $(DISKDEFS) $(ORIGINAL) \
      $(KERNEL)/os.img $(KERNEL)/os-native.img $(KERNEL)/blank.raw $(KERNEL)/blank.img $(KERNEL)/pce.cfg
	@report=$$(cmdinfo config.cmd) || exit 1; \
	printf '%s\n' "$$report" | sed -n 's/.*TYPE(\([^)]*\)).*/\1/p' | diff tests/groups.txt -
	@set -e; mkdir -p tests/work; trap '$(RM) -r tests/work' EXIT; \
	cp $(DISKDEFS) $(KERNEL)/pce.cfg tests/work/; \
	printf '%s\n' 'serial { uart="8250" address=0x2f8 irq=3 driver="null" }' >> tests/work/pce.cfg; \
	cp $(KERNEL)/blank.img tests/work/data.img; \
	cp $(KERNEL)/blank.raw tests/work/original.raw; \
	(cd tests/work && cpmcp -f cpm86-320 original.raw "$(abspath $(ORIGINAL))" 0:CPM.SYS); \
	for bios in os os-native original; do \
	    echo "CONFIG: $$bios"; \
	    if test "$$bios" != original; then \
	        python3 -B $(ORDER) untwist $(KERNEL)/$$bios.img tests/work/$$bios.raw; \
	    fi; \
	    (cd tests/work && cpmcp -f cpm86-320 $$bios.raw ../../config.cmd 0:CONFIG.CMD && \
	        cpmcp -f cpm86-320 $$bios.raw 0:CPM.SYS kernel.sys); \
	    python3 -B $(ORDER) twist tests/work/$$bios.raw tests/work/os.img; \
	    (cd tests/work && python3 -B ../test_serial.py "$(PCE)" && \
	        cmp port0 port0.expected && cmp port1 port1.expected); \
	done
