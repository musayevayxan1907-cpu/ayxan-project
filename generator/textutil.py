"""Text helpers shared by the generators: UTF-8 / LF file I/O, marker sections, Markdown escaping,
relative links and the ordering rules inherited from the PowerShell implementation."""

from __future__ import annotations

import csv
import os
import re
from collections.abc import Callable, Iterable, Sequence
from pathlib import Path

EM = "—"     # em dash
MID = "·"    # middle dot
ARROW = "→"  # right arrow


# ----------------------------------------------------------------------------- files
def read_text(path: Path) -> str:
    """Read UTF-8 (BOM tolerated); line endings normalised to LF."""
    return path.read_text(encoding="utf-8-sig")


def write_text(path: Path, content: str) -> None:
    """Write UTF-8 without BOM, LF line endings, creating the folder if needed."""
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", encoding="utf-8", newline="\n") as fh:
        fh.write(content.replace("\r\n", "\n"))


def read_csv(path: Path) -> list[dict[str, str]]:
    with path.open(encoding="utf-8-sig", newline="") as fh:
        return list(csv.DictReader(fh))


def write_csv(path: Path, fieldnames: Sequence[str], rows: Iterable[dict]) -> None:
    """All fields quoted (same layout as the former Export-Csv), UTF-8 without BOM, LF line endings."""
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", encoding="utf-8", newline="") as fh:
        writer = csv.DictWriter(fh, fieldnames=fieldnames, quoting=csv.QUOTE_ALL, lineterminator="\n")
        writer.writeheader()
        for row in rows:
            writer.writerow({k: "" if row.get(k) is None else row.get(k) for k in fieldnames})


# ----------------------------------------------------------------------------- marker sections
def set_section(path: Path, name: str, content: str, append_if_missing: bool = False) -> None:
    """Replace the text between <!-- BEGIN name --> and <!-- END name --> (markers kept)."""
    begin, end = f"<!-- BEGIN {name} -->", f"<!-- END {name} -->"
    text = read_text(path)
    block = f"{begin}\n{content.rstrip()}\n{end}"
    pattern = re.compile(re.escape(begin) + ".*?" + re.escape(end), re.S | re.I)
    if pattern.search(text):
        text = pattern.sub(lambda _m: block, text)
    elif append_if_missing:
        text = text.rstrip() + "\n\n" + block + "\n"
    else:
        raise ValueError(f"Markers {name} not found in {path}")
    write_text(path, text)


# ----------------------------------------------------------------------------- escaping
def md_cell(value: str | None) -> str:
    """Make a value safe for a Markdown table cell: escape pipes, flatten line breaks."""
    if value is None:
        return ""
    return re.sub(r"\r?\n", " ", value.replace("|", "\\|"))


def dbml_text(value: str | None) -> str:
    """Escape a value for a single-quoted DBML string."""
    if value is None:
        return ""
    return re.sub(r"\r?\n", " ", value.replace("\\", "\\\\").replace("'", "\\'"))


# ----------------------------------------------------------------------------- links
def rel_link(from_file: Path, to_path: Path, is_dir: bool = False) -> str:
    """Relative link from a Markdown file to a file or folder, with forward slashes.

    A link to the document's own folder is written as './' (the former .NET implementation produced an
    empty link '()' in that case)."""
    rel = os.path.relpath(to_path, from_file.parent).replace(os.sep, "/")
    if is_dir:
        rel = "./" if rel == "." else rel.rstrip("/") + "/"
    return rel


# ----------------------------------------------------------------------------- ordering (PowerShell compatible)
# Windows (NLS) string comparison as used by PowerShell's Sort-Object: case-insensitive; punctuation sorts
# before digits, digits before letters, and punctuation follows the Windows symbol order (not ASCII order).
_SYMBOL_ORDER = " !\"#$%&()*,./:;?@[\\]^_`{|}~+<=>"


def ps_sort_key(value: str) -> tuple:
    key = []
    for ch in value.lower():
        if ch.isalpha():
            key.append((2, ch))
        elif ch.isdigit():
            key.append((1, ch))
        else:
            pos = _SYMBOL_ORDER.find(ch)
            key.append((0, pos if pos >= 0 else 100 + ord(ch)))
    return tuple(key)


def ps_sort_unique(values: Iterable[str]) -> list[str]:
    """Equivalent of `Sort-Object -Unique` (case-insensitive uniqueness, first spelling wins)."""
    seen: dict[str, str] = {}
    for v in values:
        seen.setdefault(v.lower(), v)
    return sorted(seen.values(), key=ps_sort_key)


def ps_sort_by_count_desc(groups: list[tuple[str, list]]) -> list[tuple[str, list]]:
    """Equivalent of `Group-Object ... | Sort-Object Count -Descending` in Windows PowerShell 5.1.

    PowerShell 5.1 sorts with .NET Framework's DepthLimitedQuickSort, which is NOT stable: groups with equal
    counts come out in an order determined by the algorithm, not by first appearance. This is a faithful port
    of that algorithm so the generated tables keep exactly the same order as before."""
    keys = list(groups)

    def cmp(a, b) -> int:  # descending by group size
        return (len(b[1]) > len(a[1])) - (len(b[1]) < len(a[1]))

    def swap_if_greater(i: int, j: int) -> None:
        if i != j and cmp(keys[i], keys[j]) > 0:
            keys[i], keys[j] = keys[j], keys[i]

    def quicksort(left: int, right: int, depth: int) -> None:
        while True:
            if depth == 0:  # heapsort fallback - unreachable for the sizes used here
                keys[left:right + 1] = sorted(keys[left:right + 1], key=lambda g: -len(g[1]))
                return
            i, j = left, right
            middle = i + ((j - i) >> 1)
            swap_if_greater(i, middle)
            swap_if_greater(i, j)
            swap_if_greater(middle, j)
            x = keys[middle]
            while True:
                while cmp(keys[i], x) < 0:
                    i += 1
                while cmp(x, keys[j]) < 0:
                    j -= 1
                if i > j:
                    break
                if i < j:
                    keys[i], keys[j] = keys[j], keys[i]
                i += 1
                j -= 1
                if i > j:
                    break
            depth -= 1
            if j - left <= right - i:
                if left < j:
                    quicksort(left, j, depth)
                left = i
            else:
                if i < right:
                    quicksort(i, right, depth)
                right = j
            if left >= right:
                return

    if len(keys) > 1:
        quicksort(0, len(keys) - 1, 32)
    return keys


def group_by(items: Iterable, key: Callable) -> list[tuple[str, list]]:
    """Equivalent of `Group-Object`: groups in order of first appearance, case-insensitive keys."""
    groups: dict[str, tuple[str, list]] = {}
    for item in items:
        k = str(key(item))
        groups.setdefault(k.lower(), (k, []))[1].append(item)
    return list(groups.values())
