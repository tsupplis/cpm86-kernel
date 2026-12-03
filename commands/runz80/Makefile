CC=aztec43_acc
CFLAGS=-squeeze -Osize -I. -D__CPM__
OBJS=runz80.o cpm86.o cmdtail.o z80.o

.PHONY: all check check-live clean
.DELETE_ON_ERROR:
all: runz80.cmd

%.o: %.c z80.h Makefile
	$(CC) $(CFLAGS) -c -o $@ $<

# The unprefixed Z80 decoder has 256 cases.
z80.o: CFLAGS += -Wc,-y300
runz80.o cpm86.o cmdtail.o: guest.h

runz80.cmd: $(OBJS)
	$(CC) -o $@ $(OBJS) $(CPM_LDFLAGS)
	cmdmod -t EXTRA -n 10000 -m 10000 $@ 2

check: all
	cmdinfo runz80.cmd

PCE ?= pce-ibmpc
check-live: all
	python3 -B tests/live.py --pce "$(PCE)" $(TEST_ARGS)

clean:
	rm -f $(OBJS) runz80.cmd
