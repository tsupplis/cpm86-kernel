# CP/M-86 patch record

The [historical archive](patching/) contains the original patch documents,
problem reports and annotations. This file records those patches and the
changes made during reconstruction and maintenance. Keep new project notes
here so the archive retains its original contents.

| Scope | Patches |
| --- | --- |
| Historical | [Digital Research 01–15](#digital-research-patches), [IBM PC and XT](#ibm-pc-and-xt-patches) |
| Reconstruction | [CCP, BDOS and PC BIOS](#reconstruction-changes) |
| CCP | [REN destination and cancelled drive selection](#ccp-corrections) |
| BDOS | [Memory release, attribute protection and cross-drive reset](#bdos-corrections) |
| Standard and EXP | [RTC date and time](#rtc-date-and-time), [leap year](#year-2000-leap-year), [displayed century](#displayed-century), [disk formats](#disk-formats), [floppy relogin](#same-drive-floppy-relogin), [cache error recovery](#cache-error-recovery) |
| EXP only | [Disk reset](#exp-disk-reset), [CP/M-816 and SAVE](#cpm-816-configuration), [line editor](#exp-line-editor), [PUT](#put-redirection) |

The [source table](README.md#kernel-source-sets) identifies each build.
`cpmorg.sys` is the frozen **patched** reference. The maintained PC builds are
`cpm.sys` (standard) and `cpmexp.sys` (EXP). Dates, sizes and test counts below
describe the indicated revisions. See [patching methods](#patching-methods)
for the layout rules.

## Historical patches

### Digital Research patches

The [CP/M-86 1.1 patch bulletin](patching/patch-drcpm86.txt) covers the
kernel, utilities and sample programs. The [software performance report](patching/spr-cpm86.txt)
also records known problems, including ones without a published fix.

| No. | Component | Change |
| --- | --- | --- |
| 01 | BDOS `MCHAIN` | Stop at the terminating zero and store the correct command length. |
| 02 | LDCOPY | Write the loader on systems with a track-buffered BIOS. |
| 03 | GENDEF | Parse command-tail parameters correctly. |
| 04 | ED | Use Ctrl-Y to interrupt commands without terminating the edit session. |
| 05 | ED | Continue a macro when `0X` tries to delete a missing file. |
| 06 | BDOS `DRCOPY` | Copy directory search results to the caller’s DMA segment. |
| 07 | BDOS `BDOSB` | Clear `BH` on return from the version call. |
| 08 | BDOS `MLOADP`, `MLOADK` | Preserve both parts of the FCB address during program load. |
| 09 | PIP | Copy every extent of archived files selected by a wildcard. |
| 10 | BDOS `BDOSBC` | Return `FFFFh` for invalid function numbers. |
| 11 | BDOS `MLOADQ` | Return `FFFFh` when absolute memory allocation fails. |
| 12 | SUBMIT | Replace `MOV DX,00h` with `MOV DL,FFh` and a NOP at `00A2h`. |
| 13 | BDOS `PATCH13` | Preserve `AFWFCB` and `FLOMOD` across internal calls during load. |
| 14 | TRACK.A86 | Correct the segment directive in the sample BIOS. |
| 15 | BDOS `PATCH15` | Honour an absolute data-group base when loading a program. |

The eight BDOS fixes are present in the frozen, standard and EXP source sets.
The [tool inventory](README.md#tools) distinguishes the patched utility
binaries from later source ports. LDCOPY and the sample TRACK.A86 are
outside this kernel.

The [2003 annotations](patching/annotations.txt) describe a different patch
set in the IBM PC/XT 1.1 release. They list 08 and 15 as absent, locate 10 at
`0A2Eh` and 11 at `0A1Fh`, and describe an additional free-memory patch at
`0A3Ah` that is absent here. Historical binary offsets depend on the release.

### IBM PC and XT patches

| Date | Author and source | Change in the PC BIOS |
| --- | --- | --- |
| November 1995 | Richard Kanarek, [AT compatibility](patching/at-patch.txt) | Replace two `STOSW` instructions with `INC DI` during interrupt-vector setup. The published file offsets are `3DAFh` and `3DB9h`. |
| August 1997 | Kirk Lawrence, [default century](patching/y2k-patch.txt) | Change the initial century from `19` to `20` at file offsets `37ABh–37ACh`. Leap-year handling and the display window were addressed separately below. |

## Reconstruction changes

| Component | Change |
| --- | --- |
| CCP `DIRPAT` | Use two columns when the console width is below 60. The standard patch starts at `0A40h`. EXP places it inline at `051Fh`. |
| CCP SUBMIT | Select the saved command drive when reading the queue. A key press no longer cancels the submit file. Cold start ignores a leftover `$$$.SUB` so a queued startup command can run first. Warm boot and the SUBMIT stub retain `MDSUBE`. |
| CCP and BDOS identification | Match the OEM, version and serial bytes of the recovered reference. |
| BDOS `CONSTA` | Follow the XT console-abort call order. |
| BDOS `SRDRNZ` | Remove the erroneous S1 test when searching for user 0 system files. NOPs preserve subsequent instruction offsets. |
| BDOS `RDCNBF` | At the CCP prompt Ctrl-C cancels the line from any position: it is echoed, then the console abort warm-starts the system. The CCP is the caller that reads into the kernel segment. An application keeps the original rule: Ctrl-C aborts only as the first character and is data elsewhere. Same size: the bytes come from the two original pads in `RDCNBX`. Rubbing out a stored Ctrl-C down to one character now aborts. |
| PC BIOS video | Fall back to 80-column colour mode. |

## Standard and EXP PC kernels

### RTC date and time

At cold start, `INIT_RTC` requests the date with `INT 1Ah/AH=04h`. A valid
reply sets the entire date. An unsupported service, carry error, invalid BCD
or impossible date leaves the default intact. Stock XT firmware needs an
extension to supply this service.

`INIT_TIME` then requests the time with `INT 1Ah/AH=02h`, under the same
rules: an invalid reply keeps `00:00:00` and the date already read. It sets
both the ASCII and the packed BCD clocks. A time of `00:00:00` repeats both
requests once, because the date may have been read before midnight. The clock
can be up to one second off the RTC. ATINIT can still set the clock later.

The [RTC layout](mapping.md#optional-bios-rtc-date-and-time) shows the original
three-byte call site and the 214 date and 132 time bytes of reclaimable
initialization space. No existing symbol moved.
[RTC tests](kernel/tests/test_cpm86_rtc_date.py) cover 49 firmware replies per BIOS.

### Year 2000 leap year

On 16 November 2026 the resident `LEAP` routine was corrected to admit
29 February 2000. It had rejected year 00 before checking divisibility by
four, even though the cold-start RTC routine accepted that date.

| Kernel offsets | SYS file offsets | Original bytes | Replacement |
| --- | --- | --- | --- |
| `3121h–3124h` | `31A1h–31A4h` | `84 C0 74 0B` (`TEST AL,AL` and `JZ LEAP1`) | `90 90 90 90` (four NOPs) |

The existing four-year rule still lacks the Gregorian exceptions for 1900
and 2100. The 17-byte clock, TOD, century selection and two-digit input
policy are unchanged. At the time, both images remained 19,584 bytes.
The [RTC tests](kernel/tests/test_cpm86_rtc_date.py) passed years 99, 00, 01 and 04
on each BIOS and all 50 RTC cases. Binary and symbol comparisons confirmed
the four-byte change and fixed addresses. `make check` passed.

### Displayed century

On 16 November 2026 the status line began deriving the century from
`BYEAR`. TOD updates only the two-digit year, so printing `BCENT` literally
could show the wrong century. The window maps 00–79 to 2000–2079 and 80–99
to 1980–1999. Even an RTC date of 2080 displays as 1980.

At `3222h`, `PRNBOS1` replaces `LODSB` and `CMP AL,[DI]` (`AC 3A 05`) with
`CALL DSPCENT` (`E8 A0 00`). The [46-byte helper](mapping.md#displayed-century-cutoff)
uses `32C5h–32F2h` of the 75 resident bytes at `BIOS_DATA_RSV`. The remaining
29 bytes stay reserved. The helper substitutes only the two characters
read from `BCENT`, preserves BX and AH, advances SI once and returns the
rendered AL and comparison flags. The existing `STOSB` updates the display
cache. Clock storage, timer advancement, RTC handling, TOD and ATINIT
are unchanged.

[Display tests](kernel/tests/test_century_display.py) exercise both characters for
all 100 years with equal and unequal cached values, plus ordinary text.
The 401 cases per kernel check state, registers, flags and resident bounds.
The hook and helper were the only changed regions. Both images still
occupied 19,584 bytes at this revision.

### Disk formats

Both PC BIOSes use [pcfloppy.lib](kernel/pcfloppy.lib) to support 160K,
320K, 720K, 1.2M and 1.44M media through the original 4 KiB buffer.
The [native floppy hooks](api.md#native-floppy-implementation) preserve
the 160K and 320K parameter slots. Extended tables follow the resident
floppy code. The loader no longer needs a runtime floppy patch.

For hard disks, `BLTSHI` retains the high word of the logical record in
`TGSHI` at `24B8h`. The [BDOS layout](mapping.md#larger-volume-compatibility-additions)
keeps the standard CCP directory patch intact. The maintained kernel and
[HDMAINT](commands/hdmaint/README.md#larger-volumes-and-cdos-compatible-allocation)
support newly formatted volumes with up to 31.5 MiB of allocation space,
subject to the physical sector and geometry limits.

### Same-drive floppy relogin

On 21 November 2026, [issue 17](https://github.com/tsupplis/cpm86-kernel/issues/17)
showed that relogin could flush a dirty track onto a replacement floppy
before reading its format marker. Ctrl-C reproduced this on the frozen
reference as well.

`FD_RESET` now calls `FD_FLUSH` in the same three-byte slot. When `DISK`
matches `DSK_LAST`, the BIOS discards the old data without writing it.
For another drive, including a hard disk, it calls `WRSEC` and propagates
any error. After success it clears the dirty flag, invalidates the cache
and probes the inserted medium. The CCP and BDOS did not change in this step.

The 13-byte helper moved `FD_END` from `4DB9h` to `4DC6h` in standard and
from `5B3Dh` to `5B4Ah` in EXP at that revision. `DPH_PTR` reserved the
extension without changing either rounded image size.

The original PCE disk tests passed 22 of 26 cases. Individual B: reset and
full reset or Ctrl-C on replacement A: passed in both builds. Four cases
still failed when resetting via A: after replacing B:. The separate recovery
runs passed 13/13 standard and 22/22 EXP. The eight cache-helper cases and
`make check` passed. The [EXP reset change](#exp-disk-reset) addressed the
two EXP failures.

### Cache error recovery

On 15 December 2026 two failures reproduced in the frozen reference and
both maintained PC kernels. Both fixes are in [pcbios.a86](kernel/pcbios.a86)
and [pcbioexp.a86](kernel/pcbioexp.a86). Neither changes CCP or BDOS.

| Failure | Correction | PCE regression |
| --- | --- | --- |
| A successful B: flush followed by an accepted A: read error left the cache dirty with an invalid drive. A later miss could write stale data to A:. | `CHK_CACHE_READ` clears `DSK_DIRTY` before `RDSEC`. A failed flush returns before that clear, keeping the pending write. | `accepted-read` checks the invalid, clean cache, reads the next record and compares the entire A: image. |
| A write error while switching drives displayed the incoming request’s drive and track. | `CACHE_WRITE` saves the logical track in `WR_TRACK`. `WR_ERROR` uses that value and `DSK_LAST`. Reads still report the pending request. | `other-drive-retry` checks that the prompt identifies B: track 4 during a read of A:, then retries the write. |

The [cache layout](mapping.md#pc-bios-cache-error-recovery) uses 32 bytes
behind the reset jump. The physical key `TRK_LAST`, entry points, exported
pointers and floppy hooks retain their addresses. The standard and EXP
images remained 20,096 and 25,728 bytes respectively. Each changed in 55
byte positions. The frozen image stayed byte-identical.

Both new cases in [test_recovery.py](tests/test_recovery.py) passed on
both builds. They check the output and guard files on B: by host readback
and run `fsck.cpm`. All 10 [floppy boot cases](tests/test_cpm86_floppy_boot.py)
and `make check` passed. The PCE disk suite passed 15/15 on EXP and 13/15
on standard. The two existing standard failures, `dirty-reset` and
`dirty-ctrlc`, wrote 128 bytes to sector 64 of the replacement B: disk
before and after this BIOS change. The subsequent standard BDOS correction
below resolved both failures. These results cover emulation only.

## CCP corrections

On 15 December 2026 both failures reproduced on standard 8088 and EXP
8088/V20. The frozen patched ORG also exhibited both on 8088.

* `REN =CHECK.TXT` replaced the directory name with spaces and retained
  the allocated blocks. `RENAMP` now shares TYPE's check for a nonblank
  base name without wildcards. Invalid destinations reach the usual
  command error before drive selection or directory lookup.
* At `A>`, selecting an empty B: saved B: before login. Ctrl-C then
  selected it again at warm boot. `TRCDSL` now saves the requested drive
  on the stack across each call and updates `CURDRV` only after BDOS
  selection returns. An abort retains the previous command drive.

| In-place code | Standard | EXP |
| --- | --- | --- |
| TYPE and shared validation | `05D2h–05E3h` | `05B0h–05C1h` |
| REN and shared entry | `062Ah–0642h` | `0608h–0620h` |
| Drive selection | `06F5h–0709h` | `06D3h–06E7h` |

All 237 standard and 241 EXP existing CCP symbols retained their addresses.
The modules still emit 2,266 and 2,210 bytes respectively. Each changes
62 bytes. No data, stack reservation, hook or patch area moved. The
parser and drive calls use at most one extra stack word at a time.
The standard CCP comparison pins the original and replacement bytes
in all three ranges. ORG remains unchanged.

The [guest checks](tests/test_recovery.py) with `--ccp` compare the
persisted image after rejected and valid renames, verify one Ctrl-C
restores the A: prompt and run independent SUBMIT stacks. A: selects
B:, B: runs TYPE and selects A:, then A: resumes its pending TYPE.
SUBMIT semantics and the flag at `0805h` are unchanged.

## BDOS corrections

On 15 December 2026 the following cases were compared on the frozen
patched ORG, standard and EXP kernels. “Legacy” means reproduced on
`cpmorg.sys`. It does not date a fault to a particular factory disk.

| Operation | Legacy ORG | Standard `bdos.a86` | EXP `bdosexp.a86` |
| --- | --- | --- | --- |
| Function 13 or Ctrl-C after replacing B: with a pending write | Wrote to the replacement | Reproduced and fixed with `pcbios.a86` | Already fixed by the [EXP reset patch](#exp-disk-reset) |
| Function 57 after freeing the older of two unequal allocations | Cleanup hung | Reproduced and fixed | Reproduced and fixed |
| Function 30 on a disk protected by Function 28 | Changed directory attributes | Reproduced and fixed | Reproduced and fixed |

**Standard disk reset.** Before relogin, `MRSDSY` calls the
[standard reset hook](api.md#standard-bdos-reset-notification).
The PC handler abandons physical floppy cache entries without writing
to either drive. It leaves hard disks, the memory disk and invalid entries
alone. Save and close files before swapping floppies. MBC and AD8088
use the default return stub. Functions 37 and 48 are unchanged.

**Memory release.** After moving one five-byte record, `MDUMCV` used to
compare the released length against the next allocation. It now continues
shifting records and updates the count and pointer once. `FRCRAR` stops
at the program record or the end of the table. Failed releases return
`FFh` through Function 57 without retrying the same entry. Nested exit
decrements `CNUMCB` only after releasing the program record. The tests
cover both size orders, equal blocks, last-in-first-out, a middle block,
partial release, nested exit and forced failures.

**Disk attributes.** Function 30 runs `CHKROD` after `ENTRYS` selects
the FCB drive and before directory updates. Protected disks use the
existing disk R/O error vector. A writable disk still permits changing
the file’s own R/O attribute.

The [layout](mapping.md#bdos-corrections) preserves all 586 standard
and 592 EXP BDOS symbols. The two modules still emit 6,311 and 6,324
bytes at the same addresses. The standard PC BIOS uses 29 resident and
10 cold-start bytes of existing padding. All six SYS sizes, dispatch
tables, system data, BIOS vectors and exported pointer slots are unchanged.
ORG is byte-identical.

The [BDOS checks](kernel/tests/test_bdos.py) passed 14/14 per kernel. The
[reset tests](kernel/tests/test_floppy_mapping.py) cover eight cache states
and the uninstalled hook on each build. Under PCE, disk recovery passed
15/15 on each kernel, termination recovery passed 13/13 on standard and
22/22 on EXP, and all ten native floppy boot cases passed. Each MBC and
AD8088 image passed 15 isolated BDOS checks with simulated devices,
including the default reset callback. These checks do not boot the
target platforms.

## EXP kernel

### EXP disk reset

The second change for [issue 17](https://github.com/tsupplis/cpm86-kernel/issues/17)
on 21 November 2026 dealt with **cross-drive reset**. If B: has pending
writes and its disk is replaced, BDOS Function 13 first relogs A:. Ctrl-C
uses the same path. Same-drive invalidation alone preserves the B: buffer
and can write it to the replacement disk.

EXP BDOS clears the login vector and notifies the BIOS before relogin.
`FD_DRESET` discards cached physical floppy data without disk I/O, leaving
hard-disk, memory-disk and invalid cache entries alone. Functions 37 and 48
are unchanged. Standard CP/M-86 gained its [own reset hook](#bdos-corrections)
on 15 December 2026.
**Save and close files before removing a floppy.** Reset can abandon
pending writes and cannot detect a media change automatically.

The original implementation used eight bytes at `0AF7h–0AFEh` for `DSRST`,
a four-byte call and NOP at its caller, and a three-byte BIOS gateway at
`253Fh`. The 31-byte handler at `5B4Ah–5B68h` moved `FD_END` to `5B69h`.
The EXP image remained 23,552 bytes after rounding. That revision required
a matched EXP BDOS and BIOS.

Today `DSRST` occupies `0AF7h–0AFFh` and calls the optional
[`RSTVEC` hook](api.md#optional-exp-bdos-hooks) at `23C4h`. The BIOS retains
the old gateway for compatibility. The configuration pointers still begin
at `254Eh`. DS identifies the kernel, registers are preserved and flags
are unspecified.

[Floppy mapping tests](kernel/tests/test_floppy_mapping.py) check state before
relogin for clean and dirty A:, B: and hard disks, a memory disk and an
invalid cache. At introduction all eight reset checks, 13/13 PCE disk
cases, 22/22 native and COM recovery cases and `make check` passed.
The standard kernel stayed byte-identical. The live tests use disposable
media, [recprobe.asm](tests/recprobe.asm) and [recstate.asm](tests/recstate.asm).

### CP/M-816 configuration

On 17 November 2026 EXP gained an 8080 execution bridge based on
[MBC816](kernel/mbc816.a86) and Stephen Hunt’s V20BIOS 1.3 (1988).
[pc816.lib](kernel/pc816.lib) detects a NEC V20/V30, selects the CP/M-816
banner and enables CP/M-80 2.2 COM programs. Native CMD files take precedence.
Intel CPUs retain the CP/M-86 banner and native execution. Z80 instructions
require RUNZ80. The bridge adds no CP/M Plus services.

The existing CCP `CMDHOOK`, parser and stack are bound through
`ccpexp.equ` generated from `ccpexp.sym` and [ccpexp.bnd](kernel/ccpexp.bnd).
Three-byte hooks at `2588h`,
`3BE9h` and `3BF6h` handle warm boot, initialization and banner selection.
Resident code starts at `4C90h`. The loader uses the allocation map and
skips the CMD header. No CCP instructions are patched at runtime.

A zeroed contiguous 64 KiB bank holds the COM, FCBs, command tail and
embedded BIOS. `CLEAN816` restores DMA and interrupt vectors 80h–82h on
normal return, retaining the bank for SAVE. `RELEASE816` frees it before
another CMD or COM loads. `FREE816` handles failed loads. On Ctrl-C, BDOS
abandons the caller on its internal stack. Re-entering BDOS there corrupted
return addresses and resetting the stack alone skipped `RETEM`. `EXIT816`
recovers the `BRKEM` frame and uses `IRET` to reach the embedded `RETEM`
before native cleanup. No allocation can intervene between bank release
and that return. Native warm boot restores the CCP stack before cleanup.

#### SAVE

The 17 November port writes 0–250 decimal pages of 256 bytes from `0100h`.
Zero pages creates an empty file. The upper limit keeps writes below the
embedded bridge. The FCB stays resident. SAVE rejects invalid numbers,
wildcards, missing names, trailing arguments and existing files. Write or
close failure triggers an attempt to delete the partial file. Media failure
can also prevent deletion. A native `SAVE.CMD` retains precedence.

Repeated SAVE and resident CCP commands keep the bank. Warm boot, Ctrl-C
and a replacement program invalidate it. Tests compare 256- and 512-byte
outputs including zero padding, repeated saves, overwrite refusal, the
250-page limit and rejection after a native command or Ctrl-C.

#### Loader checks

On 21 November [pc816x.lib](kernel/pc816x.lib) added validation of the
full 24-bit BDOS Function 35 count. It accepts 1–501 records (128–64,128
bytes) at `0100h`. Early EOF, a read error or a failed close prevents
vector installation and entry into 8080 mode. The old bank is released
first. Failure cleanup closes the FCB, frees the new bank and restores DMA.
The extra code follows the disk tables. EXP uses `E/...` diagnostics and
distinguishes SAVE argument, create, write and close failures within the
existing message slots.

Since 11 December, when OPEN identifies a user 0 system COM, the size
check temporarily selects user 0 for Function 35 and then restores the
caller’s user number. The open FCB alone does not select the directory
for the size query.

[Loader tests](kernel/tests/test_exp_loader_errors.py) inject allocation and I/O
failures. [Bridge tests](tests/test_exp_bridge.py) use disposable PCE media
and include a 501-record COM. The original V20/320K, V20/720K and V30/1.44M
runs checked the banner, CMD precedence, repeated launches, Ctrl-C recovery,
arguments, FCBs, mixed SUBMIT commands, file readback and size rejection.
8088/320K and 8086/320K runs checked native commands and COM rejection.
An early argument failure came from the keyboard harness dropping the
colon. Sending shifted Semicolon fixed input delivery. Injected failures
do not establish physical-disk behaviour.

### EXP line editor

On 18 November 2026 EXP gained single-console editing and recall adapted
from CCP/M-86 CHARIO.CIO ([issue 16](https://github.com/tsupplis/cpm86-kernel/issues/16)).
The implementation is local to [lineedit.lib](kernel/lineedit.lib).
The [key list](README.md#exp-line-editing) describes the user interface.

EXP routes Function 10 through `BUFVEC` and calls `ABTVEC` before
`MRSDSY` on console abort. The PC BIOS installs the
[optional hooks](api.md#optional-exp-bdos-hooks) at cold start. Its
eight-byte keyboard sequence delegates to `53B6h`, retaining PFK handling
for other keys. The editor uses typed console bindings from `bdosbind.equ`.
The [binding tool](tools/build_bindings.py) generates that include from
`bdosexp.sym` and [bdosbind.bnd](kernel/bdosbind.bnd).
It preserves pending input, tab and control echo, Ctrl-S/C and printer
echo. Non-PC routing, disabled wrapping and incomplete video escape
sequences select the original editor.

On 15 December 2026 the EXP editor was corrected to complete Function 10
as soon as an appended or inserted character fills an application buffer.
Previously `ed_put` sent a middle insertion through the general redraw
path, which read another key. Both paths now check the caller's limit
after echo or redraw. The next keystroke remains available to the caller.
The CCP prompt and a full line recalled with Ctrl-W remain editable until
Return. A zero-sized buffer returns empty.

The console adapters preserve ES, so reading the limit via ES:DI makes
room for the redraw call and branch. Only the bytes at `5602h` and
`560Dh–5617h` change. All existing offsets and the SYS size are preserved.
Recall stores a length and up to 127 bytes, capped again to the receiving
buffer. Blank input and Ctrl-U retain recall. Ctrl-C keeps the 8080
recovery paths.

On 2 January 2027 the editor took the Ctrl-C rule of
[`RDCNBF`](#reconstruction-changes) and the repaint of the CP/M-80 and
CCP/M-86 editors:

* At the CCP prompt Ctrl-C cancels the line from any position. An
  application keeps the empty-line rule and stores Ctrl-C elsewhere.
  `^C` is echoed in both cases.
* Return, Ctrl-C, Ctrl-U, Ctrl-R and Ctrl-E first move the cursor to the
  end of the text, so `^C`, `#` and the next row follow the whole line.
  Ctrl-R and Ctrl-E keep the cursor position.
* A change repaints from its first changed byte, not from the prompt.
* The cursor is hidden for a repaint, and to move or erase more than one
  cell. It is shown again before the next key is read.

With this change the code ends at `590Dh`, 3 bytes before its state at
`5911h`. The state, `END_EDIT` and the SYS size are unchanged. The
[layout test](kernel/tests/test_bios_layout.py) rejects code that reaches
the state.

Cursor state occupies ten stack bytes. The original editor added 1,466
resident bytes including 128 for recall, with gateways between `END816`
and `END_EDIT`. At that revision `END_EDIT` marked the start of dynamic
allocation. Later extensions follow the editor and allocation now starts
at `FD_END`. Redraw and recall hide the cursor, restoring its exact prior
shape even after Ctrl-C. The 15 December cursor change uses the cached
column for left movement and measures the preceding text only for a tab.

[Editor tests](kernel/tests/test_editor.py) exercise built code with scripted
console I/O. The fixed-length cases check both the returned text and
the number of input bytes consumed. The live prompt test fills all 127
positions by insertion and then edits the line again. PCE runs of
`tests/test_exp_bridge.py --editor` passed on V20/320K and 8088/320K,
covering keyboard input, recall, wrapping, SUBMIT, execution and abort
recovery. Repaint checks cover visibility and cursor restoration. The
stream cases compare every console byte and the cursor visibility it
was sent with. The live test leaves a two-row line with Ctrl-U, Ctrl-R
and Ctrl-C from its first row. The
standard kernel retained its prior baseline. The EXP 320K images in
`disks.zip` use `cpmexp.sys`. The AT variant also starts ATINIT.

### PUT redirection

[putexp.lib](kernel/putexp.lib) wraps the CPU-specific dispatch target
selected by `INIT816`. The EXP CCP signals successful program load and
return to its prompt through `CMDHOOK`. PUT captures transient BDOS output,
suspends capture at the prompt and keeps the open FCB and partial record
between commands. Ending capture writes the last partial record and closes
the file. Direct BIOS and video output bypass capture. See
[PUT usage](README.md#redirection).

## Patching methods

Preserve working behaviour, [fixed interfaces](api.md), external patch
signatures and the [kernel layout](mapping.md). Many local edits carry a
`Ts:` marker. Kernel offsets exclude the 128-byte SYS file header.

* Fit a replacement into its original instruction space. For small fixes,
  redirect a same-size call or jump into verified reserved space.
* For larger additions, use fixed-size hooks into resident BIOS extensions.
  Generated bindings expose only the required routines and data. Preserve
  registers, stack ownership and cleanup, and avoid recursive BDOS calls.
* Include resident extensions in the loader and memory budgets. The PC BIOS
  initializes `DPH_PTR` at `420Ah` to `FD_END` so dynamic allocation starts
  after the last resident byte.
* Compare emitted bytes and symbol addresses against the preceding build.
  Check the [BIOS layout](kernel/tests/test_bios_layout.py), module boundaries and
  [pinned baselines](kernel/tests/test_kernel_baseline.py). The [build guide](BUILD.md)
  and [test inventory](tools/README.md) distinguish `make test` from
  live emulator tests.
