# DSKMAINT

`make` builds DSKMAINT and the boot stages from `bootsect.a86` and
`loader.a86`. [DFORM](../dform/README.md) uses the same boot stages.
The kernel uses them for private boot disks and media uses them for release disks.

The menu offers 160K/320K and native CP/M 720K/1200K/1440K formatting. The generic
loader supports all five, using 16 KiB of temporary workspace and restoring
INT 1Eh before entering the kernel. F7 selects 1200K.

`make test` checks the ordered CMD groups. From the repository root,
`make test` also boots both BIOSes on all
five formats, including kernels above allocation block 255 on side two,
persisted writes and unchanged system files.

Live format, verify, copy and comparison checks use disposable images:

```
TMPDIR="$PWD/tests/work" python3 -B tests/test_cpm86_disk_commands_live.py --capacity 320 --sectors 8 --dskmaint
TMPDIR="$PWD/tests/work" python3 -B tests/test_cpm86_disk_commands_live.py --capacity 720 --dskmaint
TMPDIR="$PWD/tests/work" python3 -B tests/test_cpm86_disk_commands_live.py --capacity 1200 --dskmaint
TMPDIR="$PWD/tests/work" python3 -B tests/test_cpm86_disk_commands_live.py --capacity 1440 --dskmaint
```

Run these from the root after `make kernel` and `make -C tests`. Remove
the generated fixtures with `make -C tests clean`. Each check
compares every physical byte of the copied image. For the standalone 320K
formatter, replace `--dskmaint` with `--format`.

The 1200K filesystem matches the supplied 144BLDR2 image: 15 sectors per
head, 4K blocks, 256 directory entries, two reserved logical tracks and
DSM=295. Native boot media use marker bytes 01h/78h and the generic loader;
the old 144BLDR2 boot scheme is not installed by either formatter.
