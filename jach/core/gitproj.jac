"""Git projects (JACH_PROJECT=<folder>): a project is a git repository with the app at its home and `.jach/` beside it.

  <project>/                 the app (main.jac, server.jac, ...), on the main branch
  <project>/.jach/spec.json  the requirement and browser checks
  <project>/.jach/changes/   change requests
  <project>/.jach/plan.json  the task list of the build on main
  <project>/.jach/history.md one line per run that reached main
  <project>/.jach/main.json  which run built main
  <project>/.jach/runs/      each run's logs (not committed)
  <project>/.jach/worktrees/ where each run works, one git worktree per run (not committed)

A run works on its own branch, jach/run-<id>, in its own worktree, so it never touches the files the user has open.
The scaffold, the tests and each task that passes are one commit each. When the run passes, its branch is merged into
the project's checked-out branch, and the plan and history are recorded there."""
import os;
import json;
import time;
import subprocess;

glob AUTHOR: list[str] = ["-c", "user.name=jach", "-c", "user.email=jach@localhost"];
glob JACH_IGNORE: str = "runs/\nworktrees/\nsessions/\n";

"""Run git in a folder; returns (exit code, output)."""
def git(cwd: str, args: list[str]) -> tuple[int, str] {
    p = subprocess.run(["git"] + args, cwd=cwd, capture_output=True, text=True, timeout=120);
    return (p.returncode, (p.stdout + p.stderr).strip());
}

"""The identity for commits made for the user (merges, records): theirs when git has one, else jach's."""
def identity(home: str) -> list[str] {
    (code, out) = git(home, ["config", "user.email"]);
    return [] if code == 0 and out.strip() else AUTHOR;
}

"""Whether a folder is a git project of jach's: a repository with .jach/spec.json."""
def is_git_project(home: str) -> bool {
    return os.path.isfile(os.path.join(home, ".jach", "spec.json")) and os.path.isdir(os.path.join(home, ".git"));
}

"""Make a new project folder: git init on main, .jach/spec.json, .jach/.gitignore, and a first commit."""
def init_project(home: str, spec: dict) -> str {
    os.makedirs(os.path.join(home, ".jach"), exist_ok=True);
    with open(os.path.join(home, ".jach", "spec.json"), "w") as f { f.write(json.dumps(spec, indent=1, ensure_ascii=False) + "\n"); }
    with open(os.path.join(home, ".jach", ".gitignore"), "w") as f { f.write(JACH_IGNORE); }
    with open(os.path.join(home, ".gitignore"), "w") as f { f.write(".jac/\nnode_modules/\n"); }
    git(home, ["init", "-q", "-b", "main"]);
    git(home, ["add", "-A"]);
    (code, out) = git(home, AUTHOR + ["commit", "-q", "-m", "Create project: " + str(spec.get("title", ""))]);
    return "" if code == 0 else out;
}

"""Start a run: a branch jach/run-<id> from `base_ref` in a worktree, and the run's log folder with a `project` link to it.
Returns (run_dir, project_dir); project_dir is empty when git refused, and run_dir then holds why in git-error.txt."""
def start_run(home: str, run_id: str, base_ref: str) -> tuple[str, str] {
    run_dir = os.path.join(home, ".jach", "runs", run_id);
    work = os.path.join(home, ".jach", "worktrees", run_id);
    os.makedirs(run_dir, exist_ok=True);
    os.makedirs(os.path.dirname(work), exist_ok=True);
    (code, out) = git(home, ["worktree", "add", "-q", "-b", f"jach/run-{run_id}", work, base_ref]);
    if code != 0 {
        with open(os.path.join(run_dir, "git-error.txt"), "w") as f { f.write(out); }
        return (run_dir, "");
    }
    os.symlink(os.path.relpath(work, run_dir), os.path.join(run_dir, "project"));
    return (run_dir, work);
}

"""Commit everything the run changed in its worktree, if anything; the message names the run and the model."""
def commit(work: str, title: str, run_id: str, model: str, body: str = "") -> str {
    if not work or not os.path.isdir(os.path.join(work)) { return ""; }
    git(work, ["add", "-A"]);
    (code, out) = git(work, ["diff", "--cached", "--quiet"]);
    if code == 0 { return ""; }
    msg = title + ("\n\n" + body if body else "") + f"\n\nJach-Run: {run_id}\nJach-Model: {model}";
    (code, out) = git(work, AUTHOR + ["commit", "-q", "-m", msg]);
    if code != 0 { return ""; }
    (code, sha) = git(work, ["rev-parse", "--short", "HEAD"]);
    return sha;
}

"""The run that built the project's main branch (from .jach/main.json), or an empty string."""
def main_run(home: str) -> str {
    try { return str(json.loads(open(os.path.join(home, ".jach", "main.json")).read()).get("run", "")); } except Exception { return ""; }
}

"""Whether the project's main branch already holds a built app."""
def main_has_app(home: str) -> bool {
    (code, out) = git(home, ["cat-file", "-e", "HEAD:jac.toml"]);
    return code == 0;
}

"""End a run. A run that passed is merged into the checked-out branch of the project, and .jach/plan.json, history.md and
main.json record it there in one commit. Returns what happened, in a sentence."""
def finish_run(home: str, run_id: str, run_dir: str, passed: bool, title: str, model: str) -> str {
    branch = f"jach/run-{run_id}";
    line = time.strftime("%Y-%m-%d %H:%M") + f" · run {run_id} · {title} · {model} · " + ("passed" if passed else "did not pass") + f" · branch {branch}";
    if not passed { return f"the run did not pass; its work stays on branch {branch}"; }
    (code, out) = git(home, identity(home) + ["merge", "--no-edit", "-q", branch]);
    if code != 0 {
        git(home, ["merge", "--abort"]);
        return f"the run passed, but merging {branch} failed (commit or stash your own changes first, then merge it): {out[:300]}";
    }
    jach = os.path.join(home, ".jach");
    tasks = os.path.join(run_dir, "tasks.json");
    if os.path.isfile(tasks) {
        with open(os.path.join(jach, "plan.json"), "w") as f { f.write(open(tasks).read()); }
    }
    with open(os.path.join(jach, "main.json"), "w") as f { f.write(json.dumps({"run": run_id, "branch": branch, "at": time.time()}) + "\n"); }
    with open(os.path.join(jach, "history.md"), "a") as f { f.write("- " + line + "\n"); }
    git(home, ["add", ".jach/plan.json", ".jach/main.json", ".jach/history.md"]);
    git(home, identity(home) + ["commit", "-q", "-m", f"Record run {run_id}: {title}"]);
    return f"the run passed and {branch} is merged";
}

"""Whether the process with this id is alive."""
def alive(pid: int) -> bool {
    try { os.kill(pid, 0); return True; } except Exception { return False; }
}

"""The run a new run should finish first: the newest run that started after the one that built main, did not reach main,
is not running now, and still has its worktree. Empty when there is none. A run before main's run was superseded by it."""
def leftover(home: str) -> str {
    runs_dir = os.path.join(home, ".jach", "runs");
    if not os.path.isdir(runs_dir) { return ""; }
    since = main_run(home);
    for rid in sorted(os.listdir(runs_dir), reverse=True) {
        rd = os.path.join(runs_dir, rid);
        if since and rid <= since { break; }
        if not os.path.isfile(os.path.join(rd, "spec.json")) or not os.path.isdir(os.path.join(rd, "project")) { continue; }
        pid_file = os.path.join(rd, "pid");
        if os.path.isfile(pid_file) and alive(int(open(pid_file).read().strip() or "0")) { continue; }
        (code, out) = git(home, ["merge-base", "--is-ancestor", f"jach/run-{rid}", "HEAD"]);
        if code == 0 { continue; }
        return rd;
    }
    return "";
}
