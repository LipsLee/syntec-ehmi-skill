#!/usr/bin/env python3
"""Install this Agent Skill into WorkBuddy or another skills directory.

The installer copies only the skill files, backs up an existing target, and
does not modify MCP configuration because this skill does not ship an MCP
server.
"""

from __future__ import annotations

import argparse
import datetime
import shutil
import sys
from pathlib import Path

if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
if hasattr(sys.stderr, "reconfigure"):
    sys.stderr.reconfigure(encoding="utf-8", errors="replace")

SKILL_ROOT = Path(__file__).resolve().parents[1]
DEFAULT_TARGET = Path.home() / ".workbuddy" / "skills" / "syntec-ehmi"
IGNORE = shutil.ignore_patterns(
    ".git",
    "__pycache__",
    "*.py[cod]",
    ".pytest_cache",
    ".mypy_cache",
    ".ruff_cache",
    "dist",
    "build",
    "*.egg-info",
    "downloads",
    "*.tmp",
    "*.bak",
)


def say(tag: str, message: str) -> None:
    print(f"[{tag}] {message}")


def stamp() -> str:
    return datetime.datetime.now().strftime("%Y%m%d-%H%M%S")


def validate_source() -> bool:
    ok = True
    skill = SKILL_ROOT / "SKILL.md"
    if not skill.is_file():
        say("!!", f"Missing SKILL.md: {skill}")
        return False

    text = skill.read_text(encoding="utf-8-sig")
    if not text.startswith("---"):
        say("!!", "SKILL.md does not start with YAML front matter")
        ok = False
    if "name: syntec-ehmi" not in text[:500]:
        say("!!", "SKILL.md front matter does not declare name: syntec-ehmi")
        ok = False

    for relative in ("references", "scripts", "agents"):
        if not (SKILL_ROOT / relative).is_dir():
            say("!!", f"Missing directory: {relative}")
            ok = False

    for relative in (
        "scripts/Get-EhmiWorkspace.ps1",
        "scripts/Backup-EhmiFiles.ps1",
        "scripts/Test-EhmiFiles.ps1",
        "scripts/Invoke-CncMonCheck.ps1",
    ):
        if not (SKILL_ROOT / relative).is_file():
            say("!!", f"Missing script: {relative}")
            ok = False

    if ok:
        say("OK", f"Skill structure valid: {SKILL_ROOT}")
    return ok


def backup_existing(target: Path) -> Path | None:
    if not target.exists():
        return None
    backup_root = target.parent.parent / "skills-backups"
    backup_root.mkdir(parents=True, exist_ok=True)
    backup = backup_root / f"{target.name}.bak-{stamp()}"
    shutil.move(str(target), str(backup))
    return backup


def install(target: Path) -> int:
    source = SKILL_ROOT.resolve()
    target = target.expanduser().resolve()
    if target == source:
        say("OK", f"Target is the current skill directory; nothing to copy: {target}")
        return 0
    if source in target.parents:
        say("!!", "Target cannot be inside the source skill directory")
        return 1

    backup = backup_existing(target)
    if backup is not None:
        say("OK", f"Existing skill backed up: {backup}")

    target.parent.mkdir(parents=True, exist_ok=True)
    shutil.copytree(source, target, ignore=IGNORE)
    count = sum(1 for path in target.rglob("*") if path.is_file())
    say("OK", f"Installed: {target} ({count} files)")
    return 0


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Install syntec-ehmi as an Agent Skill in WorkBuddy or another skills directory."
    )
    parser.add_argument(
        "--skills-dir",
        help=f"Target skill directory (default: {DEFAULT_TARGET})",
    )
    parser.add_argument("--check", action="store_true", help="Validate package only; do not write files")
    args = parser.parse_args(argv)

    if sys.version_info < (3, 10):
        say("!!", f"Python {sys.version_info.major}.{sys.version_info.minor} is too old; use 3.10+")
        return 1

    target = Path(args.skills_dir).expanduser() if args.skills_dir else DEFAULT_TARGET
    print("Syntec eHMI Agent Skill -> WorkBuddy / Agent Skills")
    print(f"Source : {SKILL_ROOT}")
    print(f"Target : {target.resolve()}")
    print()

    if not validate_source():
        return 1
    if args.check:
        say("OK", "Check completed; no files were modified")
        return 0
    if install(target) != 0:
        return 1

    print()
    say("OK", "Installation completed")
    print("Next steps:")
    print("1. Fully exit and reopen your agent client.")
    print("2. Start a new conversation and select or mention syntec-ehmi.")
    print("3. Confirm the target DiskC path before allowing any file change.")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except KeyboardInterrupt:
        print("\nCancelled; no further changes were made.")
        raise SystemExit(130)
