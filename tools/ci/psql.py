"""Run SQL through the psql client and collect every result grid as CSV.

Connection details come from the usual PGHOST, PGPORT and PGUSER variables.
"""

from __future__ import annotations

import os
import re
import shutil
import subprocess
import tempfile
from dataclasses import dataclass, field
from pathlib import Path

from compare import NULL_TEXT, parse_grid
from lesson_format import split_statements

READ_ONLY = "-c default_transaction_read_only=on"


@dataclass
class RunResult:
    grids: list = field(default_factory=list)   # one entry per statement, None without a grid
    extra: list = field(default_factory=list)   # grids of the queries inserted before a statement
    error: str = ""


def first_error(stderr):
    """The first error with its detail lines, without file names."""
    lines = stderr.splitlines()
    for position, line in enumerate(lines):
        match = re.search(r"\b(?:ERROR|FATAL|PANIC|error):\s+(.*)", line)
        if match:
            text = match.group(1).strip()
            for following in lines[position + 1:position + 40]:
                if following.startswith(("LOCATION:", "psql:")):
                    break
                if following.strip() not in ("", "^"):
                    text += " " + following.strip()
            return text
    return lines[-1].strip() if lines else ""


class Psql:
    def __init__(self, log_folder, program="psql"):
        self.log_folder = Path(log_folder)
        self.log_folder.mkdir(parents=True, exist_ok=True)
        self.program = program
        self.excerpts = []      # (place, message, source lines) of failed files

    def execute(self, database, script, options="", csv=False, timeout=900):
        """Run one script file. Returns (exit code, stdout, stderr)."""
        command = [self.program, "-X", "-q", "-w", "-v", "ON_ERROR_STOP=1",
                   "-v", "VERBOSITY=verbose", "-d", database, "-f", str(script)]
        if csv:
            command[1:1] = ["--csv", "-P", f"null={NULL_TEXT}"]
        env = dict(os.environ, PGCLIENTENCODING="UTF8", PGAPPNAME="course-check", PGOPTIONS=options)
        try:
            done = subprocess.run(command, env=env, capture_output=True, timeout=timeout, check=False,
                                  stdin=subprocess.DEVNULL)
        except subprocess.TimeoutExpired:
            return 124, "", f"error: stopped after {timeout} seconds"
        except OSError as error:
            return 127, "", f"error: cannot start psql: {error}"
        return (done.returncode, done.stdout.decode("utf-8", "replace"),
                done.stderr.decode("utf-8", "replace"))

    @staticmethod
    def locate(path, stderr):
        """Find the failing statement of a file. Returns (short place, excerpt)."""
        match = re.search(r"^psql:.*:(\d+): (?:ERROR|FATAL):", stderr, re.M)
        if not match:
            return "", ""
        last = int(match[1])                      # psql reports the line of the semicolon
        lines = Path(path).read_text(encoding="utf-8-sig").splitlines()
        statements, _ = split_statements("\n".join(lines))
        first = max((s.line for s in statements if s.line <= last), default=last)
        focus = last
        quoted = re.search(r"^LINE \d+: (.*)$", stderr[match.end():], re.M)
        if quoted:
            wanted = quoted[1].strip().strip(".").strip()
            focus = next((n for n in range(first, last + 1) if wanted and wanted in lines[n - 1]), last)
        elif first < last:
            focus = first
        shown = sorted(set(range(first, min(first + 3, last + 1)))
                       | set(range(max(first, focus - 6), min(last, focus + 6) + 1)))
        excerpt, before = [], first - 1
        for number in shown:
            if number != before + 1:
                excerpt.append("      ...")
            excerpt.append(f"{'>' if number == focus else ' '} {number:5}  {lines[number - 1]}")
            before = number
        place = f"line {focus}" + (f" (statement starts at line {first})" if focus != first else "")
        return place, "\n".join(excerpt)

    def _log(self, name, parts):
        text = "\n".join(f"===== {title} =====\n{body.rstrip()}\n" for title, body in parts)
        (self.log_folder / f"{name}.log").write_text(text, encoding="utf-8", newline="\n")

    def run_file(self, database, path, log, csv=False):
        """Run a repository file as it stands. Returns (error text, stdout)."""
        code, out, err = self.execute(database, Path(path).resolve(), csv=csv)
        place, excerpt = self.locate(path, err) if code else ("", "")
        self._log(log, [("file", Path(path).name), ("exit code", str(code)), ("failing statement", excerpt or "none"),
                        ("output", out), ("messages", err)])
        if excerpt:
            self.excerpts.append((f"{Path(path).name}, {place}", first_error(err), excerpt))
        if code == 0:
            return "", out
        return (f"{place}: " if place else "") + (first_error(err) or f"psql stopped with exit code {code}"), out

    def query(self, database, sql, log):
        """Run one trusted query and return its grid. Raises RuntimeError on failure."""
        with tempfile.TemporaryDirectory() as folder:
            script = Path(folder) / "query.sql"
            script.write_text(sql, encoding="utf-8", newline="\n")
            code, out, err = self.execute(database, script, csv=True)
        self._log(log, [("query", sql), ("exit code", str(code)), ("output", out), ("messages", err)])
        if code:
            raise RuntimeError(first_error(err) or f"psql stopped with exit code {code}")
        return parse_grid(out)

    def run_statements(self, database, statements, log, session=(), options="", insert_before=None, inserted=()):
        """Run statements in one connection and capture the grid of each one.

        `inserted` queries run just before the statement at index `insert_before`.
        """
        result = RunResult()
        folder = Path(tempfile.mkdtemp())
        try:
            script = ["\\pset format csv", f"\\pset null '{NULL_TEXT}'"]

            def add(name, statement):
                target = (folder / f"{name}.csv").as_posix()
                script.append(f"\\echo @@step {name} {statement.line}")
                script.append(f"\\o '{target}'")
                if statement.expect_error:
                    script.append("\\set ON_ERROR_STOP off")
                script.append(statement.text)
                if statement.expect_error:
                    script.append(f"\\echo @@expect {name} :ERROR :SQLSTATE")
                    script.append("\\set ON_ERROR_STOP on")
                script.append("\\o")

            for number, statement in enumerate(session):
                add(f"session-{number}", statement)
            for number, statement in enumerate(statements):
                if number == insert_before:
                    for place, query in enumerate(inserted):
                        add(f"inserted-{place}", query)
                add(f"main-{number}", statement)
            path = folder / "script.sql"
            path.write_text("\n".join(script) + "\n", encoding="utf-8", newline="\n")
            code, out, err = self.execute(database, path, options)
            self._log(log, [("script", path.read_text(encoding="utf-8")), ("exit code", str(code)),
                            ("progress", out), ("messages", err)])

            def grid(name):
                file = folder / f"{name}.csv"
                return parse_grid(file.read_bytes().decode("utf-8")) if file.exists() else None

            result.grids = [grid(f"main-{n}") for n in range(len(statements))]
            if insert_before is not None:
                result.extra = [grid(f"inserted-{n}") for n in range(len(inserted))]
            seen = dict(re.findall(r"^@@expect main-(\d+) (\S+ \S+)\s*$", out, re.M))
            for number, statement in enumerate(statements):
                if statement.expect_error and str(number) in seen:
                    failed, state = seen[str(number)].split()
                    if failed != "true":
                        result.error = (f"line {statement.line}: expected error {statement.expect_error}, "
                                        "but the statement succeeded")
                    elif state != statement.expect_error:
                        result.error = f"line {statement.line}: expected error {statement.expect_error}, got {state}"
                    if result.error:
                        return result
            if code:
                steps = re.findall(r"^@@step \S+ (\d+)\s*$", out, re.M)
                place = f"line {steps[-1]}: " if steps else ""
                # Expected errors come first in the messages, so read from the last one.
                last = err.rfind("ERROR:")
                message = first_error(err[last:] if last >= 0 else err)
                result.error = place + (message or f"psql stopped with exit code {code}")
            return result
        finally:
            shutil.rmtree(folder, ignore_errors=True)
