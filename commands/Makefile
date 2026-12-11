SUBDIRS=ver tod asm86 asm80 ddt86 submit pip ed gencmd help helphlp submit stat \
    mform assign function dskmaint dform hexcom setup config disk hdmaint print gendef chkcpmfs runz80 dredix

all clean:
	set -e; for d in $(SUBDIRS); do \
		$(MAKE) -C $$d $@; \
	done

.PHONY: all clean dist $(SUBDIRS) check-chkcpmfs

check-chkcpmfs:
	$(MAKE) -C chkcpmfs check
