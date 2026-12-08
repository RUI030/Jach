"""CLI entry: run one task spec on a fresh copy of the template, or resume an earlier run.

  jac run jach/core/cli.jac <spec.json>
Settings (environment): JACH_MODEL_SERVER (a llama-server address, or another model spec from llm.jac: anthropic:<model>, openai:<model>, claude-cli:<model>, codex-cli), JACH_PORT, JACH_PLAN=1 (plan first when the spec has no task list),
JACH_PROJECT=<project folder> (a git project, see gitproj.jac: the run works on its own branch and worktree, commits the scaffold, the tests and each passed task, and merges into the project when it passes),
JACH_RESUME=<run dir> (continue that run's project and task list),
JACH_JAC=<path to a jac> (the Jac that builds the app; default Jac 0.40, `path` for the one on PATH; see jacbin.jac),
JACH_LEFTOVER=skip (in a git project a new build or change request first finishes the newest run that stopped before reaching main; skip leaves it),
JACH_BRIEF_REFRESH=commit|milestone|session (when JACH.md is rewritten before a session: on a new commit of the code (default), only when a run ends, or every session),
JACH_BASE=<run dir> (a change request: the spec's goal and actions change that finished run's app; its `retire` lists old actions and tests that no longer apply), JACH_ADMIN, JACH_ADMIN_ONLY=1,
JACH_BROWSER_FEEDBACK (default 1), JACH_DRY=1,
JACH_ATTEMPTS (sessions per task, default 2), JACH_MODE=single (one session works through the tasks; default fresh, a session per task), JACH_MAX_IMPLEMENTS (functions per task in a plan, default 4), JACH_TEACHER=<model server URL or model spec> (where the student would stall, that model writes the next replies until one passes a check; tools/teacher_server.py serves Codex or a Claude model), JACH_REVIEW=<model> (after the run, that model uses the app and writes review.md; no effect on the outcome), JACH_TEMPERATURE (default 0.6; 0.7 after a failed reply), JACH_TUNED=1 (the model was trained on this Jac version: no read-first request, no preloaded pitfalls), JACH_MAX_TURNS / JACH_MAX_FAILURES / JACH_STEP_TOKENS (session limits, default 40 / 5 / 32000)."""
import os;
import json;
import sys;
import time;
import shutil;
import subprocess;
import from log { RunLog }
import from browse { run_actions, ACCOUNTS }
import from admin { takeover }
import from check { jac_version, project_files, test_blocks }
import from commands { run_suite }
import from review { review }
import from runner { run_project, MAX_ATTEMPTS, MODE }
import from session { MAX_FAILURES, MAX_TURNS, STEP_TOKENS }
import from jacbin { use_app_jac }
import from gitproj { start_run, commit, finish_run, main_has_app, main_run, leftover }

"""The project's name: in a git project the title in .jach/spec.json, else the first build's title carried by the base spec."""
def project_title(gproj: str, base_spec: dict) -> str {
    path = os.path.join(gproj, ".jach", "spec.json") if gproj else "";
    if path and os.path.isfile(path) { return str(json.loads(open(path).read()).get("title", "")); }
    return str(base_spec.get("project_title", base_spec.get("title", "")));
}

with entry {
    # One line at a time, so a launch's log shows the run as it goes (jac run otherwise buffers a redirected stdout).
    sys.stdout.reconfigure(line_buffering=True);
    # The harness re-runs itself (a leftover run) with its own Jac; every other `jac` it starts is the app Jac (jacbin.jac).
    if not os.environ.get("JACH_HARNESS_JAC", "") { os.environ["JACH_HARNESS_JAC"] = shutil.which("jac") or "jac"; }
    print(use_app_jac());
    here_dir = os.path.dirname(os.path.abspath(__file__));
    repo = os.path.dirname(os.path.dirname(here_dir));
    resume = os.environ.get("JACH_RESUME", "");
    spec_path = sys.argv[-1] if sys.argv[-1].endswith(".json") else os.path.join(repo, "jach", "tasks", "level1-hello.json");
    spec = json.loads(open(spec_path).read());
    base = os.environ.get("JACH_BASE", "");
    gproj = os.path.abspath(os.environ["JACH_PROJECT"]) if os.environ.get("JACH_PROJECT", "") else "";
    # Re-entry: a run that stopped before reaching main is finished first, in its own process, then this request goes on.
    left = leftover(gproj) if gproj and not resume and os.environ.get("JACH_LEFTOVER", "finish") != "skip" else "";
    left_id: str = left.rstrip("/").split("/")[-1] if left else "";
    if left {
        print(f"leftover: run {left_id} stopped before reaching main; finishing it first (JACH_LEFTOVER=skip to leave it)");
        env: dict[str, str] = dict(os.environ);
        env["JACH_RESUME"] = left;
        subprocess.run([os.environ["JACH_HARNESS_JAC"], "run", here_dir + "/cli.jac", left + "/spec.json"], env=env);
        if main_run(gproj) != left_id {
            print(f"the leftover run {left_id} did not reach main; this request was not started");
            sys.exit(1);
        }
        print(f"leftover run {left_id} reached main; going on with this request");
        # A change request now starts from the app the leftover run built.
        if base { base = left; }
    }
    if gproj and not resume and not base and main_has_app(gproj) {
        print("this project is already built on its main branch; change it with a change request");
        sys.exit(1);
    }
    if resume {
        run_dir = os.path.abspath(resume);
        run_id = os.path.basename(run_dir.rstrip("/"));
        project_dir = os.path.join(run_dir, "project");
        # The spec the run started with (merged with its base on a change request).
        if os.path.isfile(os.path.join(run_dir, "spec.json")) { spec = json.loads(open(os.path.join(run_dir, "spec.json")).read()); }
        if os.path.isfile(os.path.join(run_dir, "tasks.json")) { spec["tasks"] = json.loads(open(os.path.join(run_dir, "tasks.json")).read()); }
    } elif base {
        # A change request starts from a finished run's app, its task list and its actions.
        base_dir = os.path.abspath(base);
        run_id = time.strftime("%Y%m%d-%H%M%S");
        if gproj {
            # In a git project the change starts on a branch from the base run's branch.
            (run_dir, project_dir) = start_run(gproj, run_id, "jach/run-" + os.path.basename(base_dir.rstrip("/")));
            if not project_dir { print("git refused the worktree: " + open(os.path.join(run_dir, "git-error.txt")).read()); sys.exit(1); }
        } else {
            run_dir = os.path.join(repo, "runs", run_id);
            project_dir = os.path.join(run_dir, "project");
            os.makedirs(run_dir, exist_ok=True);
            # Stored data is keyed by the folder, so the copy starts with none; .jac also holds the installed packages.
            shutil.copytree(os.path.join(base_dir, "project"), project_dir, symlinks=True);
        }
        if os.path.isfile(os.path.join(base_dir, "spec.json")) { base_spec = json.loads(open(os.path.join(base_dir, "spec.json")).read()); }
        else {
            first = json.loads(open(os.path.join(base_dir, "events.jsonl")).readline());
            base_spec = json.loads(open(os.path.join(repo, "jach", "tasks", first["task_spec"] + ".json")).read());
        }
        base_rows = json.loads(open(os.path.join(base_dir, "tasks.json")).read());
        if [r for r in base_rows if r["status"] != "passed"] { print("the base run has tasks that did not pass; finish it first (JACH_RESUME)"); sys.exit(1); }
        retire = spec.get("retire", []);
        spec = {**spec, "project_title": project_title(gproj, base_spec), "base_goal": base_spec.get("base_goal", "") + ("\n" if base_spec.get("base_goal") else "") + base_spec["goal"],
                "actions": [a for a in base_spec["actions"] if a["name"] not in retire] + spec["actions"],
                "new_actions": [a["name"] for a in spec["actions"]], "retire": retire, "base_run": os.path.basename(base_dir.rstrip("/")),
                "base_tasks": [{**r, "done": True, "actions": [n for n in r["actions"] if n not in retire], "tests": [n for n in r.get("tests", []) if n not in retire]} for r in base_rows]};
    } else {
        run_id = time.strftime("%Y%m%d-%H%M%S") + (("-" + os.environ["JACH_RUN_TAG"]) if os.environ.get("JACH_RUN_TAG", "") else "");
        made_in = "";
        if gproj {
            # In a git project the build starts on a branch from main, in its own worktree.
            (run_dir, project_dir) = start_run(gproj, run_id, "HEAD");
            if not project_dir { print("git refused the worktree: " + open(os.path.join(run_dir, "git-error.txt")).read()); sys.exit(1); }
            made_in = os.path.join(run_dir, "scaffold");
            os.makedirs(made_in, exist_ok=True);
        } else {
            run_dir = os.path.join(repo, "runs", run_id);
            project_dir = os.path.join(run_dir, "project");
            os.makedirs(run_dir, exist_ok=True);
            made_in = run_dir;
        }
        # The scaffold comes from the installed Jac (`jac create`), so it follows the version; our files go on top.
        made = subprocess.run(["jac", "create", "project", "--use", "jac-shadcn"], cwd=made_in, capture_output=True, text=True, timeout=600);
        if made.returncode != 0 { print("jac create failed:\n" + made.stdout[-2000:] + made.stderr[-2000:]); sys.exit(1); }
        if gproj {
            shutil.copytree(os.path.join(made_in, "project"), project_dir, symlinks=True, dirs_exist_ok=True);
            shutil.rmtree(made_in, ignore_errors=True);
        }
        for extra in ["AGENTS.md"] { if os.path.isfile(os.path.join(project_dir, extra)) { os.remove(os.path.join(project_dir, extra)); } }
        ours = ["main.jac", "server.jac", "frontend.jac"];
        # The scaffold's own Jac files, so the description rule and hard warnings skip them (check.own_files).
        with open(os.path.join(project_dir, ".jach-scaffold"), "w") as f { f.write("\n".join([p for p in project_files(project_dir) if p not in ours])); }
        for name in ours { shutil.copy(os.path.join(repo, "jach", "template", name), os.path.join(project_dir, name)); }
        # `seed_files`: data files the requirement names (e.g. shopfront.json), copied into the project root; paths are relative to the spec file.
        for rel in spec.get("seed_files", []) { shutil.copy(os.path.join(os.path.dirname(os.path.abspath(spec_path)), rel), os.path.join(project_dir, os.path.basename(rel))); }
        if gproj { commit(project_dir, "Scaffold: jac create and the jach template", run_id, os.environ.get("JACH_MODEL_SERVER", "")); }
    }
    if not resume { with open(os.path.join(run_dir, "spec.json"), "w") as f { f.write(json.dumps(spec, indent=1)); } }
    # While this file names a live process, no other run takes this one as a leftover.
    with open(os.path.join(run_dir, "pid"), "w") as f { f.write(str(os.getpid())); }
    # Seed accounts the test setup signs up before every browser check (browse.ACCOUNTS); filled in place, it is a shared list.
    ACCOUNTS.extend(spec.get("accounts", []));
    server = os.environ.get("JACH_MODEL_SERVER", "http://127.0.0.1:8791");
    port = int(os.environ.get("JACH_PORT", "8795"));
    admin = os.environ.get("JACH_ADMIN", "");
    opts = {"plan": os.environ.get("JACH_PLAN", "") == "1", "resume": bool(resume), "feedback": os.environ.get("JACH_BROWSER_FEEDBACK", "1") == "1",
            "dry": os.environ.get("JACH_DRY", "") == "1", "port": port, "admin": admin,
            "teacher": os.environ.get("JACH_TEACHER", "")};
    # In a git project the runner commits the tests and each task that passes.
    if gproj { opts["commit"] = lambda (title: str, body: str) -> str { return commit(project_dir, title, run_id, server, body); }; }

    log = RunLog(run_dir=run_dir);
    log.meta({"run": run_id, "jac": jac_version(), "model_server": server, "limits": {"failures": MAX_FAILURES, "turns": MAX_TURNS, "step_tokens": STEP_TOKENS, "attempts": MAX_ATTEMPTS}, "fold": "failures-only", "mode": MODE});
    log.event("run", "harness", {"requirement": spec["goal"], "task_spec": spec["id"],
              "settings": {"teacher": opts["teacher"], "tuned": os.environ.get("JACH_TUNED", "0") == "1", "plan": opts["plan"], "resume": resume, "dry": opts["dry"], "browser_feedback": opts["feedback"]}});
    print(f"run {run_id}");
    if os.environ.get("JACH_ADMIN_ONLY", "") == "1" {
        card = f"Task T01: {spec['title']}\nGoal: {spec['goal']}";
        fix = takeover(log, admin or "codex", project_dir, card, "Nothing is written yet; the project is the unchanged template.", port, spec["actions"]);
    print("RESULT", spec["id"], "reference=" + ("ok:" + str(fix["attempts"]) if fix["ok"] else "failed"));
        sys.exit(0);
    }
    if base and not resume {
        # A new action must fail on the app before the change; one that passes already checks nothing (a fault in the spec).
        before = run_actions(project_dir, port, spec["actions"]);
        early = [r["name"] for r in before if r["name"] in spec["new_actions"] and r["status"] == "ok"];
        log.event("baseline", "harness", {"new_actions_passing": early});
        if early { print(f"warning: these new actions already pass before the change, so they check nothing: {', '.join(early)}"); }
    }
    out = run_project(spec, project_dir, run_dir, log, server, opts);
    log.event("run", "harness", {"outcome": out["outcome"], "turns": out["turns"]});
    for t in out["tasks"] { print(f"task {t.tid} {t.title}: {t.status} ({t.attempts} attempts) {t.note}"); }
    print(f"outcome: {out['outcome']} | turns: {out['turns']} | log: {run_dir}/events.jsonl");
    log.at({"session": "", "task": "", "step": "e2e"});
    e2e = run_actions(project_dir, port, spec["actions"]);
    for r in e2e {
        log.event("tool", "harness", {"tool": "browse", "target": r["name"], "status": r["status"], "message": r["message"], "result": r["text"]});
        print(f"e2e {r['name']}: {r['status']} {r['message']}");
    }
    passed = all([r["status"] == "ok" for r in e2e]);
    log.event("run", "harness", {"e2e": "passed" if passed else "failed"});
    # The whole test suite on the finished app; "none" when the run wrote no tests.
    tests_out = "none";
    if test_blocks(project_dir) {
        st = run_suite(project_dir);
        tests_out = f"{len([v for v in st['rows'].values() if v == 'passed'])}/{len(test_blocks(project_dir))}";
    }
    log.event("run", "harness", {"tests": tests_out});
    # Optional: a model uses the app in a browser and writes review.md. A note for people; the outcome above stands.
    if os.environ.get("JACH_REVIEW", "") {
        works = review(project_dir, run_dir, spec["goal"], port, os.environ["JACH_REVIEW"]);
        log.event("review", "harness", {"model": os.environ["JACH_REVIEW"], "works": works});
        print(f"review: {works} ({run_dir}/review.md)");
    }
    if gproj {
        said = finish_run(gproj, run_id, run_dir, out["outcome"] == "passed" and passed, str(spec.get("title", spec["id"])), server);
        log.event("git", "harness", {"result": said});
        print("git: " + said);
    }
    print("RESULT", spec["id"], "harness=" + out["outcome"], "browser=" + ("passed" if passed else "failed"), "tests=" + tests_out, "turns=" + str(out["turns"]));
}
