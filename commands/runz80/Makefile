CC=aztec43_acc
CFLAGS=-squeeze -Ospeed -I. -D__CPM__
OBJS=runz80.o guest.o cmdtail.o zcore.o bdgate.o

.PHONY: all check check-live clean
.DELETE_ON_ERROR:
all: runz80.cmd

%.o: %.c Makefile
	$(CC) $(CFLAGS) -c -o $@ $<

%.o: %.asm Makefile
	$(CC) -squeeze -c -o $@ $<
runz80.o guest.o cmdtail.o: guest.h

runz80.cmd: $(OBJS)
	$(CC) -o $@ $(OBJS) $(CPM_LDFLAGS)
	# Bound the host data, heap and stack independently of the guest TPA.
	cmdmod -n 2000 -m 2000 $@ 1
	cmdmod -t EXTRA -n 10000 -m 10000 $@ 2

check: all
	cmdinfo runz80.cmd

PCE ?= pce-ibmpc
check-live: all
	python3 -B tests/live.py --pce "$(PCE)" $(TEST_ARGS)

clean:
	rm -f $(OBJS) runz80.cmd tests/zexvec.cmd

.PHONY: check-cpu
check-cpu:
	python3 -B tests/checkcpu.py --cc "$(CC)" $(if $(Z80_REF),--reference "$(Z80_REF)")

ZEX_DIR ?= ../../local/runz80-upstream/roms
ZEX_TIMEOUT ?= 86400
.PHONY: check-zex check-zexdoc check-zexall
check-zex: check-zexdoc check-zexall
check-zexdoc check-zexall: check-%: runz80.cmd
	python3 -B tests/zex.py $* "$(ZEX_DIR)/$*.cim" --pce "$(PCE)" --timeout "$(ZEX_TIMEOUT)"

# Run all original instruction vectors and expected CRCs with the release core.
tests/zexvec.cmd: tests/zexvec.c guest.h zcore.o
	$(CC) $(CFLAGS) -o $@ $< zcore.o
	cmdmod -t EXTRA -n 10000 -m 10000 $@ 2

.PHONY: check-zex-vectors
check-zex-vectors: tests/zexvec.cmd
	python3 -B tests/zex.py zexdoc "$(ZEX_DIR)/zexdoc.cim" --vectors $<
	python3 -B tests/zex.py zexall "$(ZEX_DIR)/zexall.cim" --vectors $<
