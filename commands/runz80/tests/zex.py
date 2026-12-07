"""Run an unmodified ZEX exerciser with the production RUNZ80 on a CCP/M 8088."""
import argparse
from hashlib import sha256
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import time

from live import COMMAND, MEDIA, Monitor, REFERENCE, ROOT, run, write_config

# Upstream superzazu/z80 d64fe10. Each original image has 67 named CRC groups.
IMAGES = {
    "zexdoc": "10b7c3972ff6765712ed160e5bd8750e4a13642f62b75711e062ef06a7f2f7b5",
    "zexall": "af7e5d86146d390a68440fb85668648f14a648602da29a1816d2ef11459411ae",
}


def exercise(work, pce, name, image, groups, timeout):
    shutil.copy(MEDIA / "ccpmnative.img", work / "ccpm86.img")
    shutil.copy(MEDIA / "diskdefs", work)
    twist = REFERENCE / "tools/cpm86twist.py"
    run(work, sys.executable, twist, "untwist", MEDIA / "ccpmtools.img", "logical")
    run(work, "cpmcp", "-f", "ccpm86-320", "logical", "0:runz80.cmd", "runz80.cmd")
    if (work / "runz80.cmd").read_bytes() != (COMMAND / "runz80.cmd").read_bytes():
        raise ValueError("Rebuild the tools image to test the current RUNZ80.CMD")
    run(work, "cpmcp", "-f", "ccpm86-320", "logical", image, "0:" + name + ".com")
    run(work, sys.executable, twist, "twist", "logical", "ccpmtools.img")
    write_config(work, "8088", speed=24)
    deadline = time.monotonic() + timeout
    with subprocess.Popen([pce, "-c", "test.cfg", "-t", "null", "-g", "vga"],
                          cwd=work, stdin=subprocess.PIPE, stdout=subprocess.DEVNULL,
                          stderr=subprocess.STDOUT, text=True,
                          env=dict(os.environ, SDL_AUDIODRIVER="dummy")) as proc:
        try:
            m = Monitor(proc, work)
            m.wait("A>", prompt="A>")
            m.command("b:")
            m.wait("B>", prompt=True)
            m.command("runz80 " + name)
            m.wait("instruction exerciser")
            passed = set()
            while time.monotonic() < deadline:
                # A bounded emulation step keeps every CRC result observable.
                m.send("c 1000000")
                data = m.memory("b800:0", 4000, advance=False)
                lines = [data[i:i+160:2].decode("cp437").rstrip()
                         for i in range(0, 3840, 160)]
                if any("ERROR" in line for line in lines):
                    raise AssertionError("\n".join(lines))
                for line in lines:
                    title, sep, result = line.partition("  OK")
                    if sep and not result and title in groups and title not in passed:
                        passed.add(title)
                        print(f"{name} {len(passed)}/{len(groups)}  {line}", flush=True)
                if "\n".join(lines).rstrip().endswith("B>"):
                    if not any("Tests complete" in line for line in lines) or passed != groups:
                        raise AssertionError(f"{name} ended early; missing {sorted(groups - passed)}")
                    return
            raise TimeoutError(f"{name} timed out after {len(passed)}/{len(groups)} CRC groups")
        finally:
            proc.kill()
            proc.wait()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("suite", choices=IMAGES)
    parser.add_argument("image", type=Path)
    parser.add_argument("--timeout", type=int, default=86400, help="wall-clock seconds")
    parser.add_argument("--vectors", type=Path, help="native vector runner linked with the release core")
    parser.add_argument("--pce", default="pce-ibmpc")
    args = parser.parse_args()
    image = args.image.resolve()
    data = image.read_bytes()
    if sha256(data).hexdigest() != IMAGES[args.suite]:
        parser.error(f"unexpected {args.suite}.cim checksum")
    groups = {label.decode("ascii") for label in re.findall(rb"([ -~]{29}\.)\$", data)}
    if len(groups) != 67 or args.timeout <= 0:
        parser.error("expected 67 CRC groups and a positive timeout")
    scratch = ROOT / "local"
    scratch.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(dir=scratch) as tmp:
        if args.vectors:
            work = Path(tmp)
            shutil.copyfile(image, work / image.name)
            result = subprocess.run(["emu2", "-c", "8088", args.vectors.resolve(), image.name],
                                    cwd=work, check=True, capture_output=True, text=True,
                                    timeout=args.timeout)
            print(result.stdout, end="")
            passed = {line[:30] for line in result.stdout.splitlines()
                      if line[30:].startswith("  OK  ")}
            if passed != groups or "67/67 CRC groups passed" not in result.stdout.splitlines():
                raise SystemExit(f"{args.suite} missing CRC passes: {sorted(groups - passed)}")
            return
        exercise(Path(tmp), args.pce, args.suite, image, groups, args.timeout)
    print(f"PASS {args.suite}: all 67 CRC groups and guest completion")


if __name__ == "__main__":
    main()
