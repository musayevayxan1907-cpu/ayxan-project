"""Relative-link checker for the project's Markdown documents.

Every Markdown link ``[text](target)`` whose target is not an URL / anchor must point to an existing file or
folder. Empty targets ``[text]()`` are reported as broken (the former checker silently skipped them).
"""

from __future__ import annotations

import re
from dataclasses import dataclass
from pathlib import Path

from .config import REPO_ROOT
from .textutil import read_text

LINK = re.compile(r"\]\(([^)\s]*)\)")
FENCED = re.compile(r"^```.*?^```", re.S | re.M)
INLINE_CODE = re.compile(r"`[^`\n]*`")


def _strip_code(text: str) -> str:
    """Remove fenced code blocks and inline code spans - link syntax inside code is not a link."""
    return INLINE_CODE.sub("", FENCED.sub("", text))
EXCLUDED_DIRS = {".git", ".venv", "node_modules", "__pycache__", ".pytest_cache"}


@dataclass
class LinkReport:
    checked: int
    broken: list[tuple[Path, str]]


def markdown_files(root: Path = REPO_ROOT) -> list[Path]:
    return sorted(p for p in root.rglob("*.md") if not EXCLUDED_DIRS.intersection(p.relative_to(root).parts))


def check_links(files: list[Path] | None = None, root: Path = REPO_ROOT) -> LinkReport:
    files = files if files is not None else markdown_files(root)
    checked, broken = 0, []
    for f in files:
        for m in LINK.finditer(_strip_code(read_text(f))):
            target = m.group(1)
            if re.match(r"^(https?:|mailto:|#)", target):
                continue
            checked += 1
            path = target.split("#")[0]
            if not path or not (f.parent / path).resolve().exists():
                broken.append((f, target))
    return LinkReport(checked=checked, broken=broken)
