#!/usr/bin/env python3
"""Add or remove the Snowfall Background rows in the Omarchy menu file.

The menu file is JSONC: it may contain comments and trailing commas, and the
user owns it, so this tool edits the text in place instead of re-serializing
it. It only ever touches its own marker line and the three rows whose ids start
with ``appearance.snowfall-background``.

Usage:
    menu-entry.py add    ~/.config/omarchy/extensions/omarchy-menu.jsonc
    menu-entry.py remove ~/.config/omarchy/extensions/omarchy-menu.jsonc
"""

import re
import sys
from pathlib import Path

MARKER = "// Snowfall screensaver background (managed by omarchy-snow-screensaver)"
LEGACY_MARKER = "// Snowfall screensaver background."
ROW_ID = '"appearance.snowfall-background'
ROWS = """\
  "appearance.snowfall-background": {"icon":"󰸉","label":"Snowfall Background"},
  "appearance.snowfall-background.choose": {"icon":"","label":"Choose Image","action":"omarchy-snowfall-background"},
  "appearance.snowfall-background.reset": {"icon":"󰜺","label":"Use Theme Background","action":"omarchy-snowfall-background --reset"}"""


def scan(text):
    """Yield (index, char) for characters outside strings and comments."""
    i = 0
    length = len(text)
    while i < length:
        char = text[i]
        if char == '"':
            yield i, char
            i += 1
            while i < length:
                if text[i] == "\\":
                    i += 2
                    continue
                if text[i] == '"':
                    break
                i += 1
            i += 1
            continue
        if char == "/" and i + 1 < length and text[i + 1] == "/":
            newline = text.find("\n", i + 2)
            i = length if newline == -1 else newline + 1
            continue
        if char == "/" and i + 1 < length and text[i + 1] == "*":
            end = text.find("*/", i + 2)
            i = length if end == -1 else end + 2
            continue
        if not char.isspace():
            yield i, char
        i += 1


def last_object_close(text):
    last = -1
    for index, char in scan(text):
        if char == "}":
            last = index
    return last


def last_significant_before(text, limit):
    last = -1
    for index, _ in scan(text):
        if index >= limit:
            break
        last = index
    return last


def add(path):
    text = path.read_text() if path.exists() else ""
    original = text

    # Drop the pre-1.0 comment that came with the hand-installed rows.
    text = "".join(
        line for line in text.splitlines(keepends=True) if LEGACY_MARKER not in line
    )

    if ROW_ID in text:
        if text != original:
            path.write_text(text)
        print(f"menu-entry: Snowfall rows already present in {path}")
        return 0

    if not text.strip():
        text = "{\n}\n"

    close = last_object_close(text)
    if close == -1:
        print(
            f"menu-entry: {path} has no JSON object to extend; add the rows "
            "from the README by hand",
            file=sys.stderr,
        )
        return 1

    prefix = text[:close].rstrip()
    significant = last_significant_before(text, close)
    needs_comma = significant != -1 and text[significant] not in ("{", ",")
    if needs_comma:
        # Put the comma right after the last value, before any trailing
        # comment, so stripping comments cannot orphan it.
        text = text[: significant + 1] + "," + text[significant + 1 :]
        close += 1
        prefix = text[:close].rstrip()

    text = f"{prefix}\n  {MARKER}\n{ROWS}\n{text[close:]}"
    path.write_text(text)
    print(f"menu-entry: added Snowfall Background to {path}")
    return 0


def remove(path):
    if not path.exists():
        return 0

    text = path.read_text()
    if ROW_ID not in text and MARKER not in text and LEGACY_MARKER not in text:
        print(f"menu-entry: no Snowfall rows in {path}")
        return 0

    lines = [
        line
        for line in text.splitlines(keepends=True)
        if ROW_ID not in line and MARKER not in line and LEGACY_MARKER not in line
    ]
    cleaned = "".join(lines)

    close = last_object_close(cleaned)
    if close != -1:
        significant = last_significant_before(cleaned, close)
        if significant != -1 and cleaned[significant] == ",":
            cleaned = cleaned[:significant] + cleaned[significant + 1 :]

    cleaned = re.sub(r"\n[ \t]*\n([ \t]*})", r"\n\1", cleaned)

    path.write_text(cleaned)
    print(f"menu-entry: removed Snowfall Background from {path}")
    return 0


def main():
    if len(sys.argv) != 3 or sys.argv[1] not in ("add", "remove"):
        print(__doc__.strip(), file=sys.stderr)
        return 2
    path = Path(sys.argv[2]).expanduser()
    return add(path) if sys.argv[1] == "add" else remove(path)


if __name__ == "__main__":
    sys.exit(main())
