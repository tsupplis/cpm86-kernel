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

## Test locations

See [BUILD.md](../BUILD.md) for the build order, prerequisites, test
targets and the lifetime of private disks. The test scripts use the
`test_` prefix and live with their inputs.

| Owner | Tests |
| --- | --- |
| [Kernel](../kernel/tests/) | Pinned baselines, BIOS layout, BDOS, EXP loader, floppy mapping, RTC, century display, editor and guard self-tests |
| [Commands](../commands/Makefile) | Each command has a local `tests/` directory. GENCMD and RUNZ80 also build test programs there. |
| [Integration](../tests/Makefile) | Hard-disk capacity, DCOPY/DCOMP in PCE, floppy boot and write persistence, EXP execution and editor input |
| [Media](../media/Makefile) | Read back development tools on five release disks. The optional [HD and floppy probe](../media/tests/test_hd_floppy.py) needs an occupied hard-disk fixture. |

The manual [recovery probe](../tests/test_recovery.py) uses `recprobe.asm`
and `recstate.asm` from the same directory. The [HD volume probe](../tests/test_hd_volume.py)
uses `--system cpm` for this project. Its disposable volume is the input
to the [repair probe](../tests/test_hd_repair.py). The [HDMAINT tests](../BUILD.md#optional-diagnostics)
cover guest partition creation, MBR preservation and boot selection.

## Maintenance (`maint_`)

| Files | Purpose / entry point |
| --- | --- |
| `maint_asm_reconstruct.py`, `a86/` (18 modules) | One binary-reconstruction suite; `python3 tools/maint_asm_reconstruct.py` lists operations |
| `maint_asm_style.py` | Explicit assembly formatting tool; not invoked by builds |
| `maint_memory_map.py` | `python3 tools/maint_memory_map.py`: resolve mapping.md references against EXP symbol maps; diagnostic report, not a pass/fail test |

`help_hlp.py` was retired: the HELP database is built by the native HELP indexer.
