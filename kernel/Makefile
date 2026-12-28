PYTHON ?= python3
BINDINGS ?= ../tools/build_bindings.py
EMU2 ?= emu2
GENDEF_DIR ?= ../commands/gendef
GENDEF = $(GENDEF_DIR)/gendef.cmd

SYSTEMS = cpm.sys cpmorg.sys cpmexp.sys mbc816.sys mbcv20.sys ad88.sys
BOOT ?= ../commands/dskmaint/bootsect.bin
LOADER ?= ../commands/dskmaint/loader.bin
GEOMETRY ?= ../media/diskdefs
TOOLS ?= ../tools
PCE_CONFIG ?= ../media/cpm86-320.cfg
WORK = tests/work
IMAGES = $(WORK)/os.img $(WORK)/os-native.img

.PHONY: all test clean gendef
all: $(SYSTEMS) $(IMAGES) $(WORK)/blank.img $(WORK)/pce.cfg

# Private test disks use the same boot stages as the released floppies.
# The shared command suites discover the second BIOS as os-native.img.
$(WORK)/blank.raw: $(BOOT) $(LOADER) $(GEOMETRY) Makefile \
                     $(TOOLS)/pack_floppy_320.py $(TOOLS)/pack_media.py
	mkdir -p $(WORK)
	$(PYTHON) -B $(TOOLS)/pack_floppy_320.py $@ --format cpm86-320 --boot $(BOOT) --loader $(LOADER)

$(WORK)/os.img: cpm.sys
$(WORK)/os-native.img: cpmexp.sys
$(IMAGES): $(WORK)/blank.raw $(TOOLS)/pack_floppy_order.py Makefile
	cp $(WORK)/blank.raw $@.raw
	cd $(dir $(GEOMETRY)) && cpmcp -f cpm86-320 "$(CURDIR)/$@.raw" "$(CURDIR)/$(filter %.sys,$^)" 0:CPM.SYS
	$(PYTHON) -B $(TOOLS)/pack_floppy_order.py twist $@.raw $@
	$(RM) $@.raw

$(WORK)/blank.img: $(WORK)/blank.raw $(TOOLS)/pack_floppy_order.py
	$(PYTHON) -B $(TOOLS)/pack_floppy_order.py twist $< $@

# Retain the machine and ROM settings, replacing both distribution drives.
$(WORK)/pce.cfg: $(PCE_CONFIG) Makefile
	mkdir -p $(WORK)
	sed -e '/^disk {/,$$d' -e 's|"rom"|"$(abspath $(dir $(PCE_CONFIG))/rom)"|' \
	    -e 's/"sdl"/"null"/' -e 's/"sdl:lowpass=5000"/"null"/' $< > $@
	printf '%s\n' 'disk { drive=0 type="auto" file="os.img" optional=0 }' \
	    'disk { drive=1 type="auto" file="data.img" optional=0 }' >> $@

gendef: $(GENDEF)

.PHONY: FORCE_GENDEF
FORCE_GENDEF:

# Approved exception B14. The kernel may invoke GENDEF to refresh
# its gendef.cmd tool before generating apdisks.lib and pcdisks.lib.
$(GENDEF): FORCE_GENDEF
	$(MAKE) -C $(GENDEF_DIR) gendef.cmd

cpm.sys: cpm86.h86
	cpm86_gencmd cpm86.h86 8080 "CODE[A51,M0000]"
	mv cpm86.cmd cpm.sys


cpmorg.sys: cpm86org.h86
	cpm86_gencmd cpm86org.h86 8080 "CODE[A51,M0000]"
	mv cpm86org.cmd cpmorg.sys

cpmexp.sys: cpm86exp.h86
	cpm86_gencmd cpm86exp.h86 8080 "CODE[A51,M0000]"
	mv cpm86exp.cmd cpmexp.sys

# BIOS-only objects keep their source basenames. The *k intermediates contain
# CCP + BDOS + BIOS, and must never overwrite mbcv20.h86 or mbc816.h86.
mbcv20.sys: mbcv20k.h86
	cpm86_gencmd $< 8080 "CODE[A40]"
	mv mbcv20k.cmd $@

mbcv20.bin: mbcv20.sys
	dd bs=128 skip=1 if=$< of=$@

mbcv20k.h86: cpm.h86 mbcv20.h86
	doscat cpm.h86 > $@
	cat mbcv20.h86 >> $@

mbc816.sys: mbc816k.h86
	cpm86_gencmd $< 8080 "CODE[A40]"
	mv mbc816k.cmd $@

mbc816.bin: mbc816.sys
	dd bs=128 skip=1 if=$< of=$@

mbc816k.h86: cpm.h86 mbc816.h86
	doscat cpm.h86 > $@
	cat mbc816.h86 >> $@

# AD8088 Card for Apple II: upstream mksys.sub specifies segment 4000h.
ad88.sys: ad88.h86
	cpm86_gencmd $< 8080 "CODE[A4000]"
	mv ad88.cmd $@

ad88.h86: cpm.h86 ad88bios.h86
	doscat cpm.h86 > $@
	cat ad88bios.h86 >> $@

ad88bios.h86: apdisks.lib

cpm86.h86: cpm.h86 pcbios.h86
	doscat cpm.h86 > cpm86.h86
	cat pcbios.h86 >> cpm86.h86

cpm86exp.h86: cpmexp.h86 pcbioexp.h86
	doscat cpmexp.h86 > cpm86exp.h86
	cat pcbioexp.h86 >> cpm86exp.h86

cpm86org.h86: cpmorg.h86 pcbioorg.h86
	doscat cpmorg.h86 > cpm86org.h86
	cat pcbioorg.h86 >> cpm86org.h86

cpm.h86: ccp.h86 bdos.h86
	doscat ccp.h86 > cpm.h86
	cat bdos.h86  >> cpm.h86

cpmorg.h86: ccporg.h86 bdosorg.h86
	doscat ccporg.h86 > cpmorg.h86
	cat bdosorg.h86  >> cpmorg.h86

cpmexp.h86: ccpexp.h86 bdosexp.h86
	doscat ccpexp.h86 > cpmexp.h86
	cat bdosexp.h86  >> cpmexp.h86

%.h86: %.a86
	cpm86_asm86 $<

# Require the map producers and their consumer even when old H86 files
# exist. Make can skip an implicit rule if its source has disappeared.
ccpexp.h86 bdosexp.h86 pcbioexp.h86: %.h86: %.a86

# ASM86 emits the load image and symbol table together. Reassemble the
# image if its companion is missing, before either output is consumed.
ifeq ($(wildcard ccpexp.sym),)
.PHONY: need-ccp-symbols
ccpexp.h86: need-ccp-symbols
endif
ccpexp.sym: ccpexp.h86
	@test -s $@

ifeq ($(wildcard bdosexp.sym),)
.PHONY: need-bdos-symbols
bdosexp.h86: need-bdos-symbols
endif
bdosexp.sym: bdosexp.h86
	@test -s $@

# The EXP BIOS imports typed labels at the offsets from each assembly.
# Each list owns its aliases and types. Only the matching map supplies addresses.
ccpexp.equ: ccpexp.sym ccpexp.bnd $(BINDINGS) Makefile
	$(PYTHON) -B $(BINDINGS) $< ccpexp.bnd $@

bdosbind.equ: bdosexp.sym bdosbind.bnd $(BINDINGS) Makefile
	$(PYTHON) -B $(BINDINGS) $< bdosbind.bnd $@

pcbioexp.h86: putexp.lib pc816.lib pc816x.lib ccpexp.equ bdosbind.equ lineedit.lib

# Apple needs full tables. The PC BIOS supplies its own headers and buffers.
apdisks.lib: GENDEF_FLAGS = $$C
pcdisks.lib: GENDEF_FLAGS = $$BC

# GENDEF can return success and leave a partial LIB after a definition error.
apdisks.lib pcdisks.lib: %.lib: %.def $(GENDEF) Makefile
	$(RM) $@
	$(EMU2) $(GENDEF) $* '$(GENDEF_FLAGS)' > $*.log && \
	    grep '^ *No Error(s)' $*.log && test -s $@ || \
	    { cat $*.log; $(RM) $@ $*.log; exit 1; }
	$(RM) $*.log

pcbios.h86 pcbioexp.h86: pcfloppy.lib pcdisks.lib

# Only the kernel owns the reusable images. Dispose of per-test scratch
# files without removing inputs needed later by the command suites.
test: all
	@set -e; for image in $(IMAGES) $(WORK)/blank.img $(WORK)/blank.raw; do \
		test "$$(wc -c < $$image)" -eq 327680 || { echo "$$image: expected 320 KiB"; exit 1; }; \
	done
	@set -e; mkdir -p $(WORK)/tmp; trap '$(RM) -r $(WORK)/tmp' EXIT; \
	export TMPDIR="$(CURDIR)/$(WORK)/tmp" PYTHONPATH="$(abspath $(TOOLS))" PYTHONOPTIMIZE=0; \
	for suite in kernel_baseline bios_layout bdos floppy_mapping cpm86_rtc_date \
	              exp_loader_errors century_display editor kernel_guards; do \
		echo "Testing kernel/$$suite"; \
		$(PYTHON) -B tests/test_$$suite.py; \
		echo "Passed kernel/$$suite"; \
	done

clean:
	$(RM) -r $(WORK)
	$(RM) *.h86 *.lst *.sym *.log *.sys *.cmd bdosbind.equ ccpexp.equ pcdisks.lib apdisks.lib mbcv20.bin mbc816.bin
