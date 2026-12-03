/* CP/M-86 backend. The interpreter sees only 16-bit guest offsets. */
#include <string.h>
#include <regs.h>
#include <x86.h>
#include "guest.h"

static unsigned ram, host_ds;
static unsigned saved_base, saved_offset;
static unsigned host_version;
#define GUEST_DPB 0xfa00U
#define GUEST_ALV 0xfa20U
#define ALV_LIMIT 1024U
static const unsigned char zeros[256] = {0};

static uint8_t read_byte(void *context, uint16_t address)
{
    return (uint8_t)peekb(address, *(unsigned *)context);
}

static void write_byte(void *context, uint16_t address, uint8_t value)
{
    pokeb(address, *(unsigned *)context, value);
}

/* No physical I/O ports are exposed to a transient CP/M program. */
static uint8_t port_in(z80 *cpu, uint8_t port)
{
    (void)cpu;
    (void)port;
    return 0xff;
}

static void port_out(z80 *cpu, uint8_t port, uint8_t value)
{
    (void)cpu;
    (void)port;
    (void)value;
}

void guest_copy(unsigned address, const void *data, unsigned size)
{
    if (size != 0)
        movblock((unsigned)data, host_ds, address, ram, size);
}

static void call_segment(unsigned function, unsigned parameter, unsigned segment, union REGS *r)
{
    memset(r, 0, sizeof *r);
    r->x.ds = segment;
    r->x.es = segment;
    r->x.cx = function;
    r->x.dx = parameter;
    sysint(0xe0, r, r);
}

static void native_call(unsigned function, unsigned parameter, union REGS *r)
{
    call_segment(function, parameter, ram, r);
}

const char *guest_init(z80 *cpu)
{
    struct SREGS segments;
    unsigned page, length;
    char tail[128];

    segread(&segments);
    host_ds = segments.ds;
    /* The EXTRA descriptor gives the inclusive last offset and base segment. */
    ram = peekw(0x0f, host_ds);
    if (!ram || peekw(0x0c, host_ds) != 0xffffU || peekb(0x0e, host_ds))
        return "RUNZ80 requires a 64 KiB EXTRA group";
    for (page = 0; page < 256; ++page)
        guest_copy(page << 8, zeros, sizeof zeros);

    z80_init(cpu);
    cpu->userdata = &ram;
    cpu->read_byte = read_byte;
    cpu->write_byte = write_byte;
    cpu->port_in = port_in;
    cpu->port_out = port_out;
    cpu->pc = COM_BASE;
    cpu->sp = 0xfffeU;      /* A top-level RET pops the zero warm-boot vector. */
    pokeb(0, ram, 0xc3);
    pokew(1, ram, BIOS_TABLE + 3); /* JMP WBOOT, the second BIOS entry */
    for (page = 0; page < BIOS_COUNT; ++page) {
        unsigned slot = BIOS_TABLE + 3 * page;
        pokeb(slot, ram, 0xc3);
        pokew(slot + 1, ram, BIOS_TRAPS + page);
        pokeb(BIOS_TRAPS + page, ram, 0xc9);
    }
    pokeb(5, ram, 0xc3);
    pokew(6, ram, BDOS_GATE);
    pokeb(BDOS_GATE, ram, 0xc9); /* RET after the native service completes. */
    /* Aztec tokenizes a copy for argv. Read the original counted tail
     * before file I/O can reuse the native default DMA at 0080h. */
    length = (unsigned char)peekb(0x80, host_ds);
    if (length >= sizeof tail)
        return "Invalid native command tail";
    if (length)
        movblock(0x81, host_ds, (unsigned)tail, host_ds, length);
    tail[length] = 0;
    guest_arguments(tail);
    return NULL;
}

void guest_enter(void)
{
    union REGS r;
    unsigned drive;
    native_call(12, 0, &r);
    host_version = r.x.ax & 0xfdffU; /* mask the native network flag */
    native_call(25, 0, &r);
    drive = r.h.al;
    native_call(32, 0xff, &r);
    pokeb(4, ram, (r.h.al << 4) | drive);
    native_call(52, 0, &r);
    saved_base = r.x.es;
    saved_offset = r.x.bx;
    native_call(51, ram, &r);
    native_call(26, 0x80, &r);
}

void guest_leave(void)
{
    union REGS r;
    native_call(51, saved_base, &r);
    native_call(26, saved_offset, &r);
}

/* Far pointers returned by native BDOS cannot be used by a Z80 program.
 * Keep guest-owned copies above the TPA, refreshed on each query. */
static unsigned disk_table(unsigned function)
{
    union REGS r;
    unsigned src, seg, bytes, spt, shift;

    native_call(31, 0, &r);
    src = r.x.bx;
    seg = r.x.es;
    if (src > 0xffffU - 14 || !seg)
        return 0;
    if (function == 31) {
        spt = peekw(src, seg);
        if (host_version == 0x1431 || host_version == 0x1441) {
            /* The XIOS counts physical sectors. CP/M 2.2 counts records. */
            if (src > 0xffffU - 15)
                return 0;
            shift = (unsigned char)peekb(src + 15, seg);
            if (shift > 7 || spt > (0xffffU >> shift))
                return 0;
            spt <<= shift;
        }
        movblock(src, seg, GUEST_DPB, ram, 15);
        pokew(GUEST_DPB, ram, spt);
        /* CKS bit 15 in the native DPB is the fixed-disk flag. */
        pokew(GUEST_DPB + 11, ram, peekw(GUEST_DPB + 11, ram) & 0x7fffU);
        return GUEST_DPB;
    }
    bytes = ((unsigned)peekw(src + 5, seg) >> 3) + 1;
    if (bytes > ALV_LIMIT)
        return 0;
    native_call(27, 0, &r);
    if (!r.x.es || r.x.bx == 0xffffU || r.x.bx > 0x10000UL - bytes)
        return 0;
    movblock(r.x.bx, r.x.es, GUEST_ALV, ram, bytes);
    return GUEST_ALV;
}

/* CCP/M BIOS 15 takes the printer number in DX. Check its owner without
 * attaching, as in guest80.sup. Only CCP/M 3.1 uses this SYSDAT layout. */
static int status_device(unsigned *device)
{
    union REGS r;
    unsigned sysdat, lcb, owner;
    if (host_version == 0x22)
        return 1;               /* CP/M-86 has a single logical LIST device */
    if (host_version != 0x1431)
        return 0;
    native_call(164, 0, &r);
    *device = r.x.bx;
    native_call(154, 0, &r);
    sysdat = r.x.es;
    if (!sysdat || *device >= (unsigned char)peekb(0x84, sysdat))
        return 0;
    lcb = peekw(0x86, sysdat);
    owner = peekw(lcb + 10 * *device, sysdat);
    return !owner || owner == (unsigned)peekw(0x68, sysdat);
}

/* Native BDOS 50 uses a packed selector/CX/DX packet in DS:DX. */
static uint8_t bios_character(unsigned entry, uint8_t character, unsigned device)
{
    union REGS r;
    unsigned char packet[5];
    packet[0] = (uint8_t)entry;
    packet[1] = character;
    packet[2] = 0;
    packet[3] = (uint8_t)device;
    packet[4] = 0;
    call_segment(50, (unsigned)packet, host_ds, &r);
    return r.h.al;
}

void guest_bios(z80 *cpu, unsigned entry)
{
    union REGS r;
    unsigned device = 0;

    switch (entry) {
    case 15:                    /* LISTST */
        if (!status_device(&device)) {
            cpu->a = 0;
            return;
        }
        /* fall through */
    case 2: case 3: case 4:     /* CONST, CONIN, CONOUT */
        cpu->a = bios_character(entry, cpu->c, device);
        return;
    case 5: case 6: case 7:     /* LIST, PUNCH, READER */
        /* CP/M BIOS 5/6/7 map to BDOS 5/4/3 respectively. */
        native_call(10 - entry, cpu->c, &r);
        cpu->a = r.h.al;
        return;
    case 9: case 16:            /* SELDSK and SECTRAN: null pointer */
        cpu->h = cpu->l = 0;
        return;
    case 13: case 14:           /* sector reads and writes fail */
        cpu->a = 1;
        return;
    default:                    /* HOME, SETTRK, SETSEC, SETDMA */
        return;
    }
}

/* CP/M 2.2 CALL 5. All native buffers must fit in the guest segment.
 * Ordinary results use the CP/M-80 A/L and B/H register convention. */
int guest_call(z80 *cpu)
{
    union REGS r;
    unsigned de = ((unsigned)cpu->d << 8) | cpu->e;
    unsigned result = 0xffffU;
    unsigned address;

    switch (cpu->c) {
    case 6:
        /* Host 3.x reserves FD/FE for input/status. In 2.2 both are
         * ordinary output bytes, so use raw BIOS output for those two. */
        if (cpu->e == 0xfd || cpu->e == 0xfe) {
            result = bios_character(4, cpu->e, 0);
            goto done;
        }
        break;
    case 7:
        result = (uint8_t)peekb(3, ram);
        goto done;
    case 8:
        pokeb(3, ram, cpu->e);
        result = 0;
        goto done;
    case 12:
        result = 0x22;
        goto done;
    case 27: case 31:
        result = disk_table(cpu->c);
        goto done;
    case 9:
        address = de;
        while (peekb(address, ram) != '$') {
            if (address == 0xffffU)
                goto done;
            ++address;
        }
        break;
    case 10:
        if (de > 0xfffeU - (unsigned char)peekb(de, ram))
            goto done;
        break;
    case 14:
        if (cpu->e >= 16)
            goto done;
        break;
    case 15: case 16: case 17: case 19: case 20: case 21:
    case 22: case 23: case 30:  /* native BDOS copies a 33-byte FCB */
        if (de > 0x10000UL - 33)
            goto done;
        break;
    case 33: case 34: case 35: case 36: case 40:
        if (de > 0x10000UL - 36)
            goto done;
        break;
    case 26:
        if (de > 0xff80U)
            goto done;
        break;
    case 1: case 2: case 3: case 4: case 5: case 11:
    case 13: case 18: case 24: case 25: case 28: case 29:
    case 32: case 37:
        break;
    default:
        return 0;
    }
    native_call(cpu->c, de, &r);
    result = r.x.bx;
    if (cpu->c == 11 && r.h.al)
        result = 0xff;
done:
    cpu->a = cpu->l = (uint8_t)result;
    cpu->b = cpu->h = (uint8_t)(result >> 8);
    return 1;
}
