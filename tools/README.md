# Host tools

Run these scripts on the build host from the repository root. The first word
of each filename identifies its role.

## Build (`build_`)

| Script | Purpose |
| --- | --- |
| `build_disk_tables.sh` | Run native GENDEF to generate disk tables |
| `build_ccp_bindings.py` | Generate the EXP BIOS include from CCP symbols |
| `build_bdos_bindings.py` | Generate the EXP BIOS include from BDOS symbols |
| `../commands/helphlp/build_help_tabs.py` | Compact HELP index input while preserving displayed columns |

## Packaging (`pack_`)

| Script | Purpose |
| --- | --- |
| `pack_floppy_320.py` | Create the empty 320K filesystem and install boot inputs |
| `pack_config_sector.py` | Initialize the BIOS configuration sector on AT images |
| `pack_floppy_order.py` | Convert between logical and physical 320K sector order. Also shipped in disks.zip |

## Tests (`test_`)

| Files | Entry point / distinct coverage |
| --- | --- |
| `test_kernel_baseline.py`, `kernel-baseline.json`, `test_kernel_guards.py` | `make check`: frozen references, byte-drift guards and guard self-tests |
| `../commands/helphlp/test/test_help_style.py` | The HELP build checks source formatting before indexing |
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
