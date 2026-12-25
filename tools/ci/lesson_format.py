"""Read daily-challenges/day-NN.sql files.

The layout is described in documentation/authoring_format.md.
Run this file with one or more lesson paths to check them without a database.
"""

from __future__ import annotations

import re
import sys
from dataclasses import dataclass, field
from pathlib import Path

FORMAT_VERSION = "1"
KINDS = ("read", "write", "control")
TRANSACTIONS = ("none", "rollback", "commit")
HEADER_KEYS = ("day", "title", "format")
SETTING_KEYS = ("kind", "order", "baseline", "transaction")
BLOCKS = ("standard", "overkill", "check", "session")

MARKER = re.compile(r"^\s*--\s*@([A-Za-z][A-Za-z-]*)\s*(.*?)\s*$")
EXERCISE = re.compile(r"^(D\d{2}-Q\d{2})\s*:\s*(\S.*)$")
EXPECT = re.compile(r"^\s*--\s*@expect-error:\s*([0-9A-Z]{5})\s*$", re.M)
DOLLAR = re.compile(r"\$(?:[A-Za-z_\u0080-\uffff][\w\u0080-\uffff]*)?\$")


class FormatError(Exception):
    """One or more problems in a lesson file."""

    def __init__(self, problems):
        self.problems = list(problems)
        super().__init__("; ".join(self.problems))


@dataclass
class Statement:
    text: str                 # as written, with its comments and semicolon
    code: str                 # comments and quoted text blanked, lower case
    line: int                 # line in the lesson file where the code starts
    expect_error: str = ""    # SQLSTATE the statement must raise

    @property
    def words(self):
        return re.findall(r"[a-z_]+", self.code)

    @property
    def control(self):
        """begin, commit, rollback, rollback-to, savepoint or an empty string."""
        words = self.words + ["", "", ""]
        first = words[0]
        if first == "begin" or words[:2] == ["start", "transaction"]:
            return "begin"
        if first in ("commit", "end"):
            return "commit"
        if first in ("rollback", "abort"):
            return "rollback-to" if "to" in words[1:3] else "rollback"
        if first == "savepoint":
            return "savepoint"
        return ""

    @property
    def has_final_order_by(self):
        """True when 'order by' appears outside every bracket."""
        depth, outside = 0, []
        for char in self.code:
            if char == "(":
                depth += 1
            elif char == ")":
                depth -= 1
            outside.append(char if depth == 0 else " ")
        return re.search(r"\border\s+by\b", "".join(outside)) is not None


@dataclass
class Exercise:
    id: str
    title: str
    line: int
    settings: dict = field(default_factory=dict)
    blocks: dict = field(default_factory=dict)

    @property
    def kind(self):
        return self.settings.get("kind", "")

    @property
    def order(self):
        value = self.settings.get("order", "none")
        return "" if value.lower() == "none" else value

    @property
    def baseline(self):
        return self.settings.get("baseline", "clean")

    @property
    def transaction(self):
        return self.settings.get("transaction", "none")


@dataclass
class Lesson:
    day: int
    title: str
    session: list
    exercises: list


def split_statements(text, first_line=1):
    """Split SQL at semicolons, leaving quotes, comments and $$ bodies whole."""
    statements, problems = [], []
    start = i = 0
    code = []
    size = len(text)

    def blank(piece):
        code.append("".join("\n" if c == "\n" else " " for c in piece))

    def finish(end):
        raw = text[start:end]
        plain = "".join(code)
        if plain.strip(" \t\r\n;"):
            offset = len(plain) - len(plain.lstrip())
            line = first_line + text.count("\n", 0, start + offset)
            leading = raw[:offset]
            expected = EXPECT.findall(leading)
            everywhere = EXPECT.findall(raw)
            if len(everywhere) > len(expected):
                problems.append(f"line {line}: @expect-error must be above the statement, not inside it")
            if len(expected) > 1:
                problems.append(f"line {line}: a statement can have only one @expect-error")
            statements.append(Statement(raw.strip("\r\n"), plain.strip().lower(), line,
                                        expected[0] if expected else ""))
            return True
        return False

    while i < size:
        char = text[i]
        pair = text[i:i + 2]
        if pair == "--":
            end = text.find("\n", i)
            end = size if end < 0 else end
            blank(text[i:end])
            i = end
        elif pair == "/*":
            depth, j = 1, i + 2
            while j < size and depth:
                if text[j:j + 2] == "/*":
                    depth, j = depth + 1, j + 2
                elif text[j:j + 2] == "*/":
                    depth, j = depth - 1, j + 2
                else:
                    j += 1
            if depth:
                problems.append(f"line {first_line + text.count(chr(10), 0, i)}: comment is not closed")
            blank(text[i:j])
            i = j
        elif char in "'\"":
            before = text[i - 1] if i else ""
            before2 = text[i - 2] if i > 1 else ""
            escapes = char == "'" and before in "eE" and before != "" and not re.match(r"[\w$]", before2 or " ")
            j = i + 1
            closed = False
            while j < size:
                if escapes and text[j] == "\\":
                    j += 2
                elif text[j] == char:
                    if text[j:j + 2] == char * 2:
                        j += 2
                    else:
                        j, closed = j + 1, True
                        break
                else:
                    j += 1
            if not closed:
                problems.append(f"line {first_line + text.count(chr(10), 0, i)}: quote is not closed")
            # Keep a visible placeholder so 'x' still counts as code.
            code.append("'" + "".join("\n" if c == "\n" else " " for c in text[i + 1:j - 1]) + "'")
            i = max(j, i + 1)
        elif char == "$" and not (i and re.match(r"\w", text[i - 1])) and DOLLAR.match(text, i):
            tag = DOLLAR.match(text, i).group(0)
            end = text.find(tag, i + len(tag))
            if end < 0:
                problems.append(f"line {first_line + text.count(chr(10), 0, i)}: {tag} body is not closed")
                end = size
            end = min(size, end + len(tag))
            blank(text[i:end])
            i = end
        elif char == ";":
            code.append(";")
            i += 1
            finish(i)
            start, code = i, []
        else:
            code.append(char)
            i += 1
    rest = "".join(code)
    if rest.strip():
        line = first_line + text.count("\n", 0, start + len(rest) - len(rest.lstrip()))
        problems.append(f"line {line}: the last statement has no semicolon")
        finish(size)
    elif EXPECT.search(text[start:]):
        problems.append(f"line {first_line + text.count(chr(10), 0, start)}: "
                        "@expect-error has no statement below it")
    for statement in statements:
        if re.search(r"\bbegin\s+atomic\b", statement.code):
            problems.append(f"line {statement.line}: 'begin atomic' is not supported; use a $$ body")
        if re.search(r"(^|\s)\\", statement.code):
            problems.append(f"line {statement.line}: client commands that start with a backslash are not allowed")
        if re.search(r"(^|[\s(,=<>])[:][a-z_]", statement.code):
            problems.append(f"line {statement.line}: parameters such as :name are not allowed")
        if statement.words[:1] == ["copy"]:
            problems.append(f"line {statement.line}: 'copy' is not allowed in a lesson")
    return statements, problems


def _check_transaction(exercise, name, statements):
    """Compare a block's transaction statements with the declared setting."""
    where = f"{exercise.id} {name}"
    rule = exercise.transaction
    steps = [s.control for s in statements if s.control]
    if rule == "none":
        return [f"{where}: uses '{steps[0]}' but @transaction is none"] if steps else []
    problems = []
    is_open, last_end = False, ""
    for step in steps:
        if step == "begin":
            if is_open:
                problems.append(f"{where}: 'begin' inside an open transaction")
            is_open = True
        else:
            if not is_open:
                problems.append(f"{where}: '{step}' without a 'begin'")
            if step in ("commit", "rollback"):
                is_open, last_end = False, step
    if is_open:
        problems.append(f"{where}: the transaction is never finished")
    if rule == "rollback":
        if "commit" in steps:
            problems.append(f"{where}: contains 'commit' but @transaction is rollback")
        if last_end != "rollback":
            problems.append(f"{where}: needs a 'begin;' and a final 'rollback;'")
    return problems


def _check_exercise(exercise):
    problems = []
    where = exercise.id
    if exercise.kind not in KINDS:
        problems.append(f"{where}: @kind must be one of {', '.join(KINDS)}")
    if exercise.transaction not in TRANSACTIONS:
        problems.append(f"{where}: @transaction must be one of {', '.join(TRANSACTIONS)}")
    if exercise.kind == "read":
        if "order" not in exercise.settings:
            problems.append(f"{where}: a read exercise needs @order (use none if no order was requested)")
        if exercise.transaction != "none":
            problems.append(f"{where}: a read exercise must use @transaction: none")
        if "check" in exercise.blocks:
            problems.append(f"{where}: a read exercise has no @check block")
    if exercise.kind in ("write", "control") and "check" not in exercise.blocks:
        problems.append(f"{where}: a {exercise.kind} exercise needs a @check block")
    if exercise.kind == "write" and exercise.transaction == "none":
        problems.append(f"{where}: a write exercise must use @transaction: rollback or commit")
    path = exercise.baseline
    if path != "clean" and (not path.endswith(".sql") or path.startswith(("/", "\\")) or ".." in path
                            or "\\" in path or ":" in path):
        problems.append(f"{where}: @baseline must be 'clean' or a .sql path from the repository root")
    for name in ("standard", "overkill"):
        if name not in exercise.blocks:
            problems.append(f"{where}: the @{name} block is missing")
        elif not exercise.blocks[name]:
            problems.append(f"{where}: the @{name} block has no SQL")
        elif exercise.transaction in TRANSACTIONS:
            problems += _check_transaction(exercise, name, exercise.blocks[name])
    if "check" in exercise.blocks:
        if not exercise.blocks["check"]:
            problems.append(f"{where}: the @check block has no SQL")
        for statement in exercise.blocks["check"]:
            if statement.words[:1] not in (["select"], ["with"]):
                problems.append(f"{where}: line {statement.line}: a @check query starts with select or with")
            if statement.expect_error:
                problems.append(f"{where}: line {statement.line}: @expect-error is not allowed in @check")
    return problems


def parse_lesson(text, day=None):
    """Return a Lesson, or raise FormatError listing every problem found."""
    problems, header, exercises = [], {}, []
    session = None
    current = None
    block = None            # (name, first line, lines)

    for number, line in enumerate(text.lstrip("\ufeff").replace("\r\n", "\n").split("\n"), 1):
        match = MARKER.match(line)
        name = match.group(1).lower() if match else ""
        value = match.group(2) if match else ""
        if block:
            if name == "end":
                statements, found = split_statements("\n".join(block[2]), block[1])
                problems += found
                if block[0] == "session":
                    session = statements
                else:
                    current.blocks[block[0]] = statements
                block = None
            elif match and name != "expect-error":
                problems.append(f"line {number}: @{name} found before the @{block[0]} block ended")
                if name == "exercise" or name in BLOCKS:
                    block = None
                else:
                    continue
            else:
                if name == "expect-error" and not EXPECT.match(line):
                    problems.append(f"line {number}: write '-- @expect-error: 23503' with a five-character code")
                block[2].append(line)
                continue
            if name == "end":
                continue
        if not match:
            if line.strip() and not line.strip().startswith("--"):
                problems.append(f"line {number}: SQL outside a block: {line.strip()[:60]}")
            continue
        if name == "exercise":
            parts = EXERCISE.match(value)
            if not parts:
                problems.append(f"line {number}: write '-- @exercise D01-Q01: Title'")
                parts_id, title = value.split(":")[0].strip() or "unknown", ""
            else:
                parts_id, title = parts.groups()
            current = Exercise(parts_id, title, number)
            exercises.append(current)
        elif name in BLOCKS:
            if value:
                problems.append(f"line {number}: nothing may follow @{name}")
            if name == "session":
                if exercises or session is not None:
                    problems.append(f"line {number}: @session goes once, above the first exercise")
            elif current is None:
                problems.append(f"line {number}: @{name} appears before any @exercise")
                current = Exercise("unknown", "", number)
            elif name in current.blocks:
                problems.append(f"line {number}: {current.id} has two @{name} blocks")
            block = (name, number + 1, [])
        elif name in HEADER_KEYS or name in SETTING_KEYS:
            if not value.startswith(":") or not value[1:].strip():
                problems.append(f"line {number}: write '-- @{name}: value'")
                continue
            value = value[1:].strip()
            if name in HEADER_KEYS:
                target = header
                if exercises:
                    problems.append(f"line {number}: @{name} goes at the top of the file")
            elif current is None or current.blocks:
                problems.append(f"line {number}: @{name} goes between @exercise and @standard")
                continue
            else:
                target = current.settings
                if name in ("kind", "transaction"):
                    value = value.lower()
            if name in target:
                problems.append(f"line {number}: @{name} is set twice")
            target[name] = value
        elif name == "end":
            problems.append(f"line {number}: @end without an open block")
        else:
            problems.append(f"line {number}: unknown marker @{name}")
    if block:
        problems.append(f"line {block[1] - 1}: the @{block[0]} block has no @end")

    for key in HEADER_KEYS:
        if key not in header:
            problems.append(f"the header has no @{key}")
    if "format" in header and header["format"] != FORMAT_VERSION:
        problems.append(f"@format must be {FORMAT_VERSION}")
    day_text = header.get("day", "")
    if day_text and not re.fullmatch(r"\d{2}", day_text):
        problems.append("@day must have two digits, such as 01")
        day_text = ""
    number = int(day_text) if day_text else (day or 0)
    if day is not None and day_text and number != day:
        problems.append(f"@day is {day_text} but the file name says {day:02d}")
        number = day
    expected = [f"D{number:02d}-Q{q:02d}" for q in range(1, 6)]
    found = [e.id for e in exercises]
    if found != expected:
        problems.append(f"expected exercises {', '.join(expected)}; found {', '.join(found) or 'none'}")
    for exercise in exercises:
        problems += _check_exercise(exercise)
    if problems:
        raise FormatError(problems)
    return Lesson(number, header["title"], session or [], exercises)


def read_lesson(path):
    """Parse a file named day-NN.sql."""
    path = Path(path)
    match = re.fullmatch(r"day-(\d{2})\.sql", path.name)
    if not match:
        raise FormatError([f"{path.name}: the file name must look like day-01.sql"])
    try:
        text = path.read_bytes().decode("utf-8")
    except UnicodeDecodeError as error:
        raise FormatError([f"the file is not UTF-8: {error}"]) from error
    return parse_lesson(text, int(match.group(1)))


def main(arguments):
    if not arguments:
        print("Usage: python tools/ci/lesson_format.py daily-challenges/day-01.sql [...]")
        return 2
    failed = False
    for name in arguments:
        try:
            lesson = read_lesson(name)
            print(f"{name}: OK, {len(lesson.exercises)} exercises")
        except (FormatError, OSError) as error:
            failed = True
            for problem in getattr(error, "problems", [str(error)]):
                print(f"{name}: {problem}")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
