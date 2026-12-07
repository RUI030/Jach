"""Tools the small model can call (decision 0006). Each returns the text for the model and a record for the log."""
import os;
import re;
import difflib;
import from check { bracket_counts, first_error, wiring, entry_of, descriptions, own_files, project_files, outline, conventions, js_names }
import from knowledge { guide_text, guide_search }
import from commands { run_tests, install }
import from browse { run_actions }

"""How calls in one reply run (they always run in order):
reads never stop the reply; a failed change stops it; a run call is always the last one run."""
glob READS = ["list", "read", "search", "guide", "guide_search"];
glob CHANGES = ["write", "edit", "install"];
glob RUNS = ["test", "browse", "submit"];
glob PLANS = ["add_task", "drop_task"];
"""The tools the model sees in each phase (decision 0006 section 4)."""
glob PHASE_TOOLS: dict = {
    "plan": ["list", "read", "search", "guide", "guide_search", "write", "edit", "add_task", "drop_task", "submit"],
    "tests": READS + ["write", "edit", "test", "submit"],
    "task": READS + CHANGES + RUNS,
    "review": READS + CHANGES + RUNS
};
glob STEP_VERBS = ["open", "click", "fill", "press", "wait", "expect", "expect_not", "expect_url", "reload", "drag", "draw", "as", "type", "open_from", "restart"];

def param(desc: str) -> dict { return {"type": "string", "description": desc}; }

"""One tool schema. A parameter whose description starts with "Optional" is not required."""
def tool(name: str, desc: str, props: dict) -> dict {
    need = [k for (k, v) in props.items() if not v["description"].startswith("Optional")];
    return {"type": "function", "function": {"name": name, "description": desc,
            "parameters": {"type": "object", "properties": props, "required": need}}};
}

glob PATH_DESC = "File path relative to the project root, as `list` shows it";
glob SEARCH_HITS = 30;

glob SCHEMAS: list[dict] = [
    tool("list", "Given nothing, return every file in the project; given a folder, only the files under it. Each Jac file comes with its length and one line per top-level declaration: the line it starts on and the description written above it.",
        {"path": param("Optional: a folder; empty lists the whole project")}),
    tool("read", "Given a file path, return the file's current text exactly as stored. Given also `start` and `end` line numbers, return only those lines: for a long file, read the declarations you need (`list` shows the line each one starts on) instead of the whole file.",
        {"path": param(PATH_DESC), "start": param("Optional: the first line to return (1 is the first line)"), "end": param("Optional: the last line to return")}),
    tool("write", "Given a file path and the complete new text, replace the whole file with that text, or create the file. Then run jac check on it and return `check: clean` or the first error. An existing file must be read first, so nothing in it is lost.",
        {"path": param(PATH_DESC), "content": param("The complete new text of the file")}),
    tool("edit", "Given a file path, a piece of its current text `old`, and `new`, replace `old` with `new`. `old` is found by exact text match and must occur exactly once. Then run jac check and return `check: clean` or the first error. If `old` is not found, return the closest lines in the file.",
        {"path": param(PATH_DESC), "old": param("Text copied exactly from the file"), "new": param("The text that replaces it")}),
    tool("search", "Given a piece of text, return every line of the project's files that contains it exactly, each with its file name. Given also a path, search only that file or folder.",
        {"text": param("The exact text to find"), "path": param("Optional: a file or folder to search in; empty searches the whole project")}),
    tool("guide", "Given a topic name, return that page of the Jac guide for the installed Jac version. Given also a section title, return only that section. A page too long to show whole comes back as its list of sections.",
        {"topic": param("A guide name from the list in the system prompt, such as jac-cl-components, or a doc name such as community/breaking-changes"), "section": param("Optional: a heading title, or part of one, inside the page")}),
    tool("guide_search", "Given a word or phrase, return the guide sections of the installed Jac version that contain it, with the first matching line of each. Use it when you do not know which guide covers something.",
        {"text": param("The word or phrase to find, such as a keyword, a function name or an error code")}),
    tool("install", "Given package names and their kind (python, npm, or shadcn for a jac-shadcn UI component), add them to the project and install them. A shadcn component lands in components/ui. Return what was installed, or the installer's error.",
        {"packages": param("Package names separated by spaces, such as `requests>=2.31`, or shadcn component names such as `input select`"), "kind": param("python, npm or shadcn")}),
    tool("test", "Given nothing, run every test block in the project; given a test name, run only that test; given a path, run only the tests of that file. Each test starts with no stored data. Return passed or failed per test and, for the first failure, the line it stopped at and the assertion error.",
        {"name": param("Optional: the name of one test, as written in `test \"name\" { }`"), "path": param("Optional: a Jac file whose tests to run")}),
    tool("browse", "Given steps, one per line or separated by `; `, start a fresh copy of the app with no stored data, run the steps in a headless browser, then stop it. Steps: `open /path`, `click <label>`, `fill <label> | <text>`, `press <key>`, `wait <seconds>`, `expect <text>`, `expect_not <text>`, `expect_url <path start>`, `reload`, `drag <label> | <label>` (drag one element onto another; `<label> @ 0.3,0.7` drops at that spot of the target's box), `draw <label> | <x,y x,y ...>` (one stroke on an element, \"canvas\" for the canvas, points as 0..1 fractions of its box), `type <text>` (type into whatever has focus, such as a cell editor), `as <name>` (later steps run in another browser with its own login, such as a second user; `as A` goes back to the first), `open_from <name>` (open the page browser <name> is on, such as a room link), `restart <seconds>` (stop the server, wait, start it again; the browsers stay open); a label is the visible text, placeholder or aria-label of an element. Return each step with ok, or the first failed step with the page's text and any console error.",
        {"steps": param("The steps, one per line, such as `open /` then `click Like` then `expect Likes: 1`")}),
    tool("add_task", "Given an id, a title, a goal, the declared functions the task writes or changes, the earlier tasks it needs, and the browser actions it delivers, add the task to the plan; an id already in the plan changes that task in place. Return the task list and what the plan still lacks.",
        {"id": param("A short id, such as T01"), "title": param("A few words, such as Add an item"),
         "goal": param("One sentence saying what works when the task is done"),
         "implements": param("Optional: names of the declared functions this task writes or changes, separated by commas: those declared without a body, and existing ones it changes, such as the page component"),
         "depends_on": param("Optional: ids of tasks added earlier that must be done first, separated by commas"),
         "actions": param("Optional: names of the browser actions from the requirement this task makes pass, one per line")}),
    tool("drop_task", "Given a task id, remove the task from the plan. Return the task list and what the plan still lacks.",
        {"id": param("The id of the task to remove")}),
    tool("submit", "Given nothing (in the final review: the coverage list), run the checks the card lists under `Done when`, in that order. Return `check: clean` and end the work when all pass, or the first failure.",
        {"coverage": param("Optional, only in the final review: one line per numbered item of the requirement, `N. done <file>:<line>` naming where it is built, or `N. missing`")})
];

def result(status: str, target: str, text: str, code: str = "", message: str = "") -> dict {
    return {"status": status, "target": target, "text": text, "code": code, "message": message};
}

def safe_path(project_dir: str, path: str) -> str {
    full = os.path.realpath(os.path.join(project_dir, path));
    root_dir = os.path.realpath(project_dir);
    return full if (full == root_dir or full.startswith(root_dir + os.sep)) else "";
}

"""How many brackets of a piece of code have no partner, outside strings and comments."""
def unmatched(text: str) -> int {
    c: dict[str, int] = bracket_counts(text);
    total: int = 0;
    for (o, k) in [("{", "}"), ("[", "]"), ("(", ")")] {
        d: int = c[o] - c[k];
        total += d if d >= 0 else -d;
    }
    return total;
}

"""Check a file just written or edited. A change that leaves more brackets unmatched than the file had before, with Jac
reporting a brace error, is undone and refused (decided 2026-12-07): one edit that dropped `}`s broke the file for every
later edit and for each file importing it, and Sol sessions stalled there. `before` is the file's previous text, None if new."""
def after_change(project_dir: str, path: str, done: str, old: str = "", new: str = "", before: str | None = None) -> dict {
    chk = first_error(project_dir, path) if path.endswith(".jac") else {"clean": True, "text": "", "code": "", "message": ""};
    full = os.path.join(project_dir, path);
    if not chk["clean"] and chk["code"] == "E0002" and path.endswith(".jac") and os.path.isfile(full) {
        made = open(full).read();
        if unmatched(made) > (unmatched(before) if before is not None else 0) {
            note = "";
            if old or new {
                (a, b) = (bracket_counts(old), bracket_counts(new));
                for (o, c) in [("{", "}"), ("[", "]"), ("(", ")")] {
                    if a[o] - a[c] != b[o] - b[c] {
                        note += f"\nnote: `old` has {a[o]} `{o}` and {a[c]} `{c}`; `new` has {b[o]} `{o}` and {b[c]} `{c}`.";
                    }
                }
            }
            if before is None { os.remove(full); } else { with open(full, "w") as f { f.write(before); } }
            what = "edit" if (old or new) else "write";
            return result("failed", path, f"not applied: this {what} would leave brackets unmatched, so {path} is unchanged. "
                + f"Line numbers below are those of the file as your {what} would have made it.\n{chk['text']}{note}", chk["code"], chk["message"]);
        }
    }
    if chk["clean"] {
        w = wiring(project_dir);
        note = "" if w["clean"] else f"\ntodo: {entry_of(project_dir)} needs:\n{w['fix']}";
        return result("ok", path, f"{done}\ncheck: clean{note}");
    }
    return result("failed", path, f"{done}\n{chk['text']}", chk["code"], chk["message"]);
}

"""Every project line that contains `text`, as `file: line`, under `path` (a file or folder; empty is the whole project)."""
def search_text(project_dir: str, path: str, text: str) -> dict {
    if not text { return result("failed", path, "failed: give the text to find.", "no-text"); }
    under = path.strip().rstrip("/");
    hits: list[str] = [];
    total = 0;
    for rel in project_files(project_dir) {
        if under and rel != under and not rel.startswith(under + "/") { continue; }
        try { rows = open(os.path.join(project_dir, rel)).read().split("\n"); } except Exception { continue; }
        for ln in rows {
            if text in ln {
                total += 1;
                if len(hits) < SEARCH_HITS { hits.append(f"{rel}: {ln.strip()}"); }
            }
        }
    }
    if not hits { return result("ok", text[:60], f"no line contains `{text}`" + (f" in {under}." if under else ".")); }
    more = f"\n... {total - len(hits)} more; search a narrower path or longer text." if total > len(hits) else "";
    return result("ok", text[:60], "\n".join(hits) + more);
}

"""Project files under a folder; each Jac file with its outline."""
def list_files(project_dir: str, folder: str) -> dict {
    under = folder.strip().strip("/");
    files = [f for f in project_files(project_dir) if not under or f == under or f.startswith(under + "/")];
    if not files { return result("failed", folder, f"failed: no files under `{folder}`.", "not-found"); }
    # The scaffold's jac-shadcn components are one line, not an outline each: they are not the model's code, and their
    # outlines were most of a 23k-character listing in Opus's SchemaDraw review (decided 2026-12-07).
    listed = os.path.join(project_dir, ".jach-scaffold");
    scaffold = set(open(listed).read().split("\n")) if os.path.isfile(listed) else set();
    ui = [f for f in files if f in scaffold and f.startswith("components/ui/")];
    rows = [f"{rel}: " + outline(os.path.join(project_dir, rel)) if rel.endswith(".jac") else rel for rel in files if rel not in ui];
    if ui {
        rows.append(f"components/ui/: {len(ui)} jac-shadcn components from the scaffold (read one to see its props): " + ", ".join([str(os.path.basename(f)).replace(".jac", "") for f in ui]));
    }
    return result("ok", under or ".", "\n".join([r.rstrip() for r in rows]));
}

"""The schemas of the named tools, in the order of SCHEMAS."""
def schemas_for(names: list[str]) -> list[dict] {
    return [s for s in SCHEMAS if s["function"]["name"] in names];
}

"""Browser steps from the model's text, one per line, as [verb, argument] or [fill, label, text]. Empty `error` means they parsed."""
def parse_steps(text: str) -> dict {
    steps: list[list[str]] = [];
    # One step per line, or several on a line separated by "; ", as the task card writes an action.
    for ln in [x.strip() for x in re.split(r"\n|; ", text.strip()) if x.strip()] {
        verb = ln.split(" ")[0].strip().lower().rstrip(":");
        arg = ln[len(ln.split(" ")[0]):].strip();
        if verb not in STEP_VERBS { return {"steps": [], "error": f"`{ln}`: a step starts with one of {', '.join(STEP_VERBS)}"}; }
        if not arg and verb != "reload" { return {"steps": [], "error": f"`{ln}`: {verb} needs an argument"}; }
        if verb in ("fill", "drag", "draw") {
            if "|" not in arg { what = "text" if verb == "fill" else ("label" if verb == "drag" else "x,y x,y ..."); return {"steps": [], "error": f"`{ln}`: write it as `{verb} <label> | <{what}>`"}; }
            steps.append([verb, arg.split("|")[0].strip(), arg.split("|", 1)[1].strip()]);
        } else { steps.append([verb, arg]); }
    }
    if not steps { return {"steps": [], "error": "no steps given"}; }
    if steps[0][0] not in ("open", "open_from") { return {"steps": [], "error": "the first step must be `open /path`"}; }
    return {"steps": steps, "error": ""};
}

def run_tool(project_dir: str, name: str, args: dict, port: int = 8795) -> dict {
    if name not in READS + CHANGES + RUNS {
        return result("refused", name, f"refused: no tool `{name}`. Tools: {', '.join(READS + CHANGES + RUNS)}.", "no-such-tool");
    }
    if name == "submit" {
        mine = own_files(project_dir);
        chk = first_error(project_dir, ".", mine);
        if chk["clean"] { chk = wiring(project_dir); }
        if chk["clean"] { chk = descriptions(project_dir, mine); }
        if chk["clean"] { chk = js_names(project_dir, mine); }
        # JACH_CONVENTIONS=0 turns the convention check off (model comparisons on the harness as it was before the check).
        if chk["clean"] and os.environ.get("JACH_CONVENTIONS", "1") != "0" { chk = conventions(project_dir, mine); }
        if chk["clean"] { return result("ok", "step", "check: clean"); }
        return result("failed", "step", chk["text"], chk["code"], chk["message"]);
    }
    if name == "guide" {
        g = guide_text(str(args.get("topic", "")), str(args.get("section", "")));
        return result("ok" if g["ok"] else "failed", str(args.get("topic", "")), g["text"], "" if g["ok"] else "no-guide");
    }
    if name == "guide_search" {
        g = guide_search(str(args.get("text", "")));
        return result("ok" if g["ok"] else "failed", str(args.get("text", ""))[:60], g["text"], "" if g["ok"] else "no-match");
    }
    if name == "install" {
        r = install(project_dir, str(args.get("packages", "")), str(args.get("kind", "")));
        return result("ok" if r["ok"] else "failed", "jac.toml", r["text"], "" if r["ok"] else "install-failed", "" if r["ok"] else r["text"].split("\n")[0][:120]);
    }
    if name == "test" {
        tpath = str(args.get("path", "")).strip();
        if tpath and not (safe_path(project_dir, tpath) and os.path.isfile(os.path.join(project_dir, tpath))) {
            return result("failed", tpath, f"failed: no file `{tpath}`.", "not-found");
        }
        r = run_tests(project_dir, tpath, str(args.get("name", "")).strip());
        return result("ok" if r["ok"] else "failed", tpath or "tests", r["text"], "" if r["ok"] else "TEST", "" if r["ok"] else r["text"].split("\n")[0][:120]);
    }
    if name == "browse" {
        ps = parse_steps(str(args.get("steps", "")));
        if ps["error"] { return result("failed", "browser", f"failed: {ps['error']}.", "bad-steps", ps["error"][:120]); }
        r = run_actions(project_dir, port, [{"name": "browse", "steps": ps["steps"]}])[0];
        text = r["text"] if r["status"] == "ok" else f"failed: {r['message']}\n{r['text']}";
        return result("ok" if r["status"] == "ok" else "failed", "browser", text, "" if r["status"] == "ok" else "BROWSER", "" if r["status"] == "ok" else r["message"][:120]);
    }
    if name == "list" { return list_files(project_dir, str(args.get("path", ""))); }
    if name == "search" and not str(args.get("path", "")).strip() { return search_text(project_dir, "", str(args.get("text", ""))); }
    path = str(args.get("path", ""));
    full = safe_path(project_dir, path);
    if not path or not full {
        return result("refused", path, f"refused: `{path}` is outside the project.", "bad-path");
    }
    if name == "search" { return search_text(project_dir, path, str(args.get("text", ""))); }
    if name == "read" {
        if not os.path.isfile(full) {
            names = sorted([f for f in os.listdir(project_dir) if f.endswith(".jac") or f.endswith(".toml")]);
            return result("failed", path, f"failed: no file `{path}`. Files: {', '.join(names)}", "not-found");
        }
        text: str = open(full).read();
        # A line range (decided 2026-12-07): whole reads of a 700-line server.jac, twice a session, used up Sol's step budget.
        (a, b) = (str(args.get("start", "")).strip(), str(args.get("end", "")).strip());
        if a or b {
            rows: list[str] = str(text).split("\n");
            if (a and not a.isdigit()) or (b and not b.isdigit()) { return result("failed", path, "failed: `start` and `end` are line numbers.", "bad-range"); }
            lo = max(1, int(a) if a else 1);
            hi = min(len(rows), int(b) if b else len(rows));
            if lo > hi { return result("failed", path, f"failed: {path} has {len(rows)} lines; give `start` <= `end` within them.", "bad-range"); }
            return result("ok", path, f"lines {lo}-{hi} of {len(rows)} in {path}, exactly as stored:\n" + "\n".join(rows[lo - 1:hi]));
        }
        return result("ok", path, text);
    }
    if name == "write" {
        content = str(args.get("content", ""));
        if os.path.isfile(full) and open(full).read() == content {
            return result("refused", path, f"refused: {path} already has this content.", "no-change");
        }
        prev = open(full).read() if os.path.isfile(full) else None;
        # A new file may sit in a folder that does not exist yet (pages/notes/[id].jac): make it.
        os.makedirs(os.path.dirname(full), exist_ok=True);
        with open(full, "w") as f { f.write(content); }
        return after_change(project_dir, path, f"wrote {path}", before=prev);
    }
    # edit
    if not os.path.isfile(full) { return result("failed", path, f"failed: no file `{path}`.", "not-found"); }
    old = str(args.get("old", ""));
    new = str(args.get("new", ""));
    if old == new { return result("refused", path, "refused: `old` equals `new`.", "no-change"); }
    src = open(full).read();
    n = src.count(old) if old else 0;
    if n == 0 {
        first = old.strip().split("\n")[0] if old.strip() else "";
        close = difflib.get_close_matches(first, src.split("\n"), n=3, cutoff=0.5);
        hint = "\n".join(close) if close else "(nothing similar)";
        return result("failed", path, f"failed: `old` not found in {path}. Closest lines:\n{hint}\nCopy the text exactly.", "old-not-found");
    }
    if n > 1 { return result("failed", path, f"failed: `old` appears {n} times in {path}. Include more lines.", "old-not-unique"); }
    with open(full, "w") as f { f.write(src.replace(old, new)); }
    return after_change(project_dir, path, f"edited {path}", old, new, src);
}
