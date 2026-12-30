"""Exact answers for errors that need no model.

Some failures say precisely what is wrong. Answering those from the text is
instant and cannot invent a fix, so the sidecar tries these rules first and
asks the model only when none of them match.
"""

from __future__ import annotations

import re
from typing import Any

_REJECTED = re.compile(r"!\s*\[rejected\]\s+(\S+)\s+->\s+\S+\s+\((?:fetch first|non-fast-forward)\)")
_VLOOKUP = re.compile(
    r"VLOOKUP\(\s*[^,()]+,\s*((?:'[^']+'!|\w+!)?\$?([A-Z]{1,3})\$?\d*:\$?([A-Z]{1,3})\$?\d*)\s*,\s*(\d+)",
    re.IGNORECASE,
)


def _column(letters: str) -> int:
    number = 0
    for letter in letters.upper():
        number = number * 26 + ord(letter) - ord("A") + 1
    return number


def _rejected_push(text: str) -> dict[str, Any] | None:
    found = _REJECTED.search(text)
    if not found:
        return None
    branch = found.group(1)
    return {
        "title": f"Your push to {branch} was rejected",
        "diagnosis": f"The remote has commits that your local {branch} does not.",
        "steps": [
            f"Run git pull to bring those commits into {branch}",
            "Resolve any conflicts it reports",
            f"Push {branch} again",
        ],
    }


def _vlookup_column(text: str) -> dict[str, Any] | None:
    found = _VLOOKUP.search(text)
    if not found or "#REF!" not in text:
        return None
    area, first, last, asked = found.groups()
    width = _column(last) - _column(first) + 1
    index = int(asked)
    if width < 1 or index <= width:
        return None
    cell = re.search(r"\bCell:?\s+([A-Z]{1,3}\d+)", text)
    where = cell.group(1) if cell else "the formula"
    columns = "1 column" if width == 1 else f"{width} columns"
    return {
        "title": f"Fix the #REF! error in {where}",
        "diagnosis": f"VLOOKUP asks for column {index}, but {area} has only {columns}.",
        "steps": [
            f"In {where}, change the column number from {index} to {width}",
            f"Or widen {area} if the value you want is further right",
        ],
    }


def answer(text: str) -> dict[str, Any] | None:
    return _rejected_push(text) or _vlookup_column(text)
