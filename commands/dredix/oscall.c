#include <regs.h>
/* Legacy callers use AL as status; version and console-mode queries need AX. */
int __cpmrv;
int __BDOS(int fn, unsigned arg)
{
    union REGS regs;
    struct SREGS seg;
    segread(&seg);
    regs.x.ds=seg.ds;
    regs.x.es=seg.es;
    regs.x.cx=fn;
    regs.x.dx=arg;
    sysint(0xe0,&regs,&regs);
    __cpmrv=regs.x.ax;
    return regs.h.al;
}
