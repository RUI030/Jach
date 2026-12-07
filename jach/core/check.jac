"""Compiler access (decision 0011: all compiler calls go through this module)."""
import re;
import os;
import keyword;
import shutil;
import tempfile;
import subprocess;

"""How to fix errors whose compiler message does not say (decision 0006, error note)."""
glob ERROR_NOTES: dict = {
    "E1032": "the value has no known type. Give its variable a type, like `has items: list[Item] = [];`, and import `Item`."
};

glob HARD_WARNINGS = ["W1100", "W1101", "W1102"];

"""The installed Jac version, read from `jac --version` at run time."""
def jac_version -> str {
    words = subprocess.run(["jac", "--version"], capture_output=True, text=True).stdout.split();
    return words[1] if len(words) > 1 else "unknown";
}

glob RESERVED: list = [];

"""Words the installed compiler will not take as a name, found by compiling one parameter per candidate word
and keeping the words whose line has an error. `candidates` are words from the installed guides; Python's keywords are added."""
def reserved_words(candidates: list[str]) -> list[str] {
    if RESERVED { return RESERVED; }
    words = sorted(set([w for w in (candidates + keyword.kwlist) if re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*", w)]));
    probe_dir = tempfile.mkdtemp(prefix="jach-words-");
    # One declaration per line, blank lines between, so each error points at one word.
    src = "\n\n".join([f"def probe_{i}({w}: int) -> int {{ return 0; }}" for (i, w) in enumerate(words)]) + "\n";
    with open(os.path.join(probe_dir, "probe.jac"), "w") as f { f.write(src); }
    env = dict(os.environ);
    env["NO_COLOR"] = "1";
    out = subprocess.run(["jac", "check", "probe.jac"], cwd=probe_dir, capture_output=True, text=True, timeout=300, env=env);
    # Errors only: every probe line also warns that its parameter is unused.
    bad_lines = set([int(m.group(1)) for m in re.finditer(r"error\[E\d+\][^\n]*\n\s*--> probe\.jac:(\d+):", out.stdout + out.stderr)]);
    shutil.rmtree(probe_dir, ignore_errors=True);
    RESERVED.extend([w for (i, w) in enumerate(words) if 2 * i + 1 in bad_lines]);
    return RESERVED;
}

"""Run `jac check` on a path inside the project. Returns the diagnostics that count as errors.
A hard warning counts only in `warn_in` when it is given: the scaffold's own files are not the model's to fix."""
def diagnostics(project_dir: str, target: str, warn_in: list[str] | None = None) -> list[dict] {
    env = dict(os.environ);
    env["NO_COLOR"] = "1";
    # One unbuffered stream keeps each diagnostic next to its guide pointer, which jac prints to stdout.
    env["PYTHONUNBUFFERED"] = "1";
    proc = subprocess.run(["jac", "check", target], cwd=project_dir, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=120, env=env);
    out = proc.stdout;
    found: list[dict] = [];
    lines = out.split("\n");
    for (i, line) in enumerate(lines) {
        m = re.search(r"(error|warning)\[([EW]\d+)\]: (.*)", line);
        if not m { continue; }
        level = m.group(1);
        code = m.group(2);
        path = "";
        lno = 0;
        if i + 1 < len(lines) {
            loc = re.search(r"--> (.*?):(\d+):(\d+)", lines[i + 1]);
            if loc {
                path = os.path.relpath(loc.group(1), project_dir) if os.path.isabs(loc.group(1)) else loc.group(1);
                lno = int(loc.group(2));
            }
        }
        if level == "warning" and (code not in HARD_WARNINGS or (warn_in is not None and path not in warn_in)) { continue; }
        # The compiler ends a diagnostic with the guide that explains it: `→ run 'jac guide NAME' for guidance`.
        guide = "";
        for nxt in lines[i + 1:i + 15] {
            if re.search(r"(error|warning)\[[EW]\d+\]", nxt) { break; }
            g = re.search(r"jac guide ([\w./-]+)", nxt);
            if g { guide = g.group(1); break; }
        }
        found.append({"code": code, "message": m.group(3).strip(), "path": path, "line": lno, "guide": guide});
    }
    return found;
}

"""The lines around an error, without line numbers; the reported line starts with `> `, the others with two spaces."""
def excerpt(project_dir: str, path: str, lno: int) -> str {
    full = os.path.join(project_dir, path);
    if not path or not os.path.isfile(full) or lno <= 0 { return ""; }
    src = open(full).read().split("\n");
    lo = max(1, lno - 2);
    hi = min(len(src), lno + 1);
    rows: list[str] = [];
    for n in range(lo, hi + 1) {
        mark = "> " if n == lno else "  ";
        rows.append(mark + src[n - 1]);
    }
    return "\n".join(rows);
}

glob PAIRS: dict = {"}": "{", "]": "[", ")": "("};
glob BLOCK_START: str = r"^\s*(?:\}\s*)?(?:async\s+)?(?:if|elif|else|for|while|try|except|finally|with|match|case|switch|def|can|walker|node|edge|obj|class|enum|impl|test)\b[^\n]*\{\s*$";
glob TOP_DECL: str = r"^(?:async\s+)?(?:def|walker|node|edge|obj|class|enum|impl|glob|test|import|cl\s|sv\s|na\s)\b";

"""The code with strings and comments blanked out (newlines kept), so brackets inside them are not counted.
A one-quote string ends at its line's end at the latest, so an apostrophe in JSX text spoils only that line."""
def code_only(src: str) -> str {
    out: list[str] = [];
    i = 0;
    n = len(src);
    while i < n {
        c = src[i];
        j = i + 1;
        if src.startswith("#*", i) {
            j = src.find("*#", i + 2);
            j = n if j < 0 else j + 2;
        } elif c == "#" {
            j = src.find("\n", i);
            j = n if j < 0 else j;
        } elif src.startswith('"' * 3, i) or src.startswith("'" * 3, i) {
            j = src.find(src[i:i + 3], i + 3);
            j = n if j < 0 else j + 3;
        } elif c == '"' or c == "'" {
            # An f-string may run onto the next line while one of its `{...}` parts is open.
            fstr = i > 0 and src[i - 1] in "fF";
            depth = 0;
            while j < n and (src[j] != c or depth > 0) and (src[j] != "\n" or depth > 0) {
                if fstr and src[j] == "{" { depth += 1; } elif fstr and src[j] == "}" and depth > 0 { depth -= 1; }
                j += 2 if src[j] == "\\" else 1;
            }
            if j < n and src[j] == c { j += 1; }
        } else {
            out.append(c);
            i += 1;
            continue;
        }
        j = min(j, n);
        out.append(re.sub(r"[^\n]", " ", src[i:j]));
        i = j;
    }
    return "".join(out);
}

"""How many of each bracket a piece of code has, outside strings and comments."""
def bracket_counts(text: str) -> dict[str, int] {
    code = code_only(text);
    return {c: code.count(c) for c in "{}[]()"};
}

"""Where a bracket goes wrong in a file: a closer that closes nothing or the wrong opener, an opener still open where the
next top-level declaration starts, or one never closed. Jac reports a missing `}` at the end of the file, which does not
say where it belongs (decided 2026-12-07: 98 of Sol's failed checks were E0002 with no usable place)."""
def bracket_hint(src: str) -> str {
    code = code_only(src).split("\n");
    orig = src.split("\n");
    stack: list[tuple[str, int]] = [];
    for (k, ln) in enumerate(code) {
        # A line indented no deeper than an open `{` block's own line, and not closing it, is where its `}` is missing:
        # models drop the closers at the end of nested blocks (Sol's MoneyTrack T08 lost 5 that way).
        body = ln.strip();
        # Only blocks whose line starts a statement (`if x {`, `for ...`, `def ...`), not a JSX `{` expression or the
        # `{` at the end of a condition continued from the line before.
        if body and stack and stack[-1][0] == "{" and not body.startswith(("}", ")", "]")) and re.match(BLOCK_START, code[stack[-1][1]]) {
            at = stack[-1][1];
            if len(ln) - len(ln.lstrip()) <= len(code[at]) - len(code[at].lstrip()) {
                return f"line {k + 1} (`{orig[k].strip()[:90]}`) is indented like line {at + 1} (`{orig[at].strip()[:90]}`), but that block is not closed yet: a `}` is probably missing just before line {k + 1}.";
            }
        }
        if stack and re.match(TOP_DECL, ln) {
            opened = "; ".join([f"line {at + 1} `{orig[at].strip()[:80]}`" for (ch, at) in stack[-4:]]);
            return f"line {k + 1} starts a new declaration (`{orig[k].strip()[:90]}`) while {len(stack)} bracket(s) are still open: {opened}. Close the one that ends too early before line {k + 1}.";
        }
        for c in ln {
            if c in "{[(" {
                stack.append((c, k));
            } elif c in PAIRS {
                if stack and stack[-1][0] == PAIRS[c] {
                    stack.pop();
                } elif stack {
                    (ch, at) = stack[-1];
                    return f"line {k + 1} closes with `{c}` (`{orig[k].strip()[:90]}`) but the innermost open bracket is the `{ch}` of line {at + 1} (`{orig[at].strip()[:90]}`).";
                } else {
                    return f"line {k + 1} has a `{c}` that closes nothing (`{orig[k].strip()[:90]}`).";
                }
            }
        }
    }
    if stack {
        opened = "; ".join([f"line {at + 1} `{orig[at].strip()[:80]}`" for (ch, at) in stack[-4:]]);
        return f"{len(stack)} bracket(s) are never closed: {opened}.";
    }
    return "";
}

"""First error only, as text for the model plus a record for the log."""
def first_error(project_dir: str, target: str, warn_in: list[str] | None = None) -> dict {
    found = diagnostics(project_dir, target, warn_in);
    if not found { return {"clean": True, "text": "check: clean", "code": "", "message": ""}; }
    e = found[0];
    text = f"check failed: {e['code']} {e['message']}\nin {e['path']}:\n" + excerpt(project_dir, e["path"], e["line"]);
    if e["code"] in ERROR_NOTES { text = text.strip() + "\nnote: " + ERROR_NOTES[e["code"]]; }
    if e["code"] == "E0001" and "Expected 'in', got ','" in e["message"] { text = text.strip() + "\nnote: Jac unpacks loop variables in parentheses: `for (i, item) in enumerate(items) {`."; }
    full = os.path.join(project_dir, e["path"]);
    if e["code"] == "E0002" and re.search(r"(Missing|Unexpected) '[\]})]'", e["message"]) and os.path.isfile(full) {
        hint = bracket_hint(open(full).read());
        if hint { text = text.strip() + "\nwhere: " + hint; }
    }
    if e["guide"] { text = text.strip() + f"\nThe guide `{e['guide']}` explains this; read it with guide(topic=\"{e['guide']}\")."; }
    return {"clean": False, "text": text.strip(), "code": e["code"], "message": e["message"][:120]};
}

"""Names imported per module in one file, the module as written (`.server` keeps its dot): {module: [names]} (text scan; to be replaced by the AST walk)."""
def imports_of(path: str) -> dict {
    found: dict = {};
    for m in re.finditer(r"import\s+from\s+([\w.]+)\s*\{([^}]*)\}", open(path).read()) {
        names = [n.strip().split(" as ")[0].strip() for n in m.group(2).split(",") if n.strip()];
        found.setdefault(m.group(1), []).extend(names);
    }
    return found;
}

"""The entry file named in jac.toml (`entry-point`); main.jac if the project does not say."""
def entry_of(project_dir: str) -> str {
    path = os.path.join(project_dir, "jac.toml");
    if os.path.isfile(path) {
        m = re.search(r'^\s*entry-point\s*=\s*"([^"]+)"', open(path).read(), re.M);
        # jac 0.40 writes the module name (`entry-point = "main"`); older versions wrote the file name.
        if m { return m.group(1) if m.group(1).endswith(".jac") else m.group(1).replace(".", "/") + ".jac"; }
    }
    return "main.jac";
}

"""Project files, relative paths, skipping build output and hidden folders."""
def project_files(project_dir: str) -> list[str] {
    found: list[str] = [];
    for (base, dirs, files) in os.walk(project_dir) {
        dirs[:] = sorted([d for d in dirs if not d.startswith(".") and d not in ["node_modules", "dist", "build", "__pycache__"]]);
        for f in sorted(files) {
            if not f.startswith(".") { found.append(os.path.relpath(os.path.join(base, f), project_dir)); }
        }
    }
    return found;
}

"""What a Jac file declares at top level, with the description written above each declaration
(text scan; to be replaced by the AST walk). First line: the file's own description."""
def outline(path: str) -> str {
    src = open(path).read();
    head = re.match(r'\s*"""(.*?)"""', src, re.S);
    lines: list[str] = [(head.group(1).strip().split("\n")[0] if head else "(no description)") + f"  ({src.count(chr(10)) + 1} lines)"];
    pat = r'^(?:"""((?:(?!""").)*)"""[ \t]*\n)?((?:async\s+)?(?:def|walker|node|edge|obj|enum|glob)(?::pub|:priv|:protect)?\s+\w+[^{;=\n]*)';
    for m in re.finditer(pat, src, re.S | re.M) {
        doc = m.group(1).strip().split("\n")[0] if m.group(1) else "(no description)";
        pos: int = m.start(2);
        lines.append(f"    line {src.count(chr(10), 0, pos) + 1}: {m.group(2).strip()}  : {doc}");
    }
    return "\n".join(lines);
}

"""Description rule (decision 0016): every top-level declaration in the given files says what it does, without an input/output list."""
def descriptions(project_dir: str, files: list[str]) -> dict {
    # Decorators (`@restspec(...)`) sit between the description and the declaration: Jac refuses a docstring after them
    # (Opus's WebSocket walker stalled LiveBoard's plan on this, 2026-12-07).
    pat = r'^(?:"""((?:(?!""").)*)"""[ \t]*\n)?(?:[ \t]*@[^\n]*\n)*((?:async\s+)?(?:def|walker):pub\s+(\w+)[^{;=\n]*)';
    for rel in files {
        if not rel.endswith(".jac") or not os.path.isfile(os.path.join(project_dir, rel)) { continue; }
        src = open(os.path.join(project_dir, rel)).read();
        problem = "";
        for m in re.finditer(pat, src, re.S | re.M) {
            if problem { break; }
            doc = (m.group(1) or "").strip();
            sig = m.group(2).strip();
            if "JsxElement" in sig { continue; }
            if not doc { problem = f"`{sig}` in {rel} has no description"; }
            elif re.search(r"\b(Args|Returns|Parameters|Params)\s*:", doc) { problem = f"the description of `{sig}` in {rel} lists inputs or outputs; remove them"; }
            elif re.sub(r"[\W_]", "", doc).lower() == re.sub(r"[\W_]", "", m.group(3)).lower() { problem = f"the description of `{sig}` in {rel} only repeats its name"; }
        }
        if problem {
            text = f"check failed: DESCRIPTION {problem}.\n" + 'Put one sentence above it (above its decorators, if it has any) saying what it does, like:\n"""Store a new task and return it."""';
            return {"clean": False, "text": text, "code": "DESCRIPTION", "message": problem[:120]};
        }
    }
    return {"clean": True, "text": "", "code": "", "message": ""};
}

"""The project's own Jac files: every Jac file except those `jac create` made (listed in `.jach-scaffold` when the run starts).
The description rule and hard warnings apply to these; the scaffold's files are not the model's code."""
def own_files(project_dir: str) -> list[str] {
    listed = os.path.join(project_dir, ".jach-scaffold");
    scaffold = open(listed).read().split("\n") if os.path.isfile(listed) else [];
    return [f for f in project_files(project_dir) if f.endswith(".jac") and f not in scaffold];
}

"""Wiring rule (compiler probe section 5): an endpoint the client imports must be named in the entry file's import list.
Reports every missing name at once, with the full import line to write for each module."""
def wiring(project_dir: str, entry_file: str = "") -> dict {
    if not entry_file { entry_file = entry_of(project_dir); }
    # The entry sits at the project root, so `.server` and `server` name the same module there.
    entry_imports = {k.lstrip("."): v for (k, v) in imports_of(os.path.join(project_dir, entry_file)).items()};
    missing: dict = {};
    # Every own file, in subfolders too: routed pages live in pages/.
    for fname in [f for f in own_files(project_dir) if f != entry_file and not f.endswith(".test.jac")] {
        for (raw, names) in imports_of(os.path.join(project_dir, fname)).items() {
            mod_file = module_file(project_dir, fname, raw);
            if not mod_file { continue; }
            # The entry names the module from the project root.
            mod = os.path.relpath(mod_file, project_dir)[:-4].replace(os.sep, ".");
            src = open(mod_file).read();
            for name in names {
                # A client component (returns JsxElement) is not a server endpoint and needs no entry import.
                decl = re.search(r"(def|walker):(?:pub|protect|priv)\s+" + re.escape(name) + r"\b[^{;]*", src);
                is_endpoint = decl is not None and "JsxElement" not in decl.group(0);
                if is_endpoint and name not in entry_imports.get(mod, []) and name not in missing.get(mod, []) {
                    missing.setdefault(mod, []).append(name);
                }
            }
        }
    }
    if not missing { return {"clean": True, "text": "", "code": "", "message": "", "fix": ""}; }
    fixes = [f"import from {mod} {{ {', '.join(entry_imports.get(mod, []) + names)} }}" for (mod, names) in missing.items()];
    listed = ", ".join([f"`{n}`" for names in missing.values() for n in names]);
    fix = "\n".join(fixes);
    text = f"check failed: WIRING {entry_file} needs:\n{fix}";
    return {"clean": False, "text": text, "code": "WIRING", "message": f"{entry_file} does not import {listed}", "fix": fix};
}

"""Every top-level name the project's Jac files declare, with the file that declares it (text scan)."""
def declared_names(project_dir: str) -> dict {
    found: dict = {};
    pat = r"^(?:async\s+)?(?:def|walker|node|edge|obj|enum|glob)(?::pub|:priv|:protect)?\s+(\w+)";
    for rel in project_files(project_dir) {
        if not rel.endswith(".jac") or rel.endswith(".impl.jac") or rel.endswith(".test.jac") { continue; }
        for m in re.finditer(pat, open(os.path.join(project_dir, rel)).read(), re.M) {
            found.setdefault(m.group(1), rel);
        }
    }
    return found;
}

"""Functions among `names` that are declared without a body (`def f(...) -> T;`) and have no `impl f` anywhere.
A walker counts as without a body while one of its abilities is declared without one (`can collect with Post entry;`)."""
def missing_bodies(project_dir: str, names: list[str]) -> list[str] {
    bare: list[str] = [];
    impls: list[str] = [];
    for rel in project_files(project_dir) {
        if not rel.endswith(".jac") { continue; }
        src = open(os.path.join(project_dir, rel)).read();
        bare += [m.group(1) for m in re.finditer(r"^(?:async\s+)?def(?::pub|:priv|:protect)?\s+(\w+)[^{;]*;", src, re.M)];
        impls += [m.group(1) for m in re.finditer(r"^\s*impl\s+(\w+)", src, re.M)];
        for w in re.finditer(r"^(?:async\s+)?walker(?::pub|:priv|:protect)?\s+(\w+)[^{]*\{(.*?)^\}", src, re.M | re.S) {
            if re.search(r"^\s*(?:async\s+)?can\s+\w+\s+with\s[^{;]*;", w.group(2), re.M) { bare.append(w.group(1)); }
        }
    }
    return [n for n in names if n in bare and n not in impls];
}

"""The `test "name" { ... }` blocks in the project's own Jac files: name, file, and the block's text (text scan)."""
def test_blocks(project_dir: str) -> list[dict] {
    found: list[dict] = [];
    for rel in own_files(project_dir) {
        src = open(os.path.join(project_dir, rel)).read();
        for m in re.finditer(r'^test\s+"([^"]+)"\s*\{(.*?)^\}', src, re.M | re.S) {
            found.append({"name": m.group(1), "file": rel, "body": m.group(2)});
        }
    }
    return found;
}

"""Whether a Jac file runs on the server: it has no JSX and no npm import (a string-path import such as `import from "react"`)."""
def server_side(src: str) -> bool {
    return not re.search(r'import\s+from\s+"|-> *Jsx|<[A-Za-z][^>]*/?>', src);
}

"""Every function `jac test` can test, with or without a body: in a server-side file, each top-level `def` (any access) and each walker.
Tests are written for these, and a task that implements one is proven by its tests."""
def endpoint_names(project_dir: str) -> list[str] {
    names: list[str] = [];
    for rel in own_files(project_dir) {
        if rel.endswith(".test.jac") { continue; }
        src = open(os.path.join(project_dir, rel)).read();
        if not server_side(src) { continue; }
        names += [m.group(1) for m in re.finditer(r"^(?:async\s+)?(?:def|walker)(?::pub|:priv|:protect)?\s+(\w+)", src, re.M) if m.group(1) not in names];
    }
    return names;
}

"""The file a module name in an import points to, from the importing file: `server`, `.server` (same folder) or `..server` (one up); empty if it is not a project file."""
def module_file(project_dir: str, from_file: str, mod: str) -> str {
    dots = len(mod) - len(mod.lstrip("."));
    base = project_dir if dots == 0 else os.path.join(project_dir, os.path.dirname(from_file), *([".."] * (dots - 1)));
    path = os.path.normpath(os.path.join(base, mod.lstrip(".").replace(".", "/") + ".jac"));
    return path if os.path.isfile(path) and path.startswith(os.path.realpath(project_dir)) else "";
}

"""The testable functions (see endpoint_names) still declared without a body. The Tests phase writes tests for these."""
def open_endpoints(project_dir: str) -> list[str] {
    return missing_bodies(project_dir, endpoint_names(project_dir));
}

"""Whether the installed compiler rejects a function declared without a body (jac 0.40: E2087)."""
def probe_rejects_declaration -> bool {
    d = tempfile.mkdtemp(prefix="jach-probe-");
    try {
        with open(os.path.join(d, "probe.jac"), "w") as f { f.write("def later(x: int) -> int;\n"); }
        p = subprocess.run(["jac", "check", "probe.jac"], cwd=d, capture_output=True, text=True, timeout=120);
        return "E2087" in p.stdout + p.stderr;
    } finally { shutil.rmtree(d, ignore_errors=True); }
}

"""Server conventions a passing app can still break (found by reviewing finished rebuilds, 2026-12-07). Returns the first
problem in the same shape as the other checks. Each rule names the guide that explains it.
- A login-only endpoint (def:protect / walker:protect) that takes the caller's identity as a parameter: the server already
  knows the caller, and a client can send anyone's name.
- An endpoint that returns a node, a list of nodes, or an obj holding nodes: the page gets every field of the node,
  private ones included. Return a view obj with only the fields the page needs.
- The scaffold's demo endpoint `ping` still in the app."""
def conventions(project_dir: str, files: list[str]) -> dict {
    ok = {"clean": True, "text": "", "code": "", "message": "", "fix": ""};
    srcs: dict = {};
    for rel in files {
        if rel.endswith(".jac") and not rel.endswith(".test.jac") and not rel.startswith("components/ui/") {
            srcs[rel] = open(os.path.join(project_dir, rel)).read();
        }
    }
    nodes: list[str] = [];
    holders: dict = {};
    for src in srcs.values() {
        nodes += re.findall(r"^\s*node\s+(\w+)", src, re.M);
    }
    for src in srcs.values() {
        for m in re.finditer(r"^\s*obj\s+(\w+)[^{]*\{(.*?)^\}", src, re.M | re.S) {
            held = [n for n in nodes if re.search(r"has\s+\w+\s*:\s*[^;=]*\b" + n + r"\b", m.group(2))];
            if held { holders[m.group(1)] = held[0]; }
        }
    }
    who = r"\b(username|user_name|user_id|userid|owner|current_user|me)\s*:";
    for (rel, src) in srcs.items() {
        for m in re.finditer(r"^\s*(?:async\s+)?(def|walker):(pub|protect)\s+(\w+)\s*(\([^)]*\))?\s*(?:->\s*([^{;]+))?", src, re.M) {
            tag = m.group(2);
            name = m.group(3);
            params = m.group(4) or "";
            ret = (m.group(5) or "").strip();
            line = src[:m.start()].count("\n") + 1;
            if "JsxElement" in ret or "JsxPage" in ret or "JsxLayout" in ret { continue; }
            if name == "ping" and "str" in ret {
                return {"clean": False, "code": "CONVENTION", "message": f"the scaffold's demo endpoint `ping` is still in {rel}",
                        "text": f"check failed: CONVENTION {rel}:{line} `ping` is the scaffold's demo endpoint. Remove it, its import in the entry file and the demo page that calls it.", "fix": ""};
            }
            # A profile endpoint is the one place a name may come in: it stores the display name on the caller's own root.
            if tag == "protect" and re.search(who, params) and "profile" not in name.lower() {
                return {"clean": False, "code": "CONVENTION", "message": f"`{name}` takes the caller's identity from the client",
                        "text": f"check failed: CONVENTION {rel}:{line} `{name}` is login-only but takes the user's name as a parameter, so a client can act as anyone. The server already runs it as the logged-in user on their own root; identity is which root the endpoint sees (`jac guide jac-sv-auth`). Keep the user's name in a profile node on their own root, saved once by an endpoint such as `def:protect save_profile(username: str)` right after sign-up, and read it from there (`jac guide jac-sv-multi-user`, per-user metadata).", "fix": ""};
            }
            bad = [n for n in nodes if re.search(r"\b" + n + r"\b", ret)];
            via = [h for h in holders if re.search(r"\b" + h + r"\b", ret)];
            if bad or via {
                what = f"the node `{bad[0]}`" if bad else f"`{via[0]}`, which holds the node `{holders[via[0]]}`";
                return {"clean": False, "code": "CONVENTION", "message": f"`{name}` returns {what}",
                        "text": f"check failed: CONVENTION {rel}:{line} the endpoint `{name}` returns {what}. A node sends every field to the browser, private ones included. Return a view obj with only the fields the page needs (see `jac guide jac-sv-persistence`, view models).", "fix": ""};
            }
        }
    }
    return ok;
}

"""Parameters and variables named with a JavaScript reserved word. Code can be placed in the browser and compiled to
JavaScript, where a name such as `new` passes jac check and then breaks the client build (found in a CodeRoom build)."""
def js_names(project_dir: str, files: list[str]) -> dict {
    srcs: dict = {};
    for rel in files {
        if rel.endswith(".jac") and not rel.startswith("components/ui/") { srcs[rel] = open(os.path.join(project_dir, rel)).read(); }
    }
    js_words = "new|delete|function|var|let|const|this|typeof|instanceof|void|switch|case|default|catch|finally|throw|debugger|export|extends|super|arguments|eval|package|private|protected|public|static|interface|implements|yield|await";
    for (rel, src) in srcs.items() {
        for m in re.finditer(r"^\s*(?:async\s+)?(?:def|can)\b[^(\n]*\(([^)]*)\)", src, re.M) {
            bad = re.search(r"(?:^|,)\s*(" + js_words + r")\s*:", m.group(1));
            if bad {
                line = src[:m.start()].count("\n") + 1;
                return {"clean": False, "code": "JS-NAME", "message": f"`{bad.group(1)}` is a JavaScript reserved word ({rel}:{line})",
                        "text": f"check failed: JS-NAME {rel}:{line} a parameter is named `{bad.group(1)}`, a reserved word in JavaScript. Code can be placed in the browser and compiled to JavaScript, where this breaks the client build. Rename it.", "fix": ""};
            }
        }
        for m in re.finditer(r"^\s*(" + js_words + r")\s*(?::[^=]+)?=[^=]", src, re.M) {
            line = src[:m.start()].count("\n") + 1;
            return {"clean": False, "code": "JS-NAME", "message": f"`{m.group(1)}` is a JavaScript reserved word ({rel}:{line})",
                    "text": f"check failed: JS-NAME {rel}:{line} a variable is named `{m.group(1)}`, a reserved word in JavaScript. Code can be placed in the browser and compiled to JavaScript, where this breaks the client build. Rename it.", "fix": ""};
        }
    }
    return {"clean": True, "text": "", "code": "", "message": "", "fix": ""};
}
