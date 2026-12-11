"""CI check: a file that declares `local function X` (or `local X = function`)
but also reads a global X. That is almost always X used above its
declaration: Lua compiles the earlier use as a global lookup, which is nil at
run time, and inside an event handler the error goes unseen while the code
silently does nothing. Prints each hit and exits 1 when there is one.
Needs luajit on the PATH (bytecode listing). Libs/ is skipped."""
import pathlib
import re
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
SKIP = ("Libs", "tools", ".git", ".claude", "_local")
DECL = re.compile(r"^\s*local\s+function\s+([A-Za-z_]\w*)|^\s*local\s+([A-Za-z_]\w*)\s*=\s*function", re.M)
GGET = re.compile(r'GGET\s+\d+\s+\d+\s+;\s+"([^"]+)"')

fail = 0
for path in sorted(ROOT.rglob("*.lua")):
    if any(part in SKIP for part in path.relative_to(ROOT).parts):
        continue
    src = path.read_text(encoding="utf-8", errors="replace")
    names = {m.group(1) or m.group(2) for m in DECL.finditer(src)}
    if not names:
        continue
    listing = subprocess.run(["luajit", "-bl", str(path)], capture_output=True, text=True, errors="replace").stdout
    hits = sorted(set(GGET.findall(listing)) & names)
    if hits:
        fail = 1
        rel = path.relative_to(ROOT).as_posix()
        print(f"::error file={rel}::read as a global but declared local later in the file: {', '.join(hits)}")
sys.exit(fail)
