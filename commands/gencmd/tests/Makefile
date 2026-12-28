# Exercise the exact production command in an isolated CP/M directory.
.PHONY: all test clean
.DELETE_ON_ERROR:
all: work/test.h86 work/hellob.h86

work/test.h86: ../gencmd.h86
	mkdir -p work
	cp $< $@

work/hellob.h86: hellob.a86
	mkdir -p work
	cp $< work/
	cd work && cpm86_asm86 hellob

test: all
	cd work && emu2 ../../gencmd.cmd test.h86 '$(OPTIONS)'
	cmdinfo work/test.cmd
	cmp ../gencmd.cmd work/test.cmd
	cd work && emu2 ../../gencmd.cmd hellob.h86 8080
	cmdinfo work/hellob.cmd

clean:
	$(RM) -r work
