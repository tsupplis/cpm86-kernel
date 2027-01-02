#!/usr/bin/env python3
"""Execute the built cold-start RTC date and time path with simulated BIOS replies."""
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "commands/hdmaint/tests"))
from test_check_capacity import Machine, symbols

FALLBACK_TIME = (0xff, 0xff, 0xff, False) # XT no-op
DATE = (0x20, 0x26, 0x11, 0x13, False)
# BCD hour/minute/second, carry, expected time (None = fallback).
TIMES = [
    (0x13, 0x45, 0x59, False, "13:45:59"),
    (0x09, 0x08, 0x07, False, "09:08:07"),
    (0x23, 0x59, 0x59, False, "23:59:59"),
    (0x00, 0x00, 0x01, False, "00:00:01"),
    (0x00, 0x01, 0x00, False, "00:01:00"),
    (0x01, 0x00, 0x00, False, "01:00:00"),
    (0x00, 0x00, 0x00, False, "00:00:00"),
    (0x13, 0x45, 0x59, True, None),
    (0xff, 0xff, 0xff, False, None),
    (0xff, 0xff, 0xff, True, None),
    (0x24, 0x00, 0x00, False, None),
    (0x81, 0x00, 0x00, False, None), # 12-hour PM flag
    (0x1a, 0x45, 0x59, False, None),
    (0xa0, 0x45, 0x59, False, None),
    (0x13, 0x60, 0x59, False, None),
    (0x13, 0x4a, 0x59, False, None),
    (0x13, 0xa0, 0x59, False, None),
    (0x13, 0x45, 0x60, False, None),
    (0x13, 0x45, 0x5a, False, None),
    (0x13, 0x45, 0xa0, False, None),
]
# Dates read before and after midnight, and the date that matches 00:00:00.
ROLLOVERS = [
    ((0x20, 0x26, 0x12, 0x31, False), (0x20, 0x27, 0x01, 0x01, False), "01/01/27", "20"),
    ((0x19, 0x99, 0x12, 0x31, False), (0x20, 0x00, 0x01, 0x01, False), "01/01/00", "20"),
    ((0x20, 0x28, 0x02, 0x28, False), (0x20, 0x28, 0x02, 0x29, False), "02/29/28", "20"),
]
# Cold-only layout recorded in mapping.md. No address may move.
FIXED = {"INIT_RTC": 0x4400, "RTC_INT": 0x4412, "RTC_END": 0x44D6, "INIT_TIME": 0x44E0}
GUARD = 0x477E
DATE_CALLS = 0x4700 # Free padding, used here to count date requests


def date_reply(reply):
    century, year, month, day, carry = reply
    return f""" mov cx,{century*256+year}
 mov dx,{month*256+day}
 {"stc" if carry else "clc"}
"""


def check():
    # BCD century/year/month/day, carry, expected ASCII date (None = fallback).
    cases = [
        (0x20, 0x26, 0x11, 0x13, False, "11/13/26", "20"),
        (0x19, 0x99, 0x12, 0x31, False, "12/31/99", "19"),
        (0x20, 0x24, 0x02, 0x29, False, "02/29/24", "20"),
        (0x20, 0x00, 0x02, 0x29, False, "02/29/00", "20"),
        (0x20, 0x26, 0x11, 0x13, True, None, "20"),
        (0xff, 0xff, 0xff, 0xff, False, None, "20"), # XT no-op
        (0xff, 0xff, 0xff, 0xff, True, None, "20"),
        (0x20, 0x26, 0x02, 0x29, False, None, "20"),
        (0x19, 0x00, 0x02, 0x29, False, None, "20"),
        (0x21, 0x00, 0x02, 0x29, False, None, "20"),
        (0x20, 0x26, 0x04, 0x31, False, None, "20"),
    ]
    for field, values in enumerate(([0, 0x18, 0x2a, 0xa0], [0x1a, 0xa0],
                                    [0, 0x13, 0x1a, 0xa0], [0, 0x32, 0x1a, 0xa0])):
        for value in values:
            reply = [0x20, 0x26, 0x11, 0x13]
            reply[field] = value
            cases.append((*reply, False, None, "20"))
    for kernel, bios in (("cpm", "pcbios"), ("cpmexp", "pcbioexp")):
        raw = (ROOT / 'kernel' / (kernel + ".sys")).read_bytes()[128:]
        names = symbols(ROOT / 'kernel' / (bios + ".sym"))
        m = Machine(raw, raw, names)
        S = m.s
        for name, address in FIXED.items():
            assert S(name) == address, (kernel, name, hex(S(name)))
        if kernel == "cpm":
            assert S("INITHOOK") == 0x44D6
        assert S("TIME_END") <= GUARD # Stay inside pre-existing cold-start padding
        assert raw[GUARD] == 0xDB
        assert not any(raw[S("TIME_END"):GUARD])
        assert raw[S("TIME_INT"):S("TIME_INT")+3] == bytes.fromhex("cd1a90")
        assert raw[S("RTC_INT"):S("RTC_INT")+3] == bytes.fromhex("cd1a90")
        # Exactly one same-size cold-start call; the original reset remains resident.
        hook = 0x3CDF
        assert raw[hook] == 0xe8
        assert (hook + 3 + int.from_bytes(raw[hook+1:hook+3], "little")) & 65535 == S("INIT_RTC")
        # First date, later date, time reply, expected date, century and time.
        runs = [((*case[:5],), (*case[:5],), FALLBACK_TIME, case[5], case[6], None)
                for case in cases]
        runs += [(DATE, DATE, time[:4], "11/13/26", "20", time[4]) for time in TIMES]
        runs += [(before, after, (0, 0, 0, False), date, century, "00:00:00")
                 for before, after, date, century in ROLLOVERS]
        # Each service may be missing alone.
        runs.append(((*DATE[:4], True),) * 2 + ((0x13, 0x45, 0x59, False), None, "20", "13:45:59"))
        for first, later, time, expected, expected_century, expected_time in runs:
            fallback = "08/01/83,00:00:00"
            clock = expected_time or fallback[9:]
            expected = (expected or fallback[:8]) + "," + clock
            packed = bytes(int(part, 16) for part in clock.split(":"))
            setup = f" mov byte [{DATE_CALLS}],0\n"
            # Midnight may hide a day change, so only then is the date read twice.
            checks = f" cmp byte [{DATE_CALLS}],{2 if clock == '00:00:00' else 1}\n jne bad\n"
            for address, initial, result in (
                    (S("AMONTH"), fallback.encode(), expected.encode()),
                    (S("BCENT"), b"20", expected_century.encode()),
                    (S("DHOUR"), bytes(3), packed)):
                for i, byte in enumerate(initial):
                    setup += f" mov byte [{address+i}],{byte}\n"
                for i, byte in enumerate(result):
                    checks += f" cmp byte [{address+i}],{byte}\n jne bad\n"
            # Verify the BIOS call contract and clobber registers as a hostile BIOS might.
            def stub(function, site, reply):
                return f""" cmp ah,{function}
 jne biosbad
 cmp cx,0ffffh
 jne biosbad
 cmp dx,0ffffh
 jne biosbad
 jc biosbad
{reply}
 mov bx,9876h
 mov si,bx
 mov di,bx
 mov es,bx
 mov ds,bx
 mov ax,{S(site)+3}
 push ax
 ret
biosbad:
 mov ax,4c01h
 int 21h
"""
            dates = f""" inc byte [cs:{DATE_CALLS}]
 cmp byte [cs:{DATE_CALLS}],1
 jne later
{date_reply(first)} jmp replied
later:
{date_reply(later)}replied:
"""
            hour, minute, second, carry = time
            times = f""" mov cx,{hour*256+minute}
 mov dx,{second*256}
 {"stc" if carry else "clc"}
"""
            patches = {S("RTC_INT"): stub(4, "RTC_INT", dates),
                       S("TIME_INT"): stub(2, "TIME_INT", times), "RESETIO": "ret"}
            bridge = f"""push ds
 push es
 push cs
 pop ds
 push cs
 pop es
{setup}
 mov ax,1234h
 mov bx,2345h
 mov cx,3456h
 mov dx,4567h
 mov si,5678h
 mov di,6789h
 stc
 std
 call {S("INIT_RTC")}
 jnc bad
 pushf
 pop bp
 test bp,400h
 jz bad
 cld
 cmp ax,1234h
 jne bad
 cmp bx,2345h
 jne bad
 cmp cx,3456h
 jne bad
 cmp dx,4567h
 jne bad
 cmp si,5678h
 jne bad
 cmp di,6789h
 jne bad
 mov ax,ds
 mov bx,cs
 cmp ax,bx
 jne bad
 mov ax,es
 cmp ax,bx
 jne bad
{checks}
 pop es
 pop ds
 retf
bad:
 mov ax,4c01h
 int 21h
"""
            m.run("INIT_RTC", patches=patches, bridge=bridge)
        print(f"PASS: {kernel}: {m.count} RTC replies; date, time, fallbacks, registers and flags")
        # Resident February limits are ASCII day-after-end values, stored as
        # assembler word constants. Exercise Y2K and adjacent common/leap years.
        for year, limit in (("99", "29"), ("00", "30"), ("01", "29"),
                            ("04", "30")):
            setup = (f"mov word [{S('AYEAR')}],{int.from_bytes(year.encode(), 'little')}\n"
                     f"mov word [{S('BCENT')}],{int.from_bytes(b'20', 'little')}")
            checks = (f"cmp word [{S('FEBLENGTH')}],{int.from_bytes(limit.encode(), 'big')}\n"
                      "jne failed\n")
            m.run("LEAP", setup, checks)
        print(f"PASS: {kernel}: 4 resident leap-year cases (99, 00, 01, 04)")



if __name__ == "__main__":
    check()
