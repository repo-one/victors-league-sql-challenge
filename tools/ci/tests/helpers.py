"""Shared paths and a pretend PostgreSQL server for the unit tests."""

import re
import sys
from pathlib import Path

CI = Path(__file__).resolve().parents[1]
ROOT = CI.parents[1]
FIXTURES = Path(__file__).resolve().parent / "fixtures"
sys.path.insert(0, str(CI))

from psql import Psql  # noqa: E402


class PretendServer(Psql):
    """Acts on notes in the SQL, such as /*grid a,b|1,2*/, instead of running it.

    One number stands for the content of a database. /*set 7*/ changes it,
    /*state*/ returns it, and begin and rollback protect it.
    """

    def __init__(self, folder):
        super().__init__(folder)
        self.databases = {"postgres": 0}
        self.payers = []
        self.second_wait = 2.0

    def execute(self, database, script, options="", csv=False, timeout=900):
        text = Path(script).read_text(encoding="utf-8")
        if database not in self.databases:
            return 2, "", f'psql: error: FATAL:  database "{database}" does not exist'
        if "\\echo @@step" in text:
            return self.steps(database, text, options)
        match = re.search(r"drop database if exists (\w+)", text)
        if match:
            self.databases.pop(match[1], None)
        match = re.search(r"create database (\w+)(?: template (\w+))?", text)
        if match:
            self.databases[match[1]] = self.databases.get(match[2], 0)
        match = re.search(r"alter database (\w+) rename to (\w+)", text)
        if match:
            self.databases[match[2]] = self.databases.pop(match[1])
        match = re.search(r"/\*set (\d+)\*/", text)
        if match:
            self.databases[database] = int(match[1])
        match = re.search(r"/\*error (\w+)\*/", text)
        if match:
            return 3, "", f"psql:x.sql:1: ERROR:  {match[1]}: refused"
        if "from pg_class" in text:
            return 0, ("nspname,relname,numeric_columns\n"
                       + ("vl,club,amount\n" if self.databases[database] else "")), ""
        if "as table_name" in text:
            return 0, f"table_name,measure,value\nvl.club,rows,{self.databases[database]}\n", ""
        if "as clubs_paid" in text:
            return 0, f"payments,clubs_paid,paid,approved\n{32 * len(self.payers) // 2},32,9.00,9.00\n", ""
        if "server_version" in text:
            return 0, "server_version\n0.0\n", ""
        if "setconfig" in text:
            return 0, "setting_name\nsearch_path\n", ""
        match = re.search(r"/\*print (.*?)\*/", text)
        return 0, (match[1] + "\n" if match else ""), ""

    def steps(self, database, text, options):
        value, saved, out = self.databases[database], None, []
        marks = []
        for piece in re.split(r"(?=^\\echo @@step )", text, flags=re.M)[1:]:
            name = piece.split()[2]
            out.append(piece.splitlines()[0].replace("\\echo ", ""))
            target = Path(re.search(r"^\\o '(.*)'$", piece, re.M)[1])
            body = piece.split("\n", 2)[2]
            content = ""
            grid = re.search(r"/\*grid (.*?)\*/", body)
            if grid:
                content = grid[1].replace("|", "\n") + "\n"
            if "as started" in body:
                content = "started\n100.0\n"
            if "as answered" in body:
                content = f"answered\n{100.1 + (self.second_wait if self.payers[0] != options + text else 0)}\n"
            if "settle_batch" in body:
                self.payers.append(options + text)
                content = "outcome,payee_count,total_amount\n" + (
                    "settled,32,9.00\n" if len(self.payers) == 1 else "already_settled,0,0.00\n")
            if "/*state*/" in body:
                content = f"n\n{value}\n"
            change = re.search(r"/\*set (\d+)\*/", body)
            if change:
                if "read_only=on" in options:
                    return 3, "\n".join(out), "psql:s:1: ERROR:  25006: read-only transaction"
                value = int(change[1])
            plain = re.sub(r"--.*|/\*.*?\*/", "", body).strip()
            if re.match(r"begin|start transaction", plain):
                saved = value
            elif re.match(r"rollback;", plain):
                value = saved
            elif plain.startswith("savepoint"):
                marks.append(value)
            elif plain.startswith("rollback to"):
                value = marks[-1]
            error = re.search(r"/\*error (\w+)\*/", body)
            target.write_text(content, encoding="utf-8")
            if error and "ON_ERROR_STOP off" not in body:
                return 3, "\n".join(out), f"psql:s:1: ERROR:  {error[1]}: refused"
            if "@@expect" in body:
                out.append(f"@@expect {name} " + (f"true {error[1]}" if error else "false 00000"))
        self.databases[database] = value
        return 0, "\n".join(out) + "\n", ""
