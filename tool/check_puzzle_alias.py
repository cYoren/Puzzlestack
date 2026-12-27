#!/usr/bin/env python3
"""Check a puzzle name against the alias registry before pitching or building.

Usage: python3 tool/check_puzzle_alias.py "Light Up" "Numberlink" "Aquarium"
Exit: 0 = all absent/unknown, 2 = at least one already in app or variant.
"""
import json, re, sys, pathlib
def norm(s): return re.sub(r"[^a-z0-9]+", " ", s.lower()).strip()
data = json.loads((pathlib.Path(__file__).with_name("puzzle_aliases.json")).read_text())
index = {}
for e in data["entries"]:
    names = [e["canonical"]] + e["aliases"] + ([e["app_id"], e["app_title"]] if e["app_id"] else [])
    for n in {norm(x) for x in names}:
        if e not in index.setdefault(n, []):
            index[n].append(e)
bad = False
for q in sys.argv[1:]:
    hits = index.get(norm(q), [])
    if not hits:
        print(f"{q}: UNKNOWN, not in registry. Check CATALOG.md and the Deck twin gate before calling it original.")
        continue
    for e in hits:
        if e["status"] == "in_app":
            bad = True
            print(f"{q}: ALREADY IN APP as {e['app_id']} ({e['app_title']}). Canonical: {e['canonical']}. {e['note']}")
        elif e["status"] == "variant":
            bad = True
            print(f"{q}: VARIANT IN APP as {e['app_id']} ({e['app_title']}). Canonical: {e['canonical']}. {e['note']}")
        else:
            print(f"{q}: KNOWN CANON, ABSENT. Canonical: {e['canonical']} ({e['source']}). Not original. {e['note']}")
sys.exit(2 if bad else 0)
