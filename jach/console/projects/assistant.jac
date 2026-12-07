"""The assistant: the user's agent on this console. It talks with the model chosen in Settings, in sessions the user can reopen,
and acts through tools: find projects, read their status, runs, tasks and files, write the user's specs, create projects and
change requests. Its replies can carry buttons that open a console page (a project, run, task, file, change request, or the
run panel filled in) or a file in VS Code. It never starts a run itself: a run button opens the run panel, where the user presses Start.

A session has a scope that decides what the assistant is given up front and what it may change:
  page     the thing on screen (a spec, a run, a task or a file), and only the current project may change
  project  the current project: its requirement, runs and change requests; only it may change
  all      every project in short; it may create projects and change any of the user's own
Sessions are kept in runs/.console/sessions/<id>.json."""
import os;
import re;
import json;
import time;
import from .model { AssistantView, AssistantSession, AssistantMsg, AssistantButton, ProjectSummary, RunSummary, FileView, SpecDraft }
import from .store { runs_dir, list_projects, get_run, get_files, get_file_view }
import from .task_detail { get_task }
import from .specs { spec_location, get_spec, create_project, create_change, list_changes, write_json, commit_spec }
import from .keys { load_settings, saved_keys }
import from .llm { chat }
import from .spec_format { FORMAT, CHANGE_FORMAT, well_formed }

glob ROUNDS = 4;
glob HISTORY = 24;

def sessions_dir -> str {
    d = os.path.join(runs_dir(), ".console", "sessions");
    os.makedirs(d, exist_ok=True);
    return d;
}

def session_file(sid: str) -> str {
    return os.path.join(sessions_dir(), sid + ".json") if re.fullmatch(r"[\w-]+", sid) else "";
}

def load_session(sid: str) -> dict[str, any] {
    p = session_file(sid);
    try { return json.loads(open(p).read()) if p else {}; } except Exception { return {}; }
}

def save_session(s: dict[str, any]) {
    s["updated"] = time.time();
    write_json(session_file(str(s["id"])), s);
}

def to_info(s: dict[str, any]) -> AssistantSession {
    return AssistantSession(id=str(s["id"]), title=str(s.get("title", "") or "New chat"), scope=str(s.get("scope", "all")),
                            project=str(s.get("project", "")), updated=float(s.get("updated", 0.0) or 0.0),
                            count=len([m for m in s.get("messages", []) if m.get("role") == "user"]));
}

def to_view(s: dict[str, any], error: str = "") -> AssistantView {
    msgs: list[AssistantMsg] = [];
    for m in s.get("messages", []) {
        if m.get("role") not in ["user", "assistant"] { continue; }
        msgs.append(AssistantMsg(role=str(m["role"]), text=str(m.get("text", "")), at=float(m.get("at", 0.0) or 0.0),
                                 changed=bool(m.get("changed", False)), tools=[str(t) for t in m.get("tools", [])],
                                 buttons=[AssistantButton(label=str(b.get("label", "")), kind=str(b.get("kind", "")), target=str(b.get("target", ""))) for b in m.get("buttons", [])]));
    }
    return AssistantView(session=to_info(s), messages=msgs, model=str(load_settings().get("assistant_model", "")), error=error);
}

"""Sort key: the most recently used session first."""
def recent_key(s: AssistantSession) -> float { return -s.updated; }

"""Every session, the most recently used first; with a project, its sessions first."""
def:pub list_assistant_sessions(stamp: int) -> list[AssistantSession] {
    out: list[AssistantSession] = [];
    for n in os.listdir(sessions_dir()) {
        if not n.endswith(".json") { continue; }
        s = load_session(n[:-5]);
        if s.get("id") { out.append(to_info(s)); }
    }
    return sorted(out, key=recent_key);
}

"""Start a session with a scope (page, project or all) and, for page and project, the project it is about."""
def:pub new_assistant_session(scope: str, project: str) -> AssistantView {
    sid = time.strftime("%Y%m%d-%H%M%S") + "-" + str(int(time.time() * 1000) % 1000);
    s = {"id": sid, "title": "", "scope": scope if scope in ["page", "project", "all"] else "all", "project": project, "created": time.time(), "messages": []};
    save_session(s);
    return to_view(s);
}

"""One session with its messages, or an empty view when it is gone."""
def:pub get_assistant_session(sid: str, stamp: int) -> AssistantView | None {
    s = load_session(sid);
    return to_view(s) if s.get("id") else None;
}

def:pub rename_assistant_session(sid: str, title: str) -> AssistantView | None {
    s = load_session(sid);
    if not s.get("id") { return None; }
    s["title"] = title.strip()[:80];
    save_session(s);
    return to_view(s);
}

def:pub delete_assistant_session(sid: str) -> bool {
    p = session_file(sid);
    if not p or not os.path.isfile(p) { return False; }
    os.remove(p);
    return True;
}

# ---- What the assistant can see -------------------------------------------------------------------------------------------

"""A project in one line: id, title, whether it is the user's own, and its latest run."""
def project_line(p: ProjectSummary) -> str {
    r: RunSummary | None = p.runs[len(p.runs) - 1] if p.runs else None;
    state = (f"latest run {r.run} {r.outcome}" + (f", {r.where}" if r.where else "") + (", running now" if r.live else "")) if r is not None else "not built yet";
    return f"- {p.id}: {p.title}" + (" (mine)" if p.mine else "") + f" · {len(p.runs)} runs · {state}";
}

def find_project(pid: str) -> ProjectSummary | None {
    for p in list_projects(0) { if p.id == pid { return p; } }
    return None;
}

"""What the console knows about a project, in short."""
def project_text(pid: str) -> str {
    p = find_project(pid);
    if p is None { return f"There is no project {pid}."; }
    spec = get_spec(pid, 0);
    out = [project_line(p)];
    if spec is not None {
        out.append("Requirement: " + (spec.goal[:1500] if spec.goal else "(empty)"));
        out.append("Browser checks: " + (", ".join([a.name for a in spec.actions]) if spec.actions else "none"));
        if spec.problems { out.append("Not ready to run: " + " ".join(spec.problems)); }
    }
    recent: list[RunSummary] = list(reversed(p.runs))[:5];
    for r in recent {
        tasks = ", ".join([f"{t.id} {t.status}" for t in r.tasks]);
        out.append(f"Run {r.run}" + (" (change: " + r.spec_title + ")" if r.is_change else "") + f": {r.outcome}" + (f", {r.where}" if r.where else "") + (f"; tasks {tasks}" if tasks else ""));
    }
    changes = list_changes(pid, 0);
    if changes {
        out.append("Change requests: " + "; ".join([f"{c.id} \"{c.title}\" ({'ready' if not c.problems else 'draft'})" for c in changes]));
    }
    return "\n".join(out);
}

"""One run's tasks and what went wrong."""
def run_text(run_id: str) -> str {
    d = get_run(run_id, 0);
    if d is None { return f"There is no run {run_id}."; }
    r = d.summary;
    out = [f"Run {r.run} of {r.project or r.spec}: {r.outcome}" + (f", {r.where}" if r.where else "") + (f"; tests {r.tests}" if r.tests else "") + f"; model {d.model_server}"];
    for t in r.tasks {
        out.append(f"- {t.id} {t.title}: {t.status}, {t.attempts} attempts" + (f"; note: {t.note[:200]}" if t.note else ""));
    }
    return "\n".join(out);
}

"""One task of a run: its attempts, the failures they hit, and the files it changed."""
def task_text(run_id: str, task_id: str) -> str {
    v = get_task(run_id, task_id, 0);
    if v is None { return f"Run {run_id} has no task {task_id}."; }
    out = [f"Task {v.task.id} {v.task.title}: {v.task.status}. Goal: {v.task.goal[:600]}"];
    for a in v.attempts { out.append(f"- attempt {a.session}: {a.outcome}, {a.turns} turns, {a.failures} failures"); }
    for f in v.fails[:6] { out.append(f"- failure x{f.count}: {f.text[:300]}"); }
    for a in v.actions { if a.status != "passed" { out.append(f"- browser check {a.name}: {a.status} {a.message[:200]}"); } }
    if v.files { out.append("Files changed: " + ", ".join([f.path for f in v.files])); }
    return "\n".join(out);
}

def files_text(run_id: str) -> str {
    fs = get_files(run_id, 0);
    if not fs { return f"Run {run_id} has no files."; }
    return "\n".join([f"- {f.path} ({f.lines} lines)" + (f", by {f.owner}" if f.owner else "") + (" (scaffold)" if f.scaffold else "") for f in fs]);
}

def file_text(run_id: str, path: str) -> str {
    v = get_file_view(run_id, path, -1, 0);
    if v is None { return f"Run {run_id} has no file {path}."; }
    fv: FileView = v;
    lines = [ln.text for ln in fv.lines];
    return f"{path} (absolute path {fv.abs}, {len(lines)} lines):\n" + "\n".join(lines[:200]) + ("\n…" if len(lines) > 200 else "");
}

"""The spec as JSON the assistant can read and rewrite."""
def spec_json(spec_id: str) -> str {
    d = get_spec(spec_id, 0);
    if d is None { return f"There is no spec {spec_id}."; }
    sd: SpecDraft = d;
    data: dict[str, any] = {"id": sd.id, "title": sd.title, "goal": sd.goal,
            "actions": [{"name": a.name, "steps": [([s.verb] if s.verb == "reload" else ([s.verb, s.target, s.value] if s.verb == "fill" else [s.verb, s.target])) for s in a.steps]} for a in sd.actions]};
    if sd.kind == "change" { data["base"] = sd.base; data["retire"] = sd.retire; } else { data["level"] = sd.level; }
    return json.dumps(data, ensure_ascii=False) + ("" if sd.editable else "  (a benchmark spec: read-only)") + (("\nNot ready to run: " + " ".join(sd.problems)) if sd.problems else "");
}

# ---- Tools ------------------------------------------------------------------------------------------------------------------

glob TOOLS: str = """Tools (call them in "calls"; results come back in the next message):
- find_projects {"text": "words, or empty for all"}: projects whose id, title or requirement contain the words, with their latest run.
- project_status {"project": "<id>"}: the requirement, recent runs with their tasks, and change requests.
- run_detail {"run": "<run id>"}: a run's tasks and their status.
- task_detail {"run": "<run id>", "task": "<task id>"}: a task's attempts, failures and changed files.
- list_files {"run": "<run id>"}: the files of a run's app.
- read_file {"run": "<run id>", "path": "<path>"}: a file's text (first 200 lines) and its absolute path.
- read_spec {"spec": "<project id or change id>"}: a requirement or change request as JSON.
- write_spec {"spec": "<id>", "title": "...", "goal": "...", "level": 2, "actions": [...], "retire": [...]}: rewrite the user's own requirement or change request; give only the fields that change.
- create_change {"project": "<id>", "title": "...", "goal": "...", "actions": [...], "retire": [...]}: a new change request for a project.
- create_project {"title": "...", "goal": "...", "level": 2, "actions": [...]}: a new project of the user's (only in the everything scope).

Buttons (in "buttons"; shown under your message for the user to press):
- {"label": "Open Reading list", "open": "/p/<project>"}; add ?tab=spec|changes|overview|tasks|files|tests, ?run=<run>, ?task=<task>, ?file=<path>, ?change=<change id>
- {"label": "Start a run", "open": "/p/<project>?panel=new"}; ?panel=resume&run=<run> to resume; ?panel=change&change=<change id> to run a change request. These only open the run panel; the user presses Start.
- {"label": "Open in VS Code", "vscode": "<absolute file path>"}""";

"""Run one tool call; returns its result as text and whether it changed a spec or created something."""
def run_tool(name: str, args: dict[str, any], scope: str, project: str) -> tuple[str, bool] {
    a = args if isinstance(args, dict) else {};
    target = str(a.get("project", "") or project);
    locked = scope in ["page", "project"];
    if locked and target and project and target != project and name in ["write_spec", "create_change"] {
        return (f"refused: this session works on {project} only; ask the user to switch the scope to everything.", False);
    }
    if name == "find_projects" {
        words = str(a.get("text", "")).lower().split();
        out: list[str] = [];
        for p in list_projects(0) {
            spec = get_spec(p.id, 0);
            hay = (p.id + " " + p.title + " " + (spec.goal if spec is not None else "")).lower();
            if all([w in hay for w in words]) { out.append(project_line(p)); }
        }
        return ("\n".join(out[:40]) if out else "No project matches.", False);
    }
    if name == "project_status" { return (project_text(target), False); }
    if name == "run_detail" { return (run_text(str(a.get("run", ""))), False); }
    if name == "task_detail" { return (task_text(str(a.get("run", "")), str(a.get("task", ""))), False); }
    if name == "list_files" { return (files_text(str(a.get("run", ""))), False); }
    if name == "read_file" { return (file_text(str(a.get("run", "")), str(a.get("path", ""))), False); }
    if name == "read_spec" { return (spec_json(str(a.get("spec", "") or target)), False); }
    if name == "write_spec" {
        sid = str(a.get("spec", "") or target);
        (path, mine) = spec_location(sid);
        if not path or not mine { return (f"refused: {sid} is not one of the user's own specs.", False); }
        old: dict[str, any] = json.loads(open(path).read());
        base_of = str(old.get("base", ""));
        if locked and project and sid != project and base_of != project { return (f"refused: this session works on {project} only.", False); }
        merged = dict(old);
        for k in ["title", "goal", "actions", "retire", "level"] { if k in a { merged[k] = a[k]; } }
        if not well_formed(merged) { return ("refused: actions must be a list of {name, steps: [[verb, ...], ...]}.", False); }
        write_json(path, merged);
        commit_spec(path, "Assistant: edit " + sid);
        d = get_spec(sid, 0);
        return (f"saved {sid}." + ((" Not ready to run: " + " ".join(d.problems)) if d is not None and d.problems else " Ready to run."), True);
    }
    if name == "create_change" {
        cid = create_change(target, str(a.get("title", "")));
        if not cid { return (f"refused: there is no project {target}.", False); }
        (path, mine) = spec_location(cid);
        data: dict[str, any] = json.loads(open(path).read());
        for k in ["goal", "actions", "retire"] { if k in a { data[k] = a[k]; } }
        if well_formed(data) { write_json(path, data); commit_spec(path, "Assistant: write change request " + cid); }
        return (f"created change request {cid} for {target}; open it with /p/{target}?tab=changes&change={cid}.", True);
    }
    if name == "create_project" {
        if locked { return ("refused: projects are created from the everything scope.", False); }
        pid = create_project(str(a.get("title", "")));
        if not pid { return ("refused: the project folder could not be made.", False); }
        (path, mine) = spec_location(pid);
        data: dict[str, any] = json.loads(open(path).read());
        for k in ["goal", "actions", "level"] { if k in a { data[k] = a[k]; } }
        if well_formed(data) { write_json(path, data); commit_spec(path, "Assistant: write requirement"); }
        return (f"created project {pid}; open it with /p/{pid}.", True);
    }
    return (f"refused: there is no tool {name}.", False);
}

# ---- A turn ---------------------------------------------------------------------------------------------------------------

"""What the assistant is told up front: who it is, the scope, what is on screen, the formats, the tools and the answer shape."""
def system_text(scope: str, project: str, focus: dict[str, str]) -> str {
    where = "";
    if scope == "all" {
        where = "Scope: everything. The user's projects:\n" + "\n".join([project_line(p) for p in list_projects(0)]);
    } elif scope == "project" {
        where = f"Scope: this project ({project}). Work only on it.\n" + project_text(project);
    } else {
        parts = [f"Scope: this page, in project {project}. Work only on what is on screen and on this project."];
        tab = focus.get("tab", "");
        if focus.get("change") and tab == "changes" { parts.append("On screen: the change request " + focus["change"] + ":\n" + spec_json(focus["change"])); }
        elif tab == "spec" or not focus.get("run") { parts.append("On screen: the requirement:\n" + spec_json(project)); }
        if focus.get("task") and focus.get("run") { parts.append("On screen: task " + focus["task"] + ":\n" + task_text(focus["run"], focus["task"])); }
        elif focus.get("file") and focus.get("run") { parts.append("On screen: a file:\n" + file_text(focus["run"], focus["file"])); }
        elif focus.get("run") and tab not in ["spec", "changes"] { parts.append("On screen: " + run_text(focus["run"])); }
        where = "\n".join(parts);
    }
    return ("You are the user's assistant in the jach console, where the user keeps small web-app projects. A coding model builds each project "
            + "as a Jac app from its requirement, and browser checks prove it; a run is one build. You act for the user on this console through tools, "
            + "and you point them to pages with buttons. Be brief and concrete. Do not paste more than ten lines of a file; point to it with buttons instead.\n"
            + "To add a feature to a project that has been built, write a change request (its run plans the new tasks). For a project not built yet, rewrite its requirement. "
            + "When the user describes something new, ask at most two short questions at a time, suggest sensible defaults, and write the spec as soon as you know enough.\n\n"
            + where + "\n\n" + FORMAT + "\n\n" + CHANGE_FORMAT + "\n\n" + TOOLS + "\n\n"
            + "Answer with one JSON object and nothing else: {\"say\": \"<message to the user, plain text, no Markdown>\", \"calls\": [{\"tool\": \"<name>\", \"args\": {...}}], \"buttons\": [...]}. "
            + "Leave calls empty when you are done; while calls is not empty, say may be empty. Write say in the language the user writes in; keep labels and texts inside specs in English unless the user asks otherwise. "
            + "Add buttons whenever you mention a page or a file the user may want to open.");
}

"""The answer's parts: say, calls and buttons; a reply that is not JSON is taken as plain text."""
def read_turn(text: str) -> dict[str, any] {
    t: str = text.strip();
    t = re.sub(r"^```(?:json)?\s*|\s*```$", "", t);
    a = t.find("{");
    b = t.rfind("}");
    ans: dict[str, any] = {};
    if a >= 0 and b > a {
        try { ans = json.loads(t[a:b + 1]); } except Exception { ans = {}; }
    }
    if not isinstance(ans, dict) or not ans { return {"say": text.strip(), "calls": [], "buttons": []}; }
    calls = ans.get("calls", []);
    buttons = ans.get("buttons", []);
    return {"say": str(ans.get("say", "") or ""), "calls": calls if isinstance(calls, list) else [], "buttons": buttons if isinstance(buttons, list) else []};
}

"""Buttons from the model, kept only when they point at a console page or a file."""
def clean_buttons(raw: list) -> list[dict[str, str]] {
    out: list[dict[str, str]] = [];
    for b in raw {
        if not isinstance(b, dict) { continue; }
        label = str(b.get("label", ""))[:60];
        if b.get("open") and str(b["open"]).startswith("/") { out.append({"label": label or "Open", "kind": "open", "target": str(b["open"])}); }
        elif b.get("vscode") and str(b["vscode"]).startswith("/") { out.append({"label": label or "Open in VS Code", "kind": "vscode", "target": str(b["vscode"])}); }
    }
    return out[:6];
}

"""Send the assistant a message in a session. `scope` and the focus fields say where the user is now; the session keeps the scope."""
def:pub send_assistant_message(sid: str, text: str, scope: str, project: str, tab: str, run: str, task: str, file: str, change: str) -> AssistantView {
    s = load_session(sid);
    if not s.get("id") { s = {"id": sid, "title": "", "created": time.time(), "messages": []}; }
    if not session_file(sid) { return to_view(s, "Bad session id."); }
    s["scope"] = scope if scope in ["page", "project", "all"] else s.get("scope", "all");
    # A project session stays on its project; a page session follows the page the user is on.
    if project and (s["scope"] == "page" or not s.get("project")) { s["project"] = project; }
    if s["scope"] != "all" and not s.get("project") { s["scope"] = "all"; }
    model = str(load_settings().get("assistant_model", ""));
    if not model { return to_view(s, "Choose the assistant's model on the Settings page first."); }
    if text.strip() {
        s["messages"].append({"role": "user", "text": text.strip(), "at": time.time()});
        if not s.get("title") { s["title"] = text.strip().split("\n")[0][:60]; }
    }
    save_session(s);
    focus = {"tab": tab, "run": run, "task": task, "file": file, "change": change};
    system = system_text(str(s["scope"]), str(s.get("project", "")), focus);
    msgs: list[dict[str, str]] = [];
    for m in s["messages"][-HISTORY:] {
        if m["role"] in ["user", "assistant"] { msgs.append({"role": m["role"], "content": m.get("raw", m["text"])}); }
        elif m["role"] == "tool" { msgs.append({"role": "user", "content": m["text"]}); }
    }
    if not msgs { msgs = [{"role": "user", "content": "Hello."}]; }
    used: list[str] = [];
    changed = False;
    turn: dict[str, any] = {"say": "", "calls": [], "buttons": []};
    for rnd in range(ROUNDS) {
        try {
            r = chat(model, system, msgs, 8000, 0.4, saved_keys(), 600);
        } except Exception as err {
            save_session(s);
            return to_view(s, "The assistant could not answer: " + str(err)[:400]);
        }
        raw = str(r["text"]);
        turn = read_turn(raw);
        calls = [c for c in turn["calls"] if isinstance(c, dict) and c.get("tool")][:6];
        if not calls or rnd == ROUNDS - 1 { break; }
        results: list[str] = [];
        for c in calls {
            (res, did) = run_tool(str(c["tool"]), c.get("args", {}), str(s["scope"]), str(s.get("project", "")));
            used.append(str(c["tool"]));
            changed = changed or did;
            results.append(f"[{c['tool']}] {res}");
        }
        msgs.append({"role": "assistant", "content": raw});
        tool_msg = "Tool results:\n" + "\n\n".join(results);
        msgs.append({"role": "user", "content": tool_msg});
        s["messages"].append({"role": "tool", "text": tool_msg[:12000], "at": time.time()});
    }
    say = str(turn["say"]).replace("**", "").strip();
    s["messages"].append({"role": "assistant", "text": say if say else "(No message.)", "raw": json.dumps({"say": say, "buttons": turn["buttons"]}, ensure_ascii=False),
                          "at": time.time(), "changed": changed, "tools": used, "buttons": clean_buttons(turn["buttons"])});
    save_session(s);
    return to_view(s);
}
