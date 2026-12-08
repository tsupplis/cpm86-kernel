"""Local packaged disks and PCE drive names for RUNZ80 guest tests."""
from pathlib import Path

MEDIA = Path(__file__).resolve().parents[1] / "media"
CONFIG = MEDIA / "cpm86-exp-320.cfg"
BOOT = MEDIA / "cpm86-exp-320-at.img"
DATA = MEDIA / "cpm86-8080.img"
BOOT_SLOT = "cpm86-exp-320-at.img"
DATA_SLOT = "cpm86-320-dev.img"
HELP_DRIVE = "A"
HELP_PROMPT = 'HELP>'
HELP_EXIT = 'Return'
