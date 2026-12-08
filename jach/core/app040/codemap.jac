"""Run by the app Jac (0.40 and later), not by the harness: the compiler's view of an app, for the Map of JACH.md.

  jac run codemap.jac <project dir> <out.json>

Writes {"files": {path: [symbol]}, "uses": {name: [{"file", "line", "in"}]}}: each file's top-level declarations
(kind, signature, description, line) and, for each, where other code uses it and inside which declaration.
Paths are relative to the project. It uses the compiler's CodeIntelligence, what `jac code` runs on."""
import sys;
import json;
import from pathlib { Path }
import from jaclang.compiler.tools.code_intel { CodeIntelligence }

glob SKIP: list[str] = ["node_modules", "__pycache__", "build", "dist"];

"""CodeIntelligence that skips hidden folders only inside the project. Its own `_discover` also skips a project
whose path has a hidden folder above it, as every run worktree has (.jach/worktrees, .claude/worktrees)."""
obj ProjectCode(CodeIntelligence) {
    def _discover -> list[str] {
        base = Path(self._root_real);
        out: list[str] = [];
        for p in sorted(base.rglob("*.jac")) {
            parts = p.relative_to(base).parts;
            if any([x.startswith(".") or x in SKIP for x in parts]) { continue; }
            if p.name.endswith(".impl.jac") or ".impl/" in str(p) { continue; }
            out.append(str(p));
        }
        return out;
    }
}

"""A path relative to the project."""
def rel_to(proj: str, path: str) -> str {
    real = str(Path(path).resolve());
    return str(Path(real).relative_to(proj)) if real.startswith(proj + "/") else path;
}

"""The declaration of `decls` that line `line` falls in: the last one that starts at or above it."""
def inside(decls: list[dict[str, any]], line: int) -> str {
    best = "";
    top = 0;
    for d in decls {
        if d["line"] <= line and d["line"] >= top { best = d["name"]; top = d["line"]; }
    }
    return best;
}

with entry {
    proj = str(Path(sys.argv[1]).resolve());
    ci = ProjectCode(proj_dir=proj);
    ci.load();
    files: dict[str, list[dict[str, any]]] = {};
    for s in ci.symbols() {
        files.setdefault(rel_to(proj, s.file), []).append({"name": s.name, "kind": s.kind, "signature": s.signature, "doc": s.doc, "line": s.line});
    }
    uses: dict[str, list[dict[str, any]]] = {};
    seen: set[str] = set();
    for f in files {
        for d in files[f] {
            if d["name"] in seen { continue; }
            seen.add(d["name"]);
            found: list[dict[str, any]] = [];
            for r in ci.references(d["name"]) {
                if r.role == "def" { continue; }
                rf = rel_to(proj, r.file);
                found.append({"file": rf, "line": r.line, "in": inside(files.get(rf, []), r.line)});
            }
            if found { uses[d["name"]] = found; }
        }
    }
    with open(sys.argv[2], "w") as out { json.dump({"files": files, "uses": uses}, out, indent=1); }
}
