"""Start, resume and stop harness runs (`jac run jach/core/cli.jac`) from the console, and track the processes it started.
Launches are kept in runs/.console/launches.json and each one's output in runs/.console/<id>.log."""
import os;
import re;
import json;
import time;
import signal;
import subprocess;
import from .model { Launch }
import from .keys { saved_keys }
import from .specs { get_spec, spec_location, git_home_of }
import from .store { repo_root, runs_dir, run_path, all_run_ids, project_of_run, ALIVE_RUNS, ENDED_RUNS, SUMMARY_CACHE }

"""Processes started by this server, by launch id (a launch from an earlier server is checked by pid)."""
glob PROCS: dict[str, any] = {};

"""The folder that holds the launch list and logs."""
def console_dir() -> str {
    d = os.path.join(runs_dir(), ".console");
    os.makedirs(d, exist_ok=True);
    return d;
}

def load_launches() -> list[dict[str, any]] {
    p = os.path.join(console_dir(), "launches.json");
    try { return json.loads(open(p).read()); } except Exception { return []; }
}

def save_launches(rows: list[dict[str, any]]) {
    p = os.path.join(console_dir(), "launches.json");
    tmp = p + ".tmp";
    with open(tmp, "w") as f { f.write(json.dumps(rows, indent=1)); }
    os.replace(tmp, p);
}

"""Whether a launch's process is still running."""
def is_alive(row: dict[str, any]) -> bool {
    proc = PROCS.get(row["id"]);
    if proc is not None { return proc.poll() is None; }
    pid = int(row.get("pid", 0) or 0);
    if pid <= 0 { return False; }
    try {
        os.kill(pid, 0);
    } except Exception { return False; }
    # A finished child of another server can linger as a zombie: treat it as gone.
    try { return open(f"/proc/{pid}/stat").read().split(") ")[1][0] != "Z"; } except Exception { return True; }
}

"""The last lines of a launch's output."""
def log_tail(launch_id: str, lines: int = 40) -> str {
    p = os.path.join(console_dir(), launch_id + ".log");
    try { text = open(p, errors="replace").read()[-20000:]; } except Exception { return ""; }
    return "\n".join(text.split("\n")[-lines:]);
}

def to_launch(row: dict[str, any]) -> Launch {
    return Launch(id=row["id"], kind=row["kind"], spec=row.get("spec", ""), run=row.get("run", ""), pid=int(row.get("pid", 0) or 0),
                  alive=bool(row.get("alive", False)), started=float(row.get("started", 0.0)), command=row.get("command", ""),
                  log_tail=log_tail(row["id"]));
}

"""Bring every launch up to date: whether it still runs, and which run directory a new run made. Also tells the run reader which runs are live."""
def refresh() -> list[dict[str, any]] {
    rows = load_launches();
    claimed = set([r.get("run", "") for r in rows if r.get("run")]);
    ids = all_run_ids();
    changed = False;
    for r in rows {
        alive = is_alive(r);
        if alive != r.get("alive") { r["alive"] = alive; changed = True; }
        if not r.get("run") {
            # The harness names a new run after the second it starts: the first unclaimed run from then on is this launch's.
            stamp = time.strftime("%Y%m%d-%H%M%S", time.localtime(float(r["started"]) - 2));
            for rid in ids {
                if rid >= stamp and rid not in claimed and re.fullmatch(r"\d{8}-\d{6}", rid) {
                    r["run"] = rid;
                    claimed.add(rid);
                    changed = True;
                    break;
                }
            }
        }
    }
    if changed { save_launches(rows); }
    ALIVE_RUNS.clear();
    ALIVE_RUNS.extend([r["run"] for r in rows if r.get("alive") and r.get("run")]);
    ENDED_RUNS.clear();
    ENDED_RUNS.extend([r["run"] for r in rows if not r.get("alive") and r.get("run") and r["run"] not in ALIVE_RUNS]);
    return rows;
}

"""Start `jac run jach/core/cli.jac <spec>` in the repository with the given settings, and record it."""
def launch(kind: str, spec_path: str, spec_id: str, run_id: str, env_extra: dict[str, str]) -> Launch {
    repo = repo_root();
    launch_id = time.strftime("%Y%m%d-%H%M%S") + "-" + kind;
    cmd = ["jac", "run", "jach/core/cli.jac", spec_path];
    # Saved API keys go to the run's environment but not into the command shown in the log.
    env = {**os.environ, "NO_COLOR": "1", "PYTHONUNBUFFERED": "1", **saved_keys(), **env_extra};
    logf = open(os.path.join(console_dir(), launch_id + ".log"), "w");
    shown = " ".join([f"{k}={v}" for (k, v) in env_extra.items()] + cmd);
    logf.write(f"$ {shown}\n");
    logf.flush();
    proc = subprocess.Popen(cmd, cwd=repo, env=env, stdin=subprocess.DEVNULL, stdout=logf, stderr=subprocess.STDOUT, start_new_session=True);
    PROCS[launch_id] = proc;
    row = {"id": launch_id, "kind": kind, "spec": spec_id, "run": run_id, "pid": proc.pid, "alive": True, "started": time.time(), "command": shown};
    rows = load_launches();
    rows.append(row);
    save_launches(rows);
    if run_id { ALIVE_RUNS.append(run_id); SUMMARY_CACHE.pop(run_id, None); }
    return to_launch(row);
}

"""The JACH_* settings the console passes: model server, teacher, sessions per task, plan step, tuned model."""
def settings_env(model_server: str, teacher: str, attempts: int, plan: bool, tuned: bool) -> dict[str, str] {
    env: dict[str, str] = {};
    if model_server.strip() { env["JACH_MODEL_SERVER"] = model_server.strip(); }
    if teacher.strip() { env["JACH_TEACHER"] = teacher.strip(); }
    if attempts > 0 { env["JACH_ATTEMPTS"] = str(attempts); }
    if plan { env["JACH_PLAN"] = "1"; }
    if tuned { env["JACH_TUNED"] = "1"; }
    return env;
}

"""The spec file for a spec id (absolute), or an empty string when there is none."""
def spec_rel(spec_id: str) -> str {
    (path, mine) = spec_location(spec_id);
    return path;
}

"""Start a new run of a task spec on a fresh copy of the template."""
def:pub start_run(spec_id: str, model_server: str, teacher: str, attempts: int, plan: bool, tuned: bool) -> Launch | None {
    rel = spec_rel(spec_id);
    d = get_spec(spec_id, 0);
    if not rel or d is None or d.kind == "change" or d.problems { return None; }
    env = settings_env(model_server, teacher, attempts, plan, tuned);
    home = git_home_of(rel);
    if home {
        # A git project built on main changes only through change requests.
        if os.path.isfile(os.path.join(home, ".jach", "main.json")) { return None; }
        env["JACH_PROJECT"] = home;
    }
    return launch("new", rel, spec_id, "", env);
}

"""Continue an earlier run where it stopped: its project and its task list."""
def:pub resume_run(run_id: str, model_server: str, teacher: str, attempts: int, tuned: bool) -> Launch | None {
    rd = run_path(run_id);
    if not rd { return None; }
    for r in refresh() { if r.get("run") == run_id and r.get("alive") { return to_launch(r); } }
    env = settings_env(model_server, teacher, attempts, False, tuned);
    env["JACH_RESUME"] = rd;
    if project_of_run(rd) { env["JACH_PROJECT"] = project_of_run(rd); }
    spec_arg = os.path.join(rd, "spec.json") if os.path.isfile(os.path.join(rd, "spec.json")) else "jach/tasks/level1-hello.json";
    return launch("resume", spec_arg, run_id, run_id, env);
}

"""Start a change request: a change spec applied to a finished run's app."""
def:pub change_request(base_run: str, spec_id: str, model_server: str, teacher: str, attempts: int, tuned: bool) -> Launch | None {
    rd = run_path(base_run);
    rel = spec_rel(spec_id);
    d = get_spec(spec_id, 0);
    if not rd or not rel or d is None or d.kind != "change" or d.problems { return None; }
    env = settings_env(model_server, teacher, attempts, False, tuned);
    env["JACH_BASE"] = rd;
    if project_of_run(rd) { env["JACH_PROJECT"] = project_of_run(rd); }
    return launch("change", rel, spec_id, "", env);
}

"""Stop a launch's process and everything it started."""
def:pub stop_launch(launch_id: str) -> Launch | None {
    rows = load_launches();
    for r in rows {
        if r["id"] != launch_id { continue; }
        # SIGINT first, so the harness's cleanup runs and stops the app it started; then SIGTERM; then SIGKILL.
        for sig in [signal.SIGINT, signal.SIGTERM, signal.SIGKILL] {
            if not is_alive(r) { break; }
            try { os.killpg(int(r["pid"]), sig); } except Exception { }
            waited = 0.0;
            while is_alive(r) and waited < 8.0 { time.sleep(0.25); waited += 0.25; }
        }
        r["alive"] = False;
        save_launches(rows);
        refresh();
        return to_launch(r);
    }
    return None;
}

"""List the runs the console started, newest first, with whether each is still going and its last output."""
def:pub list_launches(stamp: int) -> list[Launch] {
    rows = refresh();
    return [to_launch(r) for r in reversed(rows[-30:])];
}
