# Building CP/M-86

Run `make` from the repository root to build the commands, six systems and
eleven release disks. Use `make kernel` to stop before release packaging.
Run `make test` for the automated regression or `make dist` for the ZIP.

## Targets and dependencies

| Root target | Prerequisites and output |
| --- | --- |
| `make commands` | Builds the 27 entries in [commands/Makefile](commands/Makefile) in order. Each directory owns its binaries and intermediate files. |
| `make kernel` | Builds the commands first, then the six system files and five private test inputs listed below. |
| `make`, `make all`, `make media` | Builds through `kernel`, then creates three blank templates and the eleven disks in [media/](media/Makefile). |
| `make dist` | Builds media, copies the eleven images to the root and creates `disks.zip` with those images, the README, both licenses, `diskdefs` and `pack_floppy_order.py`. |
| `make test` | Builds commands and kernels. Checks the test layout and runs kernel, command and integration tests. No release disks are required. |
| `make clean-images` | Removes the templates, media disks and root disk copies. |
| `make clean` | Also removes generated command and kernel files, private disks, test work directories and the ZIP. |

The [root Makefile](Makefile) orders the build. HELP produces the indexer
used by HELPHLP. DSKMAINT builds `bootsect.bin` and `loader.bin` for DFORM,
the kernel test disks and release packaging. GENDEF runs under emu2 to
generate the PC and Apple disk tables. The EXP BIOS imports CCP and BDOS
symbols through `ccpexp.bnd` and `bdosbind.bnd`. The [binding tool](tools/README.md)
resolves those lists against the corresponding assembly maps.

## Project structure

| Location | Contents |
| --- | --- |
| [commands/](commands/Makefile) | Command builds, the HELP database, maintenance utilities and boot stages. Shared commands are local copies of the CCP/M-86 reference. |
| [kernel/](kernel/Makefile) | CCP, BDOS and BIOS sources, symbol maps, generated tables and system files. |
| [media/](media/Makefile) | Release packaging, disk definitions, PCE launchers, machine configurations and ROMs. |
| [tools/](tools/README.md) | Build and packaging utilities, assembly maintenance and reconstruction tools. |
| `base/`, `dev/`, `cpm80/` | Supplied binaries, development tools and 8080 programs. |
| [tests/](tests/Makefile) | Integration checks and shared test inputs, including the RUNZ80 HELP prompt. |
| `<component>/tests/` | Local tests and fixed fixtures. Generated test files belong in the owner's `tests/work/`. |

### Kernel outputs

The [kernel build](kernel/Makefile) produces `cpm.sys` (standard PC),
`cpmexp.sys` (EXP), `cpmorg.sys` (original PC), `mbc816.sys`, `mbcv20.sys`
and `ad88.sys`. The optional targets `mbc816.bin` and `mbcv20.bin` remove
the 128-byte header from their corresponding system files.

The kernel owns these reusable files in `kernel/tests/work/`.

| File | Consumer and format |
| --- | --- |
| `blank.raw` | Empty bootable 320 KiB disk in logical order for cpmtools. |
| `blank.img` | The same blank disk in physical order for PCE. |
| `os.img` | Standard PC boot disk containing `cpm.sys` as `CPM.SYS`. |
| `os-native.img` | Second boot disk containing `cpmexp.sys` as `CPM.SYS`. |
| `pce.cfg` | Headless PC configuration with private drives and the ROM path from `media/`. |

Command tests copy these inputs into their own work directories before
adding programs or making writes. RUNZ80 and CHKCPMFS use both images.
CONFIG also installs the original BIOS on a copy of the blank disk.
The boot tests construct special geometries to exercise placement on
side two and above allocation block 255. Release packaging reads the
system files directly. No production binary or release disk uses a test result.

## Running tests

From a clean checkout, use `make test` for the whole suite. For local work,
run `make kernel` once first so sibling tools and private disks exist.
Repeat it after changing a provider such as GENDEF or DSKMAINT.

| Target | Coverage |
| --- | --- |
| `make -C kernel test` | Kernel baselines and layout, BDOS, floppy mapping, RTC, loader errors, display, editor and guard checks. |
| `make -C commands test` | All command suites. Use `make -C commands/chkcpmfs test`, for example, for just one component. |
| `make -C tests test` | Disk capacity, physical DCOPY/DCOMP, ten floppy boot and write cases, EXP 8080 execution and editor input. |
| `make -C media test` | After `make media`, reads ASM80 and HEXCOM back from five development disks and compares the bytes. This is separate from `make test`. |

Use emu2 for isolated execution. PCE runs cases requiring the live OS,
controller, serial ports or keyboard. The root checks that command and
integration tests leave the built binaries and private disks unchanged.
It cleans integration work on success and failure. When invoking
`tests/Makefile` directly, use `make -C tests clean` after inspecting results.
The kernel retains its private inputs until `make -C kernel clean`.

### Optional diagnostics

- `make -C commands/pip bptest.cmd` builds the base-page probe in
  `commands/pip/tests/work/`. It is separate from the PIP copy tests.
- `make -C commands/runz80 test ZEX=vectors` adds the Z80 reference vectors.
  See [RUNZ80](commands/runz80/README.md) for the longer exercisers.
- `make -C tests test RECONSTRUCTION=1` runs the assembly reconstruction
  tool's self-test in disposable copies instead of the OS integration suite.
- Run a release launcher such as `./media/cpm86-320` or
  `./media/cpm86-exp-320` after `make media` for an interactive session.
  These launchers replace the former interactive Make shortcuts.
- [DSKMAINT](commands/dskmaint/README.md) covers manual menu tests.
  For HDMAINT, select `--personality pc` or `--personality experimental`.
  The MBR diagnostic needs a supplied IBM DOS 3.3 disk. The fixtures use
  615 cylinders, four heads, 17 sectors per track and 640 KiB of RAM.

For manual diagnostics, set the work directory before running a probe.
Keep the work until inspection is complete, then clean it.

```sh
make -C tests
export TMPDIR="$PWD/tests/work"
python3 -B tests/test_cpm86_hdmaint_live.py --emulator pce --personality pc --layout dos-cpm
python3 -B tests/test_cpm86_hdmaint_mbr.py --emulator pce --personality pc --dos-source /path/to/ibm-dos33.img
unset TMPDIR
make -C tests clean
```

## Host tools

Put Make, standard Unix utilities, `unix2dos` and the
[cpm86-crossdev](https://github.com/tsupplis/cpm86-crossdev) tools on
`PATH`. Command recipes use Digital Research and Intel tools, Aztec C,
`cmdinfo`, `cmdmod`, `bin2asm`, `h862bin` and emu2. Kernel bindings and
disk tools use Python 3. Disk preparation uses cpmtools. Archives require
`zip`. Tests also use NASM for probes, mtools for FAT fixtures, and
`pce-ibmpc` and `psi` for emulation. The optional reconstruction suite
uses `ndisasm`.
