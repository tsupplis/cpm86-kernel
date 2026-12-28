# Integration checks use local kernel outputs and private writable copies.
KERNEL ?= ../kernel/tests/work
PCE ?= pce-ibmpc
PYTHON = python3 -B
export PYTHONPATH = $(abspath ../tools)
export TMPDIR = $(CURDIR)/work
export PYTHONOPTIMIZE = 0
export PYTHONDONTWRITEBYTECODE = 1

.PHONY: all test clean
all: work

work:
	mkdir -p work

# Keep optional reconstruction diagnostics separate from the OS regression.
INPUTS = $(KERNEL)/os.img $(KERNEL)/os-native.img $(KERNEL)/pce.cfg $(KERNEL)/blank.raw \
      ../kernel/bdos.sym ../kernel/pcbios.sym ../kernel/bdosexp.sym ../kernel/pcbioexp.sym \
      ../commands/submit/submit.cmd ../commands/dskmaint/bootsect.bin ../commands/dskmaint/loader.bin \
      ../media/cpm86-exp-320.cfg ../kernel/cpm.sys ../kernel/cpmexp.sys ../commands/disk/dcopy.cmd ../commands/disk/dcomp.cmd \
      ../commands/hdmaint/tests/test_check_capacity.py ../media/diskdefs ../tools/pack_floppy_order.py \
      test_hd_capacity.py test_disk_commands_live.py test_cpm86_floppy_boot.py test_exp_bridge.py test_editor_live.py

test: all $(if $(filter 1,$(RECONSTRUCTION)),test_asm_reconstruction.py,$(INPUTS))
ifeq ($(RECONSTRUCTION),1)
	$(PYTHON) test_asm_reconstruction.py
else
	$(PYTHON) test_hd_capacity.py
	mkdir -p work/disk
	$(PYTHON) test_disk_commands_live.py --sectors 9 --output work/disk --kernel "$(KERNEL)" --pce "$(PCE)"
	grep -F 'Copy complete' work/disk/dcopy.txt
	grep -F 'Diskettes compare ok' work/disk/dcomp.txt
	cmp work/disk/os.img work/disk/data.img
	$(PYTHON) test_cpm86_floppy_boot.py
	$(PYTHON) test_exp_bridge.py --editor --images "$(KERNEL)" --pce "$(PCE)"
endif

clean:
	$(RM) -r work
