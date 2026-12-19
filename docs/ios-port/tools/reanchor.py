#!/usr/bin/env python3
"""Move the appendices' `file:line` citations from one commit of the game to another.

The appendices in docs/ios-port cite the web game's source by line. When the game
changes, every number below the change is off. This tool carries each citation across:

- a citation whose lines are unchanged between the two commits is rewritten to the
  same lines' new numbers;
- a citation whose lines were edited, deleted or added to is left with its OLD numbers
  and marked with a warning sign (the character in MARK), so a person or an agent can
  re-read that code and bring the text beside it up to date. A hint says where the
  code seems to have gone when it has moved.

Usage (from the root of this repository, golf-ios):

    reanchor.py map   <old> <new> <file> <line[-line]>   where one citation lands
    reanchor.py apply <old> <new> [--write] [doc ...]    rewrite the docs, report what is stale
    reanchor.py check <new> [doc ...]                    every citation must lie inside its file

The game's source is read from its GolfBot checkout: the sibling directory `GolfBot`
by default, or the one named by the GOLF_GAME environment variable.

`apply` without --write only reports. Docs default to docs/ios-port/[A-Z]*.md except DESIGN.md.
"""
from __future__ import annotations

import os
import re
import subprocess
import sys
from bisect import bisect_right
from functools import lru_cache
from pathlib import Path

DOCS_ROOT = Path(__file__).resolve().parents[3]  # this repository (golf-ios)
DOCS = DOCS_ROOT / "docs" / "ios-port"
GAME_ROOT = Path(os.environ.get("GOLF_GAME", str(DOCS_ROOT.parent / "GolfBot")))  # the game's checkout
MARK = "\u26a0"  # the warning sign put after a citation that must be re-read
WEB_NAMES = ("app.js", "board.js", "ui.js", "motion.js", "gamepad.js", "tournament.js", "icons.js", "sw.js",
             "tabs.js", "offline.js", "offline-worker.js", "style.css", "index.html", "privacy.html",
             "frontend.test.cjs", "manifest.webmanifest")
# A doc whose bare `:123` citations (no file named on the line) all mean one file.
DEFAULT_FILE = {"D1-screens-home-setup.md": "app.js"}

FILE = r"(?:(?:web|tests|tools/design|deploy/pi)/)?[A-Za-z0-9_.\-]+\.(?:js|cjs|css|html|py|md|webmanifest|ps1|sh)"
RANGE = r"\d+(?:[-\u2013]\d+)?"
FULL = re.compile(rf"(?<![A-Za-z0-9_/.\-])({FILE}):({RANGE}(?:,\s?{RANGE})*)")
BARE = re.compile(rf"`:({RANGE})`")


def git(*args: str) -> str:
    return subprocess.run(["git", "-C", str(GAME_ROOT), *args], capture_output=True, text=True, check=True).stdout


def repo_path(name: str) -> str:
    """The repository path a cited file name means."""
    if "/" in name:
        return name
    if name in WEB_NAMES:
        return "web/" + name
    if name.startswith("test_") and name.endswith(".py"):
        return "tests/" + name
    return name


@lru_cache(maxsize=None)
def lines_at(commit: str, path: str) -> tuple[str, ...] | None:
    try:
        return tuple(git("show", f"{commit}:{path}").split("\n"))
    except subprocess.CalledProcessError:
        return None


@lru_cache(maxsize=None)
def hunks(old: str, new: str, path: str) -> tuple[tuple[int, int, int, int], ...]:
    """Every change to `path` between the commits, as (old start, old count, new start, new count)."""
    text = git("diff", "-w", "--histogram", "-U0", "--no-color", old, new, "--", path)
    found = []
    for a, b, c, d in re.findall(r"^@@ -(\d+)(?:,(\d+))? \+(\d+)(?:,(\d+))? @@", text, re.M):
        found.append((int(a), int(b) if b != "" else 1, int(c), int(d) if d != "" else 1))
    return tuple(found)


def carry(old: str, new: str, path: str, first: int, last: int) -> tuple[int, int, str]:
    """Where old lines first..last are now: (new first, new last, status).

    status is "same" when none of those lines changed, else "edited" (lines changed or
    deleted), "grown" (lines added inside the range) or "gone" (the file is not there).
    """
    if lines_at(old, path) is None or lines_at(new, path) is None:
        return first, last, "gone"
    status = "same"

    def one(line: int) -> int:
        offset = 0
        for a, b, c, d in hunks(old, new, path):
            if b == 0:  # lines added after old line a
                if line > a:
                    offset += d
                continue
            if line < a:
                break
            if line <= a + b - 1:  # inside what was changed: the start of its replacement
                return max(1, c)
            offset += d - b
        return line + offset

    for a, b, c, d in hunks(old, new, path):
        if b == 0:
            if first <= a < last:
                status = "grown" if status == "same" else status
        elif a <= last and a + b - 1 >= first:
            status = "edited"
    return one(first), one(last), status


@lru_cache(maxsize=None)
def index_at(commit: str) -> dict[str, list[tuple[str, int]]]:
    """Every distinctive line of the game's source at `commit`: stripped text -> [(path, line)]."""
    paths = [p for p in git("ls-tree", "-r", "--name-only", commit).split("\n")
             if re.fullmatch(r"(web/[^/]+\.(js|css|html|cjs)|[^/]+\.py|tests/[^/]+\.py|[^/]+\.md)", p) and p != "web/icons.js"]
    index: dict[str, list[tuple[str, int]]] = {}
    for path in paths:
        for number, text in enumerate(lines_at(commit, path) or (), 1):
            key = text.strip()
            if len(key) >= 24:
                index.setdefault(key, []).append((path, number))
    return index


def hint(old: str, new: str, path: str, first: int, last: int) -> str:
    """Where the code a stale citation pointed at seems to be now."""
    source = lines_at(old, path)
    if source is None:
        return "no such file at the old commit"
    index = index_at(new)
    for number in range(first, min(last, first + 12, len(source)) + 1):
        key = source[number - 1].strip()
        places = index.get(key, [])
        if len(key) >= 24 and len(places) == 1:
            where, line = places[0]
            moved = "" if where == path else " (another file)"
            return f"old line {number} is now {where}:{line}{moved}"
    named = re.search(r"(?:function\s+|const\s+|def\s+|class\s+)([A-Za-z_$][\w$]*)", "\n".join(source[first - 1:first + 2]))
    if named:
        name = named.group(1)
        places = [(p, n) for key, hits in index.items() if re.search(rf"(?:function|const|def|class)\s+{re.escape(name)}\b", key) for p, n in hits]
        if len(places) == 1:
            return f"`{name}` is now defined at {places[0][0]}:{places[0][1]}"
        if not places:
            return f"`{name}` is no longer defined anywhere (removed or renamed)"
    return "no unique match for its first lines: read the diff"


def parse_range(text: str) -> tuple[int, int, str]:
    dash = "\u2013" if "\u2013" in text else "-"
    first, _, last = text.partition(dash)
    return int(first), int(last or first), dash


def rewrite(doc: Path, old: str, new: str) -> tuple[str, list[str], int, int]:
    """The doc with its citations carried across, the stale ones found, and counts (same, stale)."""
    stale: list[str] = []
    counts = [0, 0]
    default = DEFAULT_FILE.get(doc.name)

    def carried(name: str, text: str, line_no: int) -> str:
        first, last, dash = parse_range(text)
        path = repo_path(name)
        new_first, new_last, status = carry(old, new, path, first, last)
        if status == "same":
            counts[0] += 1
            return str(new_first) if new_first == new_last and dash not in text else f"{new_first}{dash}{new_last}"
        counts[1] += 1
        stale.append(f"- line {line_no}: `{name}:{text}` {status}; {hint(old, new, path, first, last)}")
        return text + MARK

    out = []
    for line_no, line in enumerate(doc.read_text(encoding="utf-8").split("\n"), 1):
        last_file: list[str | None] = [default]
        pieces, at = [], 0
        # full citations and bare ones, in the order they appear, so a bare one takes the file named before it
        for match in sorted([*FULL.finditer(line), *BARE.finditer(line)], key=lambda m: m.start()):
            if match.start() < at:
                continue
            pieces.append(line[at:match.start()])
            if match.re is FULL:
                name, ranges = match.group(1), match.group(2)
                last_file[0] = name
                parts = re.split(r"(,\s?)", ranges)
                pieces.append(name + ":" + "".join(p if i % 2 else carried(name, p, line_no) for i, p in enumerate(parts)))
            elif last_file[0]:
                pieces.append("`:" + carried(last_file[0], match.group(1), line_no) + "`")
            else:
                counts[1] += 1
                stale.append(f"- line {line_no}: bare `:{match.group(1)}` with no file named on its line: find its file by hand")
                pieces.append("`:" + match.group(1) + MARK + "`")
            at = match.end()
        pieces.append(line[at:])
        out.append("".join(pieces))
    return "\n".join(out), stale, counts[0], counts[1]


def docs_named(names: list[str]) -> list[Path]:
    if names:
        return [Path(n) if Path(n).is_absolute() else DOCS_ROOT / n for n in names]
    return sorted(p for p in DOCS.glob("[A-Z]*.md") if p.name not in ("DESIGN.md", "PARITY.md") and not p.name.startswith("CHANGES"))


def main(argv: list[str]) -> int:
    if not (GAME_ROOT / ".git").exists():
        print(f"error: no git checkout of the game at {GAME_ROOT};"
              " set GOLF_GAME or clone GolfBot beside this repository", file=sys.stderr)
        return 2
    if len(argv) >= 5 and argv[0] == "map":
        old, new, name, text = argv[1:5]
        first, last, _ = parse_range(text)
        path = repo_path(name)
        new_first, new_last, status = carry(old, new, path, first, last)
        print(f"{path}:{first}-{last} at {old} -> {path}:{new_first}-{new_last} at {new} [{status}]")
        if status != "same":
            print("hint:", hint(old, new, path, first, last))
        return 0
    if len(argv) >= 3 and argv[0] == "apply":
        write = "--write" in argv
        old, new = argv[1], argv[2]
        report = [f"# Citations carried from `{old}` to `{new}`", "",
                  f"A citation marked {MARK} in an appendix still has its OLD line numbers: the code it pointed at",
                  "was edited, deleted or added to. Re-read that code at the new commit, bring the appendix's text",
                  f"up to date, give the citation its new numbers and delete the {MARK}.", ""]
        for doc in docs_named([a for a in argv[3:] if a != "--write"]):
            text, stale, same, bad = rewrite(doc, old, new)
            print(f"{doc.name}: {same} carried, {bad} stale")
            report += [f"## {doc.name}: {same} carried, {bad} stale", "", *stale, ""]
            if write:
                doc.write_text(text, encoding="utf-8")
        if write:
            (DOCS / "tools" / "reanchor-report.md").write_text("\n".join(report), encoding="utf-8")
        return 0
    if len(argv) >= 2 and argv[0] == "check":
        new, bad = argv[1], 0
        for doc in docs_named(argv[2:]):
            text = doc.read_text(encoding="utf-8")
            marks = text.count(MARK)
            outside = []
            for line_no, line in enumerate(text.split("\n"), 1):
                for match in FULL.finditer(line):
                    source = lines_at(new, repo_path(match.group(1)))
                    for part in re.split(r",\s?", match.group(2)):
                        first, last, _ = parse_range(part)
                        if source is None or last > len(source) or first > last or first < 1:
                            outside.append(f"  line {line_no}: {match.group(1)}:{part}")
            print(f"{doc.name}: {marks} still marked {MARK}, {len(outside)} outside their file")
            for item in outside[:40]:
                print(item)
            bad += marks + len(outside)
        return 1 if bad else 0
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
