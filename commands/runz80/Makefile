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
	python3 -B test/live.py --pce "$(PCE)" $(TEST_ARGS)

clean:
	rm -f $(OBJS) runz80.cmd test/zexvec.cmd

.PHONY: check-cpu
check-cpu:
	python3 -B test/checkcpu.py --cc "$(CC)" $(if $(Z80_REF),--reference "$(Z80_REF)")

ZEX_TIMEOUT ?= 86400
.PHONY: check-zex check-zexdoc check-zexall
check-zex: check-zexdoc check-zexall
check-zexdoc check-zexall: check-%: runz80.cmd
	python3 -B test/zex.py $* "../../tools/zex/$*.cim" --pce "$(PCE)" --timeout "$(ZEX_TIMEOUT)"

# Run all original instruction vectors and expected CRCs with the release core.
test/zexvec.cmd: test/zexvec.c guest.h zcore.o
	$(CC) $(CFLAGS) -o $@ $< zcore.o
	cmdmod -t EXTRA -n 10000 -m 10000 $@ 2

.PHONY: check-zex-vectors
check-zex-vectors: test/zexvec.cmd
	python3 -B test/zex.py zexdoc "../../tools/zex/zexdoc.cim" --vectors $<
	python3 -B test/zex.py zexall "../../tools/zex/zexall.cim" --vectors $<
