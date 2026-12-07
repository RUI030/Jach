"""A git project's history: the commits on its checked-out branch, and the run branches not merged into it."""
import os;
import from .model { CommitRow }
import json;
import from .store { git_projects, summarize, run_path }
import from .gitproj { git, finish_run }

"""The folder of a git project by id, or an empty string."""
def folder_of(project_id: str) -> str {
    for g in git_projects() { if os.path.basename(g) == project_id { return g; } }
    return "";
}

"""Commits from `git log` output with fields split by \\x1f and records by \\x1e."""
def parse_log(out: str, branch: str) -> list[CommitRow] {
    rows: list[CommitRow] = [];
    for rec in out.split("\x1e") {
        f = rec.strip("\n").split("\x1f");
        if len(f) < 5 { continue; }
        rows.append(CommitRow(sha=f[0], title=f[1], when=float(f[2] or 0), author=f[3], run=f[4].strip(), branch=branch));
    }
    return rows;
}

glob FORMAT: str = "--format=%h%x1f%s%x1f%at%x1f%an%x1f%(trailers:key=Jach-Run,valueonly,separator=)%x1e";

"""The project's history: the checked-out branch's commits, newest first, then the tips of run branches not merged into it."""
def:pub get_history(project_id: str, stamp: int) -> list[CommitRow] {
    home = folder_of(project_id);
    if not home { return []; }
    (code, out) = git(home, ["log", "-n", "200", FORMAT]);
    rows = parse_log(out, "main") if code == 0 else [];
    (code, branches) = git(home, ["branch", "--no-merged", "HEAD", "--format=%(refname:short)", "--list", "jach/run-*"]);
    for b in [x.strip() for x in branches.split("\n") if x.strip()] if code == 0 else [] {
        (c2, o2) = git(home, ["log", "-n", "1", FORMAT, b]);
        if c2 == 0 {
            got = parse_log(o2, b);
            run_id = b.replace("jach/run-", "", 1);
            s = summarize(run_id);
            for r in got { r.run = run_id; r.passed = s is not None and s.outcome == "passed" and not s.live; }
            rows = rows + got;
        }
    }
    return rows;
}

"""Merge a run branch that passed into the project's checked-out branch, as the end of the run would have. Returns what happened."""
def:pub merge_run(project_id: str, run_id: str) -> str {
    home = folder_of(project_id);
    rd = run_path(run_id);
    s = summarize(run_id);
    if not home or not rd or s is None { return "There is no such run in this project."; }
    if s.outcome != "passed" or s.live { return "Only a run that passed can be merged."; }
    spec: dict = {};
    try { spec = json.loads(open(os.path.join(rd, "spec.json")).read()); } except Exception { }
    meta: dict = {};
    try { meta = json.loads(open(os.path.join(rd, "meta.json")).read()); } except Exception { }
    return finish_run(home, run_id, rd, True, str(spec.get("title", run_id)), str(meta.get("model_server", "")));
}
