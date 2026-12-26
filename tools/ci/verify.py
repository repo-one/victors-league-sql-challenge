"""Install the course database, check it, and run every lesson.

Usage: python3 tools/ci/verify.py [--output ci-output] [--days SCOPE]

Needs psql on the path and a PostgreSQL server reached through PGHOST, PGPORT
and PGUSER. The user must be allowed to create databases. The server must be
disposable: the run drops and recreates the victors_league database.
"""

from __future__ import annotations

import argparse
import os
import re
import shutil
import subprocess
import sys
import time
import traceback
from concurrent.futures import ThreadPoolExecutor
from dataclasses import replace
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from compare import Grid, compare_grids, compare_states, markdown_preview, to_csv  # noqa: E402
from lesson_format import FormatError, read_lesson, split_statements  # noqa: E402
from psql import READ_ONLY, Psql  # noqa: E402
from scope import choose_scope  # noqa: E402

DATABASE = "victors_league"
PRISTINE = "victors_league_baseline"
MAINTENANCE = "postgres"
RESET = "database/maintenance/reset_database.sql"
CHECKS = ("database/checks/run_all_checks.sql", "database/checks/control_totals.sql")
INSTALL_COUNT = 10          # files 00 to 09
SETTLEMENT = "database/scenarios/setup_day21.sql"
SETTLEMENT_RESET = "database/maintenance/reset_settlement.sql"
LAB = "database/scenarios/day17_lab.sql"
REPORTS = ("club_financial_performance", "competition_dashboard", "competition_expenses", "competition_revenue",
           "final_settlement", "prize_distribution", "tournament_standings")
PAID_REPORTS = ("final_settlement", "competition_dashboard")   # these change when the batch is paid
LEARNER_CHECKS = ("database/checks/smoke_check.sql", "database/checks/integrity_checks.sql")
LIMIT = "-c statement_timeout=120000"

TABLES = """
select n.nspname, c.relname,
       coalesce((select string_agg(a.attname, ',' order by a.attnum)
                 from pg_attribute a
                 where a.attrelid = c.oid and a.attnum > 0 and not a.attisdropped
                   and a.atttypid = 'numeric'::regtype), '') as numeric_columns
from pg_class c
join pg_namespace n on n.oid = c.relnamespace
where c.relkind in ('r', 'p') and n.nspname !~ '^pg_' and n.nspname <> 'information_schema'
order by n.nspname, c.relname;
"""

SERVER = """
select current_setting('server_version') as server_version,
       d.datcollate, d.datlocprovider, d.datcollversion,
       current_setting('TimeZone') as time_zone,
       current_setting('DateStyle') as date_style
from pg_database d where d.datname = current_database();
"""


# One of two sessions that pay the same batch at the same time. Each keeps its
# transaction open for two seconds, so the other one has to wait for the lock.
PAY = """
begin;
select extract(epoch from clock_timestamp()) as started;
select outcome, payee_count, total_amount
from vl.settle_batch('VL2026-FINAL', date '2026-12-28', 'Payments Officer {n}');
select extract(epoch from clock_timestamp()) as answered;
select pg_sleep(2);
commit;
"""

PAID = """
select (select count(*) from vl.settlement_payment) as payments,
       (select count(distinct obligation_id) from vl.settlement_payment) as clubs_paid,
       (select sum(amount) from vl.settlement_payment) as paid,
       (select sum(net_amount) from vl.settlement_obligation) as approved;
"""


class Report:
    """Collects one line for each step and writes summary.md."""

    def __init__(self):
        self.lines = []
        self.notes = []
        self.excerpts = []

    def add(self, section, name, status, detail=""):
        self.lines.append((section, name, status, detail))
        print(f"{status:4} {name}" + (f": {detail}" if detail else ""), flush=True)

    def record(self, section, name, problem="", detail=""):
        self.add(section, name, "FAIL" if problem else "PASS", problem or detail)
        return not problem

    @property
    def failed(self):
        return [line for line in self.lines if line[2] == "FAIL"]

    def text(self, scope_text):
        count = {s: sum(1 for line in self.lines if line[2] == s) for s in ("PASS", "FAIL", "SKIP")}
        out = [f"# Course check: {'FAILED' if self.failed else 'PASSED'}", "",
               f"{count['PASS']} passed, {count['FAIL']} failed, {count['SKIP']} skipped. Scope: {scope_text}.", ""]
        out += [f"- {note}" for note in self.notes] + ([""] if self.notes else [])
        section = None
        for line in self.lines:
            if line[0] != section:
                section = line[0]
                out += ([] if out[-1] == "" else [""]) + [f"## {section}", ""]
            detail = re.sub(r"\s+", " ", line[3])
            out.append(f"- {line[2]} · {line[1]}" + (f" · {detail}" if detail else ""))
        if self.excerpts:
            out += ["", "## Failing statements"]
        for place, message, excerpt in self.excerpts:
            out += ["", f"{place}: {re.sub(r'\s+', ' ', message)}".replace("`", "'"), "", "```sql", excerpt, "```"]
        return "\n".join(out) + "\n"


def quote(name):
    return '"' + name.replace('"', '""') + '"'


def literal(text):
    return "'" + text.replace("'", "''") + "'"


class Checker:
    def __init__(self, root, output, scope, database=None):
        self.root, self.output, self.scope = Path(root), Path(output), scope
        self.db = database or Psql(self.output / "logs")
        self.report = Report()
        self.loaded = None      # baseline currently in DATABASE, None when it must be rebuilt
        self.log_number = 0

    def log(self, name):
        self.log_number += 1
        return f"{self.log_number:03d}-{name}"

    def save(self, folder, name, grid):
        if grid is None:
            return
        target = self.output / folder
        target.mkdir(parents=True, exist_ok=True)
        (target / f"{name}.csv").write_text(to_csv(grid), encoding="utf-8", newline="\n")
        (target / f"{name}.md").write_text(markdown_preview(grid), encoding="utf-8", newline="\n")

    # ---- installation ------------------------------------------------------

    def install_files(self):
        files = sorted((self.root / "database").glob("[0-9][0-9]_*.sql"))
        numbers = [int(f.name[:2]) for f in files]
        missing = [f"{n:02d}" for n in range(INSTALL_COUNT) if n not in numbers]
        if missing:
            return files, f"no install file numbered {', '.join(missing)}"
        if len(set(numbers)) != len(numbers):
            return files, "two install files have the same number"
        if any("reset" in f.name for f in files):
            return files, "a reset script must not be one of the numbered install files"
        return files, ""

    def install(self, label, files):
        for file in files:
            target = MAINTENANCE if file.name.startswith("00_") else DATABASE
            error, _ = self.db.run_file(target, file, self.log(f"{label}-{file.stem}"))
            if not self.report.record("Database", f"{label}: {file.name}", error):
                return False
        return True

    def run_checks(self, label):
        for path in CHECKS:
            file = self.root / path
            name = f"{label}: {file.name}"
            if not file.exists():
                self.report.record("Database", name, f"{path} is missing")
                continue
            error, out = self.db.run_file(DATABASE, file, self.log(f"{label}-{file.stem}"), csv=True)
            (self.output / "checks").mkdir(parents=True, exist_ok=True)
            (self.output / "checks" / f"{label.replace(' ', '-')}-{file.stem}.txt").write_text(
                out, encoding="utf-8", newline="\n")
            if not error:
                bad = [line for line in out.splitlines() if re.search(r"(^|,)\"?fail\"?(,|$)", line, re.I)]
                error = f"{len(bad)} failing check(s), first: {bad[0]}" if bad else ""
            skipped = [line.split(",")[0] for line in out.splitlines() if re.search(r",skip(,|$)", line)]
            self.report.record("Database", name, error, f"skipped: {', '.join(skipped)}" if skipped else "")
            if path == CHECKS[0]:
                self.run_learner_checks(label)

    def run_learner_checks(self, label):
        """Run the check scripts that learners open. Every row must say pass."""
        for path in LEARNER_CHECKS:
            file = self.root / path
            name = f"{label}: {file.name}"
            if not file.exists():
                self.report.record("Database", name, f"{path} is missing")
                continue
            statements, problems = split_statements(file.read_bytes().decode("utf-8-sig").replace("\r\n", "\n"))
            if problems:
                self.report.record("Database", name, "; ".join(problems))
                continue
            result = self.db.run_statements(DATABASE, statements, self.log(f"{label}-{file.stem}"), (), LIMIT)
            grids = [g for g in result.grids if g is not None]
            problem = result.error or ("" if grids else "the script returned no grid")
            bad = []
            for number, grid in enumerate(grids, 1):
                suffix = "" if len(grids) == 1 else f"-{number}"
                self.save("checks", f"{label.replace(' ', '-')}-{file.stem}{suffix}", grid)
                if "status" not in grid.columns or not grid.rows:
                    problem = problem or f"result {number} has no status column or no rows"
                    continue
                status = grid.columns.index("status")
                bad += [f"result {number}: {', '.join(row)}" for row in grid.rows if row[status] != "pass"]
            if bad and not problem:
                problem = f"{len(bad)} row(s) do not say pass, first: {bad[0]}"
            self.report.record("Database", name, problem,
                               f"all pass, rows: {', '.join(str(len(g.rows)) for g in grids)}")

    def snapshot(self, label):
        """Row count, numeric totals and a content fingerprint for every table."""
        tables = self.db.query(DATABASE, TABLES, self.log(f"{label}-tables"))
        parts = []
        for schema, table, columns in tables.rows:
            name = literal(f"{schema}.{table}")
            measures = [("rows", "count(*)::text"),
                        ("fingerprint", "coalesce(md5(string_agg(md5(t::text), '' order by md5(t::text))), '-')")]
            measures += [(f"total {c}", f"coalesce(sum(t.{quote(c)})::text, '-')")
                         for c in columns.split(",") if c]
            parts.append(f"select {name} as table_name, v.measure, v.value from (select "
                         + ", ".join(f"{expression} as m{i}" for i, (_, expression) in enumerate(measures))
                         + f" from {quote(schema)}.{quote(table)} t) s cross join lateral (values "
                         + ", ".join(f"({literal(m)}, s.m{i})" for i, (m, _) in enumerate(measures))
                         + ") as v(measure, value)")
        if not parts:
            return {}
        grid = self.db.query(DATABASE, "\nunion all\n".join(parts) + "\norder by 1, 2;\n",
                             self.log(f"{label}-totals"))
        return {(row[0], row[1]): row[2] for row in grid.rows}

    def compare_snapshots(self, name, before, after, section="Database"):
        """Fail on different counts or totals; note a difference in other content."""
        keys = sorted(set(before) | set(after))
        differ = [k for k in keys if before.get(k) != after.get(k)]
        hard = [k for k in differ if k[1] != "fingerprint"]
        tables = len({k[0] for k in keys})
        problem = "no tables were found" if not keys else ""
        if hard:
            key = hard[0]
            problem = (f"{len(hard)} difference(s), first: {key[0]} {key[1]} was "
                       f"{before.get(key, 'absent')}, then {after.get(key, 'absent')}")
        detail = f"{tables} tables, counts and totals match"
        if differ and not hard:
            detail += "; other content differs in " + ", ".join(k[0] for k in differ)
        elif not differ:
            detail += ", and so does all other content"
        return self.report.record(section, name, problem, detail)

    def save_snapshot(self, first, second):
        lines = ["table_name,measure,first_install,second_install"]
        lines += [",".join((k[0], k[1], first.get(k, ""), second.get(k, "")))
                  for k in sorted(set(first) | set(second))]
        (self.output / "checks").mkdir(parents=True, exist_ok=True)
        (self.output / "checks" / "two-installs.csv").write_text("\n".join(lines) + "\n",
                                                                encoding="utf-8", newline="\n")

    def prepare_database(self):
        files, problem = self.install_files()
        # Run what is there even when a file is missing, so its errors are found too.
        self.report.record("Database", "install files", problem, f"{len(files)} files in order")
        if not files or not files[0].name.startswith("00_"):
            return False
        self.db.query(MAINTENANCE, f"drop database if exists {DATABASE} with (force);", self.log("clear"))
        self.db.query(MAINTENANCE, f"drop database if exists {PRISTINE} with (force);", self.log("clear"))
        if not self.install("first install", files):
            return False
        server = self.db.query(DATABASE, SERVER, self.log("server"))
        self.report.notes += [f"{name}: {value}" for name, value in zip(server.columns, server.rows[0])]
        first = self.snapshot("first-install")
        self.run_checks("first install")   # a failed check is reported; lessons can still run

        reset = self.root / RESET
        if not reset.exists():
            self.report.record("Database", "reset", f"{RESET} is missing")
            return False
        error, _ = self.db.run_file(DATABASE, reset, self.log("reset"))
        if not error:
            left = self.db.query(DATABASE, TABLES, self.log("after-reset")).rows
            error = f"tables are left, such as {left[0][0]}.{left[0][1]}" if left else ""
        if not self.report.record("Database", "reset", error):
            return False
        if not self.install("second install", files[1:]):
            return False
        second = self.snapshot("second-install")
        self.save_snapshot(first, second)
        self.compare_snapshots("two installs are identical", first, second)
        self.run_checks("second install")
        self.compare_snapshots("checks leave the data unchanged", second, self.snapshot("after-checks"))
        self.db.query(MAINTENANCE, f"alter database {DATABASE} rename to {PRISTINE};", self.log("keep-baseline"))
        return True

    # ---- scenarios ---------------------------------------------------------

    def run_scenarios(self):
        """The two-session payment test, the settlement reset and the Day 17 lab."""
        for name, path, step in (("two sessions pay one batch", SETTLEMENT, self.pay_twice),
                                 ("Day 17 lab", LAB, self.run_lab)):
            if not (self.root / path).exists():
                self.report.add("Scenarios", name, "SKIP", f"{path} is not present")
                continue
            try:
                problem, detail = step()
            except RuntimeError as error:
                problem, detail = str(error), ""
            self.loaded = None
            self.report.record("Scenarios", name, problem, detail)

    def pay_twice(self):
        problem = self.load_baseline("clean", fresh=True)
        if problem:
            return problem, ""
        before = self.snapshot("before-payment")
        problem = self.load_baseline(SETTLEMENT, fresh=True)
        if problem:
            return problem, ""

        def pay(n):
            statements, _ = split_statements(PAY.format(n=n))
            return self.db.run_statements(DATABASE, statements, f"two-sessions-{n}", options=LIMIT)

        with ThreadPoolExecutor(2) as pool:
            sessions = list(pool.map(pay, (1, 2)))
        for n, session in enumerate(sessions, 1):
            if session.error:
                return f"session {n}: {session.error}", ""
        results = [s.grids[2].rows for s in sessions]
        waits = {rows[0][0]: float(s.grids[3].rows[0][0]) - float(s.grids[1].rows[0][0])
                 for rows, s in zip(results, sessions) if rows}
        self.save("checks", "two-sessions", Grid(["session", *sessions[0].grids[2].columns],
                                                [(str(n), *row) for n, rows in enumerate(results, 1) for row in rows]))
        if sorted(row[0] for rows in results for row in rows) != ["already_settled", "settled"]:
            return "expected one 'settled' and one 'already_settled', got " + str(results), ""
        payments, clubs, paid, approved = self.db.query(DATABASE, PAID, self.log("two-sessions-paid")).rows[0]
        if (payments, clubs) != ("32", "32") or paid != approved:
            return f"{payments} payments to {clubs} clubs, paid {paid}, approved {approved}", ""
        if waits["already_settled"] < 0.5:
            return "the sessions did not overlap, so the lock was not tested; run again", ""
        detail = (f"one settled, one already_settled after waiting {waits['already_settled']:.1f} s, "
                  f"32 payments, total {paid}")
        self.reports_after_payment()
        reset = self.root / SETTLEMENT_RESET
        if reset.exists():
            error, _ = self.db.run_file(DATABASE, reset, self.log("settlement-reset"))
            self.report.record("Scenarios", "settlement reset runs", error)
            if not error:
                self.compare_snapshots("settlement reset restores the baseline", before,
                                       self.snapshot("after-settlement-reset"), "Scenarios")
        return "", detail

    def reports_after_payment(self):
        """Run the reports that change with the payment while the batch is paid.

        The other run of the reports starts from the clean baseline, where no
        batch exists. These results go to their own folder, reports-paid.
        """
        for name in PAID_REPORTS:
            file = self.root / "reports" / f"{name}.sql"
            if not file.exists():
                continue
            label = f"{name}.sql after the payment"
            statements, problems = split_statements(file.read_bytes().decode("utf-8-sig").replace("\r\n", "\n"))
            if problems or not statements:
                self.report.record("Scenarios", label, "; ".join(problems) or "the file has no SQL")
                continue
            result = self.db.run_statements(DATABASE, statements, self.log(f"report-paid-{name}"), (),
                                            f"{READ_ONLY} {LIMIT}")
            grids = [g for g in result.grids if g is not None]
            for number, grid in enumerate(grids, 1):
                self.save("reports-paid", name if len(grids) == 1 else f"{name}-{number}", grid)
            self.report.record("Scenarios", label, result.error or ("" if grids else "the report returned no grid"),
                               f"rows: {', '.join(str(len(g.rows)) for g in grids)}")

    def run_lab(self):
        problem = self.load_baseline("clean", fresh=True)
        if problem:
            return problem, ""
        start = time.monotonic()
        error, _ = self.db.run_file(DATABASE, self.root / LAB, self.log("day17-lab"))
        seconds = time.monotonic() - start
        if not error:
            left = self.db.query(DATABASE, TABLES, self.log("after-lab")).rows
            if any(row[0] == "vl_lab" for row in left):
                error = "the lab schema is still there"
        return error, f"{seconds:.1f} seconds"

    # ---- baselines ---------------------------------------------------------

    def load_baseline(self, baseline, fresh):
        """Put the named baseline in DATABASE. Returns a problem or ''."""
        if self.loaded == baseline and not fresh:
            return ""
        self.loaded = None
        self.db.query(MAINTENANCE, f"drop database if exists {DATABASE} with (force);", self.log("baseline-drop"))
        self.db.query(MAINTENANCE, f"create database {DATABASE} template {PRISTINE};", self.log("baseline-copy"))
        # create database does not copy settings made with alter database ... set.
        names = self.db.query(PRISTINE, "select split_part(entry, '=', 1) as setting_name "
                              "from pg_db_role_setting s cross join unnest(s.setconfig) as entry "
                              "where s.setrole = 0 and s.setdatabase = "
                              "(select oid from pg_database where datname = current_database());",
                              self.log("baseline-settings"))
        for (name,) in names.rows:
            self.db.query(PRISTINE, f"alter database {DATABASE} set {name} from current;",
                          self.log("baseline-setting"))
        if baseline != "clean":
            file = self.root / baseline
            if not file.is_file():
                return f"baseline script {baseline} does not exist"
            error, _ = self.db.run_file(DATABASE, file, self.log(f"baseline-{file.stem}"))
            if error:
                return f"baseline script {baseline} failed: {error}"
        self.loaded = baseline
        return ""

    # ---- lessons -----------------------------------------------------------

    def run_solution(self, exercise, name, session, folder):
        """Run one solution. Returns (problem, dictionary of captured state)."""
        changes = exercise.kind != "read"
        problem = self.load_baseline(exercise.baseline, fresh=changes)
        if problem:
            return problem, {}
        checks = exercise.blocks.get("check", [])
        statements = exercise.blocks[name]
        state = {}

        def look(moment):
            found = self.db.run_statements(DATABASE, checks, self.log(f"{exercise.id}-{name}-check-{moment}"),
                                           session, f"{READ_ONLY} {LIMIT}")
            state[moment] = found.grids
            for number, grid in enumerate(found.grids, 1):
                suffix = "" if len(found.grids) == 1 else f"-{number}"
                self.save(folder, f"{exercise.id}.{name}.check-{moment}{suffix}", grid)
            return f"state check {moment}: {found.error}" if found.error else ""

        if changes:
            problem = look("before")
            if problem:
                return problem, state
            self.loaded = None

        place, aborted = None, False
        if exercise.transaction == "rollback":
            place = max(i for i, s in enumerate(statements) if s.control == "rollback")
            is_open = False
            for statement in statements[:place]:
                if statement.control in ("begin", "commit", "rollback"):
                    is_open, aborted = statement.control == "begin", False
                elif statement.control == "rollback-to":
                    aborted = False
                elif statement.expect_error and is_open:
                    aborted = True
        inside = place is not None and not aborted
        result = self.db.run_statements(
            DATABASE, statements, self.log(f"{exercise.id}-{name}"), session,
            LIMIT if changes else f"{READ_ONLY} {LIMIT}",
            place if inside else None, checks if inside else ())

        shown = [(i, g) for i, g in enumerate(result.grids) if g is not None]
        for number, (_, grid) in enumerate(shown[:-1], 1):
            self.save(folder, f"{exercise.id}.{name}.step-{number}", grid)
        if shown and not result.error:
            state["answer"] = shown[-1][1]
            state["answer_statement"] = statements[shown[-1][0]]
            self.save(folder, f"{exercise.id}.{name}", state["answer"])
        if inside:
            state["inside"] = result.extra
            for number, grid in enumerate(result.extra, 1):
                suffix = "" if len(result.extra) == 1 else f"-{number}"
                self.save(folder, f"{exercise.id}.{name}.check-inside{suffix}", grid)
        if result.error:
            return result.error, state
        if not shown:
            return "no statement returned a grid", state
        if changes:
            problem = look("after")
        return problem, state

    def judge(self, exercise, standard, overkill):
        """Compare two successful solutions. Returns (problem, detail)."""
        if exercise.kind == "read":
            for name, state in (("standard", standard), ("overkill", overkill)):
                if exercise.order and not state["answer_statement"].has_final_order_by:
                    return f"{name}: @order is '{exercise.order}' but the answer has no final 'order by'", ""
            problem = compare_grids(standard["answer"], overkill["answer"], bool(exercise.order))
            rows = len(standard["answer"].rows)
            order = f"ordered by {exercise.order}" if exercise.order else "any order"
            return problem, f"{rows} {'row' if rows == 1 else 'rows'}, {order}"

        for name, state in (("standard", standard), ("overkill", overkill)):
            changed = compare_states(state["before"], state["after"], "before", "after")
            if exercise.transaction != "commit" and changed:
                return f"{name} left a change behind: {changed}", ""
            if exercise.kind == "write":
                during = state["after"] if exercise.transaction == "commit" else state.get("inside")
                if during is not None and not compare_states(state["before"], during, "before", "during"):
                    return f"{name}: the state check does not notice any change", ""
        if exercise.transaction == "commit":
            return compare_states(standard["after"], overkill["after"], "standard", "overkill"), "same state left"
        if exercise.transaction == "none":
            return "", "nothing changed"
        if "inside" in standard and "inside" in overkill:
            problem = compare_states(standard["inside"], overkill["inside"], "standard", "overkill")
            return problem, "same state inside the transaction, nothing left behind"
        return "", "nothing left behind; the state inside was not compared because an expected error ended it"

    def run_lesson(self, day):
        section = f"Day {day:02d}"
        path = self.root / "daily-challenges" / f"day-{day:02d}.sql"
        if not path.exists():
            self.report.add(section, path.name, "SKIP", "file not present")
            return
        try:
            lesson = read_lesson(path)
        except FormatError as error:
            for problem in error.problems:
                self.report.record(section, f"{path.name} format", problem)
            return
        self.report.record(section, f"{path.name} format", "", "5 exercises, both solutions present")
        for exercise in lesson.exercises:
            try:
                states = {}
                problem = ""
                for name in ("standard", "overkill"):
                    found, states[name] = self.run_solution(exercise, name, lesson.session, f"day-{day:02d}")
                    if found:
                        problem += ("; " if problem else "") + f"{name}: {found}"
                detail = ""
                if not problem:
                    problem, detail = self.judge(exercise, states["standard"], states["overkill"])
            except RuntimeError as error:
                self.loaded = None
                problem, detail = str(error), ""
            self.report.record(section, exercise.id, problem, detail)

    def run_reports(self):
        folder = self.root / "reports"
        names = sorted({f"{name}.sql" for name in REPORTS} | {f.name for f in folder.glob("*.sql")})
        for file in (folder / name for name in names):
            if not file.exists():
                self.report.add("Reports", file.name, "SKIP", "file not present")
                continue
            try:
                problem, rows = self.run_report(file)
            except (RuntimeError, UnicodeDecodeError) as error:
                self.loaded = None
                problem, rows = str(error), []
            self.report.record("Reports", file.name, problem, f"rows: {', '.join(map(str, rows))}")

    def run_report(self, file):
        text = file.read_bytes().decode("utf-8-sig").replace("\r\n", "\n")
        match = re.search(r"^--\s*@baseline:\s*(\S+)\s*$", text, re.M)
        statements, problems = split_statements(text)
        if problems or not statements:
            return "; ".join(problems) or "the file has no SQL", []
        problem = self.load_baseline(match.group(1) if match else "clean", fresh=False)
        if problem:
            return problem, []
        result = self.db.run_statements(DATABASE, statements, self.log(f"report-{file.stem}"), (),
                                        f"{READ_ONLY} {LIMIT}")
        grids = [g for g in result.grids if g is not None]
        for number, grid in enumerate(grids, 1):
            self.save("reports", file.stem if len(grids) == 1 else f"{file.stem}-{number}", grid)
        if result.error or not grids:
            return result.error or "the report returned no grid", []
        return "", [len(g.rows) for g in grids]

    # ---- ad hoc statements ---------------------------------------------------

    def run_adhoc(self):
        """Record what each statement in _adhoc/*.sql returns. Never fails the run."""
        for file in sorted((self.root / "_adhoc").glob("*.sql")):
            try:
                text, detail = self.adhoc_file(file)
            except Exception as error:  # information only, whatever goes wrong
                self.loaded = None
                text, detail = f"Not finished: {error}\n", f"not finished: {error}"
            folder = self.output / "adhoc"
            folder.mkdir(parents=True, exist_ok=True)
            (folder / f"{file.stem}.md").write_text(f"# {file.name}\n\n{text}", encoding="utf-8", newline="\n")
            self.report.add("Ad hoc statements", file.name, "INFO", detail)

    def adhoc_file(self, file):
        source = file.read_bytes().decode("utf-8-sig").replace("\r\n", "\n")
        statements, problems = split_statements(source)
        if problems:
            return "Not run:\n\n" + "".join(f"- {p}\n" for p in problems), "not run: " + "; ".join(problems)
        problem = self.load_baseline("clean", fresh=False)
        if problem:
            raise RuntimeError(problem)
        begin = split_statements("begin;")[0]
        parts, errors = [], 0
        for number, statement in enumerate(statements, 1):
            # The connection closes without a commit, which rolls the transaction back.
            result = self.db.run_statements(DATABASE, begin + [replace(statement, expect_error="")],
                                            self.log(f"adhoc-{file.stem}-{number}"), (), f"{READ_ONLY} {LIMIT}")
            if result.error:
                errors += 1
                message = re.sub(r"^line \d+: ", "", result.error)
                match = re.match(r"([0-9A-Z]{5}): (.*)", message, re.S)
                answer = f"Error {match[1]}: {match[2]}\n" if match else f"Error: {message}\n"
            else:
                grid = result.grids[-1]
                answer = f"Columns: {', '.join(grid.columns)}\n\n" if grid else ""
                answer += markdown_preview(grid, 20)
            parts.append(f"## Statement {number} (line {statement.line})\n\n"
                         f"```sql\n{statement.text.strip()}\n```\n\n{answer}")
        return "\n".join(parts), f"{len(statements)} statements, {errors} with an error"

    # ---- whole run ---------------------------------------------------------

    def self_test(self):
        folder = Path(__file__).resolve().parent / "tests"
        done = subprocess.run([sys.executable, "-m", "unittest", "discover", "-s", str(folder)],
                              capture_output=True, text=True, check=False)
        (self.output / "logs" / "000-self-test.log").write_text(done.stdout + done.stderr, encoding="utf-8")
        last = (done.stderr.strip().splitlines() or ["no output"])
        self.report.record("Harness", "unit tests", "" if done.returncode == 0 else last[-1],
                           next((line for line in last if line.startswith("Ran ")), ""))

    def run(self, self_test=True):
        try:
            if self_test:
                self.self_test()
            if self.prepare_database():
                self.run_scenarios()
                for day in self.scope.days:
                    self.run_lesson(day)
                if self.scope.reports:
                    self.run_reports()
                self.run_adhoc()
            else:
                self.report.record("Lessons", "lessons and reports", "not run because the database is not ready")
        except Exception as error:  # the summary must be written whatever happens
            (self.output / "logs").mkdir(parents=True, exist_ok=True)
            (self.output / "logs" / "crash.log").write_text(traceback.format_exc(), encoding="utf-8")
            self.report.record("Harness", "run", f"stopped early: {error}")
        self.write_summary()
        return 1 if self.report.failed else 0

    def write_summary(self):
        self.output.mkdir(parents=True, exist_ok=True)
        self.report.excerpts = self.db.excerpts
        (self.output / "summary.md").write_text(self.report.text(self.scope.text), encoding="utf-8", newline="\n")


def commit_message(root):
    try:
        done = subprocess.run(["git", "-C", str(root), "log", "-1", "--format=%B"], capture_output=True,
                              text=True, encoding="utf-8", check=False)
        return done.stdout
    except OSError:
        return ""


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    parser = argparse.ArgumentParser(description="Install, check and run the course on a disposable server.")
    parser.add_argument("--output", default="ci-output")
    parser.add_argument("--days", default="", help="such as 5 or 1-3,7 or none or 21,reports")
    options = parser.parse_args()
    root = Path(__file__).resolve().parents[2]
    output = Path(options.output)
    if output.exists():
        if any(output.iterdir()) and not (output / "summary.md").exists():
            parser.error(f"{output} exists and is not an earlier output folder")
        shutil.rmtree(output)
    output.mkdir(parents=True)
    try:
        scope = choose_scope(options.days, os.environ.get("CI_SCOPE", ""), commit_message(root))
    except ValueError as error:
        report = Report()
        report.record("Harness", "scope", str(error))
        (output / "summary.md").write_text(report.text("unreadable"), encoding="utf-8", newline="\n")
        return 1
    return Checker(root, output, scope).run()


if __name__ == "__main__":
    sys.exit(main())
