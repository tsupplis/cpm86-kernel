# DREDIX — Aztec C, small-model CP/M-86 command.
CC=aztec43_acc
CFLAGS=-target=cpm86 -Ospeed -squeeze -I.
OBJECTS=common.o ebuf.o ecmdblk.o ecmdglb.o ecmdio.o ecmdsta.o ed.o ehelp.o ekey.o elesson.o \
 emem.o epat.o ewdv.o ewv.o oscall.o vd.o vk.o romkey.o

# Aztec can return success after a warning. Check compiler, assembler and
# linker output while preserving diagnostics and tool failures.
define aztec
@echo "$(CC) $(1)"
@output=$$($(CC) $(1) 2>&1); status=$$?; \
 printf '%s\n' "$$output" | awk '{print} tolower($$0) ~ /(^|[ :])warning([ :]|$$)/ {warn=1} END {exit warn}'; \
 test $$? -eq 0 && test $$status -eq 0
endef

.PHONY: all test clean
.DELETE_ON_ERROR:
all: dredix.cmd

dredix.cmd: $(OBJECTS)
	$(call aztec,-target=cpm86 -o $@ $(OBJECTS))

%.o: %.c Makefile $(wildcard *.h)
	$(call aztec,$(CFLAGS) -c -o $@ $<)

%.o: %.asm Makefile
	$(call aztec,-target=cpm86 -c -o $@ $<)


clean:
	$(RM) -r tests/work
	$(RM) $(OBJECTS) dredix.cmd

# Verify the ordered groups of the built command.
test: all tests/groups.txt
	@report=$$(cmdinfo dredix.cmd) || exit 1; \
	printf '%s\n' "$$report" | sed -n 's/.*TYPE(\([^)]*\)).*/\1/p' | diff tests/groups.txt -
