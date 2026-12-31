#!/usr/bin/env python3
"""Turns every `Scaffold(` that has an appBar into `GlassScaffold(`, so the bar
sits beside the clock on the iPhone Duo open and upright.

clock_corner.py <app>/lib [--check] [--only file.dart ...]
--check: changes nothing, exits 1 listing the screens still on the plain Scaffold.
"""
import re
import sys
from pathlib import Path

IMPORT = "import 'package:dm_glass/dm_glass.dart';"
# Arguments GlassScaffold does not take.
UNSUPPORTED = {"bottomSheetScrimBuilder", "restorationId", "persistentFooterDecoration", "drawerDragStartBehavior",
               "drawerBarrierDismissible"}
STRING = re.compile(r"r?'''.*?'''|r?\"\"\".*?\"\"\"|//[^\n]*|/\*.*?\*/|r'[^'\n]*'|r\"[^\"\n]*\"|'(?:\\.|[^'\\\n])*'|\"(?:\\.|[^\"\\\n])*\"", re.S)


def blank(code: str) -> str:
    """Same length, with strings and comments blanked so brackets can be counted."""
    return STRING.sub(lambda m: re.sub(r"[^\n]", " ", m[0]), code)


def arguments(plain: str, start: int) -> dict[str, int]:
    """Named arguments (name -> offset) of the call whose '(' is at start."""
    depth, names, i = 0, {}, start
    while i < len(plain):
        c = plain[i]
        if c in "([{":
            depth += 1
        elif c in ")]}":
            depth -= 1
            if depth == 0:
                break
        if depth == 1 and c in "(,":
            m = re.match(r"\s*(\w+)\s*:", plain[i + 1:])
            if m:
                names[m[1]] = i + 1 + m.start(1)
        i += 1
    return names


def convert(code: str) -> tuple[str, int, list[str]]:
    plain, edits, notes = blank(code), [], []
    global_keys = set(re.findall(r"(\w+)\s*=\s*GlobalKey<ScaffoldState>", code))
    for m in re.finditer(r"(?<![\w.$])Scaffold\(", plain):
        args = arguments(plain, m.end() - 1)
        if "appBar" not in args:
            continue
        line = code.count("\n", 0, m.start()) + 1
        if UNSUPPORTED & args.keys():
            notes.append(f"{line}: {sorted(UNSUPPORTED & args.keys())} not supported, left as is")
            continue
        edits.append((m.start(), m.start(), "Glass"))
        if "key" in args and re.match(r"key\s*:\s*(\w+)", code[args["key"]:])[1] in global_keys:
            edits.append((args["key"], args["key"] + 3, "scaffoldKey"))
    done = sum(e[2] == "Glass" for e in edits)
    for a, b, text in sorted(edits, reverse=True):
        code = code[:a] + text + code[b:]
    return code, done, notes


def add_import(path: Path, code: str) -> str:
    if IMPORT in code:
        return code
    package = [m for m in re.finditer(r"^import 'package:[^;]*;\n", code, re.M)]
    after = [m for m in package if m[0].split(" show ")[0] < IMPORT]
    if after:
        at = after[-1].end()
    elif package:
        at = package[0].start()
    else:
        first = re.search(r"^import ", code, re.M)
        at = first.start() if first else 0
    return code[:at] + IMPORT + "\n" + code[at:]


def write(path: Path, code: str) -> None:
    """Keeps the file's own line ending (some screens are CRLF)."""
    ending = "\r\n" if b"\r\n" in path.read_bytes() else "\n"
    path.write_text(code, encoding="utf-8", newline=ending)


def main(argv: list[str]) -> int:
    check = "--check" in argv
    only = [Path(p).resolve() for p in argv[argv.index("--only") + 1:]] if "--only" in argv else None
    total, libraries = 0, set()
    # An app on material_ui carries its own GlassScaffold (its Scaffold is another class).
    lib = Path(argv[0]).resolve()
    own = next((f for f in lib.rglob("glass_scaffold.dart") if "class GlassScaffold" in f.read_text(encoding="utf-8")), None)
    if own:
        name = re.search(r"^name:\s*(\S+)", (lib.parent / "pubspec.yaml").read_text(encoding="utf-8"), re.M)[1]
        global IMPORT
        IMPORT = f"import 'package:{name}/{own.relative_to(lib)}';"
    for f in sorted(Path(argv[0]).rglob("*.dart")):
        if only is not None and f.resolve() not in only:
            continue
        if own and f.resolve() == own:
            continue
        code = f.read_text(encoding="utf-8")
        new, n, notes = convert(code)
        for note in notes:
            print(f"!  {f}:{note}")
        if not n:
            continue
        total += n
        if check:
            print(f"-- {f}: {n}")
            continue
        part = re.search(r"^part of '([^']+)';", code, re.M)
        if part:
            libraries.add((f.parent / part[1]).resolve())
        else:
            new = add_import(f, new)
        write(f, new)
    for lib in libraries:
        write(lib, add_import(lib, lib.read_text(encoding="utf-8")))
    print(f"{total} {'to convert' if check else 'converted'}")
    return 1 if check and total else 0


def demo() -> None:
    src = "final _k = GlobalKey<ScaffoldState>();\nf() => Scaffold(key: _k, body: g(appBar: 1), appBar: AppBar(title: Text(')')));\nh() => Scaffold(body: Scaffold(appBar: x));\n// Scaffold(appBar: y)\n"
    out, n, _ = convert(src)
    assert n == 2 and "GlassScaffold(scaffoldKey: _k" in out and "h() => Scaffold(body: GlassScaffold(appBar" in out, out
    assert "// Scaffold(appBar: y)" in out and convert(out)[1] == 0


if __name__ == "__main__":
    demo()
    sys.exit(main(sys.argv[1:]))
