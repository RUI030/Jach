"""JACH.md: the project's overview, at the project's home, for every model session that enters the project.

  # <title>           what the app is for, and each change request since
  ## Notes            written by people and models; the harness never rewrites it
  ## Status           written by the harness: the task list and the runs that reached main
  ## Map              written by the harness: each Jac file with what it declares, the tests, the installed components

The harness keeps Notes and puts the file at the head of each session's card, so a model that enters a half-built project,
or one that changes a finished app, starts from what is there. When it is rewritten is JACH_BRIEF_REFRESH:

  commit     (default) when the code has a new commit since the file was written; edits not yet committed wait
  milestone  only when a run ends (and when the project has no JACH.md yet)
  session    before every session

The Map is built by the Jac compiler (app040/codemap.jac, run by the app Jac): each declaration's signature and description,
and where other code uses it. It is stamped with the commit it was built from and reused while the code is that commit.
Without a Jac 0.40 the Map falls back to a text outline (check.outline)."""
import os;
import re;
import json;
import hashlib;
import subprocess;
import tempfile;
import from pathlib { Path }
import from check { own_files, outline, test_blocks, entry_of, missing_bodies, endpoint_names, project_files }

glob FILE = "JACH.md";
glob NOTES_HINT = "(Decisions and conventions a later session must keep, one line each. The harness never rewrites this section.)";
glob MAP_CHARS = 12000;  # beyond this, the rest of the files are listed by name only
glob REFRESH = os.environ.get("JACH_BRIEF_REFRESH", "commit");
glob TOOL: str = str(Path(str(__file__)).resolve().parent / "app040" / "codemap.jac");
glob STAMP = "Built by the Jac compiler from ";

"""The Notes section of an existing JACH.md, without its heading; the hint when there is none."""
def notes_of(project_dir: str) -> str {
    path = os.path.join(project_dir, FILE);
    if not os.path.isfile(path) { return NOTES_HINT; }
    text = open(path).read();
    # The section runs from its heading to the next `## ` heading or the end.
    start = text.find("## Notes\n");
    if start < 0 { return NOTES_HINT; }
    body = text[start + len("## Notes\n"):];
    nxt = body.find("\n## ");
    body = (body[:nxt] if nxt >= 0 else body).strip();
    return body or NOTES_HINT;
}

"""git in the project, or None when the project is not a git repository of its own (a run under runs/)."""
def git_out(project_dir: str, args: list[str]) -> str | None {
    try {
        top = subprocess.run(["git", "-C", project_dir, "rev-parse", "--show-toplevel"], capture_output=True, text=True, timeout=30);
        if top.returncode != 0 or os.path.realpath(top.stdout.strip()) != os.path.realpath(project_dir) { return None; }
        return subprocess.run(["git", "-C", project_dir] + args, capture_output=True, text=True, timeout=30).stdout.strip();
    } except Exception { return None; }
}

"""Which version of the code the project is at: `commit <hash>` for the last commit that changed the code
(JACH.md and .jach/ are not code), with `+<hash of the files>` when the code has edits not committed yet;
`files <hash>` outside git. `committed` leaves the edits out."""
def code_key(project_dir: str, committed: bool = False) -> str {
    code: list[str] = [".", ":(exclude)JACH.md", ":(exclude).jach", ":(exclude).jach-*"];
    head = git_out(project_dir, ["log", "-1", "--format=%h", "--"] + code);
    files = [f for f in project_files(project_dir) if f.endswith(".jac")];
    digest = hashlib.sha1();
    for f in sorted(files) {
        digest.update(f.encode());
        try { digest.update(open(os.path.join(project_dir, f), "rb").read()); } except Exception { }
    }
    if head is None { return "files " + digest.hexdigest()[:12]; }
    if committed or not git_out(project_dir, ["status", "--porcelain", "--"] + code) { return "commit " + head; }
    return f"commit {head}+{digest.hexdigest()[:8]}";
}

"""A signature as the compiler prints it, `( name : str ) -> X`, written as code: `(name: str) -> X`."""
def tidy(sig: str) -> str {
    s = re.sub(r"\s*([()\[\],:*])\s*", r"\1", sig);
    s = s.replace(",", ", ").replace(":", ": ").replace("->", " -> ");
    return re.sub(r"\s+", " ", s).strip();
}

"""The compiler's view of the project (app040/codemap.jac run by the app Jac); None when it cannot run."""
def compiler_view(project_dir: str) -> dict | None {
    tool: str = TOOL;
    if not os.path.isfile(tool) { return None; }
    (fd, out) = tempfile.mkstemp(suffix=".json");
    os.close(fd);
    os.remove(out);
    try {
        subprocess.run(["jac", "run", tool, project_dir, out], capture_output=True, text=True, timeout=300, cwd=tempfile.gettempdir());
        if not os.path.isfile(out) { return None; }
        view = json.load(open(out));
        os.remove(out);
        return view;
    } except Exception { return None; }
}

"""Where a declaration is used, grouped by file: `pages/index.jac (DrawingsPage); tested in server.test.jac`."""
def used_by(name: str, file: str, uses: list[dict]) -> str {
    by_file: dict = {};
    tests: list[str] = [];
    for u in uses {
        f: str = u["file"];
        if f.startswith("components/ui/") { continue; }
        if f.endswith(".test.jac") { if f not in tests { tests.append(f); } continue; }
        inn: str = u.get("in", "") or "top level";
        if inn == name { continue; }
        if f not in by_file { by_file[f] = []; }
        if inn not in by_file[f] { by_file[f].append(inn); }
    }
    parts: list[str] = [(("this file" if f == file else f) + " (" + ", ".join(v) + ")") for (f, v) in by_file.items()];
    if tests { parts.append("tested in " + ", ".join(tests)); }
    return "; ".join(parts);
}

"""Each file as the compiler sees it: each declaration's signature and description, and where it is used."""
def compiler_files(view: dict, files: list[str]) -> list[str] {
    kinds: dict[str, str] = {"ability": "def", "symbol": "glob"};
    out: list[str] = [];
    for rel in files {
        lines: list[str] = [rel + ":"];
        all_files: dict[str, list[dict]] = view["files"];
        all_uses: dict[str, list[dict]] = view["uses"];
        decls: list[dict] = all_files.get(rel, []);
        for d in decls {
            kind: str = kinds.get(str(d["kind"]), str(d["kind"]));
            sig: str = tidy(d.get("signature", ""));
            head = f"  {kind} {d['name']}" + (sig if sig.startswith("(") else (" " + sig if sig else ""));
            doc: str = str(d.get("doc", "") or "").strip().split("\n")[0];
            lines.append(head + (f": {doc}" if doc else ""));
            where = used_by(str(d["name"]), rel, all_uses.get(str(d["name"]), []));
            if where { lines.append("      used in " + where); }
        }
        if len(lines) == 1 { lines.append("  (declares nothing)"); }
        out.append("\n".join(lines));
    }
    return out;
}

"""Each Jac file the project wrote, with what it declares, from the compiler when it can (with where each declaration
is used), else from the text; then the tests and the installed UI components. The first line is its stamp."""
def project_map(project_dir: str, key: str = "") -> str {
    entry = entry_of(project_dir);
    files = [f for f in own_files(project_dir) if not f.startswith("components/ui/") and not f.endswith(".test.jac")];
    # The entry first, then the rest by path.
    files = [f for f in files if f == entry] + [f for f in files if f != entry];
    view = compiler_view(project_dir);
    blocks: list[str] = compiler_files(view, files) if view else [f"{rel}: " + outline(os.path.join(project_dir, rel)) for rel in files];
    stamp = (STAMP + (key or code_key(project_dir)) + ".") if view else "Built from the text of the files (no Jac 0.40 to compile them).";
    bare = missing_bodies(project_dir, endpoint_names(project_dir));
    out = f"{stamp}\nEntry: {entry}. Files the app wrote, each with what it declares" + (" and where each is used" if view else "") + ":\n";
    rest: list[str] = [];
    for (i, b) in enumerate(blocks) {
        if len(out) > MAP_CHARS { rest.append(files[i]); continue; }
        out += "\n" + b + "\n";
    }
    if rest { out += "\nAlso: " + ", ".join(rest) + "\n"; }
    if bare { out += "\nDeclared without a body yet: " + ", ".join(bare) + "\n"; }
    tests = test_blocks(project_dir);
    if tests {
        by_file: dict = {};
        for t in tests { by_file[t["file"]] = by_file.get(t["file"], []) + [t["name"]]; }
        out += "\nTests:\n" + "\n".join([f"  {k}: " + "; ".join([f'"{n}"' for n in v]) for (k, v) in by_file.items()]) + "\n";
    }
    ui_dir = os.path.join(project_dir, "components", "ui");
    if os.path.isdir(ui_dir) {
        out += "\nUI components in components/ui: " + ", ".join(sorted([f[:-4] for f in os.listdir(ui_dir) if f.endswith(".jac")])) + "\n";
    }
    return out.strip();
}

"""A section of the existing JACH.md, without its heading; empty when there is none."""
def section_of(project_dir: str, name: str) -> str {
    path = os.path.join(project_dir, FILE);
    if not os.path.isfile(path) { return ""; }
    text = open(path).read();
    start = text.find(f"## {name}\n");
    if start < 0 { return ""; }
    body = text[start + len(f"## {name}\n"):];
    nxt = body.find("\n## ");
    return (body[:nxt] if nxt >= 0 else body).strip();
}

"""The code version the existing Map was built from, from its stamp; empty when there is none."""
def map_key(project_dir: str) -> str {
    first = section_of(project_dir, "Map").split("\n")[0];
    return first[len(STAMP):].rstrip(".") if first.startswith(STAMP) else "";
}

"""The Status section: each task with its state (the first open one marked next), then the runs that reached main."""
def status_text(rows: list[dict], history: str = "", run_id: str = "") -> str {
    out = f"Run {run_id} is working on this project now.\n" if run_id else "";
    if rows {
        nxt = [r["id"] for r in rows if r.get("status") not in ["passed"]];
        out += "Tasks:\n" + "\n".join([f"  {r['id']} {r['title']}: " + ("passed" if r.get("status") == "passed" or r.get("done") else str(r.get("status", "pending")))
            + (" (next)" if nxt and r["id"] == nxt[0] else "") for r in rows]) + "\n";
        left = len(nxt);
        out += (f"{left} task(s) left; finish them before anything new.\n" if left else "Every task has passed.\n");
    } else { out += "No task list yet.\n"; }
    if history.strip() { out += "Runs that reached main:\n" + history.strip() + "\n"; }
    return out.strip();
}

"""Rewrite JACH.md: title and purpose from the spec, Notes kept, Status from `rows`, Map from the files. Returns the text."""
def write_brief(project_dir: str, spec: dict, rows: list[dict], history: str = "", run_id: str = "") -> str {
    # The first goal says what the app is for; each later one is a change request, the newest last.
    earlier: str = str(spec.get("base_goal", ""));
    every: list[str] = earlier.split("\n") + [str(spec.get("goal", ""))];
    goals: list[str] = [g for g in every if g.strip()];
    purpose: str = goals[0] + ("\n\nChange requests, oldest first:\n" + "\n".join(["- " + g for g in goals[1:]]) if len(goals) > 1 else "");
    title: str = str(spec.get("project_title", "") or spec.get("title", "App"));
    # The Map is rebuilt only when the code is at another version than the one it was built from.
    key = code_key(project_dir);
    kept = section_of(project_dir, "Map") if map_key(project_dir) == key else "";
    text = (f"# {title}\n\n{purpose.strip()}\n\n"
        + f"## Notes\n\n{notes_of(project_dir)}\n\n"
        + f"## Status\n\n{status_text(rows, history, run_id)}\n\n"
        + f"## Map\n\n{kept or project_map(project_dir, key)}\n");
    with open(os.path.join(project_dir, FILE), "w") as f { f.write(text); }
    return text;
}

"""Whether JACH.md is due a rewrite before a session (JACH_BRIEF_REFRESH); a run's end always rewrites it."""
def due(project_dir: str) -> bool {
    if not os.path.isfile(os.path.join(project_dir, FILE)) or REFRESH == "session" { return True; }
    if REFRESH == "milestone" { return False; }
    # commit: due once the code has a commit the Map was not built from; edits not committed yet wait for theirs.
    built = map_key(project_dir).split("+")[0];
    return built != code_key(project_dir, committed=True);
}

"""The head of a session's card: JACH.md as it is now, or nothing when the project has none."""
def brief_card(project_dir: str) -> str {
    path = os.path.join(project_dir, FILE);
    if not os.path.isfile(path) { return ""; }
    return ("Project overview (JACH.md at the project's home; the harness keeps Status and Map, and you may add to Notes):\n\n"
        + open(path).read().strip() + "\n\n----------------\n\n");
}
