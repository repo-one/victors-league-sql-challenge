import unittest

import helpers  # noqa: F401
from compare import Grid, compare_grids, compare_states, markdown_preview, markdown_rows, parse_grid, to_csv
from scope import choose_scope, parse_scope


class CompareTests(unittest.TestCase):
    one = Grid(["a", "b"], [("1", "x"), ("2", "y"), ("2", "y")])

    def test_same(self):
        self.assertEqual(compare_grids(self.one, Grid(["a", "b"], list(self.one.rows)), True), "")

    def test_order_matters_only_when_declared(self):
        other = Grid(["a", "b"], self.one.rows[::-1])
        self.assertEqual(compare_grids(self.one, other, False), "")
        self.assertIn("different order, first at row 1", compare_grids(self.one, other, True))

    def test_repeated_rows_count(self):
        other = Grid(["a", "b"], [("1", "x"), ("1", "x"), ("2", "y")])
        self.assertIn("1 only in standard, first: 2 | y", compare_grids(self.one, other, False))

    def test_columns_and_decimals(self):
        self.assertIn("columns differ", compare_grids(self.one, Grid(["b", "a"], []), False))
        self.assertIn("rows differ", compare_grids(Grid(["a"], [("1.5",)]), Grid(["a"], [("1.50",)]), False))

    def test_missing_grid(self):
        self.assertEqual(compare_grids(None, self.one, False), "standard returned no grid")

    def test_states(self):
        self.assertEqual(compare_states([self.one], [self.one], "a", "b"), "")
        self.assertIn("check query 2", compare_states([self.one] * 2, [self.one, Grid(["a", "b"], [])], "a", "b"))


class GridTests(unittest.TestCase):
    def test_parse(self):
        self.assertIsNone(parse_grid(""))
        self.assertEqual(parse_grid("a\n").rows, [])
        self.assertEqual(parse_grid("a\nx\n\n").rows, [("x",), ("",)])
        self.assertEqual(parse_grid('a,b\n"1,000","two\nlines"\n').rows, [("1,000", "two\nlines")])

    def test_round_trip(self):
        grid = Grid(["a", "b"], [("x,y", 'say "hi"'), ("[NULL]", "")])
        self.assertEqual(parse_grid(to_csv(grid)), grid)

    def test_preview(self):
        grid = Grid(["name", "amount"], [(f"a|{n}", f"{n}.50") for n in range(12)])
        lines = markdown_preview(grid).splitlines()
        self.assertEqual(lines[:3], ["| name | amount |", "| --- | ---: |", "| a\\|0 | 0.50 |"])
        self.assertEqual(len(lines), 14)
        self.assertEqual(lines[-1], "First 10 of 12 rows.")
        self.assertTrue(markdown_preview(Grid(["a"], [("[NULL]",)])).endswith("| [NULL] |\n\n1 row.\n"))


    def test_chosen_rows(self):
        grid = Grid(["n", "x"], [(str(n), "a") for n in range(1, 13)] + [("[NULL]", "b")])
        self.assertEqual(markdown_rows(grid, 13, 13), "| n | x |\n| ---: | --- |\n| [NULL] | b |\n\nRow 13 of 13.\n")
        self.assertTrue(markdown_rows(grid, 2, 3).endswith("| 2 | a |\n| 3 | a |\n\nRows 2 to 3 of 13.\n"))


class ScopeTests(unittest.TestCase):
    def test_lists(self):
        self.assertEqual(parse_scope("1-3, 07").days, (1, 2, 3, 7))
        self.assertEqual((parse_scope("none").days, parse_scope("none").reports), ((), False))
        self.assertEqual((parse_scope("21,reports").days, parse_scope("21,reports").reports), ((21,), True))
        self.assertEqual((len(parse_scope("").days), parse_scope("").reports), (21, True))
        for bad in ("0", "22", "5-3", "five"):
            with self.assertRaises(ValueError):
                parse_scope(bad)

    def test_first_source_wins(self):
        self.assertEqual(choose_scope("2", "3", "x [days: 4]").days, (2,))
        self.assertEqual(choose_scope("", "3", "x [days: 4]").days, (3,))
        self.assertEqual(choose_scope("", "", "Day 4\n\n[Days: 4]").days, (4,))
        self.assertEqual(len(choose_scope("", "", "No directive").days), 21)


if __name__ == "__main__":
    unittest.main()
