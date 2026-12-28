# HDMAINT 1.2N

`hdmaint.a86` is the maintained 1.2N source.
Build and verify from the repository root:

```sh
make -C commands/hdmaint check
```

This binary supports **both CP/M-86 2.2 and Concurrent CP/M-86 3.1**. At CODE
0042h/0047h it accepts BDOS version words 1431h and 0022h, then selects separate
initialization paths.
The Concurrent path requires a local, dynamic console and claims the console
and disk mutex queues; the CP/M path uses fixed XIOS locations. The maintained version extends capacity for rebuilt kernels as described below.

## F5 — Reinstall CP/M boot sector and loader

Boot a maintenance diskette and start HDMAINT. From the main menu press
**F5**. With two physical disks, select the first with F2 or the second
with F4. Check the physical disk number, drive and DBh cylinder range.
**F9** cancels. **F10** on the confirmation screen installs the local
`bootsect.bin` and `loader.bin` embedded in HDMAINT.CMD.

Sector numbers below are one-based on head 0 of the first partition cylinder.

| Sectors | F5 operation |
| --- | --- |
| 1–2 | Replace both boot copies. At cylinder zero, preserve the MBR in sector 1 and replace only sector 2. |
| 3–4 | Preserve setup and the complete label, including the bad-block map. |
| 5–16 | Replace the twelve loader sectors. |

F5 checks the geometry, partition table and label before prompting and
again after confirmation. It leaves the MBR, active flags, other partitions,
directory and files alone. Use the existing partition menu for MBR renewal.
The system file must already be on the volume for a hard-disk boot.

HDMAINT keeps the original sectors in memory. It writes the loader first,
then the boot copies, reading back each sector. On failure it restores and
checks the attempted sectors in reverse order, including the failed one.
If the original bytes cannot be verified, keep the maintenance diskette
available for recovery. The in-memory backup cannot survive power loss.

`make check` runs `test/renew.py` against the built CMD with simulated disk
I/O, including write protection, partial failure and verification errors.

## Source layout

The source follows the FUNCTION/BATCH reconstruction pattern: meaningful
routine labels, comments explaining control flow and layouts, symbolic menu
callbacks and data pointers, and real mnemonics for the utility's instructions.
The main sections cover OS setup, disk discovery, partition editing, volume
creation, verification, CP/M options, cleanup, the display interpreter, input,
and BIOS/XIOS disk access. Unused helpers and original behavior are retained.

The DATA group contains these **serialized disk payloads**, grouped and labelled:

| DATA offsets | Contents |
| --- | --- |
| 0EFEh–10FDh | Default MBR/bootstrap and partition sector |
| 10FEh–12FDh | First secondary boot sector |
| 12FEh–14FDh | Duplicate secondary boot sector |
| 14FEh–16FDh | Default setup sector |
| 16FEh–18FDh | Default CP/M label sector |
| 18FEh–30FDh | Tertiary system loader and its reserved storage |

The executable stages are maintained as real, labelled assembly sources:

- `mbr.a86`: relocates the MBR, validates the active partition, reads its boot
  sector and checks the AA55h signature.
- `bootsect.a86`: reads the disk label and system loader into 3000:0000h, then
  enters the loader at 3020:0000h. Both on-disk copies use the same source.
- `loader.a86`: tries `CPM.SYS`, `CCPM.SYS`, then `MPM.SYS`. It validates the
  CMD header, loads the file and transfers control. It includes the reduced CP/M BDOS, console services,
  hard-disk BIOS, label validation, block cache and bad-block remapping.

Following DSKMAINT, ASM86 assembles each stage, H862BIN creates its flat image,
and BIN2ASM generates includes consumed directly by the main sources (ASM86
does not allow nested includes). Only actual data,
reserved storage and padding use DB. The setup and label sectors remain data
in `hdboot.inc`. Normal builds never extract bytes from the reference CMD.

CODE/DATA origins preserve the boot stages' shared offset space. Runtime-only
buffers beyond the serialized loader use EQU addresses. A SEGFIX macro keeps
short indexed CS overrides from widening under ASM86. The Makefile checks and skips
only the exact declaration-only AUX records for the MBR/boot-sector far-jump
targets before H862BIN; unexpected declarations stop the build.

Display streams contain literal text/escape bytes, NUL terminators and FFh
followed by near CODE callbacks. Callback arguments that address DATA are also
symbolic. Menu action vectors contain ten near CODE pointers, indexed by the
installed F1–F10 definitions. Disabled entries are preserved.

## Build and verification

The original executable used these groups: CODE 159h paragraphs (5,520 bytes),
DATA 4BDh paragraphs (19,408 bytes), and EXTRA with zero file bytes and an
800h-paragraph (32 KB) minimum allocation. The private 256-byte stack is in
DATA. Startup aligns the EXTRA DMA segment to a 16 KB boundary.

The BIOS reset target is declared in an absolute FFFFh code segment so JMPF
can use a proper symbolic operand. ASM86 emits a declaration-only H86 record
for it. The Makefile removes that exact record before GENCMD; otherwise GENCMD
adds an unwanted AUX descriptor. No executable bytes are patched. A SEGFIX-only
CODEMACRO retains the original redundant CS prefix on the display callback
CALL, also without raw opcode declarations.

`make check` verifies the version banner, CMD groups, embedded boot images and disk layout.

## 1.1N correction

The CP/M initialization path never assigned the floppy-drive value. Its zero
initial value made the first hard disk appear as B: even with two floppies.
Concurrent CP/M already obtains the **highest floppy index** (count minus one)
from XIOS function 20h. The shared display calculation adds one to this index.

The CP/M path now reads ROM BIOS INT 11h equipment bits 7:6 into
`floppy_max_index`, using the same representation. Thus one floppy gives B:,
two give C:, three give D:, and four give E: for the first hard disk; the next
hard disk receives the following letter. Concurrent initialization is unchanged.
This fixes display lettering; physical BIOS drive numbers remain 80h/81h.
The existing IBM PC assumption of at least one floppy is retained.

## Larger volumes and CDOS-compatible allocation

The maintained formatter creates variable cylinder-aligned volumes up to
31.5 MiB of allocation space (less metadata). The last remap sector must also
fit the existing 16-bit physical-sector path. 20 MiB and 30 MiB are supported
sizes, rounded to whole cylinders; the UI displays KiB and accepts cylinders.
Use a freshly generated maintained kernel. Old CP/M-86 kernels remain limited
to 8 MiB, and old CCP/M kernels retain their smaller allocation reservation.
This feature covers freshly created partitions, not migration of existing disks.

Allocation follows CDOS HDMAINT: 2 KiB blocks through 1 MiB, 4 KiB through
16 MiB, and 8 KiB above 16 MiB. Large volumes use EXM=1 (32 KiB extent groups,
four populated wide allocation slots), matching CDOS's formatter. Keeping
DSM below 4096 fits CDOS's allocation-vector reservation. This is a native
CP/M type-DBh volume, not FAT. Filesystem interchange does not imply that an
unchanged CDOS boot/controller path supports every BIOS geometry.

The MBR start and length fields are written as complete 32-bit values.
Foreign partition ranges, including extended-partition containers, are
reserved using their full LBA extents, rounded outward to cylinders. Invalid
ranges fail closed. The formatter does not create or edit logical partitions.

`bootsect.a86` loads the label and all twelve loader sectors.
`loader.a86` retains the high logical-record word and uses a separate
runtime allocation bitmap. The capacity test checks six fixed offsets
in the loader symbol table and exercises record addressing across 64K.

`make check` also executes capacity, MBR, remap-rounding and loader arithmetic
on an 8086 emulator. `tools/test_hd_capacity.py` tests the built kernel;
`tools/test_hd_volume.py` uses disposable PCE images for filesystem read/write
and partition-boundary checks. Neither test accesses host physical disks.

`tools/test_hd_repair.py` cold-boots an existing disposable test fixture
without a floppy, then corrupts reserved extent bits, repairs them with the
rebuilt CHKCPMFS, rescans through BDOS, and compares the entire disk image.
Use the `Diagnostics:` directory printed by `test_hd_volume.py` as `--fixture`.
For example, from the repository root after rebuilding the kernel and commands:

```
python3 tools/test_hd_volume.py --system ccpm --kib 30720 --spt 17
python3 tools/test_hd_repair.py --system ccpm --root . --maint commands/hdmaint --fixture /path/to/hd-volume-fixture
```

Use `--system cpm` for CP/M, `native` for the native CCP/M kernel, or `cdos`
with `--root` pointing to the CDOS repository and `--maint` to this formatter.
The emulator checks cover 17- and 63-sector geometries. This validates native
CP/M volume access, not CDOS FAT geometry or real-controller compatibility.

## Display-callback regression (issue #22)

Three stale numeric callbacks caused hangs on the CP/M options, creation
progress and completion screens. They now use `offset print_template` or
`offset clear_line`. The callback-only fix changed four CMD bytes and preserved group sizes and
symbol addresses. It did not change cylinder handling or MBR policy.

`make check` audits the display streams and symbolic callback sites and executes the
three affected screens with write verification both enabled and disabled.

For interactive creation, all disk fixtures use **615 cylinders, 4 heads,
17 sectors/track, 512-byte sectors** (20.42 MiB raw). PCE uses its extended
BIOS on the 5160 configuration. The tests cover the BIOS interface.

| `--layout` | Foreign space | CP/M allocation |
| --- | --- | --- |
| `dos-cpm` | 8 MiB FAT16 primary | Remaining ~12.3 MiB; starts at cylinder 242 |
| `cpm-only` | None | ~20.3 MiB; starts at cylinder 0, excludes the MBR sector |
| `mixed` (default) | 4 MiB FAT16 primary + 4 MiB extended container | Remaining ~12.3 MiB; starts at cylinder 242 |

The primary contains `DOSKEEP.TXT`; the extended container is a synthetic
boundary guard. Neither fixture contains a bootable DOS installation.
The PCE BIOS reports 615 cylinders. The last CP/M cylinder is 614.

Run each layout with both `--personality pc` and `--personality native`:

```sh
# Set system=cpm86 for CP/M-86 or system=ccpm86 for CCP/M-86.
system=ccpm86
python3 tools/test_${system}_hdmaint_live.py --emulator pce --personality pc --layout dos-cpm
```

Requires the built kernel/CMD, cpmtools, mtools and PCE on
PATH. HDMAINT creates the partition inside the guest. Tests check explicit
numeric confirmation, invalid start/size rejection, options redraw, completion
and reboot prompt, DPB, label checksum, CHS/LBA fields, default MBR replacement,
foreign entries and DOS file contents. Hashes cover all sectors outside CP/M,
except the MBR. Fixtures live under the system temporary directory.
Successful runs remove images and retain diagnostics; `--keep-images` retains
images for replay. Failed runs retain their fixture for diagnosis.
`--cylinders N` tests a smaller CP/M allocation.

For a fresh manual fixture, add `--prepare-only` (images are retained). With PCE, enter the printed
fixture directory and run:

```sh
pce-ibmpc -c pce.cfg -g vga -t sdl -r
```

Boot, run HDMAINT, then press F1, F6, F10 (accept start), F10 (accept size),
F4 (toggle verify), F10 (create), F9 (continue). Check the expected start/end
above and zero bad blocks. CP/M-86 and physical hardware testing remain separate
from these CCP/M runs.

## Cylinder display and input

Cylinder totals, boundaries and progress use four digits. Type one to four
digits and press Enter to update the proposal; press F10 to proceed after
reviewing it. F10 with digits also updates the proposal; empty F10 accepts it.
Empty Enter, a fifth digit and invalid characters ring the bell. Numbers no
longer submit automatically after three digits. Geometry and partition bounds
are unchanged; bad-block counters use five digits to display the full unsigned count.

`make check` executes 58 numeric display/input, upper-bound and CHS/LBA cases,
including values 999–1024. Four-digit input is also exercised in the 615/4/17
guest tests using leading zeroes; a physical cylinder 1000 is deliberately not
part of this smaller-disk matrix.

New-partition previews retain the cylinders occupied by foreign partitions;
replacement previews subtract the old CP/M extent before adding the proposal.
The selected extent pointer is initialized on both paths. Adjacent foreign
partitions sharing a partial cylinder count that cylinder once.

## MBR boot-code policy

On the partition menu, **F8** toggles **replace** (default) / **preserve**.
The selected value is highlighted. The choice applies to creating/deleting
a CP/M partition and changing the bootable partition. Selecting a disk again resets the choice to replace.

Replace installs HDMAINT's bootstrap. Preserve keeps MBR bytes 0–445
(including any disk signature) and the original partition-entry slots.
Both modes update the partition table/signature and verify the sector write.
Neither mode changes the contents of foreign partitions. With an invalid MBR
signature, HDMAINT still treats the partition table as empty.

To renew the MBR bootstrap after formatting, select **replace**, enter **F4**,
then press **F10** without cycling the bootable partition with F2. This writes
the MBR without reformatting the volume. Preservation does not install or
validate a boot loader.

`make check` executes both policies, all four-entry slot permutations on both
disks, entry updates, repeated writes and write-error propagation. Add
`--preserve-mbr` to `tools/test_${system}_hdmaint_live.py` to test guest creation while
retaining a marked bootstrap and foreign entries in deliberately unsorted
slots. The usual DOS-file and partition-boundary checks also apply.

## Automated MBR actions and hard-disk boots

`tools/test_${system}_hdmaint_mbr.py` tests both MBR policies through the guest menus:

| Action | Checks |
| --- | --- |
| Create CP/M alongside DOS | Original DOS bootstrap, entry slot and partition data survive |
| F4, then F10 without F2 | MBR renewal, active selection unchanged, DOS still boots |
| Select CP/M, then select DOS | Both systems cold-boot and read their test file |
| Cancel deletion | Entire disk unchanged |
| Confirm deletion | Only the expected MBR bytes change; DOS still boots |

Every hard-disk boot runs with **no floppy attached**. The test uses the
615/4/17 disk, an 8 MiB DOS partition and the remaining ~12 MiB for CP/M.
It installs the built CCP/M kernel and TYPE command into the guest-created
filesystem. Both `pc` and `native` personalities are supported.

Provide a local raw IBM DOS 3.3 hard-disk image containing one FAT16 primary:

```sh
python3 tools/test_${system}_hdmaint_mbr.py --emulator pce --personality pc --dos-source /path/to/dos33.img
```

Repeat with `--personality native`. Requires built HDMAINT, TYPE, both kernels,
cpmtools with the raw-image driver, mtools and PCE. The DOS
source is read only; its bootstrap/system files are copied into a disposable
fixture. Its original hash is checked again after testing. No DOS binaries
are added to the repository.

Fixtures stay inside the system temporary directory. Successful runs remove
all disk images and copied system binaries, retaining screen captures, hashes
and `results.json`. Failed runs retain their fixture for diagnosis; remove it
after investigation. These tests cover CCP/M, not CP/M-86 or real hardware.

For display-transition regression, add `--refresh-only` to the MBR test. It
checks F6 on an existing partition, replacement cancellation, and pause/resume
during creation and verification. Screen checks reject stale key-box borders;
partition-boundary and read-only verification checks still apply. `make check`
also executes these display transitions and compares their rendered screens.
