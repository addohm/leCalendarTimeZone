"""leCalendarTimeZone's checks: Lua 5.1 syntax, the TOC's file list, globals, and the scenarios in smoke.lua
against the fake client in wowmock.lua.

Run: .venv/bin/python tests/run_tests.py   (needs lupa: python3 -m venv .venv && .venv/bin/pip install lupa)
"""
import pathlib
import re
import subprocess
import sys

try:
    from lupa import lua51
except ImportError:
    sys.exit("lupa is not installed: python3 -m venv .venv && .venv/bin/pip install lupa")

ROOT = pathlib.Path(__file__).resolve().parent.parent
TESTS = ROOT / "tests"
ADDON = "leCalendarTimeZone"
ALLOWED_GLOBALS = {"leCalendarTimeZoneDB", "SLASH_LECALENDARTIMEZONE1", "SLASH_LECALENDARTIMEZONE2",
                   "leCalendarTimeZoneOptionsFrame", "leCalendarTimeZoneMinimapButton",
                   "leCalendarTimeZone_OnAddonCompartmentClick"}

# Real WoW functions the fake client leaves out, which the addon only calls when they exist.
OPTIONAL_GLOBALS = set()

failed = False


def fail(msg):
    global failed
    failed = True
    print("FAIL " + msg)


lua = lua51.LuaRuntime(unpack_returned_tuples=True)
compile_chunk = lua.eval("function(src, name) local f, err = loadstring(src, '@' .. name) return f or false, err end")

# The zone data is generated: Zones.lua must be what gen_data.py writes from the tz database.
gen = subprocess.run([sys.executable, str(ROOT / "tools" / "gen_data.py"), "--check"], capture_output=True, text=True)
if gen.returncode != 0:
    fail("tools/gen_data.py --check: " + (gen.stderr or gen.stdout).strip())

folder = ROOT / ADDON
toc_text = (folder / f"{ADDON}.toc").read_text(encoding="utf-8")
version = re.search(r"^## Version:\s*(\S+)", toc_text, re.M)
if not version:
    fail(f"{ADDON}.toc has no ## Version")
if not re.search(r"^## Interface:\s*16001\s*$", toc_text, re.M):
    fail(f"{ADDON}.toc isn't ## Interface: 16001")
toc = [line.strip().replace("\\", "/") for line in toc_text.splitlines()
       if line.strip().endswith(".lua") and not line.startswith("#")]
for f in sorted(str(p.relative_to(folder)) for p in folder.rglob("*.lua")):
    if f not in toc:
        fail(f"{ADDON}/{f} is not in {ADDON}.toc")
chunks = []
for f in toc:
    path = folder / f
    if not path.exists():
        fail(f"{ADDON}.toc lists {f}, which doesn't exist")
        continue
    chunk, err = compile_chunk(path.read_text(encoding="utf-8"), f"{ADDON}/{f}")
    if not chunk:
        fail(err)
    else:
        chunks.append((f, chunk))

if not failed:
    wm = lua.execute((TESTS / "wowmock.lua").read_text(encoding="utf-8"))
    wm.version = version.group(1)
    lua.globals().WM = wm
    names = lua.eval("function() local t = {} for k in pairs(_G) do t[#t+1] = k end return t end")
    before = set(names().values())
    ns = lua.table()
    for f, chunk in chunks:
        try:
            chunk(ADDON, ns)
        except Exception as e:
            fail(f"loading {ADDON}/{f}: {e}")
    wm.Fire("ADDON_LOADED", ADDON)
    wm.Fire("PLAYER_LOGIN")
    for g in sorted(set(names().values()) - before - ALLOWED_GLOBALS):
        fail(f"unexpected global {g}")
    lua.globals().ns = ns
    # Reading a global nobody defined is usually a typo.
    optional = lua.table_from({n: True for n in OPTIONAL_GLOBALS})
    lua.execute("""
        local optional = ...
        WM.unknownGlobals = {}
        setmetatable(_G, { __index = function(_, k)
            if not optional[k] then WM.unknownGlobals[k] = true end
        end })
    """, optional)
    try:
        smoke, err = compile_chunk((TESTS / "smoke.lua").read_text(encoding="utf-8"), "smoke.lua")
        if not smoke:
            raise RuntimeError(err)
        smoke()
        if not wm.done:
            fail("smoke.lua stopped before the end")
        for k in sorted(wm.unknownGlobals.keys()):
            fail(f"read an undefined global: {k}")
    except Exception as e:
        fail(f"smoke.lua: {e}")

print("FAILED" if failed else "OK: the zone data, syntax, the TOC, globals and the smoke scenarios")
sys.exit(1 if failed else 0)
