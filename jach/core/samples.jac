"""Training samples from a run's log (decision 0012 section 4). The log is never changed; changing a rule means exporting again.

  jac run jach/core/samples.jac <run dir> [<run dir> ...]
writes <run dir>/samples.jsonl and prints one summary line per run.

One sample per model reply: the exact prompt the model saw (already folded, from prompts.jsonl.gz) and the reply it wrote.
Every sample is kept; `weight` says whether it trains: 1 for a reply whose calls all did what they were for, 0 otherwise.
The reply's `actor` (student or teacher) is kept as metadata only: a teacher's turn sits in the prompt like any other turn."""
import os;
import sys;
import json;
import gzip;

"""Tools whose `failed` is something seen, not a mistake made: a test or a page that does not pass yet (as in Session.work)."""
glob OBSERVE = ["test", "browse"];

"""Whether a reply trains, from the results of its calls: 1 when every call ended ok (a failed test or browse counts as ok),
0 when a call failed, was refused, was not run, or the reply had no well-formed call."""
def weight_of(results: list[dict]) -> int {
    if not results { return 0; }
    for r in results {
        if r["status"] == "ok" { continue; }
        if r["status"] == "failed" and r["tool"] in OBSERVE { continue; }
        return 0;
    }
    return 1;
}

"""The samples of one run, in log order, with what a dataset step needs to filter them."""
def run_samples(run_dir: str) -> list[dict] {
    events = [json.loads(ln) for ln in open(os.path.join(run_dir, "events.jsonl"))];
    prompts: dict = {};
    path = os.path.join(run_dir, "prompts.jsonl.gz");
    if os.path.isfile(path) {
        for ln in gzip.open(path, "rt") { row = json.loads(ln); prompts[row["seq"]] = row["prompt"]; }
    }
    run_id = os.path.basename(run_dir.rstrip("/"));
    spec = "";
    e2e = "";
    outcome: dict = {};
    for e in events {
        if e["type"] == "run" and "task_spec" in e { spec = e["task_spec"]; }
        if e["type"] == "run" and "e2e" in e { e2e = e["e2e"]; }
        if e["type"] == "step" { outcome[e.get("session", "")] = e.get("outcome", ""); }
    }
    out: list[dict] = [];
    last_request = 0;
    for (i, e) in enumerate(events) {
        if e["type"] == "request" and e.get("actor") == "harness" { last_request = e["seq"]; continue; }
        if e["type"] != "reply" or e.get("actor") not in ["model", "student", "teacher"] { continue; }
        session = e.get("session", "");
        mid = e["id"];
        # The results of this reply's calls: the tool events of the same session whose id is mN or mN.k.
        results = [t for t in events[i + 1:] if t["type"] == "tool" and t.get("session") == session and t.get("actor") == "harness"
                   and (t.get("id") == mid or str(t.get("id", "")).startswith(mid + "."))];
        if last_request not in prompts { continue; }
        out.append({"run": run_id, "spec": spec, "session": session, "phase": session.split("-")[0], "id": mid,
                    "actor": "teacher" if e.get("actor") == "teacher" else "student",
                    "prompt": prompts[last_request], "completion": e["raw"], "weight": weight_of(results),
                    "calls": [f"{r['tool']}:{r['status']}" for r in results],
                    "session_outcome": outcome.get(session, ""), "run_e2e": e2e});
    }
    return out;
}

with entry {
    for run_dir in [a for a in sys.argv[1:] if os.path.isdir(a)] {
        rows = run_samples(run_dir);
        with open(os.path.join(run_dir, "samples.jsonl"), "w") as f { for r in rows { f.write(json.dumps(r) + "\n"); } }
        trained = [r for r in rows if r["weight"] == 1];
        print(f"{run_dir}: {len(rows)} samples, {len(trained)} with weight 1, {len([r for r in rows if r['actor'] == 'teacher'])} by a teacher, e2e {rows[0]['run_e2e'] if rows else '-'}");
    }
}
