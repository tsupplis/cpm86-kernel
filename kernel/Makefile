PYTHON ?= python3
BINDINGS ?= ../tools/build_bindings.py

.PHONY: all check clean gendef
all: cpm.sys cpmorg.sys cpmexp.sys mbc816.sys mbcv20.sys ad88.sys

gendef: ../commands/gendef/gendef.cmd

.PHONY: FORCE_GENDEF
FORCE_GENDEF:

# Approved exception B14. The kernel may invoke GENDEF to refresh
# its gendef.cmd tool before generating apdisks.lib and pcdisks.lib.
../commands/gendef/gendef.cmd: FORCE_GENDEF
	$(MAKE) -C ../commands/gendef gendef.cmd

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

apdisks.lib: apdisks.def ../tools/build_disk_tables.sh ../commands/gendef/gendef.cmd
	sh ../tools/build_disk_tables.sh apdisks '$$C'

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

# GENDEF supplies DPBs only. Symbolic ORGs in PCDISKS.DEF use placement
# constants defined by each BIOS; headers and buffers remain BIOS-owned.
pcdisks.lib: pcdisks.def ../tools/build_disk_tables.sh ../commands/gendef/gendef.cmd
	sh ../tools/build_disk_tables.sh pcdisks '$$BC'

pcbios.h86 pcbioexp.h86: pcfloppy.lib pcdisks.lib

check: all
	python3 ../tools/test_kernel_baseline.py
	python3 ../tools/test_bios_layout.py
	python3 -B ../tools/test_bdos.py
	python3 ../tools/test_floppy_mapping.py
	python3 ../tools/test_cpm86_rtc_date.py
	python3 ../tools/test_exp_loader_errors.py
	python3 -B ../tools/test_century_display.py
	python3 -B ../tools/test_editor.py
	python3 ../tools/test_kernel_guards.py

clean:
	$(RM) *.h86 *.lst *.sym *.log *.sys *.cmd bdosbind.equ ccpexp.equ pcdisks.lib apdisks.lib mbcv20.bin mbc816.bin
