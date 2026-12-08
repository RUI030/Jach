"""Run a project: an optional Plan session, then each task in its own fresh session (decisions 0004, 0005).
Task status comes from checks the harness runs; the handover between attempts is facts the harness saw."""
import os;
import json;
import from tree { Project, Feature, Task, Step, Has }
import from log { RunLog }
import from session { Session }
import from tools { run_tool }
import from check { missing_bodies, entry_of, open_endpoints, test_blocks, endpoint_names }
import from planning { assign_tests, named_in, MAX_IMPLEMENTS }
import from commands { run_suite }
import from browse { run_actions }
import from admin { takeover, snapshot }
import from brief { write_brief, due as brief_due }
import from coverage { requirement_items, items_text }

glob CONVENTION_ROW = "the server keeps Jac conventions: a login-only endpoint takes no user name as a parameter, no endpoint returns a node (return a view obj), and the scaffold's ping demo is gone";
glob MODE = os.environ.get("JACH_MODE", "fresh");  # setting: fresh (a fresh session per task) or single (one session works through the tasks; pilot040 DECISIONS 2026-12-08)
glob MAX_ATTEMPTS = int(os.environ.get("JACH_ATTEMPTS", "2"));  # setting: fresh sessions per task before it counts as stalled

"""Files whose text differs between two snapshots."""
def changed_files(before: dict, after: dict) -> list[str] {
    return sorted([p for p in set(list(before.keys()) + list(after.keys())) if before.get(p) != after.get(p)]);
}

"""One browser action as one line: its name and its steps."""
def action_line(a: dict) -> str {
    # Written the way the browse tool takes steps, so a step can be copied into it as it is.
    return f"  {a['name']}: " + "; ".join([(f"{s[0]} {s[1]} | {s[2]}" if s[0] in ("fill", "drag", "draw") and len(s) > 2 else " ".join(s)) for s in a["steps"]]);
}

"""The checks submit runs, in order, as the card's `Done when` list (the same order as tools.run_tool and Session.act).
`earlier` are the finished tasks' actions. A task with actions of its own runs them first, since actions run on the data the
earlier ones leave; a task with none runs no browser action. The finished tasks' tests and the full action list run once, after the
last task (cli.jac), not on every submit."""
def done_when(t: Task, bare: list[str], entry_file: str, earlier: list[dict], with_actions: bool, earlier_tests: list[str] = [], order: list[str] = []) -> str {
    rows = ["jac check passes on the whole project",
            f"{entry_file} imports every server function the client calls",
            "every public def and walker has a one-sentence description above it",
            "no parameter or variable is named with a JavaScript reserved word (such as `new`)"];
    if os.environ.get("JACH_CONVENTIONS", "1") != "0" { rows.append(CONVENTION_ROW); }
    if bare { rows.append("these have bodies: " + ", ".join(bare)); }
    if t.tests { rows.append("these tests pass (written before the tasks, in .test.jac files, which cannot change): " + ", ".join([f'"{n}"' for n in t.tests])); }
    if earlier_tests { rows.append("the finished tasks' tests still pass: " + ", ".join([f'"{n}"' for n in earlier_tests])); }
    if with_actions and t.actions {
        mine = [a["name"] for a in t.actions];
        rows.append("these browser actions pass, run in this order on one fresh copy of the app, each on the data the ones before it left; the server restarts before the last one:\n"
            + "\n".join([("   " + action_line(a)) + ("" if a["name"] in mine else " (from a finished task)") for a in in_order(t.actions + earlier, order)]));
    }
    return "Done when (submit checks these in order and stops at the first that fails):\n" + "\n".join([f"  {i + 1}. {r}" for (i, r) in enumerate(rows)]);
}

"""Actions in the order the requirement lists them: they run in that order, each on the data the earlier ones left."""
def in_order(acts: list[dict], order: list[str]) -> list[dict] {
    return [a for n in order for a in acts if a["name"] == n] + [a for a in acts if a["name"] not in order];
}

"""The task card: what to do, what is done, what earlier attempts ended with, and when it is done."""
def task_intro(t: Task, requirement: str, done: list[Task], attempts: list[dict], bare: list[str], entry_file: str, with_actions: bool, order: list[str] = []) -> str {
    s = f"App: {requirement}\n\n" if requirement else "";
    s += f"Task {t.tid}: {t.title}\nGoal: {t.goal}";
    if bare { s += f"\nGive bodies to: {', '.join(bare)}. They are declared already; keep each signature and write its body in place of the `;`."; }
    changed = [n for n in t.implements if n not in bare];
    if changed { s += f"\nChange: {', '.join(changed)}. They have bodies already; rewrite them as the goal needs."; }
    if done { s += "\nDone already: " + "; ".join([f"{d.tid} {d.title}" for d in done]); }
    for a in attempts {
        s += f"\nEarlier attempt {a['n']}: {a['outcome']} after {a['turns']} replies; files changed: {', '.join(a['changed']) or 'none'}; last result: {a['last']}";
    }
    return s + "\n\n" + done_when(t, bare, entry_file, [a for d in done for a in d.actions], with_actions, [], order);
}

"""The card of the final review: the requirement as numbered items, and what submit checks."""
def review_intro(spec: dict, items: list[str], tasks: list[Task], entry_file: str, actions: list[dict]) -> str {
    rows = ["jac check passes on the whole project",
            f"{entry_file} imports every server function the client calls",
            "every public def and walker has a one-sentence description above it",
            "no parameter or variable is named with a JavaScript reserved word (such as `new`)"]
           + ([CONVENTION_ROW] if os.environ.get("JACH_CONVENTIONS", "1") != "0" else [])
           + ["every test passes",
              "every endpoint is called from a page",
              "the coverage list names, for every requirement item above, the file and line that build it (`N. done <file>:<line>`); an item marked `N. missing` fails",
              "every browser action passes, in order on one fresh copy of the app; the server restarts before the last one"];
    return (f"App: {spec['goal']}\n\nAll {len(tasks)} tasks are done: " + "; ".join([f"{t.tid} {t.title}" for t in tasks])
            + "\n\nReview the app against the requirement, item by item. The whole app does not fit in this session, so check each item where it is built: "
            + "`list` shows every declaration and the line it starts on, `search` finds where a label or name is used, and `read` with `start` and `end` shows just those lines. "
            + "Build what is missing or only partly done, "
            + "fix what does not do what the item says, and remove code nothing uses. Then call submit with the coverage list.\n\nRequirement items:\n"
            + items_text(items) + "\n\nDone when (submit checks these in order and stops at the first that fails):\n"
            + "\n".join([f"  {i + 1}. {r}" for (i, r) in enumerate(rows)]));
}

"""The card head of the Plan session. On a change request (spec has `base_goal`) the app exists and its actions already pass."""
def plan_intro(spec: dict) -> str {
    new = spec.get("new_actions", [a["name"] for a in spec["actions"]]);
    if spec.get("base_goal") {
        head = (f"The app exists. It was built for: {spec['base_goal']}\n\nChange request: {spec['goal']}\n\n"
            + "Browser actions the changed app must pass. They run in this order on one app, each on the data the ones before it left; those marked (passes now) already pass and must keep passing:\n"
            + "\n".join([action_line(a) + ("" if a["name"] in new else " (passes now)") for a in spec["actions"]])
            + ("\nRetired by this request, no longer checked: " + ", ".join(spec["retire"]) if spec.get("retire") else "") + "\n\n"
            + "Tasks done in the earlier run: " + "; ".join([f"{r['id']} {r['title']}" for r in spec.get("base_tasks", [])]) + f". Number the new tasks from T{len(spec.get('base_tasks', [])) + 1:02d}.\n\n"
            + "Plan it in three steps:\n"
            + "1. JACH.md above maps the app; read the files the change touches, then declare what the change needs: each new node or field, and each new function with a description, a typed signature and no body, ending in `;`; a read or update more than one hop from root is a `walker:pub`. "
            + "Where an existing function's behaviour changes, change only its description. The project must keep compiling, so a changed signature, a removal and the code that uses them are done in a task.\n");
    } else {
        head = (f"Requirement: {spec['goal']}\n\n"
            + "Browser actions the finished app must pass. They run in this order on one app, each on the data the ones before it left:\n" + "\n".join([action_line(a) for a in spec["actions"]]) + "\n\n"
            + "Plan it in three steps:\n"
            + "1. Read the app's files, then declare in them what the app needs: each node with its fields, and each function with a description, a typed signature and no body, ending in `;`, such as `def:pub add_item(title: str) -> Item;`. "
            + "A read or update one hop from root is a `def:pub`; one that goes further, such as a post's comments, is a `walker:pub` whose abilities you declare without bodies, such as `can collect with Post entry;`. Keep the code that is already there.\n");
    }
    return (head
        + "2. Call add_task once per task. Keep tasks small: one visible piece, such as a form, a table or a toggle, or one piece of logic, such as game rules or a calculation; about 10 turns of work, "
        + f"and at most {MAX_IMPLEMENTS} functions in implements. In implements, name the functions it gives bodies to and the existing functions it changes, such as the page component. "
        + "A feature with server functions and a page part is often two tasks: the server functions first, then the page part. Add a task only after the tasks it depends on, and give no task an action listed before an action of an earlier task. "
        + "Every task needs a proof, and it need not be its own browser action: a server function it implements (the Tests phase writes its tests), "
        + "or, for a page part, a browser action of a later task that depends on it. Each new action above belongs to exactly one task.\n"
        + f"3. Call submit. It checks the declarations, that every function without a body is in exactly one task, that no task implements more than {MAX_IMPLEMENTS}, that every task has a proof, and that every new action is in exactly one task.");
}

"""The card of the Tests session: what to test, where, and when it is done."""
def tests_intro(spec: dict, required: list[str], retired: list[str] = []) -> str {
    if spec.get("base_goal") {
        return (f"The app exists. It was built for: {spec['base_goal']}\n\nChange request: {spec['goal']}\n\n"
            + "Write the unit tests for this change now, before any code changes. They are frozen after this phase, and each task is built until its tests pass.\n"
            + "- New behaviour, or a bug the request fixes: add a test that checks it; it must fail now.\n"
            + "- Behaviour the request changes: rewrite the tests of the old behaviour; they must fail now.\n"
            + "- Behaviour the request keeps: leave its tests as they are; they must still pass.\n"
            + "- Behaviour the request removes: delete its tests.\n"
            + ("- Delete these tests, retired by the request: " + ", ".join(retired) + "\n" if retired else "")
            + ("" if not required else f"- Each of these new functions, declared without a body, is called in at least one test: {', '.join(required)}\n")
            + "If the change is only on the page and no server function changes, write no test and call submit; the browser actions check it.\n"
            + "Tests go in `<module>.test.jac` next to the module they test; guide(topic=\"jac-testing\") shows how they are written. "
            + "Each test starts with no stored data: it creates everything it checks, such as every member an expense is split among.\n\n"
            + "Done when (submit checks these in order and stops at the first that fails):\n"
            + "  1. jac check passes on the whole project\n"
            + "  2. every public def and walker has a one-sentence description above it\n"
            + "  3. every test is in a .test.jac file, the new functions are each called in a test and still have no bodies, the retired tests are gone\n"
            + "  4. every new or changed test fails now, and every other test still passes");
    }
    return (f"Requirement: {spec['goal']}\n\n"
        + f"Write the unit tests now, before any body exists. Functions to test, declared without bodies: {', '.join(required)}. "
        + "Read their declarations and descriptions, then test what each description promises: the values it returns and what it stores.\n"
        + "Put the tests in `<module>.test.jac` next to the module that declares the functions, such as `server.test.jac` for `server.jac`; "
        + "it sees that module's declarations without imports. guide(topic=\"jac-testing\") shows how tests are written. "
        + "Each test starts with no stored data: it creates everything it checks, such as every member an expense is split among.\n\n"
        + "Done when (submit checks these in order and stops at the first that fails):\n"
        + "  1. jac check passes on the whole project\n"
        + "  2. every public def and walker has a one-sentence description above it\n"
        + "  3. every test is in a .test.jac file\n"
        + f"  4. each of these is called in at least one test: {', '.join(required)}\n"
        + "  5. they still have no bodies\n"
        + "  6. every test fails now: with no bodies written, a test that passes tests nothing");
}

"""Single mode: what a finished task left, as the line the next card starts with: what was built, the files and functions it changed, its tests."""
def task_summary(t: Task, changed: list[str], where: str = "") -> str {
    s = f"Task {t.tid} ({t.title}) is done" + (f" {where}" if where else "") + ". ";
    s += "Files changed: " + (", ".join(changed) if changed else "none") + ". ";
    if t.implements { s += "Functions written or changed: " + ", ".join(t.implements) + ". "; }
    if t.tests { s += "Its tests pass: " + "; ".join([f'"{n}"' for n in t.tests]) + ". "; }
    if t.actions { s += "Its browser actions pass: " + ", ".join([a["name"] for a in t.actions]) + "."; }
    return s.strip();
}

"""Single mode: a passed task folded for the rest of the conversation: its card, then the reply that passed submit and its result."""
def folded_task(card: str, turns: list[dict]) -> list[dict] {
    out: list[dict] = [{"role": "user", "content": card}];
    ok = [x for x in turns if x["call"] and x["tool"] == "submit" and x["status"] == "ok"];
    if ok {
        out.append({"role": "assistant", "content": "", "tool_calls": [{"type": "function", "function": {"name": "submit", "arguments": ok[-1]["args"]}}]});
        out.append({"role": "tool", "content": ok[-1]["result"]});
    }
    return out;
}

"""The harness's own check that a task is done, used on resume: submit's checks, bodies, browser actions."""
def task_passes(project_dir: str, t: Task, port: int, acts: list[dict]) -> bool {
    if run_tool(project_dir, "submit", {}, port)["status"] != "ok" { return False; }
    if missing_bodies(project_dir, t.implements) { return False; }
    if t.tests and not all([run_suite(project_dir)["rows"].get(n) == "passed" for n in t.tests]) { return False; }
    return all([r["status"] == "ok" for r in run_actions(project_dir, port, acts)]) if acts else True;
}

"""The task list as data and as a page for people (decision 0005 section 3)."""
def save_tasks(run_dir: str, tasks: list[Task]) {
    rows = [{"id": t.tid, "title": t.title, "goal": t.goal, "implements": t.implements,
             "depends_on": t.depends_on, "actions": [a["name"] for a in t.actions], "tests": t.tests, "status": t.status, "attempts": t.attempts, "note": t.note} for t in tasks];
    with open(os.path.join(run_dir, "tasks.json"), "w") as f { f.write(json.dumps(rows, indent=2)); }
    md = "| Task | Title | After | Status | Attempts | Note |\n|---|---|---|---|---|---|\n"
        + "\n".join([f"| {r['id']} | {r['title']} | {', '.join(r['depends_on'])} | {r['status']} | {r['attempts']} | {r['note']} |" for r in rows]);
    with open(os.path.join(run_dir, "tasks.md"), "w") as f { f.write(md + "\n"); }
}

"""The task list as rows for JACH.md."""
def task_rows(tasks: list[Task]) -> list[dict] {
    return [{"id": t.tid, "title": t.title, "status": t.status} for t in tasks];
}

"""Rewrite JACH.md before a session, so the session starts from the project as it is now (brief.jac)."""
def refresh_brief(project_dir: str, run_dir: str, spec: dict, rows: list[dict], live: bool = True) {
    hist = os.path.join(project_dir, ".jach", "history.md");
    run_id: str = run_dir.rstrip("/").split("/")[-1] if live else "";
    # Before a session it is rewritten when JACH_BRIEF_REFRESH says so; at the end of a run, always.
    if live and not brief_due(project_dir) { return; }
    write_brief(project_dir, spec, rows, open(hist).read() if os.path.isfile(hist) else "", run_id);
}

"""Run the whole project. `opts`: plan, resume, feedback, dry, port, admin. Returns outcome, turns, tasks."""
def run_project(spec: dict, project_dir: str, run_dir: str, log: RunLog, server: str, opts: dict) -> dict {
    p = Project(name="app", dir=project_dir, brief=spec["goal"]);
    f = Feature(fid="F1", title=spec["title"]);
    root +>:Has:+> p;
    p +>:Has:+> f;
    by_name = {a["name"]: a for a in spec["actions"]};
    order = [a["name"] for a in spec["actions"]];
    port = opts["port"];
    turns = 0;
    if spec.get("tasks") {
        plan_rows = spec["tasks"];
    } elif opts["plan"] {
        pt = Task(tid="PLAN", title="Plan", goal=spec["goal"]);
        f +>:Has:+> pt;
        pt +>:Has:+> Step(kind="plan");
        new = spec.get("new_actions", order);
        # The testable functions that exist before Plan: the ones Plan adds must come without bodies (planning.plan_problems).
        with open(os.path.join(project_dir, ".jach-before-plan"), "w") as fb { fb.write("\n".join(endpoint_names(project_dir))); }
        refresh_brief(project_dir, run_dir, spec, spec.get("base_tasks", []));
        w = pt spawn Session(server=server, log=log, project_dir=project_dir, sid="PLAN", phase="plan", intro=plan_intro(spec),
                             actions=[a for a in spec["actions"] if a["name"] in new], tasks=[dict(r) for r in spec.get("base_tasks", [])], dry=opts["dry"], port=port, teacher=opts.get("teacher", ""));
        turns += w.n;
        pt.status = "passed" if w.outcome == "passed" else "stalled";
        log.event("plan", "harness", {"outcome": w.outcome, "tasks": w.tasks});
        if w.outcome != "passed" { return {"outcome": "stalled:plan", "turns": turns, "tasks": []}; }
        plan_rows = w.tasks;
    } else {
        plan_rows = spec.get("base_tasks", []) + [{"id": f"T{len(spec.get('base_tasks', [])) + 1:02d}", "title": spec["title"], "goal": spec["goal"], "actions": spec.get("new_actions", order)}];
    }
    tasks: list[Task] = [];
    for r in plan_rows {
        t = Task(tid=r["id"], title=r["title"], goal=r["goal"], implements=r.get("implements", []),
                 depends_on=r.get("depends_on", []), actions=[by_name[n] for n in r.get("actions", []) if n in by_name]);
        # A task done in the earlier run of a change request stays done, with its tests.
        t.tests = r.get("tests", []);
        if r.get("done") { t.status = "passed"; }
        f +>:Has:+> t;
        tasks.append(t);
    }
    # Tests phase (decision 0004): tests for the server functions still without a body, written before any body and frozen after.
    tested = [n for b in test_blocks(project_dir) for n in named_in(b["body"], open_endpoints(project_dir))];
    required = [n for n in open_endpoints(project_dir) if n not in tested];
    change = bool(spec.get("base_goal"));
    before = {b["name"]: b["body"] for b in test_blocks(project_dir)};
    retired = [n for n in spec.get("retire", []) if n in before];
    if required or (change and not opts["resume"]) {
        tt = Task(tid="TESTS", title="Tests", goal=spec["goal"], implements=required);
        f +>:Has:+> tt;
        tt +>:Has:+> Step(kind="tests");
        refresh_brief(project_dir, run_dir, spec, task_rows(tasks));
        w = tt spawn Session(server=server, log=log, project_dir=project_dir, sid="TESTS", phase="tests", intro=tests_intro(spec, required, retired),
                             before_tests=before, retired=retired, dry=opts["dry"], port=port, teacher=opts.get("teacher", ""));
        turns += w.n;
        tt.status = "passed" if w.outcome == "passed" else "stalled";
        log.event("tests", "harness", {"outcome": w.outcome, "tests": [b["name"] for b in test_blocks(project_dir)]});
        if w.outcome != "passed" { return {"outcome": "stalled:tests", "turns": turns, "tasks": []}; }
        if opts.get("commit") {
            names = [b["name"] for b in test_blocks(project_dir)];
            opts["commit"](f"Tests: {len(names)} tests", "\n".join(["- " + n for n in names]));
        }
    }
    # On resume the stored task list keeps each task's tests.
    if change and not opts["resume"] {
        # New and rewritten tests go to the new tasks; the earlier tasks keep the tests left as they were.
        now = {b["name"]: b["body"] for b in test_blocks(project_dir)};
        fresh = [n for n in now if before.get(n) != now[n]];
        new_tasks = [t for t in tasks if t.status != "passed"];
        owned = assign_tests(project_dir, [(t.tid, t.implements) for t in new_tasks], fresh) if new_tasks else {};
        for t in tasks { t.tests = owned.get(t.tid, []) if t.status != "passed" else [n for n in t.tests if n in now and n not in fresh]; }
    } elif not opts["resume"] {
        owned = assign_tests(project_dir, [(t.tid, t.implements) for t in tasks]);
        for t in tasks { t.tests = owned.get(t.tid, []); }
    }
    frozen = any([t.tests for t in tasks]);
    if opts["resume"] {
        # Never trust a stored status: re-run each task's checks.
        # Actions chain, so a task's actions are checked with those of the tasks before it.
        for (i, t) in enumerate(tasks) { t.status = "passed" if task_passes(project_dir, t, port, in_order([a for x in tasks[:i + 1] for a in x.actions], order)) else "pending"; }
        log.event("resume", "harness", {"passed": [t.tid for t in tasks if t.status == "passed"]});
    }
    save_tasks(run_dir, tasks);
    requirement = (f"{spec['base_goal']}\n\nChange request: {spec['goal']}" if change else spec["goal"]) if len(tasks) > 1 or change else "";
    # Single mode: one conversation (session SINGLE) takes the tasks in order. A passed task folds to its card and its passing
    # submit; the next card starts with a summary of it. A task the conversation stalls on is retried in fresh sessions as in
    # fresh mode, and the conversation goes on with a summary of what that session did.
    convo: list[dict] = [];
    note = "";
    replies = 0;
    while True {
        done = [t for t in tasks if t.status == "passed"];
        ready = [t for t in tasks if t.status == "pending" and all([d in [x.tid for x in done] for d in t.depends_on])];
        if not ready { break; }
        t = ready[0];  # plan order
        # Read once when the task starts: which of its functions still have no body.
        bare = missing_bodies(project_dir, t.implements);
        attempts: list[dict] = [];
        card = "";
        start = snapshot(project_dir);
        while t.attempts < MAX_ATTEMPTS {
            t.attempts += 1;
            t +>:Has:+> Step(kind="task");
            refresh_brief(project_dir, run_dir, spec, task_rows(tasks));
            before = snapshot(project_dir);
            # Single mode: the first attempt is a turn of the shared conversation; a retry is a fresh session.
            single = MODE == "single" and t.attempts == 1;
            intro = task_intro(t, "" if (single and convo) else requirement, done, attempts, bare, entry_of(project_dir), opts["feedback"], order);
            w = t spawn Session(server=server, log=log, project_dir=project_dir, sid=("SINGLE" if single else f"{t.tid}-{t.attempts}"),
                                intro=((note + "\n\nNext task.\n\n" if note else "") + intro if single else intro),
                                history=(list(convo) if single else []), n=(replies if single else 0), n0=(replies if single else 0),
                                actions=(in_order(t.actions + [a for d in done for a in d.actions], order) if opts["feedback"] and t.actions else []),
                                tests=t.tests, frozen=frozen,
                                dry=opts["dry"], port=port, teacher=opts.get("teacher", ""));
            turns += w.n - w.n0;
            if single { replies = w.n; }
            card = w.card;
            if w.outcome == "passed" {
                t.status = "passed";
                if single { convo += folded_task(w.card, w.turns); note = ""; }
                break;
            }
            # Status comes from checks, not from who pressed submit: a session can stall right after the edit that
            # fixed the task (level3-booking: the teacher's last allowed reply fixed the page, then the round ended).
            if task_passes(project_dir, t, port, in_order(t.actions + [a for d in done for a in d.actions], order)) {
                t.status = "passed";
                t.note = f"passed the checks after attempt {t.attempts} ended ({w.outcome})";
                if single { convo += folded_task(w.card, w.turns); note = ""; }
                break;
            }
            # The last failure in the harness's own words: the tool, its error code and message.
            bad = [x for x in w.turns if x["status"] not in ["ok", "not-run"]];
            last = f"{bad[-1]['tool']} {bad[-1]['target']}: {bad[-1]['code']} {bad[-1]['message']}".strip()[:300] if bad else "none";
            attempts.append({"n": t.attempts, "outcome": w.outcome, "turns": w.n - w.n0, "changed": changed_files(before, snapshot(project_dir)), "last": last});
            t.status = "pending";
        }
        if t.status != "passed" and opts["admin"] {
            fix = takeover(log, opts["admin"], project_dir, card, attempts[-1]["last"] if attempts else "", port, in_order(t.actions + [a for d in done for a in d.actions], order), t.tests + [n for d in done for n in d.tests]);
            if fix["ok"] { t.status = "passed"; t.note = f"admin fixed in {fix['attempts']}"; }
        }
        if t.status != "passed" {
            t.status = "stalled";
            t.note = "; ".join([f"attempt {a['n']}: {a['outcome']}" for a in attempts]);
        }
        if MODE == "single" and t.status == "passed" {
            # Passed in the conversation: the summary heads the next card. Passed in a fresh session: the conversation's
            # stalled turns are dropped, and the summary says where it was done.
            note = (note + "\n" if note and t.attempts > 1 else "") + task_summary(t, changed_files(start, snapshot(project_dir)), "" if t.attempts == 1 else "(finished in a separate session)");
        }
        log.event("task", "harness", {"task": t.tid, "status": t.status, "attempts": t.attempts, "note": t.note, "mode": MODE});
        save_tasks(run_dir, tasks);
        if t.status == "passed" and opts.get("commit") {
            opts["commit"](f"{t.tid}: {t.title}", t.goal + ("\n\nChecks: " + ", ".join([a["name"] for a in t.actions] + t.tests) if t.actions or t.tests else ""));
        }
    }
    left = [t.tid for t in tasks if t.status != "passed"];
    # Final review (rebuilds, level 7 and up; JACH_REVIEW=0 turns it off): every task can pass while items of the
    # requirement were never built. One fresh session checks the whole requirement and builds what is missing.
    if not left and int(spec.get("level", 0)) >= 7 and os.environ.get("JACH_REVIEW", "1") != "0" {
        items = requirement_items(spec["goal"]);
        rt = Task(tid="REVIEW", title="Review the app against the requirement", goal="Every requirement item is built.");
        f +>:Has:+> rt;
        rt +>:Has:+> Step(kind="task");
        w = rt spawn Session(server=server, log=log, project_dir=project_dir, sid="REVIEW", phase="review",
                             intro=review_intro(spec, items, tasks, entry_of(project_dir), spec["actions"]),
                             actions=(in_order(list(spec["actions"]), order) if opts["feedback"] else []),
                             tests=[n for t in tasks for n in t.tests], frozen=frozen, items=len(items),
                             dry=opts["dry"], port=port, teacher=opts.get("teacher", ""));
        turns += w.n;
        rt.status = "passed" if w.outcome == "passed" else "stalled";
        log.event("task", "harness", {"task": "REVIEW", "status": rt.status, "items": len(items)});
        tasks.append(rt);
        save_tasks(run_dir, tasks);
        if rt.status == "passed" and opts.get("commit") { opts["commit"]("REVIEW: requirement checked item by item", "Every requirement item is built."); }
        if rt.status != "passed" { return {"outcome": "stalled:REVIEW", "turns": turns, "tasks": tasks}; }
    }
    # The last word of the run in JACH.md: every task's final state, no run working on it.
    refresh_brief(project_dir, run_dir, spec, task_rows(tasks), False);
    if opts.get("commit") { opts["commit"]("Update JACH.md", ""); }
    return {"outcome": "passed" if not left else "stalled:" + ",".join(left), "turns": turns, "tasks": tasks};
}
