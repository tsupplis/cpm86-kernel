# HDMAINT — local command build.
# all builds the declared tools; test validates them; clean removes generated files.

CMDINFO=pcdev_cmdinfo
ASM86=cpm86_asm86
GENCMD=cpm86_gencmd
H862BIN=pcdev_h862bin
BIN2ASM=pcdev_bin2asm

IMAGES=mbr.bin bootsect.bin loader.bin
INCS=$(IMAGES:.bin=.inc)

TOOLS=hdmaint.cmd

.PHONY: all test clean
.DELETE_ON_ERROR:
all: $(TOOLS)

# The reset target adds a declaration for FFFF:0000. Only CODE, DATA
# and an allocation-only 32 KiB EXTRA belong in the command.
hdmaint.cmd: hdmain.h86 Makefile
	$(GENCMD) $< 'extra[m800]'
	mv hdmain.cmd $@
	$(CMDINFO) $@

hdmain.h86: hdmaint.h86 Makefile
	printf ':02000085FFFF7B\r\n' > $@
	dd if=$< bs=17 count=1 | cmp - $@
	dd if=$< of=$@ bs=17 skip=1

hdmaint.h86: hdboot.inc $(INCS)
%.h86: %.a86 Makefile
	$(ASM86) $<

# Each absolute JMPF target adds one 17-byte H86 declaration (CRLF).
# Check the exact records before passing the remaining image to H862BIN.
mbr.hex: mbr.h86 Makefile
	printf ':02000085006019\r\n:02000085000079\r\n' > $@
	dd if=$< bs=17 count=2 | cmp - $@
	dd if=$< of=$@ bs=17 skip=2

bootsect.hex: bootsect.h86 Makefile
	printf ':0200008507C0B2\r\n:02000085302029\r\n' > $@
	dd if=$< bs=17 count=2 | cmp - $@
	dd if=$< of=$@ bs=17 skip=2

mbr.bin: mbr.hex
bootsect.bin: bootsect.hex
loader.bin: loader.h86
$(IMAGES):
	$(H862BIN) $< $@

%.inc: %.bin Makefile
	$(BIN2ASM) -m -f $@ $<

# Keep temporary files and interpreter caches out of the source tree.
test: $(TOOLS) $(IMAGES)
	mkdir -p tests/work
	@set -e; trap '$(RM) -r tests/work' EXIT; \
	export TMPDIR="$(CURDIR)/tests/work" PYTHONDONTWRITEBYTECODE=1 PYTHONOPTIMIZE=0; \
	python3 -B tests/test_check_maintained.py; \
	python3 -B tests/test_check_templates.py; \
	python3 -B tests/test_check_refresh.py; \
	python3 -B tests/test_check_numbers.py; \
	python3 -B tests/test_check_capacity.py; \
	python3 -B tests/test_check_mbr.py; \
	python3 -B tests/test_renew.py

clean:
	$(RM) -r tests/work
	rm -f *.cmd *.obj *.hex *.h86 *.sym *.lst *.prn *.log $(IMAGES) $(INCS)
