"""Decide which days a run covers.

A scope is a list such as '5', '1-3,7', 'all', 'none' or '21,reports'.
The first source that has a value wins: the manual-run input, the scope sent
by submit.sh, then a line like [days: 5] in the commit message.
"""

from __future__ import annotations

import re
from dataclasses import dataclass

ALL_DAYS = tuple(range(1, 22))
DIRECTIVE = re.compile(r"\[days:\s*([^\]\n]*)\]", re.I)


@dataclass(frozen=True)
class Scope:
    days: tuple
    reports: bool
    text: str


def parse_scope(text):
    text = (text or "").strip().lower()
    if text in ("", "all"):
        return Scope(ALL_DAYS, True, "all")
    days, reports = set(), False
    for part in (p.strip() for p in text.split(",")):
        match = re.fullmatch(r"(\d{1,2})(?:\s*-\s*(\d{1,2}))?", part)
        if part == "all":
            days.update(ALL_DAYS)
        elif part == "reports":
            reports = True
        elif match:
            first, last = int(match.group(1)), int(match.group(2) or match.group(1))
            if not 1 <= first <= last <= 21:
                raise ValueError(f"days must be between 1 and 21: '{part}'")
            days.update(range(first, last + 1))
        elif part != "none":
            raise ValueError(f"cannot read the day scope '{part}'")
    return Scope(tuple(sorted(days)), reports, text)


def choose_scope(manual="", submitted="", message=""):
    for text in (manual, submitted):
        if text and text.strip():
            return parse_scope(text)
    match = DIRECTIVE.search(message or "")
    return parse_scope(match.group(1) if match else "")
