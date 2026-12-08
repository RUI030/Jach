"""Read the harness's run directories (runs/<id>/) and task specs (jach/tasks/) into the console's records. Nothing here writes."""
import os;
import re;
import json;
import time;
import difflib;
import from .model {
    Phase, TaskRow, SessionRow, RunSummary, ProjectSummary, RunDetail, Decl, FileInfo, ArchBox,
    CallRow, Turn, SessionView, DiffLine, FileView, TestRow, ActionRow, TestsView, SpecRow
}

"""Seconds since the last event after which a run with no console process counts as no longer live."""
glob LIVE_SECONDS = 90;
"""Per-run summaries, kept until the run's events.jsonl or tasks.json changes."""
glob SUMMARY_CACHE: dict[str, any] = {};
"""Run ids whose process the console started and that is still going; set by the launch module."""
glob ALIVE_RUNS: list[str] = [];
"""Run ids whose console-started process has ended; such a run is not live however recent its last event."""
glob ENDED_RUNS: list[str] = [];

"""The repository root: JACH_REPO, or three folders up from this file (jach/console/projects)."""
def repo_root() -> str {
    env_root = os.environ.get("JACH_REPO", "");
    if env_root { return os.path.abspath(env_root); }
    this_dir = os.path.dirname(os.path.abspath(__file__));
    guess = os.path.abspath(os.path.join(this_dir, "..", "..", ".."));
    if os.path.isdir(os.path.join(guess, "runs")) { return guess; }
    return os.path.abspath(os.path.join(os.getcwd(), "..", ".."));
}

"""Where the user's git projects live: JACH_PROJECTS_DIR, else ~/jach-projects."""
def projects_home() -> str {
    return os.path.abspath(os.path.expanduser(os.environ.get("JACH_PROJECTS_DIR", "") or "~/jach-projects"));
}

"""Every git project folder (a folder in the projects home with .jach/spec.json), by name."""
def git_projects() -> list[str] {
    home = projects_home();
    try { names = sorted(os.listdir(home)); } except Exception { return []; }
    return [os.path.join(home, n) for n in names if os.path.isfile(os.path.join(home, n, ".jach", "spec.json"))];
}

"""The git project folder a run belongs to, or an empty string for a run under runs/."""
def project_of_run(run_dir: str) -> str {
    marker = os.sep + os.path.join(".jach", "runs") + os.sep;
    return run_dir.split(marker)[0] if marker in run_dir else "";
}

"""The runs/ folder."""
def runs_dir() -> str {
    return os.path.join(repo_root(), "runs");
}

"""The folder of one run, or an empty string when the id is not a run directly under runs/."""
def run_path(run_id: str) -> str {
    if not re.fullmatch(r"[\w.-]+", run_id) or run_id.startswith(".") { return ""; }
    p = os.path.join(runs_dir(), run_id);
    if os.path.isfile(os.path.join(p, "events.jsonl")) { return p; }
    for g in git_projects() {
        q = os.path.join(g, ".jach", "runs", run_id);
        if os.path.isfile(os.path.join(q, "events.jsonl")) { return q; }
    }
    return "";
}

"""Every event of a run, in order; a half-written last line is skipped."""
def read_events(run_dir: str) -> list[dict[str, any]] {
    out: list[dict[str, any]] = [];
    try {
        with open(os.path.join(run_dir, "events.jsonl")) as f {
            for line in f {
                line = line.strip();
                if not line { continue; }
                try { out.append(json.loads(line)); } except Exception { continue; }
            }
        }
    } except Exception { return out; }
    return out;
}

"""Read a JSON file, or return the fallback when it is missing or broken."""
def read_json(path: str, fallback: any) -> any {
    try { return json.loads(open(path).read()); } except Exception { return fallback; }
}

"""A task spec by id: jach/tasks/<id>.json, or jach/tasks/change/<id without change->.json."""
def spec_file(spec_id: str) -> dict[str, any] {
    base = os.path.join(repo_root(), "jach", "tasks");
    short = spec_id.replace("change-", "", 1);
    cands = [os.path.join(base, spec_id + ".json"), os.path.join(base, "change", short + ".json"),
             os.path.join(base, "user", spec_id + ".json"), os.path.join(base, "user", "change", short + ".json")];
    for g in git_projects() {
        if os.path.basename(g) == spec_id { cands.append(os.path.join(g, ".jach", "spec.json")); }
        cands.append(os.path.join(g, ".jach", "changes", short + ".json"));
    }
    for p in cands {
        if os.path.isfile(p) { return read_json(p, {}); }
    }
    return {};
}

"""The spec a run started with: its spec.json, else the spec its first event names."""
def run_spec(run_dir: str, events: list[dict[str, any]]) -> dict[str, any] {
    s = read_json(os.path.join(run_dir, "spec.json"), {});
    if s { return s; }
    sid = events[0].get("task_spec", "") if events else "";
    return spec_file(sid) if sid else {};
}

def to_task(t: dict[str, any]) -> TaskRow {
    return TaskRow(
        id=str(t.get("id", "")), title=str(t.get("title", "")), goal=str(t.get("goal", "")),
        status=str(t.get("status", "pending")), attempts=int(t.get("attempts", 0) or 0),
        implements=[str(x) for x in t.get("implements", [])], depends_on=[str(x) for x in t.get("depends_on", [])],
        actions=[str(x) for x in t.get("actions", [])], tests=[str(x) for x in t.get("tests", [])], note=str(t.get("note", "") or "")
    );
}

"""The run's task list: tasks.json when present, else the last plan event's list."""
def run_tasks(run_dir: str, events: list[dict[str, any]]) -> list[TaskRow] {
    rows = read_json(os.path.join(run_dir, "tasks.json"), None);
    if rows is None {
        rows = [];
        for e in events { if e.get("type") == "plan" and e.get("tasks") { rows = e["tasks"]; } }
    }
    return [to_task(t) for t in rows if isinstance(t, dict)];
}

"""How far one step got, from its session's outcome."""
def state_of(by_step: dict[str, SessionRow], key: str) -> str {
    if key not in by_step { return "pending"; }
    o = by_step[key].outcome;
    return "done" if o == "passed" else ("current" if o in ["running", "active"] else ("pending" if o == "stopped" else "failed"));
}

"""The timeline of a run: Scaffold, Plan, Tests, Implement, E2E, Done."""
def phases_of(sessions: list[SessionRow], tasks: list[TaskRow], tests: str, e2e_result: str, outcome: str) -> list[Phase] {
    by_step: dict[str, SessionRow] = {};
    for s in sessions { by_step[s.id.split("-")[0]] = s; }
    legacy = "PLAN" not in by_step and "S1" in by_step;
    passed = len([t for t in tasks if t.status == "passed"]);
    impl_state = "pending";
    if legacy { impl_state = state_of(by_step, "S1"); }
    elif tasks and passed == len(tasks) { impl_state = "done"; }
    elif [t for t in tasks if t.status == "stalled"] { impl_state = "failed"; }
    elif [s for s in sessions if s.id[0] == "T" and s.outcome == "running"] { impl_state = "current"; }
    e2e = "pending";
    if tests and "/" in tests {
        parts = tests.split("/");
        e2e = "done" if parts[0] == parts[1] else "failed";
    } elif e2e_result == "passed" { e2e = "done"; }
    elif tests == "none" or outcome == "failed" { e2e = "failed"; }
    plan_meta = f"{len(tasks)} tasks · {by_step['PLAN'].turns} turns" if "PLAN" in by_step else ("no plan step" if legacy else "");
    tests_meta = f"{by_step['TESTS'].turns} turns" if "TESTS" in by_step else "";
    rows = [
        Phase(name="Scaffold", state="done", meta="jac create"),
        Phase(name="Plan", state="skip" if legacy else state_of(by_step, "PLAN"), meta=plan_meta),
        Phase(name="Tests", state="skip" if legacy else state_of(by_step, "TESTS"), meta=tests_meta),
        Phase(name="Implement", state=impl_state, meta=f"{passed}/{len(tasks)} tasks" if tasks else ("1 session" if legacy else "")),
        Phase(name="E2E", state=e2e, meta=f"tests {tests}" if tests else ""),
        Phase(name="Done", state="done" if outcome == "passed" else "pending", meta="delivered" if outcome == "passed" else "")
    ];
    # A live run is at its first step not yet done; a stopped one stopped before it.
    if outcome in ["running", "stopped"] and not [p for p in rows if p.state in ["current", "failed"]] {
        for p in rows { if p.state == "pending" { p.state = "current"; break; } }
    }
    return rows;
}

"""One line saying where the run stands."""
def where_of(phases: list[Phase], tasks: list[TaskRow], outcome: str) -> str {
    if outcome == "passed" { return "Delivered"; }
    for p in phases {
        if p.state == "failed" {
            stuck = [t.id for t in tasks if t.status == "stalled"];
            return f"Stuck at {p.name}" + (f" · {stuck[0]}" if p.name == "Implement" and stuck else "");
        }
        if p.state == "current" { return (f"Running {p.name}" if outcome == "running" else f"Stopped before {p.name}"); }
    }
    return "";
}

"""Summarize one run from its files (cached until they change)."""
def summarize(run_id: str) -> RunSummary | None {
    rd = run_path(run_id);
    if not rd { return None; }
    ev_path = os.path.join(rd, "events.jsonl");
    st = os.stat(ev_path);
    tj = os.path.join(rd, "tasks.json");
    key = f"{st.st_mtime}:{st.st_size}:{os.path.getmtime(tj) if os.path.isfile(tj) else 0}";
    live = run_id in ALIVE_RUNS or (run_id not in ENDED_RUNS and time.time() - st.st_mtime < LIVE_SECONDS);
    hit = SUMMARY_CACHE.get(run_id);
    if hit and hit[0] == key and hit[1].live == live { return hit[1]; }
    events = read_events(rd);
    spec = run_spec(rd, events);
    tasks = run_tasks(rd, events);
    sessions: list[SessionRow] = [];
    seen: dict[str, SessionRow] = {};
    for e in events {
        sid = str(e.get("session", "") or "");
        if not sid { continue; }
        if sid not in seen {
            row = SessionRow(id=sid, task=str(e.get("task", "")), outcome="running" if live else "stopped");
            seen[sid] = row;
            sessions.append(row);
        }
        row = seen[sid];
        if e.get("type") == "step" {
            row.outcome = str(e.get("outcome", ""));
            row.turns = int(e.get("turns", 0) or 0);
            row.failures = int(e.get("failures", 0) or 0);
        } elif e.get("type") == "reply" {
            if e.get("actor") == "teacher" { row.teacher_replies += 1; }
            if row.outcome in ["running", "stopped"] { row.turns += 1; }
        }
    }
    tests = "";
    e2e = "";
    for e in events {
        if e.get("type") == "run" and e.get("step") == "e2e" {
            if "tests" in e { tests = str(e["tests"]); }
            if "e2e" in e { e2e = str(e["e2e"]); }
        }
    }
    finished = bool(tests or e2e);
    full = bool(tests) and "/" in tests and tests.split("/")[0] == tests.split("/")[-1];
    all_passed = bool(tasks) and len([t for t in tasks if t.status != "passed"]) == 0;
    outcome = "running" if live else "stopped";
    if finished {
        outcome = "passed" if ((all_passed and (full or not tests)) or e2e == "passed") else "failed";
    }
    phases = phases_of(sessions, tasks, tests, e2e, outcome);
    is_change = bool(spec.get("base_run", "")) or str(spec.get("id", "")).startswith("change-");
    summary = RunSummary(
        run=run_id, spec=str(spec.get("id", "") or (events[0].get("task_spec", "") if events else "")),
        spec_title=str(spec.get("title", "")), outcome=outcome, tests=tests,
        where=where_of(phases, tasks, outcome), live=live and not finished,
        started=float(events[0]["ts"]) if events else st.st_mtime, ended=float(events[-1]["ts"]) if events else st.st_mtime,
        events=len(events), base_run=str(spec.get("base_run", "") or ""), is_change=is_change,
        tasks=tasks, sessions=sessions, phases=phases
    );
    SUMMARY_CACHE[run_id] = (key, summary);
    return summary;
}

"""Every run id under runs/ (folders that hold an events.jsonl), oldest first."""
def all_run_ids() -> list[str] {
    try { names = sorted(os.listdir(runs_dir())); } except Exception { names = []; }
    out = [n for n in names if not n.startswith(".") and os.path.isfile(os.path.join(runs_dir(), n, "events.jsonl"))];
    for g in git_projects() {
        d = os.path.join(g, ".jach", "runs");
        try { more = os.listdir(d); } except Exception { more = []; }
        out = out + [n for n in more if os.path.isfile(os.path.join(d, n, "events.jsonl"))];
    }
    return sorted(out);
}

"""List every project with its runs (change requests included), the most recently active project first. `stamp` only defeats the client's read cache."""
def:pub list_projects(stamp: int) -> list[ProjectSummary] {
    runs = [r for r in [summarize(i) for i in all_run_ids()] if r is not None];
    by_run: dict[str, RunSummary] = {};
    for r in runs { by_run[r.run] = r; }
    projects: dict[str, ProjectSummary] = {};
    for r in runs {
        pid = r.spec;
        if r.is_change {
            spec = spec_file(r.spec);
            pid = str(spec.get("base", "")) or pid;
            hop = r.base_run;
            while hop in by_run and by_run[hop].is_change { hop = by_run[hop].base_run; }
            if hop in by_run { pid = by_run[hop].spec; }
        }
        if not pid { continue; }
        r.project = pid;
        if pid not in projects {
            spec = spec_file(pid);
            projects[pid] = ProjectSummary(id=pid, title=str(spec.get("title", pid)), level=int(spec.get("level", 0) or 0), difficulty=str(spec.get("difficulty", "")));
        }
        projects[pid].runs.append(r);
    }
    # The user's own projects show up before their first run, and are marked as theirs.
    udir = os.path.join(repo_root(), "jach", "tasks", "user");
    try { unames = sorted(os.listdir(udir)); } except Exception { unames = []; }
    for n in unames {
        if not n.endswith(".json") { continue; }
        spec = read_json(os.path.join(udir, n), {});
        pid = str(spec.get("id", ""));
        if not pid { continue; }
        if pid not in projects {
            projects[pid] = ProjectSummary(id=pid, title=str(spec.get("title", pid)), level=int(spec.get("level", 0) or 0), difficulty=str(spec.get("difficulty", "")));
        }
        projects[pid].mine = True;
        projects[pid].created = float(spec.get("created", 0) or os.path.getmtime(os.path.join(udir, n)));
    }
    # Git projects: a folder each, with the app at its root and .jach/ beside it.
    for g in git_projects() {
        spec = read_json(os.path.join(g, ".jach", "spec.json"), {});
        pid = os.path.basename(g);
        if pid not in projects {
            projects[pid] = ProjectSummary(id=pid, title=str(spec.get("title", pid)), level=int(spec.get("level", 0) or 0));
        }
        projects[pid].mine = True;
        projects[pid].folder = g;
        projects[pid].built = os.path.isfile(os.path.join(g, ".jach", "main.json"));
        projects[pid].created = float(spec.get("created", 0) or os.path.getmtime(os.path.join(g, ".jach", "spec.json")));
    }
    def last_seen(p: ProjectSummary) -> float { return p.runs[-1].ended if p.runs else p.created; }
    return sorted(list(projects.values()), key=last_seen, reverse=True);
}

"""Return one run's summary and the facts the Overview tab shows."""
def:pub get_run(run_id: str, stamp: int) -> RunDetail | None {
    summary = summarize(run_id);
    if summary is None { return None; }
    rd = run_path(run_id);
    events = read_events(rd);
    spec = run_spec(rd, events);
    meta = read_json(os.path.join(rd, "meta.json"), {});
    limits = meta.get("limits", {});
    first = events[0] if events else {};
    review = "";
    if os.path.isfile(os.path.join(rd, "review.md")) { review = open(os.path.join(rd, "review.md")).read()[:20000]; }
    plan_turns: list[str] = [];
    for e in events {
        if e.get("session") == "PLAN" and e.get("type") == "tool" and e.get("tool") in ["add_task", "drop_task", "submit"] {
            args = e.get("args", {}) or {};
            label = f"{e.get('tool')} {args.get('id', '')} {args.get('title', '')}".strip();
            plan_turns.append(f"{e.get('id', '')}|{label}|{e.get('status', '')}");
        }
    }
    req = str(spec.get("goal", "") or first.get("requirement", ""));
    if spec.get("base_goal") { req = "Change: " + req + "\n\nBuilt on: " + str(spec["base_goal"]); }
    return RunDetail(
        summary=summary, requirement=req, jac=str(meta.get("jac", "")), model_server=str(meta.get("model_server", "")),
        limits=(f"{limits.get('failures', '?')} failures · {limits.get('turns', '?')} turns · {limits.get('attempts', '?')} attempts" if limits else ""),
        fold=str(meta.get("fold", "")), settings=json.dumps(first.get("settings", {})), review=review, plan_turns=plan_turns
    );
}

"""Project files, skipping hidden folders and installed packages."""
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

glob DECL_RE = r'^(?:"""((?:(?!""").)*)"""[ \t]*\n)?((?:async\s+)?(def|walker|node|edge|obj|enum|glob)(?::pub|:priv|:protect)?\s+(\w+)[^{;=\n]*)';

"""The top-level declarations of a Jac source, each with the first line of its description."""
def decls_of(src: str) -> list[Decl] {
    out: list[Decl] = [];
    for m in re.finditer(DECL_RE, src, re.S | re.M) {
        doc = m.group(1).strip().split("\n")[0] if m.group(1) else "";
        out.append(Decl(kind=m.group(3), name=m.group(4), sig=m.group(2).strip(), desc=doc));
    }
    return out;
}

"""Which task wrote each declared name (from the tasks' `implements`)."""
def owners(tasks: list[TaskRow]) -> dict[str, str] {
    who: dict[str, str] = {};
    for t in tasks { for n in t.implements { who[n] = t.id; } }
    return who;
}

"""List a run's project files with their descriptions, declarations, owning task and the last session step that changed them."""
def:pub get_files(run_id: str, stamp: int) -> list[FileInfo] {
    rd = run_path(run_id);
    if not rd { return []; }
    pd = os.path.join(rd, "project");
    if not os.path.isdir(pd) { return []; }
    events = read_events(rd);
    who = owners(run_tasks(rd, events));
    scaffold_list = os.path.join(pd, ".jach-scaffold");
    scaffold = set(open(scaffold_list).read().split("\n")) if os.path.isfile(scaffold_list) else set();
    last: dict[str, str] = {};
    for e in events {
        if e.get("type") == "tool" and e.get("tool") in ["write", "edit"] and e.get("status") == "ok" {
            p = str((e.get("args", {}) or {}).get("path", ""));
            if p { last[p] = f"{e.get('session', '')} {e.get('id', '')}".strip(); }
        } elif e.get("type") == "file" and e.get("path") {
            last[str(e["path"])] = f"{e.get('session', '')} admin".strip();
        }
    }
    out: list[FileInfo] = [];
    for rel in project_files(pd) {
        full = os.path.join(pd, rel);
        try { src = open(full).read(); } except Exception { src = ""; }
        decls: list[Decl] = decls_of(src) if rel.endswith(".jac") else [];
        for d in decls { d.owner = who.get(d.name, ""); }
        tally: dict[str, int] = {};
        for d in decls { if d.owner { tally[d.owner] = tally.get(d.owner, 0) + 1; } }
        owner = "TESTS" if rel.endswith(".test.jac") else (max(tally, key=tally.get) if tally else "");
        head = re.match(r'\s*"""(.*?)"""', src, re.S) if rel.endswith(".jac") else None;
        out.append(FileInfo(
            path=rel, lines=src.count("\n") + (1 if src and not src.endswith("\n") else 0),
            desc=head.group(1).strip().split("\n")[0] if head else "", owner=owner,
            scaffold=rel in scaffold or rel.startswith("components/") or rel.startswith("lib/") or rel.startswith("styles/") or rel == "jac.toml",
            last_change=last.get(rel, ""), decls=decls
        ));
    }
    return out;
}

"""Lay a run's app out in four layers: the client files, the entry module, the server modules and the graph's node and edge types."""
def:pub get_architecture(run_id: str, stamp: int) -> list[ArchBox] {
    files = get_files(run_id, stamp);
    pd = os.path.join(run_path(run_id), "project");
    boxes: list[ArchBox] = [];
    graph_types: list[Decl] = [];
    for f in files {
        if not f.path.endswith(".jac") or f.scaffold { continue; }
        src = open(os.path.join(pd, f.path)).read();
        stem = f.path[:-4];
        imports: list[str] = [];
        for m in re.finditer(r"import\s+from\s+\.?([\w.]+)\s*\{([^}]*)\}", src) {
            mod = m.group(1).strip(".");
            if mod.startswith("components") or mod.startswith("lib") { continue; }
            dep = mod.split(".")[-1];
            if os.path.isfile(os.path.join(pd, mod.replace(".", "/") + ".jac")) { imports.append(dep); }
        }
        is_client = "JsxElement" in src or "JsxPage" in src;
        if f.path == "main.jac" { layer = "entry"; }
        elif f.path.endswith(".test.jac") { layer = "server"; }
        elif is_client { layer = "client"; }
        else { layer = "server"; }
        items: list[str] = [];
        for d in f.decls {
            if d.kind in ["node", "edge"] { graph_types.append(d); continue; }
            if d.kind == "glob" { continue; }
            items.append(re.sub(r"^(async\s+)?", "", d.sig));
        }
        if f.path.endswith(".test.jac") { items = [f"{len(re.findall(r'^test\s', src, re.M))} tests"]; }
        boxes.append(ArchBox(id=stem, layer=layer, title=f.path, items=items, owner=f.owner, calls=sorted(set(imports))));
    }
    who = owners(run_tasks(run_path(run_id), read_events(run_path(run_id))));
    for d in graph_types {
        fields: list[str] = [];
        for f in files {
            if not f.path.endswith(".jac") { continue; }
            src = open(os.path.join(pd, f.path)).read();
            m = re.search(r"(?:node|edge)\s+" + d.name + r"\b[^{]*\{(.*?)\n\}", src, re.S);
            if m { fields = [x.strip().rstrip(";,") for x in re.findall(r"has\s+([^;]+)", m.group(1))]; break; }
        }
        boxes.append(ArchBox(id=d.name, layer="graph", title=f"{d.kind} {d.name}", items=fields, owner=who.get(d.name, "")));
    }
    return boxes;
}

"""A short form of a tool call's arguments for the trajectory."""
def args_text(tool: str, args: dict[str, any]) -> str {
    if not args { return ""; }
    if tool == "write" { return f"{args.get('path', '')} ({str(args.get('content', '')).count(chr(10)) + 1} lines)"; }
    if tool == "edit" {
        old = str(args.get("old", "")).strip().split("\n")[0][:70];
        return f"{args.get('path', '')}  “{old}”";
    }
    if tool == "browse" { return str(args.get("steps", "")).replace("\n", " ; ")[:160]; }
    if tool in ["guide"] { return str(args.get("topic", "")) + (f" § {args.get('section')}" if args.get("section") else ""); }
    if tool == "add_task" { return f"{args.get('id', '')} {args.get('title', '')}"; }
    parts = [f"{k}={str(v)[:60]}" for (k, v) in args.items()];
    return ", ".join(parts)[:160];
}

"""A session's task card and trajectory: replies with their tool calls, and the harness's stall, takeover and handback events."""
def:pub get_session(run_id: str, session_id: str, stamp: int) -> SessionView | None {
    rd = run_path(run_id);
    if not rd { return None; }
    view = SessionView(id=session_id);
    cur: Turn | None = None;
    for e in read_events(rd) {
        if str(e.get("session", "")) != session_id { continue; }
        et = e.get("type");
        if et == "task" and e.get("card") and not view.card { view.card = str(e["card"])[:12000]; }
        elif et == "reply" {
            raw = str(e.get("raw", ""));
            prose = re.split(r"<tool_call>|<function=", raw)[0].strip();
            prose = re.sub(r"(?s)<think>.*?</think>", "", prose).strip();
            cur = Turn(id=str(e.get("id", "")), actor=str(e.get("actor", "model")), text=prose[:600]);
            if e.get("error") { cur.calls.append(CallRow(tool="(reply)", status="failed", message=str(e["error"])[:300])); }
            view.turns.append(cur);
        } elif et == "tool" {
            row = CallRow(tool=str(e.get("tool", "")), args=args_text(str(e.get("tool", "")), e.get("args", {}) or {}) or str(e.get("target", "")),
                          status=str(e.get("status", "")), code=str(e.get("code", "") or ""), message=str(e.get("message", "") or "")[:300],
                          result=str(e.get("result", "") or "")[:1500]);
            if cur is None {
                cur = Turn(id=str(e.get("id", "") or "harness"), kind="harness", actor="harness");
                view.turns.append(cur);
            }
            cur.calls.append(row);
        } elif et in ["stall", "takeover", "handback", "escalate"] {
            text = {"stall": f"Stalled: rule {e.get('rule', '')}, {e.get('failures', '')} failed checks.",
                    "takeover": f"Teacher takes over (rule {e.get('rule', '')}, round {e.get('round', '')}).",
                    "handback": f"Teacher hands back (round {e.get('round', '')}).",
                    "escalate": f"Admin takeover by {e.get('provider', '')}."}[et];
            view.turns.append(Turn(id=str(e.get("id", "") or et), kind=et, actor="harness", text=text));
            cur = None;
        } elif et == "step" {
            view.outcome = str(e.get("outcome", ""));
            view.turns.append(Turn(id="end", kind="step", actor="harness", text=f"Session {e.get('outcome', '')}: {e.get('turns', 0)} turns, {e.get('failures', 0)} failed checks."));
            cur = None;
        }
    }
    return view;
}

"""Every version of one project file the run's events record, oldest first, as (label, text). The starting text is the template's file."""
def file_versions(run_dir: str, path: str) -> list[tuple[str, str]] {
    tpl = os.path.join(repo_root(), "jach", "template", path);
    text = open(tpl).read() if os.path.isfile(tpl) else "";
    versions: list[tuple[str, str]] = [("start", text)];
    for e in read_events(run_dir) {
        et = e.get("type");
        args = e.get("args", {}) or {};
        if et == "tool" and e.get("tool") == "read" and str(args.get("path", "")) == path and e.get("status") == "ok" {
            text = str(e.get("result", ""));
        } elif et == "tool" and e.get("tool") == "write" and str(args.get("path", "")) == path and e.get("status") == "ok" {
            text = str(args.get("content", ""));
            versions.append((f"{e.get('session', '')} {e.get('id', '')} write", text));
        } elif et == "tool" and e.get("tool") == "edit" and str(args.get("path", "")) == path and e.get("status") == "ok" {
            old = str(args.get("old", ""));
            if old in text { text = text.replace(old, str(args.get("new", "")), 1); }
            versions.append((f"{e.get('session', '')} {e.get('id', '')} edit", text));
        } elif et == "file" and str(e.get("path", "")) == path {
            text = str(e.get("content", ""));
            versions.append((f"{e.get('session', '')} admin", text));
        }
    }
    return versions;
}

"""Show one project file: the current text when `version` is -1, else that recorded version with the lines it added and removed."""
def:pub get_file_view(run_id: str, path: str, version: int, stamp: int) -> FileView | None {
    rd = run_path(run_id);
    if not rd { return None; }
    pd = os.path.realpath(os.path.join(rd, "project"));
    full = os.path.realpath(os.path.join(pd, path));
    if not full.startswith(pd + os.sep) { return None; }
    versions = file_versions(rd, path);
    view = FileView(path=path, abs=full, versions=[v[0] for v in versions[1:]], version=version);
    if version < 0 or version >= len(versions) - 1 {
        try { cur = open(full).read(); } except Exception { cur = ""; }
        view.version = -1;
        view.lines = [DiffLine(kind=" ", no=i + 1, text=t) for (i, t) in enumerate(cur.split("\n"))];
        return view;
    }
    before = versions[version][1].split("\n");
    after = versions[version + 1][1].split("\n");
    no = 0;
    for (tag, i1, i2, j1, j2) in difflib.SequenceMatcher(None, before, after, autojunk=False).get_opcodes() {
        if tag == "equal" {
            for t in after[j1:j2] { no += 1; view.lines.append(DiffLine(kind=" ", no=no, text=t)); }
            continue;
        }
        for t in before[i1:i2] { view.lines.append(DiffLine(kind="-", no=0, text=t)); }
        for t in after[j1:j2] { no += 1; view.lines.append(DiffLine(kind="+", no=no, text=t)); }
    }
    return view;
}

"""A run's unit tests and browser actions with their latest results."""
def:pub get_tests(run_id: str, stamp: int) -> TestsView | None {
    rd = run_path(run_id);
    if not rd { return None; }
    events = read_events(rd);
    tasks = run_tasks(rd, events);
    spec = run_spec(rd, events);
    view = TestsView();
    test_task: dict[str, str] = {};
    action_task: dict[str, str] = {};
    names: list[str] = [];
    for t in tasks {
        for n in t.tests { test_task[n] = t.id; if n not in names { names.append(n); } }
        for n in t.actions { action_task[n] = t.id; }
    }
    for e in events { if e.get("type") == "tests" { for n in e.get("tests", []) { if n not in names { names.append(str(n)); } } } }
    result: dict[str, str] = {};
    browse: dict[str, dict[str, any]] = {};
    for e in events {
        if e.get("type") == "tool" and e.get("tool") == "test" {
            for ln in str(e.get("result", "")).split("\n") {
                m = re.match(r"(passed|failed): (.*)", ln.strip());
                if m { result[m.group(2).strip()] = m.group(1); }
            }
        } elif e.get("type") == "task" and e.get("status") == "passed" {
            # A task passes only when submit finds all its tests passing, and submit does not log their names.
            for t in tasks { if t.id == e.get("task") { for n in t.tests { result[n] = "passed"; } } }
        } elif e.get("type") == "tool" and e.get("tool") == "browse" and e.get("target") {
            browse[str(e["target"])] = e;
        } elif e.get("type") == "run" and e.get("step") == "e2e" {
            if "tests" in e { view.unit_summary = str(e["tests"]); }
            if "e2e" in e { view.e2e = str(e["e2e"]); }
        }
    }
    view.unit = [TestRow(name=n, status=result.get(n, "unknown"), task=test_task.get(n, "")) for n in names];
    for a in spec.get("actions", []) {
        name = str(a.get("name", ""));
        e = browse.get(name);
        row = ActionRow(name=name, task=action_task.get(name, ""));
        if e {
            row.status = "passed" if e.get("status") == "ok" else "failed";
            row.message = str(e.get("message", "") or "");
            row.steps = [ln for ln in str(e.get("result", "")).split("\n") if ln.strip()][:40];
        } else {
            row.steps = [" ".join([str(x) for x in s]) for s in a.get("steps", [])];
        }
        view.actions.append(row);
    }
    return view;
}

"""List the task specs a run can start from: the base specs, then the change requests with the project they change."""
def:pub list_specs(stamp: int) -> list[SpecRow] {
    base = os.path.join(repo_root(), "jach", "tasks");
    out: list[SpecRow] = [];
    for (folder, kind) in [(base, "base"), (os.path.join(base, "change"), "change"), (os.path.join(base, "user"), "base"), (os.path.join(base, "user", "change"), "change")] {
        try { names = sorted(os.listdir(folder)); } except Exception { continue; }
        for n in names {
            if not n.endswith(".json") { continue; }
            s = read_json(os.path.join(folder, n), {});
            if not s.get("id") { continue; }
            out.append(SpecRow(id=str(s["id"]), title=str(s.get("title", "")), level=int(s.get("level", 0) or 0), kind=kind, base=str(s.get("base", ""))));
        }
    }
    return out;
}
