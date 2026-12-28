# RUNZ80

RUNZ80 is a software Z80 interpreter for CP/M 2.2 COM programs. The first
tested configuration is CCP/M-86 Native TMP on an 8088 in PCE. The live
tests also pass on both stock and EXP CP/M-86 with 128 KiB of RAM.

    make -C commands/runz80
    RUNZ80 [d:]program[.ZPM|.COM] [arguments]

A bare name selects .ZPM first, then .COM. An explicit extension selects that file.

Each process has its own 64 KiB EXTRA group. The guest image starts at 0100h
and can reach F97Fh (497 records, 63,616 bytes). BDOS starts at F980h,
leaving room for Turbo Pascal programs compiled under CP/M-816 that
use the F900h record. The interpreter code lives in
CODE. The Aztec linker sizes the separate DATA group for the native data,
heap and stack.

| Source | Responsibility |
| --- | --- |
| `zcore.asm` | 8086 instruction interpreter and process-private Z80 registers |
| `cmdtail.c` | Counted command tail and default FCBs at 005Ch and 006Ch |
| `runz80.c` | Filename, binary image loading and guest execution loop |
| `guest.c` | EXTRA group access, page zero, console and FCB services, DMA ownership |
| `bdgate.asm` | Native BDOS interrupt call and register return to the C backend |

The CP/M 2.2 BDOS interface covers functions 0–37 and 40. Version returns
22h. Console and file calls use native BDOS. Disk parameter and allocation
queries return pointers to copies in guest RAM, with room for a 1024-byte
allocation vector. The guest owns its IOBYTE at 0003h. The host supplies
the command tail and the two default FCBs, including CP/M wildcards.

The BIOS jump table supports console status, input, output and the assigned
printer. Cold and warm boot end the guest. Direct sector reads and writes
return failure. CCP/M has no auxiliary reader or punch backend. Z80 port
reads return FFh and port writes are ignored.

## Tests

Run `make kernel` once, then `make -C commands/runz80 test`.
PCE boots a disposable copy of the local system disk. Override `PCE` to select the emulator.
The runner and RUNZ80-specific guest fixtures are in `tests/`. They check
instructions, loader limits, arguments, sequential copying, wildcard search
and random file access, plus edited console input and raw BIOS I/O.
The host checks the modified files byte for byte.
Pass optional guest programs through `TEST_ARGS`:

- `--prelim /path/to/prelim.com` runs Frank Cringle's preliminary instruction exerciser.
- `--assembler /path/to/asm.com` runs Digital Research ASM 2.0 and verifies
  that it replaces an existing HEX file with the expected object code.

The same target runs 12,896 single-instruction
comparisons against the reference C core included in `tests/reference/`. The cases cover all seven opcode
families, register and memory results, flags, and address wraparound.

For the full ZEX instruction vectors, run the following with Frank Cringle’s
pinned exerciser images. The release CPU executes the original Z80 register
setup, instruction and state capture. An 8086 test driver enumerates the
vectors and compares each group with its original expected CRC.

    make -C commands/runz80 test ZEX=vectors

The long PCE regressions run Frank Cringle’s original exerciser images
against the current RUNZ80.CMD. The images and corresponding sources are in `commands/runz80/tests/zex/`
from `superzazu/z80` revision `d64fe10`.

    make -C commands/runz80 test ZEX=zexdoc
    make -C commands/runz80 test ZEX=zexall

`make -C commands/runz80 test ZEX="zexdoc zexall"` runs both. Each suite must report all 67 CRC groups as OK,
print `Tests complete` and return to TMP. The default timeout is 86,400
seconds per suite and can be overridden with `ZEX_TIMEOUT`.

## CPU core

The assembly interpreter keeps one fixed register block in each process’s
DATA group. During dispatch, SI holds the guest PC and ES addresses guest
RAM. The C bridge accesses the public register prefix at BDOS and BIOS gates.
The guest and interpreter use separate stacks. RUNZ80 models a CP/M
application CPU without virtual interrupts or instruction-cycle accounting.

The assembly core was translated from the CCP/M port of Nicolas Allemand’s
[superzazu/z80 at d64fe10](https://github.com/superzazu/z80/tree/d64fe10a2274e5e40019b1086bf7d8990cbc5f23).
Its original notice is in [LICENSE.md](LICENSE.md).
