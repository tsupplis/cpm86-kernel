# Host tools

Run these scripts on the build host from the repository root. The first word
of each filename identifies its role.

## Build (`build_`)

| Script | Purpose |
| --- | --- |
| `build_disk_tables.sh` | Run native GENDEF to generate disk tables |
| `build_bindings.py` | Resolve an ordered list of typed ASM86 aliases against a symbol map |

### ASM86 bindings

The [kernel Makefile](../kernel/Makefile) selects the inputs and output.
Run `make -C kernel ccpexp.equ bdosbind.equ` to regenerate the includes or
`make -C kernel cpmexp.sys` to build the complete EXP image.

| ASM86 symbol map | Binding list | Generated BIOS include |
| --- | --- | --- |
| `ccpexp.sym` | [ccpexp.bnd](../kernel/ccpexp.bnd) | `ccpexp.equ` |
| `bdosexp.sym` | [bdosbind.bnd](../kernel/bdosbind.bnd) | `bdosbind.equ` |

The tool takes those three paths in column order. Each list declares
`type alias symbol` in assembly order. Use the symbol spelling printed
by ASM86. A semicolon starts a comment. The tool takes the byte offset
from the map and emits an `org` and a label for each row.

| Type | Segment | Label |
| --- | --- | --- |
| `code` | `cseg` | `alias:` |
| `byte` | `dseg` | `alias rb 0` |
| `word` | `dseg` | `alias rw 0` |

The data declarations reserve zero bytes. To change an import, edit the
corresponding binding list. The tool rejects missing or duplicate symbols,
duplicate aliases and invalid rows before writing the include.

## Shared floppy packaging

Each checkout uses four local files under `tools/`. The workspace checker
`../check_shared_commands` compares their contents across CP/M-86, CCP/M-86,
Concurrent DOS 4.1 and CP/M-80. Update the four copies together. No build
reads another checkout. The tools use the Python standard library.
`media/Makefile` owns the recipes, disk format names, labels and file lists.

### Building a disk

1. `pack_media.py blank IMAGE --size KIB` creates or replaces a disposable
   image filled with E5h. KIB is 320, 720 or 1440. Make runs `mkfs.cpm`
   using the local `media/diskdefs` before installing the boot stages.
2. On 320 KiB media, `pack_floppy_320.py IMAGE --formatted --format FORMAT
   --boot BOOT --loader LOADER` requires an erased 327680-byte logical
   image. FORMAT is `cpm86-320` or `ccpm86-320`. Without `--formatted`
   it creates a fresh erased image for standalone fixture callers.
   CCP/M-86 also supplies `--label "CCPM86  31"`. A label takes 1 to 11
   ASCII bytes. Directory entry 0 holds the label with recording disabled.
   Entries 3, 7 through 63 at intervals of four hold timestamp records.
3. On 720 and 1440 KiB media, `pack_media.py install IMAGE --size KIB
   --boot BOOT --loader LOADER` checks the image length and erased prefix.
   It replaces the first 4096 bytes only. The `track` operation takes
   the same arguments and writes just those 4096 bytes to its output.
4. Each disk starts from a copy of the corresponding `blankKIB.tmp`
   template. Make runs `cpmcp` and any required attribute commands on
   that copy. CP/M-86 AT disks also use `pack_config_sector.py IMAGE atinit`
   before adding files. The template is never edited by a disk recipe.
5. For 320 KiB only, `pack_floppy_order.py twist LOGICAL PHYSICAL` writes
   tracks 0, 79, 1, 78 through 39, 40 in 4096-byte units. Use `untwist`
   to reverse the mapping before reading physical images with cpmtools.
   Both operations require exactly 327680 bytes. Larger disks need no conversion.

### Reserved bytes

All offsets below are byte offsets from the start of the logical image.
The formatter and the boot stages must agree on these values.

| Offset | Meaning |
| --- | --- |
| 0 | Boot code. At least one byte, at most 511 on 320 KiB and 510 on larger disks |
| 510–511 | 320 KiB reserves only byte 511 for 01h. Larger disks use 01h followed by 48h or 90h |
| 512–1023 | Optional configuration sector. The CP/M-86 tool recognizes little-endian DDB2h and preserves existing settings |
| 528–547 | ASCII startup command plus CR and zero padding, at most 20 bytes in total |
| 2304–4095 | Loader, 1 to 1792 bytes. Unused boot space stays E5h |
| 4096 | Start of the 64-entry directory on these 320 KiB formats |

When no configuration signature exists, the configuration tool clears that
sector, installs the BIOS defaults and writes the startup field. Use it on
a working image before physical track conversion. `make -C media clean`
removes the generated templates and disk outputs.

## Tests (`test_`)

| Files | Entry point / distinct coverage |
| --- | --- |
| `test_kernel_baseline.py`, `kernel-baseline.json`, `test_kernel_guards.py` | `make check`: frozen references, byte-drift guards and guard self-tests |
| `../commands/helphlp/test/test_help_style.py` | `make -C commands/helphlp check` verifies HELP source formatting |
| `test_recovery.py` | Manual guest media and termination recovery with recprobe.asm and recstate.asm. Use `--ccp --variant cpm` or `--ccp --variant cpmexp` for drive abort, REN, TYPE and SUBMIT stack switching |
| `test_bdos.py` | `make check` executes both BDOS dispatchers for memory allocation, partial and out-of-order free, nested exit, failed cleanup and disk protection on attribute changes |
| `test_exp_loader_errors.py` | `make check` exercises the EXP loader with injected BDOS errors |
| `test_asm_reconstruction.py` | `make check-reconstruction` exercises reconstruction in disposable copies |
| `test_bios_layout.py` | `make check`: preserved BIOS sites, native hooks and module boundaries |
| `test_floppy_mapping.py` | `make check`: execute floppy record/cache/CHS mapping |
| `test_cpm86_rtc_date.py`, `test_century_display.py`, `test_editor.py` | `make check`: RTC conversion, century display and EXP line editor |
| `../commands/disk/test/test_disk_commands.py` | `make check-disk`: execute DCOPY/DCOMP with synthetic devices |
| `../commands/dform/test/check.py` | `make -C commands/dform check`: execute DFORM with synthetic devices |
| `../tools/test_cpm86_disk_commands_live.py` | `make check-disk-live`: guest copy/compare of nine physical sectors; `--capacity 720/1440` checks native media, `--dskmaint` exercises menu format/verify/copy, `--format --sectors 8` checks 320K DFORM |
| `test_cpm86_floppy_boot.py` | `make check-floppy-live`: both BIOSes, four formats, boot and persisted writes |
| `test_hd_capacity.py` | `make check-hd-capacity`: execute HD capacity/address calculations |
| `test_exp_bridge.py`, `test_editor_live.py` | `make check-exp-live`: 8080 execution and keyboard/display checks; script options select CPU/media |
| `test_hd_volume.py` | Manual: occupied HD, disk-full writes/readback and partition guards |
| `test_hd_repair.py` | Manual: cold boot and metadata repair using an HD-volume fixture |
| `../tools/test_cpm86_hdmaint_live.py` | Manual: guest partition creation, MBR preservation and volume geometry |
| `../tools/test_cpm86_hdmaint_mbr.py` | Manual: boot selection/deletion and DOS/CP/M boot; requires a DOS source disk |
| `test_hd_floppy.py` | Manual: production 720K/1440K images with an occupied HD fixture; checks combined media access |

For HD fixture creation and maintenance commands see
[HDMAINT validation](../commands/hdmaint/README.md). The combined-media check is:

```
python3 tools/test_hd_floppy.py --fixture /absolute/path/to/hd-volume-fixture
```

Build the four standard/EXP 720K/1440K AT images first. The fixture must contain
`hard.img` and `hdtest.cmd` from `test_hd_volume.py`; private copies are used.
These HD checks are not replacements for the native floppy or command tests.

## Maintenance (`maint_`)

| Files | Purpose / entry point |
| --- | --- |
| `maint_asm_reconstruct.py`, `a86/` (18 modules) | One binary-reconstruction suite; `python3 tools/maint_asm_reconstruct.py` lists operations |
| `maint_asm_style.py` | Explicit assembly formatting tool; not invoked by builds |
| `maint_memory_map.py` | `python3 tools/maint_memory_map.py`: resolve mapping.md references against EXP symbol maps; diagnostic report, not a pass/fail test |

`help_hlp.py` was retired: the HELP database is built by the native HELP indexer.
