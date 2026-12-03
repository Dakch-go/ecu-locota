"""schema.sql мен queries.sql-ды sqlite3 утилитасынсыз тексеру: python db/run_db.py"""
import sqlite3
from pathlib import Path

HERE = Path(__file__).parent
db_path = HERE.parent / "diploma.db"
conn = sqlite3.connect(db_path)
conn.executescript((HERE / "schema.sql").read_text(encoding="utf-8"))
print(f"schema.sql орындалды → {db_path.name}")
for t, in conn.execute("SELECT name FROM sqlite_master WHERE type='table' ORDER BY name"):
    print(f"  {t:<18} {conn.execute(f'SELECT COUNT(*) FROM {t}').fetchone()[0]} жазба")
blocks = [b.strip() for b in (HERE / "queries.sql").read_text(encoding="utf-8").split(";") if "SELECT" in b]
for b in blocks:
    title = next((l for l in b.splitlines() if l.startswith("-- ") and "Прецедент" in l), "")
    sql = "\n".join(l for l in b.splitlines() if not l.strip().startswith("--"))
    rows = conn.execute(sql).fetchall()
    print(f"\n{title}  → {len(rows)} жол")
    for r in rows[:5]:
        print("   ", r)
