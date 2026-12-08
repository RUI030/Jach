"""JACH.md: the project's overview, at the project's home, for every model session that enters the project.

  # <title>           what the app is for, and each change request since
  ## Notes            written by people and models; the harness never rewrites it
  ## Status           written by the harness: the task list and the runs that reached main
  ## Map              written by the harness: each Jac file with what it declares, the tests, the installed components

The harness rewrites the file before each session, keeping Notes, and puts it at the head of the session's card,
so a model that enters a half-built project, or one that changes a finished app, starts from what is there."""
import os;
import from check { own_files, outline, test_blocks, entry_of, missing_bodies, endpoint_names }

glob FILE = "JACH.md";
glob NOTES_HINT = "(Decisions and conventions a later session must keep, one line each. The harness never rewrites this section.)";
glob MAP_CHARS = 9000;  # beyond this, the rest of the files are listed by name only

"""The Notes section of an existing JACH.md, without its heading; the hint when there is none."""
def notes_of(project_dir: str) -> str {
    path = os.path.join(project_dir, FILE);
    if not os.path.isfile(path) { return NOTES_HINT; }
    text = open(path).read();
    # The section runs from its heading to the next `## ` heading or the end.
    start = text.find("## Notes\n");
    if start < 0 { return NOTES_HINT; }
    body = text[start + len("## Notes\n"):];
    nxt = body.find("\n## ");
    body = (body[:nxt] if nxt >= 0 else body).strip();
    return body or NOTES_HINT;
}

"""Each Jac file the project wrote, with what it declares and the description above each declaration; then the tests and the installed UI components."""
def project_map(project_dir: str) -> str {
    entry = entry_of(project_dir);
    files = [f for f in own_files(project_dir) if not f.startswith("components/ui/") and not f.endswith(".test.jac")];
    # The entry first, then the rest by path.
    files = [f for f in files if f == entry] + [f for f in files if f != entry];
    bare = missing_bodies(project_dir, endpoint_names(project_dir));
    out = f"Entry: {entry}. Files the app wrote, each with what it declares:\n";
    rest: list[str] = [];
    for rel in files {
        if len(out) > MAP_CHARS { rest.append(rel); continue; }
        out += f"\n{rel}: " + outline(os.path.join(project_dir, rel)) + "\n";
    }
    if rest { out += "\nAlso: " + ", ".join(rest) + "\n"; }
    if bare { out += "\nDeclared without a body yet: " + ", ".join(bare) + "\n"; }
    tests = test_blocks(project_dir);
    if tests {
        by_file: dict = {};
        for t in tests { by_file[t["file"]] = by_file.get(t["file"], []) + [t["name"]]; }
        out += "\nTests:\n" + "\n".join([f"  {k}: " + "; ".join([f'"{n}"' for n in v]) for (k, v) in by_file.items()]) + "\n";
    }
    ui_dir = os.path.join(project_dir, "components", "ui");
    if os.path.isdir(ui_dir) {
        out += "\nUI components in components/ui: " + ", ".join(sorted([f[:-4] for f in os.listdir(ui_dir) if f.endswith(".jac")])) + "\n";
    }
    return out.strip();
}

"""The Status section: each task with its state (the first open one marked next), then the runs that reached main."""
def status_text(rows: list[dict], history: str = "", run_id: str = "") -> str {
    out = f"Run {run_id} is working on this project now.\n" if run_id else "";
    if rows {
        nxt = [r["id"] for r in rows if r.get("status") not in ["passed"]];
        out += "Tasks:\n" + "\n".join([f"  {r['id']} {r['title']}: " + ("passed" if r.get("status") == "passed" or r.get("done") else str(r.get("status", "pending")))
            + (" (next)" if nxt and r["id"] == nxt[0] else "") for r in rows]) + "\n";
        left = len(nxt);
        out += (f"{left} task(s) left; finish them before anything new.\n" if left else "Every task has passed.\n");
    } else { out += "No task list yet.\n"; }
    if history.strip() { out += "Runs that reached main:\n" + history.strip() + "\n"; }
    return out.strip();
}

"""Rewrite JACH.md: title and purpose from the spec, Notes kept, Status from `rows`, Map from the files. Returns the text."""
def write_brief(project_dir: str, spec: dict, rows: list[dict], history: str = "", run_id: str = "") -> str {
    # The first goal says what the app is for; each later one is a change request, the newest last.
    earlier: str = str(spec.get("base_goal", ""));
    every: list[str] = earlier.split("\n") + [str(spec.get("goal", ""))];
    goals: list[str] = [g for g in every if g.strip()];
    purpose: str = goals[0] + ("\n\nChange requests, oldest first:\n" + "\n".join(["- " + g for g in goals[1:]]) if len(goals) > 1 else "");
    title: str = str(spec.get("project_title", "") or spec.get("title", "App"));
    text = (f"# {title}\n\n{purpose.strip()}\n\n"
        + f"## Notes\n\n{notes_of(project_dir)}\n\n"
        + f"## Status\n\n{status_text(rows, history, run_id)}\n\n"
        + f"## Map\n\n{project_map(project_dir)}\n");
    with open(os.path.join(project_dir, FILE), "w") as f { f.write(text); }
    return text;
}

"""The head of a session's card: JACH.md as it is now, or nothing when the project has none."""
def brief_card(project_dir: str) -> str {
    path = os.path.join(project_dir, FILE);
    if not os.path.isfile(path) { return ""; }
    return ("Project overview (JACH.md at the project's home; the harness keeps Status and Map, and you may add to Notes):\n\n"
        + open(path).read().strip() + "\n\n----------------\n\n");
}
