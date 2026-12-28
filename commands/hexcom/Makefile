# HEXCOM — local command build.
# all builds the declared tools; test validates them; clean removes generated files.

CMDINFO=cmdinfo
TOOLS=hexcom.cmd

CC=aztec43_acc
LD=aztec43_acc
CFLAGS=-squeeze -Osize -I. -D__CPM__

.PHONY: all test clean
.DELETE_ON_ERROR:
all: binaries

OBJS=hexcom.o

binaries: hexcom.cmd

%.o: %.c Makefile
	$(CC) $(CFLAGS) -c -o $@ $<

hexcom.cmd: $(OBJS) Makefile
	$(LD) -o $@ $(OBJS) $(CPM_LDFLAGS)

clean:
	rm -rf *.o *.cmd

# Compare the ordered group types with the command’s expected memory layout.
test: all tests/groups.txt
	@set -e; for file in $(TOOLS); do \
	    echo "Checking $$file"; \
	    report=$$($(CMDINFO) "$$file"); \
	    printf '%s\n' "$$report" | sed -n 's/.*TYPE(\([^)]*\)).*/\1/p' | diff tests/groups.txt -; \
	done
