DIST_DISKS = cpm86-8080.img cpm86-320.img cpm86-320-at.img cpm86-exp-320-at.img cpm86-exp-320.img cpm86-320-dev.img \
    cpm86-chkcpmfs.img cpm86-1440-at.img cpm86-exp-1440-at.img \
    cpm86-720-at.img cpm86-exp-720-at.img

# Build

all: media

.PHONY: all kernel commands clean dist check test test-exp test-320

commands: | kernel
	$(MAKE) -C commands

kernel:
	$(MAKE) -C kernel all

$(addprefix kernel/,cpm.sys cpmorg.sys cpmexp.sys mbc816.sys mbcv20.sys ad88.sys): | kernel
	@test -s $@

.PHONY: media clean-images
media: commands
	$(MAKE) -C media

$(addprefix media/,$(DIST_DISKS)): | media
	@test -s $@

$(DIST_DISKS): %: media/%
	cp $< $@

.PHONY: chkcpmfs-live-images
chkcpmfs-live-images: cpm86-chkcpmfs.img

dist: media
	$(MAKE) disks.zip

disks.zip: Makefile $(DIST_DISKS) README.md LICENSE.md LICENSE-bis.md media/diskdefs tools/pack_floppy_order.py
	$(RM) $@.tmp.zip
	zip -j $@.tmp.zip $(DIST_DISKS) README.md LICENSE.md LICENSE-bis.md media/diskdefs tools/pack_floppy_order.py
	mv $@.tmp.zip $@

# Test

test test-320: media
	./media/cpm86-320

test-exp: media
	./media/cpm86-exp-320

# Check

# Frozen references and pinned hashes guard source cleanup against code drift.
.PHONY: check
check: all
	$(MAKE) -C media check-devtools
	$(MAKE) -C commands/submit check
	$(MAKE) -C commands/helphlp check
	$(MAKE) -C kernel check
	$(MAKE) -C commands/disk check
	$(MAKE) -C commands/chkcpmfs check-bdos

# Raw floppy maintenance checks; live tests use disposable images only.
.PHONY: check-disk check-disk-live
check-disk:
	$(MAKE) -C commands/disk check

check-disk-live: all
	python3 tools/test_cpm86_disk_commands_live.py

# Native floppy boot/read/write tests on both BIOS variants.
.PHONY: check-floppy-live
check-floppy-live: kernel/cpm.sys kernel/cpmexp.sys commands
	python3 tools/test_cpm86_floppy_boot.py

# Execute built hard-disk capacity/addressing routines; no physical disks.
.PHONY: check-hd-capacity
check-hd-capacity: kernel/cpm.sys kernel/cpmexp.sys
	$(MAKE) -C commands/hdmaint check
	python3 tools/test_hd_capacity.py

# EXP execution and command-line editing use disposable PCE images.
.PHONY: check-exp-live check-reconstruction
check-exp-live: kernel/cpmexp.sys commands
	python3 tools/test_exp_bridge.py --editor

# Manual reconstruction tooling is independent of the production build.
check-reconstruction:
	python3 tools/test_asm_reconstruction.py

# Clean

clean: clean-images
	$(MAKE) -C commands clean
	$(MAKE) -C kernel clean
	$(RM) disks.zip disks.zip.tmp.zip *.img.wrk

clean-images:
	$(MAKE) -C media clean
	$(RM) $(DIST_DISKS)
