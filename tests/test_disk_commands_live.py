"""Boot a private copy of the kernel and exercise DCOPY and DCOMP in PCE."""
import argparse
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
ORDER = ROOT / "tools/pack_floppy_order.py"
TOOLS = ROOT / "commands/disk"
# KiB -> cylinders, sectors per track, sectors per cluster.
FAT12 = {360: (40, 9, 2), 720: (80, 9, 2), 1200: (80, 15, 1), 1440: (80, 18, 1)}


def run(folder, *command):
    subprocess.run(command, cwd=folder, check=True)


def cpm_disk(folder, sectors):
    """Keep the original eight-sector filesystem and pattern the extra sectors."""
    for name in ("dcopy.cmd", "dcomp.cmd"):
        run(folder, "cpmcp", "-f", "ccpm86-320", "boot.raw", TOOLS / name, "0:")
    run(folder, "python3", ORDER, "twist", "boot.raw", "os.img")
    source = (folder / "os.img").read_bytes()
    assert len(source) == 327680
    if sectors == 9:
        source = b"".join(source[i*4096:(i+1)*4096] + bytes([0xa0 + i % 48])*512
                          for i in range(80))
        (folder / "os.img").write_bytes(source)
    (folder / "data.img").write_bytes(b"\xe5" * len(source))
    # Specify the geometry explicitly on the controller, including the ninth sector.
    for name in ("os", "data"):
        run(folder, "psi", "-n", str(40 * sectors), "-p", "load", name+".img", "-o", name+".psi")


def fat_disk(folder, size):
    """Preserve the BPB while installing the local FAT bootstrap and standard system."""
    cylinders, sectors, cluster = FAT12[size]
    run(folder, "mformat", "-C", "-i", "os.img", "-t", str(cylinders), "-h", "2",
        "-n", str(sectors), "-c", str(cluster), "::")
    disk = folder / "os.img"
    content = bytearray(disk.read_bytes())
    bpb = content[11:32]
    content[:512] = (ROOT / "commands/dskmaint/dosbootx.bin").read_bytes()
    content[11:32] = bpb
    disk.write_bytes(content)
    run(folder, "cpmcp", "-f", "ccpm86-320", "boot.raw", "0:CCPM.SYS", "ccpm.sys")
    run(folder, "mcopy", "-i", "os.img", "ccpm.sys", "::CCPM.SYS")
    for name in ("dcopy.cmd", "dcomp.cmd"):
        run(folder, "mcopy", "-i", "os.img", TOOLS / name, "::")
    # Pattern the last sector on each of the final 15 tracks, past the files.
    content = bytearray(disk.read_bytes())
    for i, track in enumerate(range(cylinders*2 - 15, cylinders*2)):
        start = ((track + 1)*sectors - 1)*512
        content[start:start+512] = bytes([0xa0 + i])*512
    disk.write_bytes(content)
    (folder / "data.img").write_bytes(b"\xe5" * (size * 1024))


def exercise(folder, args):
    shutil.copyfile(ROOT / "media/diskdefs", folder / "diskdefs")
    run(folder, "python3", ORDER, "untwist", args.kernel / "os.img", "boot.raw")
    cfg = (args.kernel / "pce.cfg").read_text()
    if args.sectors:
        cpm_disk(folder, args.sectors)
        cfg = cfg.replace('"os.img"', '"os.psi"').replace('"data.img"', '"data.psi"')
    else:
        fat_disk(folder, args.format)
    (folder / "test.cfg").write_text(cfg)
    # PCE takes a snapshot before answering the repeat prompt for each operation.
    script = ["c f000000"]
    keys = {":": "+Shift Semicolon -Shift", " ": "Space", "[": "LeftBracket", "]": "RightBracket"}
    for command in ("dcopy", "dcomp"):
        line = command + " a: b:" + (f" [{args.sectors}]" if args.sectors else "")
        for char in line:
            script.extend(["key " + keys.get(char, char), "c 200000"])
        script.extend(["key Return", "c 6000000", "key Space", "c 40000000"])
        if args.format:
            script.append("c 40000000")
        script.extend([f'save "{command}.bin" bin b800:0000 fa0', "key n", "c 4000000"])
    script.append("q")
    with (folder / "pce.log").open("wb") as log:
        subprocess.run([args.pce, "-c", "test.cfg", "-t", "null", "-g", "vga"],
                       cwd=folder, input=("\n".join(script)+"\n").encode(),
                       stdout=log, stderr=log, timeout=360, check=True)
    for command in ("dcopy", "dcomp"):
        video = (folder / (command+".bin")).read_bytes()
        assert len(video) == 4000, command
        lines = [video[i:i+160:2].decode("cp437").rstrip() for i in range(0, 3840, 160)]
        (args.output / (command+".txt")).write_text("\n".join(lines)+"\n")
    for name in ("os", "data"):
        output = args.output / (name+".img")
        if args.sectors:
            run(folder, "psi", name+".psi", "-O", "raw", "-o", output)
        else:
            shutil.copyfile(folder / (name+".img"), output)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    geometry = parser.add_mutually_exclusive_group(required=True)
    geometry.add_argument("--sectors", type=int, choices=(8, 9))
    geometry.add_argument("--format", type=int, choices=FAT12)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--kernel", type=Path, required=True)
    parser.add_argument("--pce", default="pce-ibmpc")
    args = parser.parse_args()
    args.kernel = args.kernel.resolve()
    args.output = args.output.resolve()
    with tempfile.TemporaryDirectory(dir=args.output) as directory:
        exercise(Path(directory), args)
