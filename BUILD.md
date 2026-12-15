# Building and testing

`make -C kernel` builds the six system images in `kernel/`. At the project root, `make` also builds commands and creates the floppy images in `media/`. `make dist` copies the release images to the root and packages them in `disks.zip`.

The CP/M-86 cross development toolkit [cpm86-crossdev](https://github.com/tsupplis/cpm86-crossdev) is used for building kernels, tools and distribution.

CP/M-86 HDMAINT regressions run only under PCE. Use `--personality pc` (`cpm.sys`) or
`--personality experimental` (`cpmexp.sys`):

```sh
make -C commands/hdmaint check
python3 tools/test_cpm86_hdmaint_live.py --emulator pce --personality pc --layout dos-cpm
python3 tools/test_cpm86_hdmaint_mbr.py --emulator pce --personality pc --dos-source /path/to/ibm-dos33.img
```

Fixtures use 615/4/17 geometry and 640 KiB RAM (the hard-disk loader uses
`3000:0000`). Repeat with `--personality experimental`. The MBR test exercises both policies,
F4 renewal/switching, cancelled/confirmed deletion and DOS/CP/M hard-disk boots.
The shared HDMAINT notes describe the corresponding CCP/M harness; this project's
scripts use CP/M media and kernels. Fixtures stay in the system temporary directory;
successful runs remove images and retain diagnostics. Manual `--prepare-only`
fixtures are retained until removed after inspection.
