/* Fast ZEX CRC regression. zex.py checks the identity of the external image.
 * The production CPU executes the original register setup, instruction under
 * test, and state capture. The native harness enumerates vectors and folds
 * the captured bytes into the exerciser's CRC. No CP/M file service is timed. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <regs.h>
#include <x86.h>
#include "guest.h"

/* Labels in the two pinned .cim images, both assembled at 0100h. */
#define TABLE       0x013a
#define GROUPS      67
#define MSBT        0x0103  /* memory operand and input register pairs */
#define TEST_SETUP  0x1d2e  /* DI, then save SP and load the register pairs */
#define IUT         0x1d42  /* four-byte instruction slot, padded with NOPs */
#define FLAG_MASK   0x1d65
#define AFTER_STATE 0x1d67  /* registers and masked flags have been captured */
#define MSAT        0x1d7d  /* memory operand and output register pairs */

typedef unsigned char byte;
typedef struct { byte offset, mask; } vector_bit;
static byte image[8588], vector[20], state[16];
static unsigned host_ds;
static unsigned long crc_table[256];

void unknown_ed(unsigned opcode)
{
    printf("Unexpected ED opcode %02x\n", opcode);
    exit(1);
}

static unsigned long run_vector(unsigned long crc)
{
    unsigned i;
    /* The original exerciser skips HALT and its IX/IY-prefixed forms. */
    if (vector[0] == 0x76 ||
        ((vector[0] & 0xdf) == 0xdd && vector[1] == 0x76))
        return crc;
    movblock((unsigned)vector, host_ds, IUT, cpu.segment, 4);
    movblock((unsigned)(vector + 4), host_ds, MSBT, cpu.segment, 16);
    cpu.pc = TEST_SETUP;
    cpu.sp = 0xed00;    /* harness stack, restored by the original guest code */
    if (z80_run() || cpu.pc != BDOS_GATE) {
        puts("Unexpected exit during instruction test");
        exit(1);
    }
    movblock(MSAT, cpu.segment, (unsigned)state, host_ds, sizeof state);
    for (i = 0; i < sizeof state; ++i)
        crc = (crc >> 8) ^ crc_table[(byte)crc ^ state[i]];
    return crc;
}

static unsigned mask_bits(const byte *mask, vector_bit *bits)
{
    unsigned i, bit, count = 0;
    for (i = 0; i < sizeof vector; ++i) {
        for (bit = 1; bit < 256; bit <<= 1) {
            if (mask[i] & bit) {
                bits[count].offset = i;
                bits[count++].mask = bit;
            }
        }
    }
    return count;
}

static void flip(const vector_bit *bit)
{
    vector[bit->offset] ^= bit->mask;
}

static int check_group(const byte *descriptor)
{
    vector_bit increment[160], shift[160];
    unsigned n_inc = mask_bits(descriptor + 21, increment);
    unsigned n_shift = mask_bits(descriptor + 41, shift);
    unsigned scan, i;
    unsigned long count, limit;
    unsigned long expected = 0, crc = 0xffffffffUL;
    if (n_inc >= 32) {
        puts("Invalid ZEX counter width");
        exit(1);
    }
    limit = 1UL << n_inc;
    pokeb(FLAG_MASK, cpu.segment, descriptor[0]);
    for (i = 0; i < 4; ++i)
        expected = (expected << 8) | descriptor[61+i];
    /* Each scan bit is toggled for a whole counter cycle. ZEX runs the
     * unmodified base vector first and finishes with an unshifted cycle. */
    for (scan = 0; scan <= n_shift; ++scan) {
        memcpy(vector, descriptor + 1, sizeof vector);
        if (scan && scan < n_shift)
            flip(&shift[scan]);
        for (count = 0; count < limit; ++count) {
            crc = run_vector(crc);
            if (!scan && !count && n_shift)
                flip(&shift[0]);
            for (i = 0; i < n_inc; ++i) {
                flip(&increment[i]);
                if (!(count & (1UL << i))) break;
            }
        }
    }
    printf("%.30s  %s  %08lx / %08lx\n", descriptor + 65,
           crc == expected ? "OK" : "FAIL", crc, expected);
    fflush(stdout);
    return crc == expected;
}

int main(int argc, char **argv)
{
    struct SREGS seg;
    FILE *file;
    unsigned i, bit, offset, passed = 0;
    unsigned long v;
    if (argc != 2) return 1;
    file = fopen(argv[1], "r");   /* Aztec CP/M binary record stream */
    if (!file || fread(image, 1, sizeof image, file) != sizeof image) {
        puts("Cannot read exerciser image");
        return 1;
    }
    fclose(file);
    segread(&seg);
    host_ds = seg.ds;
    cpu.segment = peekw(0x0f, host_ds);
    if (!cpu.segment) return 1;
    movblock((unsigned)image, host_ds, COM_BASE, cpu.segment, sizeof image);
    /* Return to the host only after ZEX saves and masks the complete state. */
    pokeb(AFTER_STATE, cpu.segment, 0xc3);
    pokew(AFTER_STATE + 1, cpu.segment, BDOS_GATE);
    for (i = 0; i < 256; ++i) {
        v = i;
        for (bit = 0; bit < 8; ++bit)
            v = (v >> 1) ^ ((v & 1) ? 0xedb88320UL : 0);
        crc_table[i] = v;
    }
    for (i = 0; i < GROUPS; ++i) {
        offset = TABLE - COM_BASE + 2*i;
        offset = image[offset] | ((unsigned)image[offset+1] << 8);
        if (offset < COM_BASE || offset - COM_BASE > sizeof image - 96) {
            puts("Invalid ZEX descriptor address");
            return 1;
        }
        passed += check_group(image + (offset - COM_BASE));
    }
    printf("%u/67 CRC groups passed\n", passed);
    return passed != GROUPS;
}
