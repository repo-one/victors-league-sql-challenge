import re
import unittest

import helpers
from lesson_format import FormatError, parse_lesson, read_lesson, split_statements

GOOD = (helpers.FIXTURES / "day-01.sql").read_text(encoding="utf-8")


def problems(text, day=1):
    try:
        parse_lesson(text, day)
    except FormatError as error:
        return " / ".join(error.problems)
    return ""


class SplitTests(unittest.TestCase):
    def codes(self, text):
        statements, found = split_statements(text)
        self.assertEqual(found, [])
        return statements

    def test_quotes_comments_and_bodies_stay_whole(self):
        text = ("select ';', 'it''s; fine', \"odd;name\"; -- a ; here\n"
                "/* outer ; /* inner ; */ ; */ select e'\\';' ;\n"
                "do $x$ begin; $$ ; $$ end; $x$;\nselect $1;")
        self.assertEqual(len(self.codes(text)), 4)

    def test_line_is_where_the_code_starts(self):
        statements = self.codes("-- note\n\nselect 1;\n\n-- more\nselect 2;")
        self.assertEqual([s.line for s in statements], [3, 6])

    def test_missing_semicolon(self):
        self.assertIn("no semicolon", split_statements("select 1;\nselect 2")[1][0])

    def test_unclosed_quote_and_body(self):
        self.assertIn("quote is not closed", split_statements("select 'a;")[1][0])
        self.assertIn("body is not closed", split_statements("do $$ begin;")[1][0])

    def test_rejected_forms(self):
        for text in ("\\d club\n;", "copy vl.club to stdout;", "select :club_id;",
                     "create function f() returns int begin atomic select 1; end;"):
            self.assertTrue(split_statements(text)[1], text)

    def test_casts_slices_and_assignments_are_not_parameters(self):
        self.codes("select a::text, b[1:2], f(x := 3), '12:30' from t;")

    def test_control_words(self):
        text = ("begin; start transaction; savepoint a; rollback to savepoint a; rollback to a; "
                "rollback; commit; select 1;")
        self.assertEqual([s.control for s in self.codes(text)],
                         ["begin", "begin", "savepoint", "rollback-to", "rollback-to", "rollback", "commit", ""])

    def test_final_order_by(self):
        inner = self.codes("select row_number() over (order by a) from (select 1 a order by 1) t;")[0]
        outer = self.codes("select a from t order\n by a;")[0]
        self.assertFalse(inner.has_final_order_by)
        self.assertTrue(outer.has_final_order_by)

    def test_expected_error_belongs_to_the_next_statement(self):
        statements = self.codes("select 1;\n-- @expect-error: 23503\ninsert into t values (1);\nselect 2;")
        self.assertEqual([s.expect_error for s in statements], ["", "23503", ""])


class LessonTests(unittest.TestCase):
    def test_fixture(self):
        lesson = read_lesson(helpers.FIXTURES / "day-01.sql")
        self.assertEqual([e.id for e in lesson.exercises], [f"D01-Q0{n}" for n in range(1, 6)])
        self.assertEqual(len(lesson.session), 1)
        self.assertEqual(lesson.exercises[0].order, "club_id")
        self.assertEqual(lesson.exercises[1].order, "")
        self.assertEqual(len(lesson.exercises[0].blocks["overkill"]), 2)

    def test_windows_line_endings(self):
        self.assertEqual(problems("\ufeff" + GOOD.replace("\n", "\r\n")), "")

    def test_documented_example(self):
        guide = (helpers.ROOT / "documentation" / "authoring_format.md").read_text(encoding="utf-8")
        example = re.search(r"## 1\. .*?```sql\n(.*?)```", guide, re.S)[1]
        head, exercise = example.split("-- @exercise", 1)
        text = head + "".join("-- @exercise" + exercise.replace("D01-Q01", f"D01-Q0{n}") + "\n"
                              for n in range(1, 6))
        self.assertEqual(problems(text), "")

    def test_each_mistake_is_named(self):
        cases = [
            (GOOD.replace("D01-Q05", "D01-Q06"), "expected exercises"),
            (GOOD.split("-- @exercise D01-Q05")[0], "expected exercises"),
            (GOOD.replace("@day: 01", "@day: 02"), "file name says 01"),
            (GOOD.replace("-- @kind: control", "-- @kind: other"), "@kind must be"),
            (GOOD.replace("-- @order: none\n", ""), "needs @order"),
            (GOOD.replace("-- @overkill", "-- @overkil", 1), "unknown marker @overkil"),
            (GOOD.replace("-- @end\n\n-- @exercise D01-Q02", "\n-- @exercise D01-Q02"), "before the @overkill block ended"),
            (GOOD.replace("-- @exercise D01-Q02", "select 1;\n-- @exercise D01-Q02"), "SQL outside a block"),
            (GOOD.replace("commit;\n", ""), "never finished"),
            (GOOD.replace("-- @transaction: rollback\n", ""), "must use @transaction"),
            (GOOD.replace("database/scenarios/", "../"), "@baseline must be"),
            (GOOD.replace("@expect-error: 23503", "@expect-error: soon"), "five-character code"),
            (GOOD[:GOOD.rindex("-- @check")], "needs a @check block"),
            (GOOD[:GOOD.rindex("-- @end")], "has no @end"),
        ]
        for text, expected in cases:
            with self.subTest(expected):
                self.assertNotEqual(text, GOOD)
                self.assertIn(expected, problems(text))


if __name__ == "__main__":
    unittest.main()
