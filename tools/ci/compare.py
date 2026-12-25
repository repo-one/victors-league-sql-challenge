"""Result grids: read them from psql CSV, compare them and write previews."""

from __future__ import annotations

import csv
import io
import re
from collections import Counter
from dataclasses import dataclass

NULL_TEXT = "[NULL]"
PREVIEW_ROWS = 10


@dataclass
class Grid:
    columns: list
    rows: list


def parse_grid(text):
    """Return a Grid, or None when the statement returned no grid."""
    if not text.strip("\r\n"):
        return None
    records = list(csv.reader(io.StringIO(text, newline="")))
    # psql writes an empty string in a one-column grid as a blank line.
    return Grid(records[0], [tuple(row) or ("",) for row in records[1:]])


def _show(row):
    text = " | ".join(row)
    return text if len(text) <= 160 else text[:157] + "..."


def compare_grids(left, right, ordered, left_name="standard", right_name="overkill"):
    """Return an empty string when the grids agree, otherwise the reason."""
    if left is None or right is None:
        if left is right:
            return ""
        return f"{left_name if left is None else right_name} returned no grid"
    if left.columns != right.columns:
        return (f"columns differ: {left_name} has ({', '.join(left.columns)}), "
                f"{right_name} has ({', '.join(right.columns)})")
    only_left = Counter(left.rows) - Counter(right.rows)
    only_right = Counter(right.rows) - Counter(left.rows)
    if only_left or only_right:
        reason = f"rows differ: {left_name} {len(left.rows)}, {right_name} {len(right.rows)}"
        if only_left:
            reason += (f"; {sum(only_left.values())} only in {left_name}, "
                       f"first: {_show(next(r for r in left.rows if r in only_left))}")
        if only_right:
            reason += (f"; {sum(only_right.values())} only in {right_name}, "
                       f"first: {_show(next(r for r in right.rows if r in only_right))}")
        return reason
    if ordered and left.rows != right.rows:
        place = next(i for i, pair in enumerate(zip(left.rows, right.rows), 1) if pair[0] != pair[1])
        return (f"same rows in a different order, first at row {place}: "
                f"{left_name} has {_show(left.rows[place - 1])}; "
                f"{right_name} has {_show(right.rows[place - 1])}")
    return ""


def compare_states(left, right, left_name, right_name):
    """Compare two lists of state-check grids. Row order is ignored."""
    if len(left) != len(right):
        return f"{left_name} ran {len(left)} check queries, {right_name} ran {len(right)}"
    for number, (one, two) in enumerate(zip(left, right), 1):
        reason = compare_grids(one, two, False, left_name, right_name)
        if reason:
            return f"check query {number}: {reason}"
    return ""


def _cell(value):
    value = re.sub(r"([\\|*`<])", r"\\\1", value)
    return re.sub(r"\r\n|\r|\n", "<br>", value)


def _table(grid, rows):
    """Markdown table lines. The whole grid decides which columns are numbers."""
    number = re.compile(r"-?\d+(\.\d+)?$")

    def numeric(position):
        values = [row[position] for row in grid.rows if row[position] != NULL_TEXT]
        return bool(values) and all(number.match(v) for v in values)

    lines = ["| " + " | ".join(_cell(c) for c in grid.columns) + " |",
             "| " + " | ".join("---:" if numeric(i) else "---" for i in range(len(grid.columns))) + " |"]
    lines += ["| " + " | ".join(_cell(v) for v in row) + " |" for row in rows]
    return "\n".join(lines) + "\n"


def markdown_preview(grid, limit=PREVIEW_ROWS):
    """A Markdown table of the first rows, followed by the total row count."""
    if grid is None:
        return "No result grid.\n"
    total = len(grid.rows)
    noun = "row" if total == 1 else "rows"
    count = f"{total:,} {noun}." if total <= limit else f"First {limit} of {total:,} {noun}."
    return _table(grid, grid.rows[:limit]) + f"\n{count}\n"


def markdown_rows(grid, first, last):
    """The same table for rows first to last, counted from 1."""
    total = f"{len(grid.rows):,}"
    count = f"Row {first} of {total}." if first == last else f"Rows {first} to {last} of {total}."
    return _table(grid, grid.rows[first - 1:last]) + f"\n{count}\n"


def to_csv(grid):
    if grid is None:
        return ""
    out = io.StringIO()
    writer = csv.writer(out, lineterminator="\n")
    writer.writerow(grid.columns)
    writer.writerows(grid.rows)
    return out.getvalue()
