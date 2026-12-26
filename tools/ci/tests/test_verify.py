"""Runs the whole check against a pretend server. No PostgreSQL is needed."""

import contextlib
import io
import shutil
import tempfile
import unittest
from pathlib import Path

import helpers
from combine import combine
from psql import Psql, first_error
from scope import parse_scope
from verify import CHECKS, LAB, LEARNER_CHECKS, PAID_REPORTS, REPORTS, RESET, SETTLEMENT, SETTLEMENT_RESET, Checker

LESSON = (helpers.FIXTURES / "day-01.sql").read_text(encoding="utf-8")


class VerifyTests(unittest.TestCase):
    def setUp(self):
        self.folder = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.folder, True)
        self.write("database/00_create_database.sql", "create database victors_league;")
        for n in range(1, 10):
            self.write(f"database/{n:02d}_file.sql", "/*set 5*/")
        self.write(RESET, "/*set 0*/")
        self.write(CHECKS[0], "/*print result*/")
        self.write(CHECKS[1], "/*print total*/")
        self.write(LEARNER_CHECKS[0], "select 1 /*grid check_name,status|place,pass*/;\n"
                                      "select 2 /*grid line,check_name,status|1,a,pass|2,b,pass*/;\n")
        self.write(LEARNER_CHECKS[1], "select 1 /*grid check_name,status|c,pass*/;")
        self.write("database/scenarios/setup_nine.sql", "/*set 9*/")
        self.write("daily-challenges/day-01.sql", LESSON)

    def write(self, path, text):
        file = self.folder / path
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_text(text, encoding="utf-8")

    def run_check(self, scope="1-2"):
        output = self.folder / "out"
        self.server = helpers.PretendServer(output / "logs")
        checker = Checker(self.folder, output, parse_scope(scope), self.server)
        with contextlib.redirect_stdout(io.StringIO()):
            code = checker.run(self_test=False)
        return code, (output / "summary.md").read_text(encoding="utf-8")

    def assert_fails(self, expected, scope="1-2"):
        code, summary = self.run_check(scope)
        self.assertEqual(code, 1)
        self.assertIn(expected, summary)
        return summary

    def test_everything_passes(self):
        code, summary = self.run_check()
        self.assertEqual(code, 0, summary)
        self.assertIn("- PASS · D01-Q05 · nothing changed", summary)
        self.assertIn("- SKIP · day-02.sql", summary)
        day = self.folder / "out" / "day-01"
        self.assertEqual((day / "D01-Q01.standard.csv").read_text(), "club_id,club_name\n101,Alpha\n102,Beta\n")
        self.assertIn("2 rows.", (day / "D01-Q01.overkill.md").read_text())
        self.assertTrue((day / "D01-Q01.overkill.step-1.csv").exists())
        self.assertIn("7", (day / "D01-Q03.standard.check-inside.csv").read_text())
        self.assertIn("9", (day / "D01-Q04.standard.check-before.csv").read_text())
        self.assertIn("12", (day / "D01-Q04.standard.check-after.csv").read_text())

    def test_lesson_problems(self):
        cases = [
            ("102,Beta*/\nfrom vl.club", "102,Gamma*/\nfrom vl.club", "rows differ"),
            ("102,Beta*/\nfrom vl.club\norder by club_id;", "102,Beta*/\nfrom vl.club;", "no final 'order by'"),
            ("/*grid code|A|B|B*/", "/*set 3*/", "25006"),
            ("/*error 23503*/", "", "expected error 23503, but the statement succeeded"),
            ("/*error 23503*/", "/*error 23505*/", "expected error 23503, got 23505"),
            ("$body$ /*set 7*/", "$body$ /*set 8*/", "check query 1: rows differ"),
            ("club_name = 'x' /*set 7*/", "club_name = 'x'", "does not notice any change"),
            ("select 1 /*grid QUERY PLAN|cost 1*/", "select 1 /*set 6*/ /*grid QUERY PLAN|cost 1*/", "left a change behind"),
            ("explain select 1 /*grid QUERY PLAN|cost 1*/", "explain select 1", "no statement returned a grid"),
            ("select 1 as done /*grid done|1*/;\nrollback;", "select 1 /*error 42P01*/;\nrollback;", "line 46: 42P01: refused"),
            ("setup_nine.sql", "setup_ten.sql", "does not exist"),
        ]
        for old, new, expected in cases:
            with self.subTest(expected):
                self.assertIn(old, LESSON)
                self.write("daily-challenges/day-01.sql", LESSON.replace(old, new, 1))
                self.assert_fails(expected)

    def test_unfinished_transaction_state_is_reported_not_hidden(self):
        text = LESSON.replace("rollback to savepoint before_bad_row;\n", "").replace("$body$ /*set 7*/", "$body$")
        self.write("daily-challenges/day-01.sql", text)
        code, summary = self.run_check()
        self.assertEqual(code, 0, summary)
        self.assertIn("the state inside was not compared", summary)

    def test_scope_protects_other_days(self):
        self.write("daily-challenges/day-02.sql", "unfinished")
        self.assertEqual(self.run_check("1")[0], 0)
        self.assert_fails("day-02.sql format", "2")

    def test_database_problems(self):
        (self.folder / "database/05_file.sql").unlink()
        summary = self.assert_fails("no install file numbered 05")
        self.assertIn("PASS · first install: 09_file.sql", summary)
        self.write("database/05_file.sql", "/*set 5*/")
        self.write(CHECKS[0], "/*print groups,FAIL,7*/")
        self.assert_fails("1 failing check(s), first: groups,FAIL,7")
        self.write(CHECKS[0], "/*set 6*/")
        self.assert_fails("checks leave the data unchanged")
        self.write(CHECKS[0], "")
        self.write(RESET, "")
        self.assert_fails("tables are left")
        self.write("database/07_file.sql", "select 1;\n\nselect 2\nfrom t /*error 42601*/;\n")
        summary = self.assert_fails("42601: refused")
        self.assertIn("not run because the database is not ready", summary)

    def test_learner_checks(self):
        code, summary = self.run_check("none")
        self.assertEqual(code, 0, summary)
        for label in ("first", "second"):
            self.assertIn(f"PASS · {label} install: smoke_check.sql · all pass, rows: 1, 2", summary)
            self.assertIn(f"PASS · {label} install: integrity_checks.sql · all pass, rows: 1", summary)
        self.assertTrue((self.folder / "out/checks/first-install-smoke_check-2.csv").exists())
        for sql, expected in (
                ("select 1 /*grid check_name,status|a,pass|b,note*/;", "1 row(s) do not say pass, first: result 1: b, note"),
                ("select 1 /*grid check_name|a*/;", "no status column"),
                ("select 1 /*error 42P01*/;", "42P01: refused"),
                ("select 1;", "returned no grid")):
            with self.subTest(expected):
                self.write(LEARNER_CHECKS[0], sql)
                self.assert_fails(expected, "none")
        (self.folder / LEARNER_CHECKS[0]).unlink()
        self.assert_fails("smoke_check.sql is missing", "none")

    def test_scenarios(self):
        self.write(SETTLEMENT, "/*set 6*/")
        self.write(SETTLEMENT_RESET, "/*set 5*/")
        self.write(LAB, "/*print done*/")
        code, summary = self.run_check("none")
        self.assertEqual(code, 0, summary)
        self.assertIn("one settled, one already_settled after waiting 2.1 s, 32 payments", summary)
        self.assertRegex(summary, r"PASS · Day 17 lab · \d+\.\d seconds")
        self.write(SETTLEMENT_RESET, "/*set 8*/")
        self.assert_fails("vl.club rows was 5, then 8", "none")

    def test_failing_statement_is_located(self):
        self.write("x.sql", "select 1;\n\n-- note\ncreate function f()\nas $$\nbegin;\n  bad line here;\nend;\n$$;\n")
        errors = ("psql:/r/x.sql:9: ERROR:  42601: syntax error\nLINE 4:   bad line here;\n          ^\n"
                  "LOCATION:  scanner_yyerror, scan.l:1\n")
        place, excerpt = Psql.locate(self.folder / "x.sql", errors)
        self.assertEqual(place, "line 7 (statement starts at line 4)")
        self.assertIn(">     7    bad line here;", excerpt)
        self.assertEqual(first_error(errors), "42601: syntax error LINE 4:   bad line here;")

    def test_early_public_tree(self):
        """Foundation plus days 1 to 3: later scenarios, days and reports are skipped."""
        for day in (2, 3):
            self.write(f"daily-challenges/day-{day:02d}.sql",
                       LESSON.replace("@day: 01", f"@day: {day:02d}").replace("D01-", f"D{day:02d}-"))
        code, summary = self.run_check("all")
        self.assertEqual(code, 0, summary)
        skipped = [line for line in summary.splitlines() if line.startswith("- SKIP")]
        expected = ["two sessions pay one batch", "Day 17 lab"]
        expected += [f"day-{day:02d}.sql" for day in range(4, 22)] + [f"{name}.sql" for name in REPORTS]
        self.assertEqual([line.split(" · ")[1] for line in skipped], expected)
        for day in (1, 2, 3):
            self.assertEqual(summary.count(f"- PASS · D{day:02d}-Q"), 5)

    def test_full_tree_runs_every_step(self):
        self.write(SETTLEMENT, "/*set 6*/")
        self.write(SETTLEMENT_RESET, "/*set 5*/")
        self.write(LAB, "/*print done*/")
        for name in REPORTS:
            self.write(f"reports/{name}.sql", "select n /*state*/;")
        code, summary = self.run_check("1,reports")
        self.assertEqual(code, 0, summary)
        self.assertNotIn("SKIP", summary)
        for name in ("two sessions pay one batch", "Day 17 lab", *(f"{n}.sql" for n in REPORTS)):
            self.assertIn(f"- PASS · {name}", summary)
        # The two reports that change with the payment also run while the batch is paid.
        for name in PAID_REPORTS:
            self.assertIn(f"- PASS · {name}.sql after the payment · rows: 1", summary)
            self.assertIn("6", (self.folder / f"out/reports-paid/{name}.csv").read_text())
        self.assertFalse((self.folder / "out/reports-paid/prize_distribution.csv").exists())

    def test_reports(self):
        self.write("reports/dashboard.sql", "-- @baseline: database/scenarios/setup_nine.sql\nselect n /*state*/;")
        code, summary = self.run_check("reports")
        self.assertEqual(code, 0, summary)
        self.assertIn("9", (self.folder / "out/reports/dashboard.csv").read_text())
        self.write("reports/empty.sql", "select 1;")
        self.assert_fails("the report returned no grid", "reports")
        self.assertEqual(self.run_check("none")[0], 0)

    def test_adhoc_statements_are_recorded(self):
        self.write("_adhoc/day-01.sql", "-- Mistake\nselect nope /*error 42703*/;\n"
                   "select n /*grid n|" + "|".join(map(str, range(25))) + "*/;\n"
                   "-- @expect-error: 23503\nupdate t set a = 1 /*set 3*/;\nselect 5 /*state*/;\n")
        self.write("_adhoc/unfinished.sql", "select 1")
        code, summary = self.run_check("none")
        self.assertEqual(code, 0, summary)
        self.assertIn("- INFO · day-01.sql · 4 statements, 2 with an error", summary)
        self.assertIn("- INFO · unfinished.sql · not run: line 1: the last statement has no semicolon", summary)
        text = (self.folder / "out/adhoc/day-01.md").read_text(encoding="utf-8")
        self.assertIn("## Statement 1 (line 2)\n\n```sql\n-- Mistake\nselect nope", text)
        self.assertIn("Error 42703: refused", text)
        self.assertIn("Columns: n\n\n| n |\n| ---: |\n| 0 |", text)
        self.assertIn("| 19 |\n\nFirst 20 of 25 rows.", text)
        self.assertIn("Error 25006: read-only transaction", text)
        self.assertIn("| 5 |\n\n1 row.", text)

    def test_combined_summary(self):
        self.run_check()
        results = self.folder / "results"
        shutil.copytree(self.folder / "out", results / "pg16")
        text = combine(results, "a" * 40, ["16", "18"])
        self.assertIn("**PostgreSQL 16: PASSED**", text)
        self.assertIn("**PostgreSQL 18: FAILED**", text)
        shutil.copytree(self.folder / "out", results / "pg18")
        (results / "pg18/day-01/D01-Q02.standard.csv").write_text("code\nZ\n")
        text = combine(results, "a" * 40, ["16", "18"])
        self.assertIn("- day-01/D01-Q02.standard.csv: 16 and 18 differ", text)
        self.assertEqual((results / "SOURCE_SHA").read_text().strip(), "a" * 40)


if __name__ == "__main__":
    unittest.main()
