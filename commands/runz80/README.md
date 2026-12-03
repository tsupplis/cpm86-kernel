# RUNZ80

RUNZ80 is a software Z80 interpreter for CP/M 2.2 COM programs. The first
tested configuration is CCP/M-86 Native TMP on an 8088 in PCE. An earlier
build passed instruction, argument and file-copy checks on CP/M-86 1.1
with 640 KiB of RAM. The 128 KiB profile reported insufficient memory.

    make -C commands/runz80
    RUNZ80 [d:]program[.COM] [arguments]

Each process has its own 64 KiB EXTRA group. The guest image starts at 0100h
and can reach F8FFh (496 records, 62 KiB). The native interpreter, C runtime
and native stack are outside this group.

| Source | Responsibility |
| --- | --- |
| `z80.c`, `z80.h` | Instruction execution, registers and memory/port callbacks |
| `cmdtail.c` | Counted command tail and default FCBs at 005Ch and 006Ch |
| `runz80.c` | Filename, binary image loading and guest execution loop |
| `cpm86.c` | EXTRA group access, page zero, console and FCB services, DMA ownership |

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

With the CCP/M-86 reference media built, `make -C commands/runz80 check-live` boots one
disposable Native TMP image in PCE. From a port, keep the CCP/M-86 checkout
alongside it or set `CCPM86_ROOT` to its path. Override `PCE` for a headless binary.
The runner and RUNZ80-specific guest fixtures are in `tests/`. They check
instructions, loader limits, arguments, sequential copying, wildcard search
and random file access, plus edited console input and raw BIOS I/O.
The host checks the modified files byte for byte.
Pass optional guest programs through `TEST_ARGS`:

- `--prelim /path/to/prelim.com` runs Frank Cringle's preliminary instruction exerciser.
- `--assembler /path/to/asm.com` runs Digital Research ASM 2.0 and verifies
  that it replaces an existing HEX file with the expected object code.

## CPU source

The core is adapted from Nicolas Allemand's MIT-licensed
[superzazu/z80 at d64fe10](https://github.com/superzazu/z80/tree/d64fe10a2274e5e40019b1086bf7d8990cbc5f23).
The local port uses C89 declaration syntax, Aztec's fixed-width integer
header, integer booleans and explicit byte/word conversions for 16-bit
arithmetic. The compiler's switch table is enlarged for the 256-opcode
decoder. The original copyright and permission notice is in [LICENSE.md](LICENSE.md), included alongside the command on disk.
