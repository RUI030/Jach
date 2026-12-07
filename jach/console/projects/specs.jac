"""The user's own projects and change requests: create, read, edit and check task specs.
A new project is a git repository in the projects home (see store.projects_home and gitproj.jac): its spec is <folder>/.jach/spec.json
and its change requests <folder>/.jach/changes/<name>.json (id change-<name>); every edit is a commit there.
Projects made before git projects keep jach/tasks/user/<id>.json and jach/tasks/user/change/<name>.json.
The benchmark specs under jach/tasks/ are shown but never written."""
import os;
import re;
import json;
import time;
import from .model { SpecDraft, ActionDraft, StepDraft }
import from .store { repo_root, read_json, spec_file, projects_home, git_projects }
import from .gitproj { init_project, git, AUTHOR }

glob VERBS: list[str] = ["open", "click", "fill", "press", "wait", "expect", "expect_not", "expect_url", "reload"];
glob WRITES: list[str] = ["server.jac", "frontend.jac", "main.jac"];

def tasks_dir -> str { return os.path.join(repo_root(), "jach", "tasks"); }
def user_dir -> str { return os.path.join(tasks_dir(), "user"); }
def user_change_dir -> str { return os.path.join(user_dir(), "change"); }

"""Where a spec id lives, and whether the console may write it (only under jach/tasks/user/)."""
def spec_location(spec_id: str) -> tuple[str, bool] {
    if not re.fullmatch(r"[\w.-]+", spec_id) { return ("", False); }
    short = spec_id.replace("change-", "", 1);
    cands = [(os.path.join(user_dir(), spec_id + ".json"), True), (os.path.join(user_change_dir(), short + ".json"), True),
             (os.path.join(tasks_dir(), spec_id + ".json"), False), (os.path.join(tasks_dir(), "change", short + ".json"), False)];
    for g in git_projects() {
        if os.path.basename(g) == spec_id { cands.append((os.path.join(g, ".jach", "spec.json"), True)); }
        cands.append((os.path.join(g, ".jach", "changes", short + ".json"), True));
    }
    for (p, mine) in cands {
        if os.path.isfile(p) { return (p, mine); }
    }
    return ("", False);
}

"""A short id from a title: lowercase words joined by '-'."""
def slug(title: str) -> str {
    s = re.sub(r"[^a-z0-9]+", "-", title.lower()).strip("-")[:40].strip("-");
    return s if s else "project";
}

"""A spec step [verb, arg, text] as the editor shows it."""
def to_step(raw: list) -> StepDraft {
    parts = [str(x) for x in raw];
    return StepDraft(verb=parts[0] if parts else "open", target=parts[1] if len(parts) > 1 else "", value=parts[2] if len(parts) > 2 else "");
}

"""A step as the spec stores it."""
def from_step(s: StepDraft) -> list[str] {
    if s.verb == "reload" { return ["reload"]; }
    if s.verb == "fill" { return ["fill", s.target, s.value]; }
    return [s.verb, s.target];
}

"""What is missing or wrong before a run can start from this spec."""
def problems_of(d: SpecDraft) -> list[str] {
    out: list[str] = [];
    if not d.goal.strip() { out.append("The requirement is empty."); }
    if not d.actions { out.append("There are no browser actions, so nothing would check the app."); }
    names: list[str] = [];
    for a in d.actions {
        label = a.name if a.name else "(no name)";
        if not a.name.strip() { out.append("An action has no name."); }
        elif a.name in names { out.append(f"Two actions are named \"{a.name}\"."); }
        names.append(a.name);
        if not a.steps { out.append(f"Action \"{label}\" has no steps."); continue; }
        if a.steps[0].verb != "open" or not a.steps[0].target.startswith("/") { out.append(f"Action \"{label}\" must start with open /."); }
        for s in a.steps {
            if s.verb not in VERBS { out.append(f"Action \"{label}\": `{s.verb}` is not a step."); }
            elif s.verb != "reload" and not s.target.strip() { out.append(f"Action \"{label}\": a {s.verb} step has nothing to act on."); }
            elif s.verb == "fill" and not s.value.strip() { out.append(f"Action \"{label}\": fill {s.target} has no text to type."); }
        }
    }
    return out;
}

"""A spec file's path as the page shows it: under the repository, or ~/… for a git project."""
def shown_path(path: str) -> str {
    if not path { return ""; }
    if git_home_of(path) { return path.replace(os.path.expanduser("~"), "~", 1); }
    return os.path.relpath(path, repo_root());
}

"""A spec file's content as the editor's record."""
def to_draft(spec_id: str, data: dict[str, any], path: str, mine: bool) -> SpecDraft {
    kind = "change" if data.get("base") or "/change/" in path else "base";
    d = SpecDraft(id=spec_id, kind=kind, title=str(data.get("title", "")), goal=str(data.get("goal", "")), level=int(data.get("level", 0) or 0),
                  base=str(data.get("base", "")), retire=[str(x) for x in data.get("retire", [])], editable=mine,
                  path=shown_path(path), updated=os.path.getmtime(path) if path else 0.0);
    for a in data.get("actions", []) {
        d.actions.append(ActionDraft(name=str(a.get("name", "")), steps=[to_step(s) for s in a.get("steps", [])]));
    }
    if kind == "change" and d.base {
        d.base_actions = [str(a.get("name", "")) for a in spec_file(d.base).get("actions", [])];
    }
    d.problems = problems_of(d);
    return d;
}

"""The editor's record as the spec file's content, keeping fields the editor does not show."""
def from_draft(d: SpecDraft, old: dict[str, any]) -> dict[str, any] {
    out = dict(old);
    out.update({"id": d.id, "title": d.title.strip(), "goal": d.goal.strip(),
                "actions": [{"name": a.name.strip(), "steps": [from_step(s) for s in a.steps]} for a in d.actions]});
    if d.kind == "change" {
        out["base"] = d.base;
        out["kind"] = str(old.get("kind", "feature"));
        out["retire"] = [r for r in d.retire if r];
    } else {
        out["level"] = d.level;
        out["writes"] = old.get("writes", WRITES);
    }
    return out;
}

def write_json(path: str, data: dict[str, any]) {
    os.makedirs(os.path.dirname(path), exist_ok=True);
    tmp = path + ".tmp";
    with open(tmp, "w") as f { f.write(json.dumps(data, indent=1, ensure_ascii=False) + "\n"); }
    os.replace(tmp, path);
}

"""The git project folder a spec file is in, or an empty string."""
def git_home_of(path: str) -> str {
    marker = os.sep + ".jach" + os.sep;
    return path.split(marker)[0] if marker in path else "";
}

"""Commit one spec file of a git project (after an edit, a new change request, or a delete)."""
def commit_spec(path: str, message: str) {
    home = git_home_of(path);
    if not home { return; }
    rel = os.path.relpath(path, home);
    git(home, ["add", "-A", "--", rel]);
    git(home, AUTHOR + ["commit", "-q", "-m", message, "--", rel]);
}

"""A spec by id as the editor shows it, or None."""
def:pub get_spec(spec_id: str, stamp: int) -> SpecDraft | None {
    (path, mine) = spec_location(spec_id);
    if not path { return None; }
    return to_draft(spec_id, read_json(path, {}), path, mine);
}

"""Write an edited spec back to its file (only the user's own specs). Returns it as stored, with its problems."""
def:pub save_spec(draft: SpecDraft) -> SpecDraft | None {
    (path, mine) = spec_location(draft.id);
    if not path or not mine { return None; }
    write_json(path, from_draft(draft, read_json(path, {})));
    commit_spec(path, ("Edit change request " + draft.id) if draft.kind == "change" else "Edit requirement");
    return to_draft(draft.id, read_json(path, {}), path, mine);
}

"""Create an empty project named by its title, as a git repository in the projects home; returns its id (the folder name)."""
def:pub create_project(title: str) -> str {
    base = slug(title);
    pid = base;
    n = 2;
    home = projects_home();
    while spec_location(pid)[0] or os.path.isfile(os.path.join(tasks_dir(), pid + ".json")) or os.path.exists(os.path.join(home, pid)) { pid = f"{base}-{n}"; n += 1; }
    os.makedirs(home, exist_ok=True);
    err = init_project(os.path.join(home, pid), {"id": pid, "level": 0, "title": title.strip() if title.strip() else pid,
                       "goal": "", "writes": WRITES, "actions": [], "created": time.time()});
    return pid if not err else "";
}

"""Create an empty change request for a project; returns its id."""
def:pub create_change(project_id: str, title: str) -> str {
    if not spec_location(project_id)[0] { return ""; }
    base = slug(project_id + "-" + (title if title.strip() else "change"));
    name = base;
    n = 2;
    while spec_location("change-" + name)[0] {
        name = f"{base}-{n}";
        n += 1;
    }
    cid = "change-" + name;
    (spec_path, mine) = spec_location(project_id);
    home = git_home_of(spec_path);
    target = os.path.join(home, ".jach", "changes", name + ".json") if home else os.path.join(user_change_dir(), name + ".json");
    write_json(target, {"id": cid, "base": project_id, "kind": "feature", "title": title.strip(), "goal": "", "actions": [], "retire": [], "created": time.time()});
    commit_spec(target, "New change request " + cid);
    return cid;
}

"""Sort key: the most recently written spec first."""
def newest_key(d: SpecDraft) -> float { return -d.updated; }

"""Every change request for a project (the benchmark's and the user's), newest file first."""
def:pub list_changes(project_id: str, stamp: int) -> list[SpecDraft] {
    out: list[SpecDraft] = [];
    folders = [(user_change_dir(), True), (os.path.join(tasks_dir(), "change"), False)];
    for g in git_projects() { folders.append((os.path.join(g, ".jach", "changes"), True)); }
    for (folder, mine) in folders {
        try { names = os.listdir(folder); } except Exception { continue; }
        for n in names {
            if not n.endswith(".json") { continue; }
            p = os.path.join(folder, n);
            data = read_json(p, {});
            if str(data.get("base", "")) != project_id or not data.get("id") { continue; }
            out.append(to_draft(str(data["id"]), data, p, mine));
        }
    }
    return sorted(out, key=newest_key);
}

"""Delete one of the user's change requests, or the user's project when it has no runs yet. Returns whether it was deleted."""
def:pub delete_spec(spec_id: str) -> bool {
    (path, mine) = spec_location(spec_id);
    if not path or not mine { return False; }
    if git_home_of(path) and path.endswith(os.path.join(".jach", "spec.json")) { return False; }
    os.remove(path);
    commit_spec(path, "Delete " + spec_id);
    return True;
}
