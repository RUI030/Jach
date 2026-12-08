"""The task list the model builds in Plan, and the checks on it (decisions 0004, 0005).
A task is a dict: id, title, goal, implements (names), depends_on (task ids), actions (brief action names)."""
import os;
import re;
import from check { declared_names, missing_bodies, entry_of, test_blocks, endpoint_names }
import from commands { run_suite, not_ran_text }

glob MAX_IMPLEMENTS = int(os.environ.get("JACH_MAX_IMPLEMENTS", "4"));  # setting: functions one task may implement (pilot040 DECISIONS 2026-12-08)

"""Names in a model's list argument: separated by commas, spaces or new lines."""
def names_in(text: str) -> list[str] {
    return [n for n in re.split(r"[\s,]+", text.strip()) if n];
}

"""Functions declared without a body anywhere in the project: each must belong to one task."""
def open_names(project_dir: str) -> list[str] {
    return missing_bodies(project_dir, list(declared_names(project_dir).keys()));
}

"""What still keeps the plan from passing, as short lines."""
def plan_problems(project_dir: str, tasks: list[dict], actions: list[dict]) -> list[str] {
    out: list[str] = [];
    if not tasks { out.append("no task yet: call add_task"); }
    owned: dict = {};
    for t in tasks { for n in t["implements"] { owned.setdefault(n, []).append(t["id"]); } }
    for n in open_names(project_dir) {
        if n not in owned { out.append(f"`{n}` is declared without a body but no task implements it"); }
        elif len(owned[n]) > 1 { out.append(f"`{n}` is in more than one task: {', '.join(owned[n])}"); }
    }
    # Tests come before bodies: a testable function Plan adds is declared only. Without this the Tests phase finds nothing
    # to test and is skipped (thinking-off JacLLM wrote every server body in Plan on level2-checkin, 2026-11-20).
    ends = endpoint_names(project_dir);
    before = os.path.join(project_dir, ".jach-before-plan");
    if os.path.isfile(before) {
        old = open(before).read().split("\n");
        new = [n for n in ends if n not in old];
        bare = missing_bodies(project_dir, new);
        out += [f"`{n}` has a body; in Plan declare it only, ending in `;`, so its tests are written before its body" for n in new if n not in bare];
    }
    # Small tasks: a task that implements many functions takes many turns and often stalls (55 Sol runs: median 2 functions
    # for a first-try pass, 4 for a retry or stall).
    for t in tasks {
        if not t.get("done") and len(t["implements"]) > MAX_IMPLEMENTS {
            out.append(f"task {t['id']} implements {len(t['implements'])} functions ({', '.join(t['implements'])}); a task implements at most {MAX_IMPLEMENTS}. "
                + f"Split it: call add_task with id {t['id']} keeping at most {MAX_IMPLEMENTS} of them, and add tasks after it for the rest, "
                + "such as one task for a feature's server functions (its tests prove it) and one for its page part");
        }
    }
    # Every task proves itself: by an action, by the tests the Tests phase writes for a server endpoint it implements,
    # or, for a page part, by the action of a later task that depends on it.
    for t in tasks {
        if t.get("done") or t["actions"] or [n for n in t["implements"] if n in ends] { continue; }
        if not [x for x in tasks if x["actions"] and t["id"] in needs_of(tasks, x["id"])] {
            out.append(f"task {t['id']} has nothing that proves it works: give it a server function (its tests prove it), "
                + "or make a later task that has a browser action depend on it, so that action covers this task's page part");
        }
    }
    ids = [t["id"] for t in tasks];
    at: list[int] = [];
    for a in actions {
        who = [t["id"] for t in tasks if a["name"] in t["actions"]];
        if not who { out.append(f"action \"{a['name']}\" belongs to no task"); }
        elif len(who) > 1 { out.append(f"action \"{a['name']}\" is in more than one task: {', '.join(who)}"); }
        else {
            # Actions run in list order on one app, each on the data the earlier ones left.
            k = ids.index(who[0]);
            later = [actions[i]["name"] for (i, j) in enumerate(at) if j > k];
            if later { out.append(f"action \"{a['name']}\" is listed after \"{later[0]}\" and runs on the data it left, so its task {who[0]} cannot come before {[t['id'] for t in tasks if later[0] in t['actions']][0]}"); }
            at.append(k);
            continue;
        }
        at.append(-1);
    }

    return out;
}

"""Every task the given task depends on, directly or through others."""
def needs_of(tasks: list[dict], tid: str) -> list[str] {
    by_id = {t["id"]: t for t in tasks};
    out: list[str] = [];
    todo = list(by_id[tid]["depends_on"]) if tid in by_id else [];
    while todo {
        d = todo.pop();
        if d in out or d not in by_id { continue; }
        out.append(d);
        todo += by_id[d]["depends_on"];
    }
    return out;
}

"""The task list as text, one task per line."""
def list_text(tasks: list[dict]) -> str {
    if not tasks { return "Tasks: (none)"; }
    rows = [f"  {t['id']}: {t['title']}" + (" (done in an earlier run)" if t.get("done") else "") + f"  implements: {', '.join(t['implements']) or '-'}  after: {', '.join(t['depends_on']) or '-'}  actions: {', '.join(t['actions']) or '-'}" for t in tasks];
    return "Tasks:\n" + "\n".join(rows);
}

"""The list and what still fails, appended to every task-list tool result."""
def status_text(project_dir: str, tasks: list[dict], actions: list[dict]) -> str {
    probs = plan_problems(project_dir, tasks, actions);
    return list_text(tasks) + ("\nStill to do:\n" + "\n".join(["  " + p for p in probs]) if probs else "\nThe plan is complete; call submit.");
}

"""The `add_task` tool. Earlier tasks only in depends_on, so the list can never have a cycle."""
def add_task(project_dir: str, tasks: list[dict], args: dict, actions: list[dict]) -> dict {
    tid = str(args.get("id", "")).strip();
    title = str(args.get("title", "")).strip();
    goal = str(args.get("goal", "")).strip();
    impl_names = names_in(str(args.get("implements", "")));
    deps = names_in(str(args.get("depends_on", "")));
    acts = [a.strip() for a in str(args.get("actions", "")).split("\n") if a.strip()];
    if not tid or not title or not goal { return {"ok": False, "text": "failed: id, title and goal are required."}; }
    # An existing id changes that task in place, so a task others depend on can still be fixed.
    ids = [t["id"] for t in tasks];
    at = ids.index(tid) if tid in ids else len(tasks);
    if at < len(tasks) and tasks[at].get("done") { return {"ok": False, "text": f"failed: {tid} was done in an earlier run; add a new task for the change."}; }
    where = declared_names(project_dir);
    # A walker's ability, such as load_board.ensure_columns, stands for its walker: the walker is the unit that gets a body
    # (level4-kanban, 2026-11-20: the teacher named abilities and lost its last working reply to this refusal).
    impl_names = list(dict.fromkeys([n.split(".")[0] if "." in n and n.split(".")[0] in where else n for n in impl_names]));
    unknown = [n for n in impl_names if n not in where];
    if unknown {
        return {"ok": False, "text": f"failed: not declared in any file: {', '.join(unknown)}. Declare it first. Declared: {', '.join(sorted(where.keys()))}"};
    }
    later = [d for d in deps if d not in ids[:at]];
    if later { return {"ok": False, "text": f"failed: depends_on names tasks not added before {tid}: {', '.join(later)}. A task depends only on tasks added before it."}; }
    names = [a["name"] for a in actions];
    bad = [a for a in acts if a not in names];
    if bad { return {"ok": False, "text": f"failed: no action named {', '.join(bad)}. Actions: {', '.join(names)}"}; }
    row = {"id": tid, "title": title, "goal": goal, "implements": impl_names, "depends_on": deps, "actions": acts};
    if at < len(tasks) { tasks[at] = row; } else { tasks.append(row); }
    return {"ok": True, "text": ("changed " if at < len(ids) else "added ") + f"{tid}\n" + status_text(project_dir, tasks, actions)};
}

"""The `drop_task` tool. A task others depend on cannot be dropped."""
def drop_task(project_dir: str, tasks: list[dict], args: dict, actions: list[dict]) -> dict {
    tid = str(args.get("id", "")).strip();
    if tid not in [t["id"] for t in tasks] { return {"ok": False, "text": f"failed: no task {tid}.\n" + list_text(tasks)}; }
    if [t for t in tasks if t["id"] == tid and t.get("done")] { return {"ok": False, "text": f"failed: {tid} was done in an earlier run; add a new task for the change."}; }
    users = [t["id"] for t in tasks if tid in t["depends_on"]];
    if users { return {"ok": False, "text": f"failed: {', '.join(users)} depend on {tid}; drop them first, or call add_task with id {tid} to change it in place."}; }
    tasks[:] = [t for t in tasks if t["id"] != tid];
    return {"ok": True, "text": f"dropped {tid}\n" + status_text(project_dir, tasks, actions)};
}

"""The names among `names` that a test block mentions."""
def named_in(body: str, names: list[str]) -> list[str] {
    return [n for n in names if re.search(r"\b" + re.escape(n) + r"\b", body)];
}

"""What still keeps the Tests phase from passing, as short lines. `required` are the functions to test;
`before` maps each test that existed when the session began to its text (empty on a new app); `retired` are tests the request drops.
A new or changed test must fail now; an old test left as it was must still pass. The suite runs only when everything else holds."""
def tests_problems(project_dir: str, required: list[str], before: dict = {}, retired: list[str] = []) -> list[str] {
    blocks = test_blocks(project_dir);
    out: list[str] = [];
    if not blocks and not before { return ["no test yet: write `test \"name\" { ... }` blocks in a .test.jac file"]; }
    out += [f"test \"{b['name']}\" is retired by this request; delete it" for b in blocks if b["name"] in retired];
    out += [f"test \"{b['name']}\" is in {b['file']}; tests go in .test.jac files" for b in blocks if not b["file"].endswith(".test.jac")];
    named = [n for b in blocks for n in named_in(b["body"], required)];
    out += [f"`{n}` is called in no test" for n in required if n not in named];
    gave = [n for n in required if n not in missing_bodies(project_dir, required)];
    if gave { out.append(f"these have bodies now: {', '.join(gave)}; write no bodies in this phase, put the `;` back"); }
    if out or not blocks { return out; }
    fresh = [b["name"] for b in blocks if before.get(b["name"]) != b["body"]];
    s = run_suite(project_dir);
    if not s["ran"] { return [not_ran_text(s, "no tests found")]; }
    out += [f"test \"{k}\" passes already; before the code is written it tests nothing, so make it check what the description promises" for k in fresh if s["rows"].get(k) == "passed"];
    out += [f"test \"{k}\" fails now though you did not change it; if this request changes what it tests, rewrite it, otherwise it must still pass" for (k, v) in s["rows"].items() if k not in fresh and v != "passed"];
    return out;
}

"""Which task's tests each test is: the first task in plan order after which every function it calls has a body.
`order` is [(task id, implements)] in plan order. Returns {task id: [test names]}."""
def assign_tests(project_dir: str, order: list[tuple], only: list[str] | None = None) -> dict {
    owner: dict = {};
    for (tid, impl) in order { for n in impl { owner.setdefault(n, tid); } }
    ids = [tid for (tid, impl) in order];
    out: dict = {tid: [] for tid in ids};
    if not ids { return out; }
    names = list(owner.keys());
    for b in test_blocks(project_dir) {
        if only is not None and b["name"] not in only { continue; }
        at = [ids.index(owner[n]) for n in named_in(b["body"], names)];
        # A test that names none of the tasks' functions: the first task on a new app, the last one on a change.
        out[ids[max(at) if at else (0 if only is None else len(ids) - 1)]].append(b["name"]);
    }
    return out;
}
