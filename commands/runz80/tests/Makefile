# CPU oracle and private disks for the production RUNZ80.
CC=aztec43_acc
KERNEL ?= ../../../kernel/tests/work
IMAGES = $(KERNEL)/os.img $(wildcard $(KERNEL)/os-native.img)
BOOTS = $(addprefix work/,$(notdir $(IMAGES)))
ASSETS ?= ../../../media
ORDER ?= ../../../tools/pack_floppy_order.py
HELP ?= ../../help/help.cmd
HLP ?= ../../helphlp/help.hlp
Z80_REF ?= reference
PCE ?= pce-ibmpc
ZEX_TIMEOUT ?= 86400
export TMPDIR=$(CURDIR)/work
export PYTHONDONTWRITEBYTECODE=1
export PYTHONOPTIMIZE=0

.PHONY: all test clean
.DELETE_ON_ERROR:
all: work/opcheck.cmd $(BOOTS) work/data.img

work:
	mkdir -p work
	cp $(ASSETS)/diskdefs work/

# The oracle and the assembly core are compiled with different options.
work/opcheck.cmd: ../zcore.asm $(Z80_REF)/z80.c $(Z80_REF)/z80.h opcheck.c Makefile | work
	cp $(filter-out Makefile,$^) work/
	cd work && $(CC) -DSINGLE=1 -c -o step.o zcore.asm
	cd work && $(CC) -Ospeed -Wc,-y512 -I. -c -o oracle.o z80.c
	cd work && $(CC) -Ospeed -I. -o opcheck.cmd opcheck.c oracle.o step.o
	cmdmod -t EXTRA -n 10000 -m 10000 $@ 2

$(BOOTS): work/%.img: $(KERNEL)/%.img $(HELP) $(HLP) $(ORDER) Makefile | work
	python3 -B $(ORDER) untwist $< work/$*.raw
	cd work && cpmcp -f ccpm86-320 $(basename $(@F)).raw $(abspath $(HELP) $(HLP)) 0:
	python3 -B $(ORDER) twist work/$*.raw $@

work/data.img: $(KERNEL)/blank.raw ../runz80.cmd $(ORDER) Makefile | work
	cp $< work/data.raw
	cd work && cpmcp -f ccpm86-320 data.raw ../../runz80.cmd 0:RUNZ80.CMD
	python3 -B $(ORDER) twist work/data.raw $@

# The two long exercisers remain selectable through the single test target.
ifeq ($(ZEX),vectors)
all: work/zexvec.cmd
work/zexvec.cmd: zexvec.c ../guest.h ../zcore.o Makefile | work
	cd .. && $(CC) -squeeze -Ospeed -I. -D__CPM__ -o tests/$@ tests/$< zcore.o
	cmdmod -t EXTRA -n 10000 -m 10000 $@ 2
endif

test: all $(KERNEL)/pce.cfg ../../../tests/help.txt
	cmdinfo ../runz80.cmd
	cd work && emu2 -c 8088 opcheck.cmd > cpu.txt
	tr -d '\r' < work/cpu.txt | grep -Fx '12896 instruction cases, 0 differences'
	@set -e; for image in $(BOOTS); do \
	    echo "RUNZ80: $$image"; \
	    cp "$$image" work/boot.img; \
	    python3 -B test_live.py --pce "$(PCE)" $(TEST_ARGS); \
	done
ifeq ($(ZEX),vectors)
	python3 -B test_zex.py zexdoc zex/zexdoc.cim --vectors work/zexvec.cmd
	python3 -B test_zex.py zexall zex/zexall.cim --vectors work/zexvec.cmd
else ifneq ($(ZEX),)
	@set -e; for suite in $(ZEX); do \
		python3 -B test_zex.py $$suite zex/$$suite.cim --pce "$(PCE)" --timeout "$(ZEX_TIMEOUT)"; \
	done
endif

clean:
	$(RM) -r work
