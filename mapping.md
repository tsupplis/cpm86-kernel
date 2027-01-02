# CP/M-86 Memory Map

This map covers the maintained PC systems, `kernel/cpm.sys` (standard)
and `kernel/cpmexp.sys` (EXP). It describes the assembled layout and the
storage reserved at boot. See [api.md](api.md) for consumers of fixed
addresses. The original PC, MBC and AD8088 images have different BIOSes.

## Segment model

The [kernel Makefile](kernel/Makefile) combines the CCP, BDOS and BIOS
H86 records before running GENCMD in 8080 mode with `CODE[A51,M0000]`.
Each PC system has one fixed CODE group at segment `0051h`. The
[floppy loader](commands/dskmaint/loader.a86) enters the BIOS at `2500h`.
For an offset `n` in this group, the byte in the SYS file is at `0080h + n`
and the physical address is `00510h + n`. The first 128 file bytes are
the CMD header. These coordinates describe the loaded image before boot
writes to it. Segment registers can change during calls and interrupts.

All ranges below include both endpoints. Sizes without a suffix are decimal
bytes. Bare `CSEG` and `DSEG` contribute offsets in the same group. `ORG`
sets the assembler position. `RS`, `RB` and `RW` can reserve storage without
emitting data records. A blank range in the H86 file or a run of zeroes in
the SYS file does not establish that the space is available.

## Load-segment address map

| Offset | Owner | Use |
| --- | --- | --- |
| `0000h–07FFh` | CCP | Entry jumps, input buffer, command processing and transient dispatch |
| `0800h–09FFh` | CCP | Variables, FCBs, stack, command tables and patches |
| `0A00h–0AFFh` | BDOS and patches | Standard CCP also uses `0A40h–0A4Eh`. EXP keeps its CCP patches below `0A00h` |
| `0B00h–21FFh` | BDOS | Six ID bytes followed by the interrupt handler at `0B06h` and service routines |
| `2200h–24FFh` | BDOS | Work areas, vectors, stack and system data at `24A0h` |
| `2500h–32C4h` | PC BIOS | Jump table, configuration pointers and resident routines |
| `32C5h–3BE1h` | PC BIOS | Resident helpers, devices, disk structures and stacks |
| `3BE2h–4BE1h` | PC BIOS | Cold-start code and data, reused as the 4096-byte disk buffer |
| `4BE2h–4C85h` | PC BIOS | Directory buffer and space for the memory disk allocation vector |
| `4C86h–4DC5h` standard, `4C86h–640Fh` EXP | PC BIOS | Native floppy signature, resident extensions and disk tables |
| From `4DC6h` standard, `6410h` EXP | PC BIOS | Drive-dependent allocation at boot, starting at `FD_END` |

## ccpexp.a86 — ORG / segment detail

The [EXP CCP](kernel/ccpexp.a86) starts with three near jumps at `0000h`,
`0003h` and `0006h` to `CCPCLD`, `CCPABE` and `CCPHOT`. `CMBUFF`
holds the maximum (127) at `0009h`, the count at `000Ah` and space for
characters and a terminator at `000Bh–008Ah`. The last 74 bytes of that
space are reserved. `ENBDOS` starts at `008Bh`.

| EXP offset | Meaning |
| --- | --- |
| `00DAh–00DCh` | `SUBMITSELDRV` falls through to `SELDRV` at `00DDh` |
| `0347h–0349h` | `CCPCLD` uses `xor al,al` and `nop`. Cold start gives typed-ahead commands priority over a leftover `$$$.SUB`. The [standard CCP](kernel/ccp.a86) has the patch at `0344h`. Warm boot and SUBMIT still use `MDSUBE` |
| `051Fh–0527h` | Inline `DIRPAT` falls through to `DIROUP` at `0528h` |
| `07E2h–07E5h` | `CMDPTR`, two words at the end of the body |
| `0800h` | Start of the CCP data area |
| `09C0h–09E9h` | `CMDPROMPT`, `CMDCRLF`, `PROMPTEVT`, `CMDREADY` and `CMDMA` |

The first three rows are positions in the assembled code. Moving preceding
instructions can move these labels. The data and upper patch areas have
explicit origins.

### CCP data area layout (DSEG, from 0800h)

| EXP offset | Contents |
| --- | --- |
| `0800h–0805h` | `CODCMD`, `DDMASG` and the shared `MDSUBE` flag at `0805h` |
| `0806h–0826h` | `SUBFCB`, `SUBNAM` and zero fill |
| `0827h–084Ah` | `WKFCB`, 36 bytes |
| `084Bh–08CAh` | `RWBUFF`, 128 bytes |
| `08CBh–08CFh` | Two bytes followed by `BSDIRC`, `USRCOD` and `TRCMOD` |
| `08D0h–092Fh` | 96-byte downward-growing stack, initial `STACK` at `0930h` |
| `0930h–093Ah` | `WKBIOS`, `PNTCMD`, `TPNCMD`, `CURDRV` and `TDRVNU` |
| `093Bh–09A9h` | `IXTERM`, command data, error strings and identification bytes |
| `09AAh–09B9h` | `IXRSRT`, seven words, followed by `MODIRE` and `MODDIR` |
| `09BAh–09BBh` | `CMDHOOK`, writable near offset, initially zero |

The BIOS imports `CMDHOOK` as `ccp_hook` through [ccpexp.bnd](kernel/ccpexp.bnd).
[INIT816](kernel/pc816.lib) selects the CPU path. [INITPUT](kernel/putexp.lib)
saves that target or the default command handler, then installs `EXTDISPATCH`.
The CCP jumps through the word for transient lookup and calls through it for
the prompt token (`DX=09D1h`) and successful native load (`DX=0`).

In the standard CCP, `CMDPTR` occupies `07F9h–07FCh`, `IXRSRT` begins
at `09E2h` and `MODIRE` and `MODDIR` occupy `09F0h–09F1h`.
Its SUBMIT patch occupies `09FAh–09FFh` and `DIRPAT` occupies
`0A40h–0A4Eh`. Standard and EXP patch slots are not interchangeable.

## bdosexp.a86 — ORG / segment detail

| EXP range | [BDOS](kernel/bdosexp.a86) contents |
| --- | --- |
| `0A00h–0A1Fh` | `PATCH13` |
| `0A20h–0A3Fh` | `MLOADQ`, `MLOADK` at `0A2Fh` and `BDOSBC` at `0A34h` |
| `0A40h–0A55h` | `PATCH15` |
| `0A56h–0A64h` | `BLTSHI` ends with the shared `HOOKRET` instruction |
| `0A65h–0A71h` | `BUFENT` and `ABTRST` |
| `0A80h–0AEBh` | `IXMAIN`, 54 word entries for functions 0–40 and 47–59 |
| `0AECh–0AF6h` | `MRTVNO` and `MGTSAD`. Function 49 returns the address of `DMAADD` |
| `0AF7h–0AFFh` | `DSRST` clears the login vector and calls through `RSTVEC` before relogin |
| `0B00h–0B05h` | OEM, version, product and user ID bytes |
| `0B06h–21FFh` | `BDOSEN` through the final `RET` of `MFLUSH` |

### BDOS data area layout (DSEG, from 2200h)

| Range | Contents |
| --- | --- |
| `2200h–220Bh` | `JPBIOS`, `SGBIOS` and four error vectors |
| `220Ch–2253h` | `BFGRDC`, 36 words |
| `2254h–22D3h` | `BFLDPR`, 128 bytes |
| `22D4h–22E6h` | `DGBASE`, `MODE80`, `SYSMCB`, loader and console state |
| `22E7h–22F1h` | `DLTFCB`, `RODSKV`, `LGDSKV`, `PNDRCK`, `PNTRAK` and `PNSCTR` |
| `22F2h–2308h` | Four DPH pointers followed by a 15-byte DPB copy at `22FAh` |
| `2309h–2328h` | `PNXTBL` and disk work, including `INPARB`, `FLOMOD`, `FCBOFF` and `AFWFCB` |
| `2329h–236Ah` | `CNTREG` and `SIZREG` followed by 64 bytes for `TBLREG` |
| `236Bh–239Ah` | `TBUMCB` (40 bytes), `CNUMCB`, `PNUMCB` and memory management flags |
| `239Bh–23C5h` | Error text and, in EXP, three hook words described below |
| `23C6h–23E9h` | `WKFCB`, 36 bytes for a working FCB or MCB |
| `23EAh–248Dh` | 164 bytes below `STACK` at `248Eh` |
| `248Eh–249Fh` | Three zero words, `INSTSG`, `INSTOF`, `FLINSD`, `INPARA`, `OTPARA`, `INDSEG` and a zero byte |
| `24A0h–24B9h` | System data from `DMAADD` and `DMASEG` through `TGSHI` |
| `24BAh–24DFh` | 38 bytes reserved by BDOS, including PC clock and status storage |
| `24E0h–24E3h` | `CONWID`, `PRNWID`, `CONCOL` and `PRNCOL` |
| `24E4h–24F4h` | 16 bytes reserved, then a final `DB 0` |

### BDOS error-message area

The [standard BDOS](kernel/bdos.a86) uses `239Bh–23C5h` for 43 bytes
of text, ending with `CRODSK` (`R/O$`) at `23C2h–23C5h`. Its reset
pointer lives at `0F21h`. EXP compresses the text to 32 bytes at
`239Bh–23BAh`. `BUFVEC`, `ABTVEC` and `RSTVEC` occupy `23C0h`,
`23C2h` and `23C4h`. Their loaded values are `14B9h`, `0A64h`
and `0A64h`. See the [EXP hook contracts](api.md#optional-exp-bdos-hooks).

## pcbioexp.a86 — ORG / segment detail

The [standard BIOS](kernel/pcbios.a86) and [EXP BIOS](kernel/pcbioexp.a86)
share the following addresses except where indicated.

### Interrupt vector table aliases (DSEG 0, segment 0000h)

`DSEG 0` names the offset and segment words of each vector. They belong
to segment zero, outside the kernel group.

| Offset | Interrupt | BIOS names |
| --- | --- | --- |
| `0000h` | Divide error, 00h | `ZEROOFF` / `ZEROSEG` |
| `006Ch` | Break, 1Bh | `BREAKOFF` / `BREAKSEG` |
| `0070h` | Timer tick, 1Ch | `TIMEROFF` / `TIMERSEG` |
| `0078h` | Diskette parameters, 1Eh | `I1EOFF` / `I1ESEG` |
| `0380h` | BDOS, E0h | `BDOSOFF` / `BDOSSEG` |
| `0398h` | Unknown disk, E6h | `UNDSKOFF` / `UNDSKSEG` |

### ROM BIOS data area alias

`BIOSHDW` uses a bare `DSEG` with `ORG 10h`. `SETCURCRT` supplies
`ES=0040h` to read the equipment byte at `0040:0010h`. An absolute
`DSEG 40h` would introduce an additional group descriptor.

### BDOS internal variable aliases (DSEG, load segment)

| Offset | BIOS name and meaning |
| --- | --- |
| `24A5h` | `BDOSUSER`, current user |
| `24AFh` | `BDOSMODABT`, abort mode |
| `24B7h` | `BDOSCURDRV`, default drive |
| `24BDh–24BFh` | `DHOUR`, `DMINUTE` and `DSECOND` |
| `24C0h–24D0h` | 17 ASCII bytes starting at `AMONTH`, formatted `mm/dd/yy,hh:mm:ss` |
| `24D1h` | One reserved byte |
| `24D2h–24DFh` | `SYSMESSAGE`, 14 bytes |
| `24E0h` | `BDOSCONWID`, alias of `CONWID` |

### BIOS entries and resident data

| Range | Use |
| --- | --- |
| `2500h–253Eh` | 21 three-byte jumps. The last starts at `253Ch` |
| `253Fh–254Dh` | Standard reserves 15 bytes. EXP uses the first three for a private reset jump |
| `254Eh–2559h` | Six near pointers. In order, `PFKTABLE` (`338Ch`), `DISK` (`3A5Bh`), `SER1` (`3A2Bh`), `SYS_CONI` (`3310h`), `FIDDSMEM` (`3AC0h`) and `CRTMOD` (`36ADh`) |
| `255Ah–257Dh` | Copyright string, followed by `WBOOT` at `257Eh` |
| `32C5h–330Fh` | `BIOS_DATA_RSV`, 75 bytes shared with `DSPCENT` and standard `FD_DRESET` |
| `3310h–3AD1h` | Device tables, handler state, function keys, serial settings and disk state |
| `3AD2h–3B21h` | Five 16-byte disk parameter headers. `DPB4` at `3B1Ch` holds the memory disk DPB pointer. Its allocation pointer at `3B20h` contains `4C62h` |
| `3B22h–3B61h` | Four 15-byte DPB slots, each followed by a guard byte. `DPB0` and `DPB1` occupy `3B22h` and `3B32h`. `DPBK3` and `DPBK4` are memory disk templates |
| `3B62h–3BE1h` | Two 64-byte stacks |

### Cold-start overlay and disk buffers

`DSKBUF` spans `3BE2h–4BE1h`. Everything in this 4096-byte range
must be expendable when normal disk buffering begins.

| Range | Cold-start use |
| --- | --- |
| `3BE2h–4062h` | `INIT` code, 1153 bytes |
| `4063h–420Fh` | `SIGNON` and initialization data. `DPH_PTR`, `DPH_BASE` and `BIOS_SEGSZ` are words at `420Ah`, `420Ch` and `420Eh` |
| `4210h–477Fh` | Padding, RTC helper, standard reset installation and guard bytes |
| `4780h–497Fh` | `CFG_BUF` and configuration fields, ending with 400 bytes of `CFG_PFKTBL` at `47F0h` |
| `4980h–4B7Fh` | `HDDBUF`, 512-byte hard disk label buffer |
| `4B80h–4BC9h` | `HD_CAPACITY`, 74 bytes of cold-start code |
| `4BCAh–4BE1h` | Remaining 24 bytes of the overlay |

`DIRBUF` follows the overlay at `4BE2h–4C61h` (128 bytes). `CSV14`
starts at `4C62h`, leaving 36 bytes before the `FDN1` signature at
`4C86h–4C89h`. The next extension begins at `4C90h`.

### Resident extensions

[GENDEF](commands/gendef/README.md) emits five DPBs from
[pcdisks.def](kernel/pcdisks.def). The 160K and 320K tables occupy the
fixed slots above. `FD_TABLES` locates the remaining three tables in
each BIOS. In each column the ranges include reserved workspace.

| Contents | Standard | EXP |
| --- | --- | --- |
| [8080 bridge](kernel/pc816.lib) | — | `4C90h–53AFh` |
| [Console editor](kernel/lineedit.lib) | — | `53B0h–5994h` |
| [Floppy routines](kernel/pcfloppy.lib) | `4C90h–4D8Bh` | `5995h–5A90h` |
| `DPB2`, 720K | `4D8Ch–4D9Ah` | `5A91h–5A9Fh` |
| `DPB3`, 1440K | `4D9Bh–4DA9h` | `5AA0h–5AAEh` |
| `DPB5`, 1200K | `4DAAh–4DB8h` | `5AAFh–5ABDh` |
| [Additional 8080 routines](kernel/pc816x.lib) | — | `5ABEh–5B89h` |
| `FD_FLUSH` | `4DB9h–4DC5h` | `5B8Ah–5B96h` |
| `FD_DRESET` | `32F3h–330Fh` | `5B97h–5BB5h` |
| `INITEXT` | — | `5BB6h–5BBBh` |
| [Output capture and workspace](kernel/putexp.lib) | — | `5BBCh–63C4h` |
| `INITHOOK` and following helpers | See [BDOS corrections](#bdos-corrections) | `63C5h–640Fh` |
| `FD_END`, first byte after the resident extension | `4DC6h` | `6410h` |

### Drive allocation and the memory region table

1. `DPH_PTR` starts at `FD_END`. `DPH_BASE` starts at `3AD2h` and
   advances 16 bytes per header. These two pointers advance independently.
2. `INIT_FDD` reserves space using `DPB2` for each physical floppy.
   `CHKCP4` advances `DPH_PTR` by `CKS` bytes for the check vector and
   `floor(DSM / 8) + 1` bytes for the allocation vector. With `CKS=64`
   and `DSM=354` each floppy costs 64 + 45 = 109 bytes.
3. For each accepted hard disk label the BIOS copies `39 + 2 × word[HDDBUF+68]`
   bytes starting at `HDDBUF+33`, then allocates both vectors from that
   DPB. These label offsets are decimal.
4. `INIT_DRIVES` sets `BIOS_SEGSZ = floor(DPH_PTR / 16) + 1` paragraphs.
   It adds one even at an exact paragraph boundary. The initial `MRTSTART`
   is the kernel segment plus `BIOS_SEGSZ`. The upper limit is conventional
   memory capped by the memory disk segment if applicable. `SETFIDMEM` can
   advance `MRTSTART` and shorten `MRTLEN` by the accepted FIDD reservation.

For example, with two physical floppies and no hard disk label, the two
vectors per drive consume `00DAh` bytes in total. Before FIDD reservations
the standard pointer reaches `4EA0h`, giving `04EBh` paragraphs and a
start segment of `053Ch`. EXP reaches `64EAh`, giving `064Fh` paragraphs
and a start segment of `06A0h`. These are boot-time region boundaries.
The CMD header alone cannot determine a transient program's allocation.

## Gaps between fixed origins

These counts measure the space between the end of one assembled span and
the next boundary. They include reservations inside each span. They do
not establish that an external patch can safely occupy any of the gaps.

| EXP region | Last occupied byte | Next boundary | Intervening bytes | Range |
| --- | --- | --- | ---: | --- |
| CCP body | `07E5h` | `0800h` | 26 | `07E6h–07FFh` |
| CCP data including `CMDHOOK` | `09BBh` | `09C0h` | 4 | `09BCh–09BFh` |
| CCP patch | `09E9h` | `0A00h` | 22 | `09EAh–09FFh` |
| BDOS patch and hooks | `0A71h` | `0A80h` | 14 | `0A72h–0A7Fh` |
| BDOS dispatch and stubs | `0AFFh` | `0B00h` | 0 | — |
| BDOS code | `21FFh` | `2200h` | 0 | — |
| BDOS messages | `23BAh` | `23C0h` | 5 | `23BBh–23BFh` |
| BDOS data | `24F4h` | `2500h` | 11 | `24F5h–24FFh` |

To recheck the layout, run `make kernel` from the repository root.
Compare the standard and EXP `.lst` listings and `.h86` records under
`kernel/`. Use `cmdinfo kernel/cpm.sys` and `cmdinfo kernel/cpmexp.sys`
for the fixed group and its paragraph-aligned length. The standard
group is `4DD0h` bytes including ten bytes of alignment after `FD_END`.
The EXP group is `6410h` bytes. Run `make -C kernel test` for the
[layout checks](kernel/tests/test_bios_layout.py) and related suites.

### Larger-volume compatibility additions

`BLTSHI` uses `0A25h`–`0A2Dh` and `0A76h`–`0A7Fh` in the standard
BDOS, preserving the CCP DIR patch at `0A40h`. The EXP BDOS uses
`0A56h`–`0A64h`. The EXP return at `0A64h` doubles as `HOOKRET`.
`TGSHI` uses the previously reserved word at `24B8h`. Native floppy hook targets and preserved unrelated instructions are checked
by `kernel/tests/test_bios_layout.py`.

### BDOS corrections

Both BDOS builds use six bytes at `0C45h–0C4Ah` behind the unconditional
branch to `PATCH13` for `ATTRCHK`. Function 30 still enters at `213Bh`.
See the [patch record](patch.md#bdos-corrections).

Both BDOS builds change the Function 10 reader `RDCNBF` (`14B9h–15AAh`) for
Ctrl-C at the CCP prompt. Its size and entry are unchanged. Its labels from
`RDCNBY` to `RDCNBS` are two bytes lower and `RDCNBM` and `RDCNBE` two bytes higher.
See the [reconstruction changes](patch.md#reconstruction-changes).

| Standard PC only | Use |
| --- | --- |
| `0F21h–0F23h` | Near reset pointer and default RET behind the jump to `MLOADQ` |
| `2019h–202Ah` | Clear both disk vectors, call the hook and prepare the current drive |
| `32F3h–330Fh` | Resident `FD_DRESET` in the last 29 bytes of `BIOS_DATA_RSV` |
| `3BF6h–3BF8h` | Cold-start call replacing the sign-on address load |
| `44D6h–44DFh` | Reclaimable `INITHOOK` installs the handler and loads SI with the original sign-on address |

### PC BIOS cache error recovery

Both maintained PC BIOSes clear `DSK_DIRTY` at `CHK_CACHE_READ` (2C36h),
after a successful flush and before reading another track. A failed flush
returns with the buffer still dirty. If the read fails and invalidates
`DSK_LAST`, the next miss can no longer write the previous track again.

The reset jump at 2D18h skips the following resident area in both builds.

| Range | Use |
| --- | --- |
| `2D1Bh–2D26h` | `CACHE_WRITE` records the logical track before the existing DMA copy |
| `2D27h–2D38h` | `WR_ERROR` uses the cached drive and saved track, then joins the common error formatter at `2DE8h` |
| `2D39h–2D3Ah` | `WR_TRACK` holds the logical track of the last buffered write. `TRK_LAST` remains the physical cache key |
| `2D3Bh–2D43h` | Nine reserved bytes before `SETUP_INTREG` |

Read errors still use the pending request. Both paths preserve the same
operator response flags.
The `accepted-read` and `other-drive-retry` cases in
[the recovery suite](tests/test_recovery.py) check disk contents and
the reported drive and track on disposable media.

### Optional BIOS RTC date and time

Applies to `pcbios.a86` and `pcbioexp.a86`.

| Location | Use |
| --- | --- |
| `3CDFh`–`3CE1h` | Existing three-byte cold-start CALL now targets `INIT_RTC` |
| `4400h`–`44D5h` | Cold-only RTC helper and month-length table in 214 bytes of INIT padding |
| `4412h` | `INT 1Ah` instruction, with `AH=04h` |
| `449Bh`–`449Dh` | Jump from the date helper to `INIT_TIME` |
| `44D6h` | `RTC_END`, first byte after the date helper |
| `44E0h`–`4563h` | Cold-only `INIT_TIME` in 132 bytes of INIT padding |
| `44F2h` | `INT 1Ah` instruction, with `AH=02h` |
| `4564h` | `TIME_END`, first byte after the time helper |
| `4780h` | Existing `CFG_BUF` boundary, unchanged |

`INIT_TIME` finishes by jumping to the original `RESETIO`. Disk buffering reuses
this space after boot.

| BIOS response | Cold-start result |
| --- | --- |
| Valid RTC date | Set century, year, month and day together |
| Unsupported call, carry error, invalid BCD or impossible date | Keep the existing default date |
| Valid RTC time | Set the ASCII clock and `DHOUR`, `DMINUTE` and `DSECOND` together |
| Unsupported call, carry error, invalid BCD or impossible time | Keep `00:00:00` |
| Clock at `00:00:00` after the first pass | Request the date and time once more, in case midnight passed between them |

A stock IBM PC/XT BIOS provides timer ticks through `INT 1Ah/AH=00h`, but
not the AT-style RTC services `AH=02h` and `AH=04h`. An XT needs a replacement or
extension BIOS implementing those services; an add-on clock alone is insufficient.
No CMOS ports are accessed. A later startup utility such as ATINIT can overwrite
the initialized date/time.

Each call clears carry first for BIOSes that leave it unchanged on success
([RBIL](https://fd.lod.bz/rbil/interrup/bios/1a04.html)). `FFFFh` sentinels in
CX/DX detect unsupported no-op replies even when carry is clear.

`kernel/tests/test_cpm86_rtc_date.py`, included in `make -C kernel test`, tests 49 simulated BIOS replies
per kernel, including fallback, date and time validation, midnight rollover and
register/flag preservation.

### Displayed century cutoff

The [century patch](patch.md#displayed-century) uses `3222h`–`3224h` for a
same-size CALL from `PRNBOS1`, and `32C5h`–`32F2h` for the 46-byte
`DSPCENT` helper inside resident `BIOS_DATA_RSV`. The remaining 29 bytes
(`32F3h`–`330Fh`) stay reserved in EXP. The standard BIOS uses them for
[disk reset](#bdos-corrections).
The 80 cutoff affects only the rendered century. Stored dates are unchanged.
