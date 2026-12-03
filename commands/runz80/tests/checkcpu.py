"""Compare the active assembly with the archived Aztec C core on an 8088."""
import argparse
from pathlib import Path
import shutil
import subprocess
import tempfile

COMMAND = Path(__file__).resolve().parents[1]
ROOT = COMMAND.parents[1]
REFERENCE = "b2cf11c124e8cb4815ed14aa66e56c2ebdd7c42c"
EXPECTED = "12896 instruction cases, 0 differences"


def compare(work, compiler, reference):
    for name in ("z80.c", "z80.h"):
        if reference:
            shutil.copyfile(reference / name, work / name)
        else:
            result = subprocess.run(
                ["git", "show", f"{REFERENCE}:commands/runz80/{name}"],
                cwd=ROOT, capture_output=True,
            )
            if result.returncode:
                raise SystemExit("Set Z80_REF to the archived CCP/M RUNZ80 C source directory")
            (work / name).write_bytes(result.stdout)
    shutil.copyfile(COMMAND / "zcore.asm", work / "zcore.asm")
    shutil.copyfile(COMMAND / "tests/opcheck.c", work / "opcheck.c")
    for args in (
        [compiler, "-DSINGLE=1", "-c", "-o", "step.o", "zcore.asm"],
        [compiler, "-Ospeed", "-Wc,-y512", "-I.", "-c", "-o", "oracle.o", "z80.c"],
        [compiler, "-Ospeed", "-I.", "-o", "opcheck.cmd", "opcheck.c", "oracle.o", "step.o"],
        ["cmdmod", "-t", "EXTRA", "-n", "10000", "-m", "10000", "opcheck.cmd", "2"],
    ):
        subprocess.run(args, cwd=work, check=True)
    result = subprocess.run(["emu2", "-c", "8088", "opcheck.cmd"], cwd=work,
                            check=True, stdout=subprocess.PIPE, text=True, timeout=120)
    print(result.stdout, end="")
    if EXPECTED not in result.stdout.splitlines():
        raise SystemExit("Instruction comparison failed or did not finish")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cc", default="aztec43_acc")
    parser.add_argument("--reference", type=Path)
    args = parser.parse_args()
    scratch = ROOT / "local"
    scratch.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(dir=scratch) as tmp:
        compare(Path(tmp), args.cc, args.reference)
