"""Exercise the packaged RUNZ80 on disposable floppies from this project."""
import argparse
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import time

HERE = Path(__file__).resolve().parent
COMMAND = HERE.parent
ROOT = COMMAND.parents[1]
sys.path.insert(0, str(ROOT / "tools"))
from runz80_guest import CONFIG, BOOT, DATA, BOOT_SLOT, DATA_SLOT, HELP_DRIVE, HELP_PROMPT, HELP_EXIT


def run(directory, *args, **kwargs):
    result = subprocess.run(args, cwd=directory, stdout=subprocess.PIPE,
                            stderr=subprocess.STDOUT, **kwargs)
    if result.returncode:
        raise RuntimeError(f"{args}: {result.stdout.decode(errors='replace')}")


def write_config(directory, cpu, speed=None):
    config = CONFIG.read_text()
    config = config.replace('"rom"', f'"{CONFIG.parent / "rom"}"')
    config, matched = re.subn(r'(\bcpu\s*\{\s*model\s*=\s*)"[^"]+"', rf'\g<1>"{cpu}"', config)
    if matched != 1:
        raise ValueError("Expected one CPU model in the PCE configuration")
    if speed is not None:
        config, matched = re.subn(r'(\bcpu\s*\{[^}]*?\bspeed\s*=\s*)\d+', rf'\g<1>{speed}', config)
        if matched != 1:
            raise ValueError("Expected one CPU speed in the PCE configuration")
    config = config.replace(BOOT_SLOT, "boot.img").replace(DATA_SLOT, "data.img")
    (directory / "test.cfg").write_text(config.replace("sdl:lowpass=5000", "null"))


class Monitor:
    def __init__(self, process, directory):
        self.process = process
        self.dump = directory / "screen"

    def send(self, command):
        self.process.stdin.write(command + "\n")
        self.process.stdin.flush()

    def memory(self, address, count, advance=True):
        self.dump.unlink(missing_ok=True)
        if advance:
            self.send("c 300000")
        self.send(f'save "screen" bin {address} {count:x}')
        deadline = time.monotonic() + 10
        while not self.dump.exists() or self.dump.stat().st_size != count:
            if self.process.poll() is not None or time.monotonic() > deadline:
                raise RuntimeError("PCE did not deliver the memory dump")
            time.sleep(.01)
        return self.dump.read_bytes()

    def screen(self):
        data = self.memory("b800:0", 4000)
        return "\n".join(data[i:i+160:2].decode("cp437").rstrip() for i in range(0, 4000, 160))

    def wait(self, marker, prompt=False, polls=80):
        suffix = "B>" if prompt is True else prompt
        for _ in range(polls):
            screen = self.screen()
            body = screen.splitlines()[:-1]  # exclude status bar
            if marker in screen and (not suffix or "\n".join(body).rstrip().endswith(suffix)):
                print(marker, flush=True)
                return screen
        raise AssertionError(f"Missing {marker!r}\n{screen}")

    def command(self, command):
        keys = {" ": "Space", ":": "+Shift Semicolon -Shift", ".": "Period", "[": "LeftBracket", "]": "RightBracket",
                ",": "Comma", "=": "Equal", "(": "+Shift 9 -Shift", ")": "+Shift 0 -Shift",
                "*": "+Shift 8 -Shift", "?": "+Shift Slash -Shift"}
        for char in command:
            self.send("key " + keys.get(char, char) + "\nc 18000")
        self.send("key Return")


def fixture(work, name, source):
    (work / (name + ".asm")).write_bytes(source.replace("\n", "\r\n").encode() + b"\x1a")
    run(work, "cpm_asm80", name)
    run(work, "hexcom", name + ".hex")


def exercise(work, pce, prelim, assembler):
    shutil.copy(BOOT, work / "boot.img")
    # HELP and the two loader-limit probes cannot share a 320K floppy.
    # Check the shipped HELP topic before installing probes on the disposable B disk.
    shutil.copy(DATA, work / "data.img")
    write_config(work, "8088")
    with subprocess.Popen([pce, "-c", "test.cfg", "-t", "null", "-g", "vga"],
                          cwd=work, stdin=subprocess.PIPE, stdout=subprocess.DEVNULL,
                          stderr=subprocess.STDOUT, text=True,
                          env=dict(os.environ, SDL_AUDIODRIVER="dummy")) as proc:
        try:
            m = Monitor(proc, work)
            m.wait("A>", prompt="A>")
            if HELP_DRIVE == "B":
                m.command("b:")
                m.wait("B>", prompt=True)
            m.command("help runz80")
            assert "RUNZ80 [d:]name[.ZPM|.COM] [arguments]" in m.wait(HELP_PROMPT, prompt=HELP_PROMPT)
            m.send("key " + HELP_EXIT)
            m.wait(HELP_DRIVE + ">", prompt=HELP_DRIVE + ">")
            m.send("q")
            assert proc.wait(timeout=10) == 0
        finally:
            if proc.poll() is None:
                proc.kill()
    shutil.copy(CONFIG.parent / "diskdefs", work)
    twist = ROOT / "tools/pack_floppy_order.py"
    run(work, sys.executable, twist, "untwist", DATA, "logical")
    # Keep the shipped command in its directory entry. Reclaim space on
    # this disposable copy for the two loader-limit fixtures.
    listing = subprocess.check_output(
        ["cpmls", "-f", "ccpm86-320", "logical", "0:*"], cwd=work, text=True
    ).lower().split()
    keep = "runz80.cmd"
    assert keep in listing, "Tools image is missing RUNZ80.CMD"
    run(work, "cpmcp", "-f", "ccpm86-320", "logical", "0:" + keep, keep)
    assert (work / keep).read_bytes() == (COMMAND / keep).read_bytes(), "Stale tools image"
    discard = ["0:" + name for name in listing if name not in ("0:", keep)]
    run(work, "cpmrm", "-f", "ccpm86-320", "logical", *discard)
    fixture(work, "smoke", (HERE / "smoke.asm").read_text())
    fixture(work, "block", (HERE / "block.asm").read_text())
    fixture(work, "page", (HERE / "page.asm").read_text())
    fixture(work, "search", (HERE / "search.asm").read_text())
    fixture(work, "random", (HERE / "random.asm").read_text())
    fixture(work, "args", (HERE / "args.asm").read_text())
    fixture(work, "fileio", (HERE / "fileio.asm").read_text())
    fixture(work, "biosdisk", (HERE / "biosdisk.asm").read_text())
    fixture(work, "bdos", (HERE / "bdos.asm").read_text())
    fixture(work, "biosio", (HERE / "biosio.asm").read_text())
    expected = bytes(range(128))
    (work / "before.dat").write_bytes(expected)
    (work / "input.dat").write_bytes(expected)
    prefix = b"".join(bytes([n]) * 128 for n in range(256))
    last_record_data = b"\xa5" + expected[1:]
    (work / "random.dat").write_bytes(prefix + last_record_data)
    for name in ("find1.key", "find2.key"):
        (work / name).touch()
    # Start with JP to the very last record. CP/M binary input must also
    # preserve embedded 1Ah bytes before that record.
    # Execute at F900h, formerly the BDOS gate. CP/M-816 Turbo Pascal
    # images can place data in this record even for a tiny program.
    limit = 497 * 128
    image = bytearray([0x1a]) * limit
    image[:3] = bytes.fromhex("c3 00 f9")
    code = bytes.fromhex("0e 09 11 0b f9 cd 05 00 c3 00 00")
    last_record = code + b"LIMIT OK$"
    image[limit - 128:limit - 128 + len(last_record)] = last_record
    (work / "limit.com").write_bytes(image)
    (work / "large.com").write_bytes(image + bytes(128))
    (work / "empty.com").touch()
    names = ["smoke.com", "fileio.com", "args.com", "page.com", "input.dat", "limit.com", "large.com", "empty.com"]
    names.extend(["search.com", "find1.key", "find2.key", "random.com", "random.dat"])
    names.extend(["block.com", "biosdisk.com", "bdos.com", "biosio.com", "before.dat"])
    shutil.copy(work / "block.com", work / "smoke.zpm")
    (work / "block.zpm").touch()
    names.extend(["smoke.zpm", "block.zpm"])
    if prelim:
        shutil.copy(prelim, work / "prelim.com")
        names.append("prelim.com")
    if assembler:
        shutil.copy(assembler, work / "asm.com")
        (work / "hello.asm").write_bytes(
            b"        org 100h\r\n        mvi a,42h\r\n        ret\r\n        end\r\n\x1a"
        )
        # A successful assembly must replace this longer, pre-existing file.
        (work / "hello.hex").write_bytes(b"X" * 512)
        names.extend(["asm.com", "hello.asm", "hello.hex"])
    for name in names:
        run(work, "cpmcp", "-f", "ccpm86-320", "logical", name, "0:")
    run(work, sys.executable, twist, "twist", "logical", "data.img")
    write_config(work, "8088")
    with subprocess.Popen([pce, "-c", "test.cfg", "-t", "null", "-g", "vga"],
                          cwd=work, stdin=subprocess.PIPE, stdout=subprocess.DEVNULL,
                          stderr=subprocess.STDOUT, text=True,
                          env=dict(os.environ, SDL_AUDIODRIVER="dummy")) as proc:
        try:
            m = Monitor(proc, work)
            m.wait("A>", prompt="A>")
            m.command("b:")
            m.wait("B>", prompt=True)
            m.command("runz80 bdos")
            m.wait("EDIT LINE NOW")
            for key in ("a", "b", "Backspace", "c", "Return"):
                m.send("key " + key + "\nc 18000")
            m.wait("BDOS SERVICES OK", prompt=True)
            m.command("runz80 biosdisk")
            m.wait("BIOS DISK OK", prompt=True)
            m.command("runz80 biosio")
            m.wait("BIOS INPUT READY")
            m.send("key k")
            m.wait("X BIOS OK", prompt=True)
            m.command("runz80 search find?.key")
            m.wait("DIRECTORY SEARCH OK", prompt=True)
            m.command("runz80 random")
            m.wait("RANDOM I/O OK", prompt=True)
            for name, marker in (("b:smoke", "Z80 BLOCK OK"), ("smoke.com", "Z80 SMOKE OK"),
                                 ("smoke.zpm", "Z80 BLOCK OK"), ("block", "Empty program"),
                                 ("block.com", "Z80 BLOCK OK"), ("empty", "Empty program"),
                                 ("large", "Program exceeds 497-record TPA"), ("limit", "LIMIT OK")):
                m.command("runz80 " + name)
                m.wait(marker, prompt=True)
            m.command("runz80 args a:one.txt b:two.bin")
            m.wait("BASE PAGE OK", prompt=True)
            m.command("runz80 page")
            m.wait("EMPTY PAGE SAVED", prompt=True)
            m.command("runz80 page a:*.tx?   b:data.* more")
            m.wait("ARG PAGE SAVED", prompt=True)
            if prelim:
                m.command("runz80 prelim")
                m.wait("Preliminary tests complete", prompt=True)
            if assembler:
                m.command("runz80 asm hello")
                m.wait("END OF ASSEMBLY", prompt=True, polls=480)
            m.command("runz80 fileio")
            m.wait("RECORD READY")
            m.send("key x")
            m.wait("RECORD CLOSED", prompt=True)
            m.send("q")
            assert proc.wait(timeout=10) == 0
        finally:
            if proc.poll() is None:
                proc.kill()
    run(work, sys.executable, twist, "untwist", "data.img", "after")
    run(work, "cpmcp", "-f", "ccpm86-320", "after", "0:output.dat", "result")
    assert (work / "result").read_bytes() == expected
    run(work, "cpmcp", "-f", "ccpm86-320", "after", "0:after.dat", "renamed")
    assert (work / "renamed").read_bytes() == expected
    files = subprocess.check_output(
        ["cpmls", "-f", "ccpm86-320", "after"], cwd=work, text=True
    ).lower().split()
    assert "before.dat" not in files
    listing = subprocess.check_output(
        ["cpmls", "-l", "-f", "ccpm86-320", "after", "0:after.dat", "0:input.dat"],
        cwd=work, text=True
    )
    modes = {line.split()[-1].lower(): line.split()[0] for line in listing.splitlines()
             if line.startswith("-")}
    assert modes["after.dat"][1:3] == "r-" and modes["input.dat"][1:3] == "rw", listing
    modified = b"\x5a" + last_record_data[1:]
    for name, contents in (("random.dat", prefix + modified),
                           ("filled.dat", bytes(256) + modified)):
        run(work, "cpmcp", "-f", "ccpm86-320", "after", "0:" + name, name + ".out")
        assert (work / (name + ".out")).read_bytes() == contents, name
    if assembler:
        run(work, "cpmcp", "-f", "ccpm86-320", "after", "0:hello.hex", "hello.out")
        record = (work / "hello.out").read_bytes()
        assert len(record) == 128
        assert record.split(b"\x1a", 1)[0] == b":030100003E42C9B3\r\n:0000000000\r\n"
        print("PASS ASM 2.0 replaced HELLO.HEX with the expected object code")
    for filename, tail, first, second in (
        ("page0.dat", b"", b"\0" + b" " * 11, b"\0" + b" " * 11),
        ("page1.dat", b" A:*.TX?   B:DATA.* MORE", b"\1????????TX?", b"\2DATA    ???"),
    ):
        run(work, "cpmcp", "-f", "ccpm86-320", "after", "0:" + filename, filename)
        page = (work / filename).read_bytes()
        assert len(page) == 256
        assert page[0x5c:0x6c] == first + bytes(4)
        assert page[0x6c:0x7c] == second + bytes(4)
        assert page[0x80:0x81 + len(tail)] == bytes([len(tail)]) + tail
    print("PASS default FCBs and counted tails verified from page-zero dumps")
    print("PASS RUNZ80, 8088: output record verified byte for byte", flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--pce", default="pce-ibmpc")
    parser.add_argument("--prelim", type=Path, help="optional upstream prelim.com exerciser")
    parser.add_argument("--assembler", type=Path, help="optional Digital Research ASM 2.0 COM")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as tmp:
        exercise(Path(tmp), args.pce, args.prelim, args.assembler)
