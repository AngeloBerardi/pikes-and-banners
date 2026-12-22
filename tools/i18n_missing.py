"""Texts of the code that no language table knows. python3 tools/i18n_missing.py
Reads every L.t("...") and the plain strings of the engines whose words reach the screen."""
import glob, re, sys

STR = r'"((?:[^"\\]|\\.)*)"'
# engines that hold sentences in tables, not in L.t(): their quoted texts with a space or a capital
TABLES = ["scripts/sim/esordio.gd", "scripts/sim/meta.gd", "scripts/sim/ambizioni.gd", "scripts/sim/aperture.gd", "scripts/battle/lessons.gd"]
NAMES = {"scripts/world/libro.gd": "BOOKS", "scripts/sim/aperture.gd": "DOORS"}      # tables whose every word is shown

def keys(path):
    return set(re.findall(r'^\t' + STR + r':', open(path, encoding="utf8").read(), re.M))

es = keys("scripts/i18n/es.gd")
seen = {}
for f in glob.glob("scripts/**/*.gd", recursive=True):
    if "/i18n/" in f or "/tools/" in f or f.endswith("lang.gd"):
        continue
    src = open(f, encoding="utf8").read()
    src = re.sub(r'(?m)^\s*#.*$', '', src)
    for m in re.finditer(r'L\.t\(' + STR + r'\)', src):
        seen.setdefault(m[1], f)
    for m in re.finditer(r'(?:_note|_toast|_say)\(' + STR, src):
        seen.setdefault(m[1], f)
    if f in NAMES:
        table = src[src.index("const " + NAMES[f]):]
        for m in re.finditer(STR, table[:table.index("\n]" if f.endswith("libro.gd") else "\n}")]):
            if re.match(r"[A-ZÈ]", m[1]) or " " in m[1]:
                seen.setdefault(m[1], f)
    if f in TABLES:
        for m in re.finditer(r'"(?:title|text|say|desc|name|end|tale|why|what)": ' + STR, src):
            seen.setdefault(m[1], f)
        for m in re.finditer(STR, src):
            if re.match(r'^[A-ZÈ«][^_/]*[a-zàèéìòù]', m[1]) and " " in m[1]:
                seen.setdefault(m[1], f)
miss = [(k, f) for k, f in seen.items() if k and k not in es and re.search(r'[A-Za-z]{2}', k)]
for k, f in sorted(miss, key=lambda x: x[1]):
    print(f"{f.split('/')[-1]}\t{k}")
print(len(miss), "missing", file=sys.stderr)
