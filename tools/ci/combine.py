"""Join the results of the PostgreSQL versions into one summary.

Usage: python3 tools/ci/combine.py RESULTS_FOLDER SOURCE_SHA VERSION [VERSION ...]

RESULTS_FOLDER holds one folder for each version, such as pg16 and pg18.
"""

from __future__ import annotations

import sys
from pathlib import Path


def differences(folder, versions):
    """Names of answers that are not the same in every version."""
    found = []
    first = folder / f"pg{versions[0]}"
    for version in versions[1:]:
        other = folder / f"pg{version}"
        for file in (sorted(first.glob("day-*/*.csv")) + sorted(first.glob("reports/*.csv"))
                     + sorted(first.glob("reports-paid/*.csv"))):
            twin = other / file.relative_to(first)
            if twin.exists() and twin.read_bytes() != file.read_bytes():
                found.append(f"{file.relative_to(first).as_posix()}: {versions[0]} and {version} differ")
    return found


def combine(folder, sha, versions):
    folder = Path(folder)
    parts, headings = [], []
    for version in versions:
        summary = folder / f"pg{version}" / "summary.md"
        if summary.exists():
            text = summary.read_text(encoding="utf-8").rstrip()
            verdict = "PASSED" if text.startswith("# Course check: PASSED") else "FAILED"
            fails = [line for line in text.splitlines() if line.startswith("- FAIL")]
        else:
            text, verdict, fails = "# Course check: no output was produced", "FAILED", []
        headings += [f"PostgreSQL {version}: {verdict}"] + fails
        parts += ["", "---", "", f"# PostgreSQL {version}", "", text.replace("\n#", "\n##").replace("# ", "## ", 1)]
    changed = differences(folder, versions)
    notes = ["", "Answers that differ between versions (expected for query plans only):", ""]
    notes += [f"- {line}" for line in changed] or ["- none"]
    body = [f"Source commit: {sha}", ""]
    for line in headings:
        body.append(line if line.startswith("- ") else f"**{line}**\n")
    text = "\n".join(body + notes + parts) + "\n"
    (folder / "summary.md").write_text(text, encoding="utf-8", newline="\n")
    (folder / "SOURCE_SHA").write_text(sha + "\n", encoding="utf-8", newline="\n")
    return text


if __name__ == "__main__":
    if len(sys.argv) < 4:
        sys.exit(__doc__)
    combine(sys.argv[1], sys.argv[2], sys.argv[3:])
