"""Everything about one task of a run, for the task drawer: its attempts and how far each got, why it stopped, its proof and the files it changed. Nothing here writes."""
import os;
import re;
import difflib;
import from .model { Phase, TaskRow, DiffLine, Attempt, FailCount, UnitProof, ActionStep, ActionProof, ImplRef, TaskFile, TaskView }
import from .store { run_path, read_events, run_tasks, run_spec, project_files, decls_of, file_versions }

glob STAGES: list[str] = ["Code", "Check", "Unit tests", "Browser", "Done"];
"""Tools whose failures say nothing about the task (lookups)."""
glob QUIET_TOOLS: list[str] = ["guide", "guide_search", "read", "list", "search"];

"""Whether a session id belongs to a task (T04-1, T04-2 for T04)."""
def of_task(session: str, task_id: str) -> bool {
    return session.startswith(task_id + "-");
}

"""How far one attempt got, from its tool calls and its end."""
def stages_of(events: list[dict[str, any]], task: TaskRow, outcome: str) -> list[Phase] {
    st: dict[str, str] = {"Code": "none", "Check": "none", "Unit tests": "skip", "Browser": "none" if task.actions else "skip", "Done": "none"};
    for e in events {
        if e.get("type") != "tool" { continue; }
        tool = str(e.get("tool", ""));
        res = str(e.get("result", "") or "");
        if tool in ["write", "edit"] {
            if e.get("status") == "ok" or res.startswith("wrote") or res.startswith("edited") { st["Code"] = "done"; }
            if "check: clean" in res { st["Check"] = "done"; }
            elif "check failed" in res and st["Check"] != "done" { st["Check"] = "failed"; }
        } elif tool == "test" {
            st["Unit tests"] = "failed" if "failed:" in res else "done";
        } elif tool == "browse" and e.get("target") {
            if e.get("status") == "ok" { st["Browser"] = "done"; }
            elif st["Browser"] != "done" { st["Browser"] = "failed"; }
        }
    }
    if outcome == "passed" {
        for k in STAGES {
            if k == "Browser" and not task.actions { continue; }
            if k == "Unit tests" and st[k] == "skip" { continue; }
            st[k] = "done";
        }
    }
    return [Phase(name=k, state=st[k]) for k in STAGES];
}

"""The unit tests in a project's *.test.jac files, by name, with their source."""
def test_sources(project_dir: str) -> dict[str, str] {
    out: dict[str, str] = {};
    for rel in project_files(project_dir) {
        if not rel.endswith(".test.jac") { continue; }
        try { src = open(os.path.join(project_dir, rel)).read(); } except Exception { continue; }
        for m in re.finditer(r'^test\s+"([^"]+)"\s*\{\n(.*?)^\}', src, re.S | re.M) {
            out[m.group(1)] = m.group(2).rstrip();
        }
    }
    return out;
}

"""Which project file declares each name."""
def decl_paths(project_dir: str) -> dict[str, str] {
    out: dict[str, str] = {};
    for rel in project_files(project_dir) {
        if not rel.endswith(".jac") or rel.endswith(".test.jac") { continue; }
        try { src = open(os.path.join(project_dir, rel)).read(); } except Exception { continue; }
        for d in decls_of(src) { if d.name not in out { out[d.name] = rel; } }
    }
    return out;
}

"""A browser action's steps from the spec, colored by the last run of it (a `browse` call aimed at that action)."""
def action_proof(spec_steps: list[any], name: str, last: dict[str, any] | None) -> ActionProof {
    proof = ActionProof(name=name);
    ok = 0;
    msg = "";
    if last is not None {
        res = str(last.get("result", "") or "");
        proof.status = "passed" if last.get("status") == "ok" else "failed";
        msg = str(last.get("message", "") or "");
        proof.message = msg;
        ok = len(spec_steps) if proof.status == "passed" else len(re.findall(r"-> ok", res.split("page at failure:")[0]));
        if "page at failure:" in res { proof.page = res.split("page at failure:", 1)[1].strip()[:4000]; }
    }
    for (i, s) in enumerate(spec_steps) {
        parts = [str(x) for x in s] if isinstance(s, list) else str(s).split(" ", 1);
        step = ActionStep(verb=parts[0] if parts else "", value=" · ".join(parts[1:]));
        if last is not None {
            if i < ok { step.state = "ok"; }
            elif i == ok and proof.status == "failed" { step.state = "failed"; step.message = msg; }
        }
        proof.steps.append(step);
    }
    return proof;
}

"""What a task did to one file: from the text before its first change to the text after its last, in hunks with two lines of context."""
def task_file(run_dir: str, path: str, task_id: str, edits: int) -> TaskFile {
    out = TaskFile(path=path, edits=edits);
    versions = file_versions(run_dir, path);
    mine = [i for (i, v) in enumerate(versions) if i > 0 and of_task(v[0].split(" ")[0], task_id)];
    if not mine { return out; }
    before = versions[mine[0] - 1][1].split("\n");
    after = versions[mine[-1]][1].split("\n");
    for group in difflib.SequenceMatcher(None, before, after, autojunk=False).get_grouped_opcodes(2) {
        first = group[0];
        out.lines.append(DiffLine(kind="@", no=0, text=f"@@ line {first[3] + 1} @@"));
        for (tag, i1, i2, j1, j2) in group {
            if tag == "equal" {
                for (k, t) in enumerate(after[j1:j2]) { out.lines.append(DiffLine(kind=" ", no=j1 + k + 1, text=t)); }
                continue;
            }
            for t in before[i1:i2] { out.lines.append(DiffLine(kind="-", no=0, text=t)); }
            for (k, t) in enumerate(after[j1:j2]) { out.lines.append(DiffLine(kind="+", no=j1 + k + 1, text=t)); }
        }
        if len(out.lines) > 400 { break; }
    }
    return out;
}

"""Everything the task drawer shows about one task of a run. `stamp` only defeats the client's read cache."""
def:pub get_task(run_id: str, task_id: str, stamp: int) -> TaskView | None {
    rd = run_path(run_id);
    if not rd { return None; }
    events = read_events(rd);
    tasks = run_tasks(rd, events);
    found: TaskRow | None = None;
    for t in tasks { if t.id == task_id { found = t; } }
    if found is None { return None; }
    task: TaskRow = found;
    pd = os.path.join(rd, "project");
    view = TaskView(task=task, unblocks=[t.id for t in tasks if task_id in t.depends_on]);
    where = decl_paths(pd) if os.path.isdir(pd) else {};
    view.implements = [ImplRef(name=n, path=where.get(n, "")) for n in task.implements];

    by_session: dict[str, list[dict[str, any]]] = {};
    order: list[str] = [];
    for e in events {
        sid = str(e.get("session", "") or "");
        if not of_task(sid, task_id) { continue; }
        if sid not in by_session { by_session[sid] = []; order.append(sid); }
        by_session[sid].append(e);
    }
    counts: dict[str, int] = {};
    edits: dict[str, int] = {};
    last_browse: dict[str, dict[str, any]] = {};
    for sid in order {
        evs = by_session[sid];
        a = Attempt(session=sid, outcome="running");
        stamps = [float(e.get("ts", 0) or 0) for e in evs if e.get("ts")];
        if stamps { a.minutes = round((max(stamps) - min(stamps)) / 60, 1); }
        for e in evs {
            et = e.get("type");
            if et == "step" {
                a.outcome = str(e.get("outcome", ""));
                a.turns = int(e.get("turns", 0) or 0);
                a.failures = int(e.get("failures", 0) or 0);
            } elif et == "takeover" {
                a.takeovers += 1;
            } elif et == "tool" {
                tool = str(e.get("tool", ""));
                args = e.get("args", {}) or {};
                if tool in ["write", "edit"] and e.get("status") == "ok" and isinstance(args, dict) and args.get("path") {
                    p = str(args["path"]);
                    edits[p] = edits.get(p, 0) + 1;
                }
                if e.get("status") in ["failed", "refused"] and tool not in QUIET_TOOLS {
                    key = tool + ": " + str(e.get("message", "") or e.get("code", "") or "failed")[:160];
                    counts[key] = counts.get(key, 0) + 1;
                }
            } elif et == "file" and e.get("path") {
                p = str(e["path"]);
                edits[p] = edits.get(p, 0) + 1;
            }
        }
        a.stages = stages_of(evs, task, a.outcome);
        view.attempts.append(a);
    }
    for e in events {
        if e.get("type") == "tool" and e.get("tool") == "browse" and e.get("target") in task.actions {
            last_browse[str(e["target"])] = e;
        }
    }
    ranked = sorted(counts.items(), key=lambda (kv: tuple[str, int]) -> int { return -kv[1]; });
    view.fails = [FailCount(text=k, count=v) for (k, v) in ranked[:5]];

    sources = test_sources(pd) if os.path.isdir(pd) else {};
    result: dict[str, str] = {};
    for e in events {
        if e.get("type") == "tool" and e.get("tool") == "test" {
            for ln in str(e.get("result", "") or "").split("\n") {
                m = re.match(r"(passed|failed): (.*)", ln.strip());
                if m { result[m.group(2).strip()] = m.group(1); }
            }
        } elif e.get("type") == "task" and e.get("task") == task_id and e.get("status") == "passed" {
            # The task passes only when submit finds all its tests passing, and submit does not log their names.
            for n in task.tests { result[n] = "passed"; }
        }
    }
    view.unit = [UnitProof(name=n, status=result.get(n, "unknown"), source=sources.get(n, "")) for n in task.tests];

    spec = run_spec(rd, events);
    steps_of: dict[str, list[any]] = {};
    for a in spec.get("actions", []) { steps_of[str(a.get("name", ""))] = a.get("steps", []) or []; }
    view.actions = [action_proof(steps_of.get(n, []), n, last_browse.get(n)) for n in task.actions];

    view.files = [task_file(rd, p, task_id, n) for (p, n) in edits.items()];
    return view;
}
