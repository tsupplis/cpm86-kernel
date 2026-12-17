/* RUNZ80 loads a binary COM in guest RAM, then runs until warm boot. */
#include <ctype.h>
#include <errno.h>
#include <fcntl.h>
#include <string.h>
#include <unistd.h>
#include "guest.h"

/* Aztec supplies open() but omits its declaration from fcntl.h. */
extern int open(const char *name, int flags, ...);

/* Use the native descriptors so the command processor can redirect output. */
static void write_text(int fd, const char *text)
{
    write(fd, text, strlen(text));
}

static void write_char(int fd, int ch)
{
    char byte = (char)ch;
    write(fd, &byte, 1);
}

static void write_line(const char *text)
{
    write_text(STDOUT_FILENO, text);
    write_text(STDOUT_FILENO, "\r\n");
}

static const char *load_com(char *name)
{
    unsigned char buffer[512];
    unsigned address = COM_BASE;
    int count;
    int file;
    const char *error = NULL;

    /* Resolve an omitted extension on the supplied drive. Once opened,
     * a bad image reports its own load error without trying another file. */
    if (!strchr(name, '.')) {
        char *extension = name + strlen(name);
        strcpy(extension, ".ZPM");
        file = open(name, O_RDONLY, 0);
        if (file < 0 && errno == ENOENT) {
            strcpy(extension, ".COM");
            file = open(name, O_RDONLY, 0);
        }
    } else {
        file = open(name, O_RDONLY, 0);
    }
    if (file < 0)
        return "Cannot open program";

    /* Aztec record I/O can return a short count on either EOF or a disk
     * error. Only the latter sets errno. Keep embedded 1Ah bytes as data. */
    errno = 0;
    while ((count = read(file, buffer, sizeof buffer)) > 0 && !errno) {
        if ((unsigned)count > BDOS_GATE - address) {
            error = "Program exceeds 497-record TPA";
            break;
        }
        guest_copy(address, buffer, count);
        address += count;
    }
    if (count < 0 || errno)
        error = "Program read error";
    else if (address == COM_BASE && !error)
        error = "Empty program";
    close(file);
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
    if (stem[n] && strlen(stem + n) != 4)
        return 0;
    strcpy(name, arg);
    if (stem[n]) {
        char *ext = strchr(name, '.') + 1;
        char *p;
        for (p = ext; *p; ++p)
            *p = toupper((unsigned char)*p);
        if (strcmp(ext, "ZPM") && strcmp(ext, "COM"))
            return 0;
    }
    return 1;
}

/* Preserve the reference core's diagnostic for undefined ED instructions. */
void unknown_ed(unsigned opcode)
{
    static const char digits[] = "0123456789ABCDEF";
    write_text(STDERR_FILENO, "unknown ED opcode: ");
    write_char(STDERR_FILENO, digits[(opcode >> 4) & 15]);
    write_char(STDERR_FILENO, digits[opcode & 15]);
    write_text(STDERR_FILENO, "\r\n");
}

int main(int argc, char **argv)
{
    char name[15];              /* D:12345678.COM plus terminator */
    const char *error;

    if (argc < 2) {
        write_line("Usage: RUNZ80 [d:]program[.ZPM|.COM] [arguments]");
        return 1;
    }
    if (!program_name(name, argv[1])) {
        write_line("Invalid program name");
        return 1;
    }
    error = guest_init(&cpu);
    if (error) {
        write_line(error);
        return 1;
    }
    error = load_com(name);
    if (error) {
        write_text(STDOUT_FILENO, error);
        write_text(STDOUT_FILENO, ": ");
        write_line(name);
        return 1;
    }
    guest_enter();
    for (;;) {
        if (z80_run()) {
            error = "Guest halted";
            break;
        }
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
    }
    guest_leave();
    if (error) {
        if (cpu.pc == BDOS_GATE) {
            unsigned n = cpu.c;
            write_text(STDOUT_FILENO, error);
            write_char(STDOUT_FILENO, ' ');
            if (n >= 100)
                write_char(STDOUT_FILENO, '0' + n / 100);
            if (n >= 10)
                write_char(STDOUT_FILENO, '0' + n / 10 % 10);
            write_char(STDOUT_FILENO, '0' + n % 10);
            write_text(STDOUT_FILENO, "\r\n");
        } else {
            write_line(error);
        }
        return 1;
    }
    return 0;
}
