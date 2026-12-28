DIST_DISKS = cpm86-8080.img cpm86-320.img cpm86-320-at.img cpm86-exp-320-at.img cpm86-exp-320.img cpm86-320-dev.img \
    cpm86-chkcpmfs.img cpm86-1440-at.img cpm86-exp-1440-at.img \
    cpm86-720-at.img cpm86-exp-720-at.img

# Build

all: media

.PHONY: all kernel commands media clean clean-images dist test

# Commands supply GENDEF and the boot stages before the kernel packs disks.
commands:
	$(MAKE) -C commands all

kernel: commands
	$(MAKE) -C kernel all

media: kernel
	$(MAKE) -C media all

$(addprefix media/,$(DIST_DISKS)): | media
	@test -s $@

$(DIST_DISKS): %: media/%
	cp $< $@

dist: media
	$(MAKE) disks.zip

disks.zip: Makefile $(DIST_DISKS) README.md LICENSE.md LICENSE-bis.md media/diskdefs tools/pack_floppy_order.py
	$(RM) $@.tmp.zip
	zip -j $@.tmp.zip $(DIST_DISKS) README.md LICENSE.md LICENSE-bis.md media/diskdefs tools/pack_floppy_order.py
	mv $@.tmp.zip $@

# Guard the command and kernel outputs, including private test images.
SNAPSHOT = find commands kernel -type f \
    ! -path 'commands/*/tests/*' ! -path 'kernel/tests/tmp/*' \
    \( -name '*.cmd' -o -name '*.com' -o -name '*.raw' -o -name '*.hlp' \
    -o -name '*.bin' -o -name '*.edx' -o -name '*.cfg' -o -name '*.sys' -o -name '*.img' \) \
    -exec cksum {} + | LC_ALL=C sort

# Packaging and interactive PCE sessions are independent of this suite.
test: commands
	@set -e; for file in Makefile $$(find commands kernel media tests -name Makefile); do \
		grep -Eq '^\.PHONY:.*[[:space:]]test([[:space:]]|$$)' "$$file" && \
		test "$$(grep -c '^test:' "$$file")" -eq 1 && \
		! grep -Eq '^(check([-: ]|$$)|test-)' "$$file" || \
		{ echo "$$file: expected one phony test target"; exit 1; }; \
	done
	@bad=$$(find commands kernel media tests tools -path '*/tests/work' -prune -o \
		\( -type d -name test -o -type f -name '*.py' ! -path 'tools/pack_*.py' \
		    ! -path 'tools/build_bindings.py' ! -path 'tools/maint_*.py' ! -path 'tools/a86/*' ! -name 'test_*.py' \
		   -o -type f -name 'test_*.py' ! -path '*/tests/*' ! -path 'tests/*' \) -print); \
	test -z "$$bad" || { echo "Use tests/ and prefix Python tests with test_"; echo "$$bad"; exit 1; }
	$(MAKE) -C kernel test
	@mkdir -p tests/work
	@set -e; \
	trap '$(MAKE) -C tests clean || exit 1' EXIT; \
	before=$$($(SNAPSHOT)); \
	result=0; \
	$(MAKE) -C commands test && $(MAKE) -C tests && $(MAKE) -C tests test || result=$$?; \
	after=$$($(SNAPSHOT)); \
	if test "$$before" != "$$after"; then \
		echo "Test changed a build output or kernel disk"; \
		printf '%s\n' "$$before" > tests/work/before; \
		printf '%s\n' "$$after" | diff tests/work/before -; exit 1; \
	fi; \
	exit $$result

clean: clean-images
	$(MAKE) -C tests clean
	$(MAKE) -C commands clean
	$(MAKE) -C kernel clean
	$(RM) disks.zip disks.zip.tmp.zip *.img.wrk

clean-images:
	$(MAKE) -C media clean
	$(RM) $(DIST_DISKS)
