SUBDIRS=ver tod asm86 asm80 ddt86 submit pip ed gencmd help helphlp stat \
    mform assign function dskmaint dform hexcom setup config disk hdmaint print gendef chkcpmfs runz80 dredix

.PHONY: all test clean
.DELETE_ON_ERROR:

all clean:
	set -e; for d in $(SUBDIRS); do \
		$(MAKE) -C $$d $@; \
	done

# Tests can run independently after the production build.
SUITES = $(addsuffix /tests,$(SUBDIRS))
.PHONY: $(SUITES)
test: $(SUITES)
$(SUITES):
	@echo "Testing commands/$(@D)"
	$(MAKE) -C $(@D) test
	@echo "Passed commands/$(@D)"
