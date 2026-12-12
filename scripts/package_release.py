#!/usr/bin/env python3
"""Create the distributable skill zip and SHA256 checksum."""

from __future__ import annotations

import hashlib
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
VERSION = (ROOT / "VERSION").read_text(encoding="utf-8").strip()
OUTPUT = ROOT / "downloads" / f"syntec-ehmi-skill-{VERSION}.zip"

INCLUDE = (
    "SKILL.md",
    "README.md",
    "PORTABLE.md",
    "CHANGELOG.md",
    "VERSION",
    "NOTICE.md",
    "agents",
    "references",
    "scripts",
)
EXCLUDE_PARTS = {
    ".git",
    "__pycache__",
    ".pytest_cache",
    ".mypy_cache",
    ".ruff_cache",
    "dist",
    "build",
    "downloads",
}
EXCLUDE_SUFFIXES = {".pyc", ".pyo", ".tmp", ".bak"}


def iter_files() -> list[Path]:
    files: list[Path] = []
    for name in INCLUDE:
        path = ROOT / name
        if not path.exists():
            raise FileNotFoundError(f"Missing release file: {path}")
        if path.is_file():
            files.append(path)
            continue
        for child in path.rglob("*"):
            if not child.is_file():
                continue
            relative = child.relative_to(ROOT)
            if any(part in EXCLUDE_PARTS for part in relative.parts):
                continue
            if child.suffix.lower() in EXCLUDE_SUFFIXES:
                continue
            files.append(child)
    return sorted(set(files), key=lambda item: item.as_posix().lower())


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def main() -> int:
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    files = iter_files()
    with zipfile.ZipFile(OUTPUT, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as archive:
        for path in files:
            arcname = Path("syntec-ehmi") / path.relative_to(ROOT)
            archive.write(path, arcname.as_posix())

    digest = sha256(OUTPUT)
    checksum = OUTPUT.with_suffix(OUTPUT.suffix + ".sha256")
    checksum.write_text(f"{digest}  {OUTPUT.name}\n", encoding="ascii")
    print(f"Created: {OUTPUT}")
    print(f"Files  : {len(files)}")
    print(f"SHA256 : {digest}")
    print(f"Checksum: {checksum}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
