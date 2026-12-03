/* Translate the native command tail into the CP/M-80 page-zero fields.
 * The counted tail retains its original separators. Only the two FCB
 * headers are parsed as filenames. The overlapping FCBs are 16 bytes apart. */
#include <ctype.h>
#include <string.h>
#include "guest.h"

static const char separators[] = " \t\r.:;=,/[]<>";

static const char *field(const char *p, unsigned char *out, unsigned width)
{
    while (*p && !strchr(separators, *p)) {
        if (!width || (unsigned char)*p < ' ')
            return NULL;
        if (*p == '*') {
            memset(out, '?', width);
            width = 0;
        } else {
            *out++ = (unsigned char)toupper((unsigned char)*p);
            --width;
        }
        ++p;
    }
    return p;
}

/* Return the next operand, or NULL if this name cannot be represented.
 * On failure the caller leaves this FCB and any following FCB blank. */
static const char *filename(const char *p, unsigned char *fcb)
{
    int drive;
    unsigned char password[8];

    p += strspn(p, " \t");
    if (!*p || strchr(separators, *p))
        return NULL;
    if (p[1] == ':') {
        drive = toupper((unsigned char)*p) - 'A' + 1;
        if (drive < 1 || drive > 16)
            return NULL;
        fcb[0] = (unsigned char)drive;
        p += 2;
        if (*p && strchr(".:;", *p))
            return NULL;
    }
    p = field(p, fcb + 1, 8);
    if (p && *p == '.')
        p = field(p + 1, fcb + 9, 3);
    if (p && *p == ';')
        p = field(p + 1, password, sizeof password);
    if (!p)
        return NULL;
    p += strspn(p, " \t");
    if (*p && strchr(separators, *p))
        ++p;
    return p;
}

void guest_arguments(const char *host_tail)
{
    const char *p = host_tail + strspn(host_tail, " \t");
    unsigned char fcb[16], blank[16], count;
    unsigned slot;

    p += strcspn(p, " \t");      /* skip the COM name passed to RUNZ80 */
    count = (unsigned char)strlen(p);
    guest_copy(0x80, &count, 1);
    guest_copy(0x81, p, count);
    memset(blank, 0, sizeof blank);
    memset(blank + 1, ' ', 11);
    for (slot = 0; slot < 2; ++slot) {
        memcpy(fcb, blank, sizeof fcb);
        if (p)
            p = filename(p, fcb);
        guest_copy(0x5c + slot * 16, p ? fcb : blank, sizeof fcb);
    }
}
