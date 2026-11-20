"""After a run, a model uses the finished app in a browser and writes a short review (decided 2026-11-19).
The review is a note for people; it never changes the run's outcome, which comes from the scripted actions."""
import os;
import time;
import shutil;
import signal;
import subprocess;
import from browse { http_status }

"""Start the app on a fresh copy of the project. Returns the server process, the copy, and whether it became ready."""
def start_app(project_dir: str, port: int) -> dict {
    copy = f"{project_dir.rstrip(os.sep)}-review-{time.time_ns()}";
    shutil.copytree(project_dir, copy, symlinks=True);
    logf = open(os.path.join(copy, ".jach-server.log"), "a");
    proc = subprocess.Popen(["jac", "start", "main.jac", "--port", str(port)], cwd=copy, stdin=subprocess.DEVNULL,
                            stdout=logf, stderr=subprocess.STDOUT, start_new_session=True);
    for i in range(90) {
        if http_status(f"http://127.0.0.1:{port}/static/client.js") == 200 { return {"proc": proc, "dir": copy, "ok": True}; }
        if proc.poll() is not None { break; }
        time.sleep(2);
    }
    return {"proc": proc, "dir": copy, "ok": False};
}

"""Stop the app and remove its copy."""
def stop_app(app: dict) {
    try { os.killpg(app["proc"].pid, signal.SIGTERM); } except Exception { }
    time.sleep(2);
    shutil.rmtree(app["dir"], ignore_errors=True);
}

"""What the reviewer is asked: use the app as a user would, then answer in three fixed parts."""
def review_prompt(requirement: str, port: int, session: str) -> str {
    return (f"A web app is running at http://127.0.0.1:{port}/. Test it as a user would. It was built for this requirement:\n\n{requirement}\n\n"
        + f"Use only `jac browse -s {session} <action>`: open <url>, snapshot (lists elements as @eN), click @eN, fill @eN <text>, press <Key>, get text <selector>. "
        + "Try every feature the requirement names, then what a user would also try: an empty input, reloading the page, clicking twice. "
        + "Do not read or change files and do not start or stop anything.\n\n"
        + "Reply in exactly this form:\nWorks: yes | partly | no\nProblems: one line each, what you did and what happened; or none\nLooks: one or two lines on how the page looks and how easy it is to use");
}

"""Run the review with `model` through the `claude` CLI and write review.md in the run folder. Returns the Works line."""
def review(project_dir: str, run_dir: str, requirement: str, port: int, model: str) -> str {
    app = start_app(project_dir, port);
    if not app["ok"] { stop_app(app); return "Works: no (the app did not start)"; }
    session = f"review{port}";
    empty = os.path.join(run_dir, "review-cwd");
    os.makedirs(empty, exist_ok=True);
    # Own pid namespace and only its own browser session: the reviewer cannot stop other apps on the machine.
    cmd = ["bwrap", "--dev-bind", "/", "/", "--unshare-pid", "--proc", "/proc", "--die-with-parent",
           "claude", "-p", "--model", model, "--setting-sources", "project", "--strict-mcp-config",
           "--allowedTools", f"Bash(jac browse -s {session}:*)"];
    try {
        p = subprocess.run(cmd, input=review_prompt(requirement, port, session), cwd=empty, capture_output=True, text=True, timeout=900);
        text = (p.stdout or p.stderr).strip();
    } except subprocess.TimeoutExpired {
        text = "Works: no (the review timed out)";
    }
    subprocess.run(["jac", "browse", "-s", session, "close"], cwd=empty, capture_output=True, text=True, timeout=60);
    stop_app(app);
    shutil.rmtree(empty, ignore_errors=True);
    with open(os.path.join(run_dir, "review.md"), "w") as f { f.write(f"Reviewer: {model}\n\n{text}\n"); }
    works = [ln.strip() for ln in text.split("\n") if ln.strip().startswith("Works:")];
    return works[0] if works else "Works: ? (no Works line in the review)";
}
