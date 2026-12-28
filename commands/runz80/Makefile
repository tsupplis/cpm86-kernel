CC=aztec43_acc
CFLAGS=-squeeze -Ospeed -I. -D__CPM__
OBJS=runz80.o guest.o cmdtail.o zcore.o bdgate.o

.PHONY: all test clean
.DELETE_ON_ERROR:
all: runz80.cmd

%.o: %.c Makefile
	$(CC) $(CFLAGS) -c -o $@ $<

%.o: %.asm Makefile
	$(CC) -squeeze -c -o $@ $<
runz80.o guest.o cmdtail.o: guest.h

runz80.cmd: $(OBJS)
	$(CC) -o $@ $(OBJS) $(CPM_LDFLAGS)
	# guest_init reads the 64 KiB guest segment from the EXTRA descriptor.
	cmdmod -t EXTRA -n 10000 -m 10000 $@ 2

test: all
	@result=0; \
	$(MAKE) -C tests && $(MAKE) -C tests test || result=$$?; \
	$(MAKE) -C tests clean || exit 1; \
	exit $$result

clean:
	$(MAKE) -C tests clean
	$(RM) $(OBJS) runz80.cmd
