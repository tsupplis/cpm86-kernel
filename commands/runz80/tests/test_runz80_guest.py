"""Local disposable disks and PCE drive names for RUNZ80 guest tests."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
CONFIG = ROOT / "kernel/tests/work/pce.cfg"
BOOT = Path(__file__).resolve().parent / "work/boot.img"
DATA = Path(__file__).resolve().parent / "work/data.img"
BOOT_SLOT = "os.img"
DATA_SLOT = "data.img"
HELP_DRIVE = "A"
HELP_PROMPT = (ROOT / "tests/help.txt").read_text().strip()
HELP_EXIT = 'Return'
