/* Compare one assembled instruction with the C interpreter, using identical
 * memory, flags and registers. The reference buffers its writes until the
 * assembly result has been checked. Run as a native CP/M-86 test command. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <regs.h>
#include <x86.h>
#include "z80.h"

typedef unsigned char byte;
typedef unsigned word;
typedef struct {
    word pc, sp, seg;
    byte f, a, c, b, e, d, l, h;
    word ix, iy;
    byte altf, alta, altc, altb, alte, altd, altl, alth;
    word wz;
    byte i, r, iff;
} Registers;

extern Registers cpu;
extern int z80_run(void);
static z80 ref;
static unsigned ram, writes;
static word address[4];
static byte value[4];
static unsigned random_state = 1;

static byte next_byte(void)
{
    random_state = random_state * 25173U + 13849U;
    return random_state >> 8;
}

static byte read_byte(void *unused, word addr)
{
    unsigned n = writes;
    while (n) {
        --n;
        if (address[n] == addr)
            return value[n];
    }
    return peekb(addr, ram);
}

static void write_byte(void *unused, word addr, byte val)
{
    if (writes == 4)
        exit(2);
    address[writes] = addr;
    value[writes++] = val;
}

static byte input(z80 *unused, byte port) { return 0xff; }
static void output(z80 *unused, byte port, byte data) {}
void unknown_ed(unsigned opcode) {}

static void unpack(void)
{
    byte f = cpu.f;
    z80_init(&ref);
    ref.read_byte = read_byte; ref.write_byte = write_byte;
    ref.port_in = input; ref.port_out = output;
    ref.pc = cpu.pc; ref.sp = cpu.sp; ref.ix = cpu.ix; ref.iy = cpu.iy;
    ref.mem_ptr = cpu.wz; ref.i = cpu.i; ref.r = cpu.r;
    ref.iff1 = ref.iff2 = cpu.iff;
    ref.a = cpu.a; ref.b = cpu.b; ref.c = cpu.c; ref.d = cpu.d;
    ref.e = cpu.e; ref.h = cpu.h; ref.l = cpu.l;
    ref.a_ = cpu.alta; ref.f_ = cpu.altf; ref.b_ = cpu.altb; ref.c_ = cpu.altc;
    ref.d_ = cpu.altd; ref.e_ = cpu.alte; ref.h_ = cpu.alth; ref.l_ = cpu.altl;
    ref.sf = f >> 7; ref.zf = (f >> 6) & 1; ref.yf = (f >> 5) & 1;
    ref.hf = (f >> 4) & 1; ref.xf = (f >> 3) & 1; ref.pf = (f >> 2) & 1;
    ref.nf = (f >> 1) & 1; ref.cf = f & 1;
}

#define CHECK(field, expected) if (cpu.field != (expected)) return #field
static const char *check(unsigned halted)
{
    unsigned n;
    byte f = (ref.sf << 7) | (ref.zf << 6) | (ref.yf << 5) | (ref.hf << 4)
           | (ref.xf << 3) | (ref.pf << 2) | (ref.nf << 1) | ref.cf;
    if (halted != ref.halted) return "halt";
    CHECK(pc, ref.pc); CHECK(sp, ref.sp); CHECK(f, f); CHECK(a, ref.a);
    CHECK(b, ref.b); CHECK(c, ref.c); CHECK(d, ref.d); CHECK(e, ref.e);
    CHECK(h, ref.h); CHECK(l, ref.l); CHECK(ix, ref.ix); CHECK(iy, ref.iy);
    CHECK(alta, ref.a_); CHECK(altf, ref.f_); CHECK(altb, ref.b_); CHECK(altc, ref.c_);
    CHECK(altd, ref.d_); CHECK(alte, ref.e_); CHECK(alth, ref.h_); CHECK(altl, ref.l_);
    CHECK(i, ref.i); CHECK(r, ref.r); CHECK(iff, ref.iff2); CHECK(wz, ref.mem_ptr);
    for (n = 0; n < writes; ++n)
        if ((byte)peekb(address[n], ram) != value[n]) return "memory";
    return NULL;
}

/* Undefined ED entries only print a diagnostic in the reference. */
static int defined_ed(unsigned op)
{
    if (op >= 0x40 && op <= 0x7f)
        return op != 0x4e && op != 0x6e && op != 0x77 && op != 0x7f;
    return (op & 0xe4) == 0xa0;
}

static const char *trial(unsigned group, unsigned op, unsigned seed)
{
    static const byte prefix[] = {0, 0xcb, 0xed, 0xdd, 0xfd, 0xdd, 0xfd};
    static const byte edge[] = {0, 1, 0x0f, 0x10, 0x7f, 0x80, 0xfe, 0xff};
    unsigned n, pc;
    byte *bytes = (byte *)&cpu;
    for (n = 0; n < (unsigned)(&cpu.iff - bytes) + 1; ++n)
        bytes[n] = next_byte();
    cpu.seg = ram;
    cpu.pc = seed & 1 ? 0xfffe : 0x100;
    cpu.sp = seed == 0 ? 1 : cpu.sp;
    cpu.a = edge[seed];
    cpu.f = seed == 0 ? 0 : seed == 7 ? 0xff : cpu.f;
    cpu.r = edge[seed];
    cpu.iff &= 1;
    writes = 0;
    pc = cpu.pc;
    if (group)
        pokeb(pc++, ram, prefix[group]);
    if (group >= 5) {
        pokeb(pc++, ram, 0xcb);
        pokeb(pc++, ram, edge[seed]);
    }
    pokeb(pc++, ram, op);
    /* Follow a standalone ED prefix with the defined LD I,A instruction. */
    for (n = 0; n < 4; ++n)
        pokeb(pc++, ram, n == 0 && op == 0xed ? 0x47 : edge[(seed+n)&7]);
    unpack();
    z80_step(&ref);
    return check(z80_run());
}

int main(void)
{
    struct SREGS seg;
    unsigned group, op, seed, addr = 0, count = 0, failed = 0;
    const char *error;
    segread(&seg);
    ram = peekw(0x0f, seg.ds);
    /* EMU2 reports the EXTRA length (10000h); CCP/M reports its last offset. */
    if (!ram || !((peekw(0x0c, seg.ds) == 0xffffU && !peekb(0x0e, seg.ds)) ||
                  (!peekw(0x0c, seg.ds) && peekb(0x0e, seg.ds) == 1))) {
        puts("Missing 64 KiB EXTRA group");
        return 2;
    }
    puts("Starting instruction comparison"); fflush(stdout);
    do {
        pokeb(addr++, ram, next_byte());
    } while (addr);
    for (group = 0; group < 7; ++group) {
        printf("group %u\n", group); fflush(stdout);
        for (op = 0; op < 256; ++op) {
            if (group == 2 && !defined_ed(op)) continue;
            for (seed = 0; seed < 8; ++seed) {
                ++count;
                error = trial(group, op, seed);
                if (error) {
                    if (failed++ < 60)
                        printf("group %u opcode %02x seed %u: %s\n", group, op, seed, error);
                }
            }
        }
    }
    printf("%u instruction cases, %u differences\n", count, failed);
    return failed != 0;
}
