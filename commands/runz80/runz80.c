/* RUNZ80 loads a binary COM in guest RAM, then runs until warm boot. */
#include <ctype.h>
#include <stdio.h>
#include <string.h>
#include "guest.h"

static const char *load_com(const char *name)
{
    unsigned char buffer[512];
    unsigned address = COM_BASE;
    size_t count;
    FILE *file;
    const char *error = NULL;

    /* Aztec uses "r" for record files. fread preserves all byte values. */
    file = fopen(name, "r");
    if (file == NULL)
        return "Cannot open program";
    while ((count = fread(buffer, 1, sizeof buffer, file)) != 0) {
        if (count > BDOS_GATE - address) {
            error = "Program exceeds 62 KiB TPA";
            break;
        }
        guest_copy(address, buffer, count);
        address += count;
    }
    if (ferror(file))
        error = "Program read error";
    else if (address == COM_BASE && !error)
        error = "Empty program";
    fclose(file);
    return error;
}

/* Accept one exact CP/M 8.3 program name. Check the stem before passing
 * it to the Aztec runtime, whose FCB conversion can truncate long names. */
static int program_name(char *name, const char *arg)
{
    const char *stem = arg;
    size_t n;
    if (arg[0] && arg[1] == ':') {
        int drive = toupper((unsigned char)arg[0]);
        if (drive < 'A' || drive > 'P')
            return 0;
        stem += 2;
    }
    n = strcspn(stem, ".");
    if (n == 0 || n > 8 || strpbrk(stem, "*?:/\\ ;,=[]<>"))
        return 0;
    if (stem[n] && (strlen(stem + n) != 4 ||
        toupper((unsigned char)stem[n+1]) != 'C' ||
        toupper((unsigned char)stem[n+2]) != 'O' ||
        toupper((unsigned char)stem[n+3]) != 'M'))
        return 0;
    strcpy(name, arg);
    if (!stem[n])
        strcat(name, ".COM");
    return 1;
}

int main(int argc, char **argv)
{
    z80 cpu;
    char name[15];              /* D:12345678.COM plus terminator */
    const char *error;

    if (argc < 2) {
        puts("Usage: RUNZ80 [d:]program[.COM] [arguments]");
        return 1;
    }
    if (!program_name(name, argv[1])) {
        puts("Invalid program name");
        return 1;
    }
    error = guest_init(&cpu);
    if (error) {
        puts(error);
        return 1;
    }
    error = load_com(name);
    if (error) {
        printf("%s: %s\n", error, name);
        return 1;
    }
    guest_enter();
    for (;;) {
        if (cpu.pc == BDOS_GATE) {
            if (cpu.c == 0)
                break;
            if (!guest_call(&cpu)) {
                error = "Unsupported BDOS function";
                break;
            }
        } else if (cpu.pc >= BIOS_TRAPS && cpu.pc < BIOS_TRAPS + BIOS_COUNT) {
            unsigned entry = cpu.pc - BIOS_TRAPS;
            if (entry < 2)      /* cold boot or warm boot */
                break;
            guest_bios(&cpu, entry);
        }
        z80_step(&cpu);
        if (cpu.halted) {
            error = "Guest halted";
            break;
        }
    }
    guest_leave();
    if (error) {
        if (cpu.pc == BDOS_GATE)
            printf("%s %u\n", error, (unsigned)cpu.c);
        else
            puts(error);
        return 1;
    }
    return 0;
}
