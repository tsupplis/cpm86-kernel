#ifndef RUNZ80_GUEST_H
#define RUNZ80_GUEST_H

#include <stdint.h>

/* Public prefix of the assembly state. Register pairs are little endian. */
typedef struct {
    uint16_t pc, sp, segment;
    uint8_t f, a, c, b, e, d, l, h;
} guest_cpu_t;

extern guest_cpu_t cpu;
int z80_run(void); /* Execute through the next service gate, or return 1 on HALT. */

#define COM_BASE  0x0100U
#define BDOS_GATE 0xf900U
#define BIOS_TABLE 0xf910U
#define BIOS_TRAPS 0xf950U
#define BIOS_COUNT 17U

/* The CP/M backend owns this process's guest segment and DMA binding. */
const char *guest_init(guest_cpu_t *state);
void guest_copy(unsigned address, const void *data, unsigned size);
void guest_arguments(const char *host_tail);
void guest_enter(void);
void guest_leave(void);
int guest_call(guest_cpu_t *state);
void guest_bios(guest_cpu_t *state, unsigned entry);

#endif
