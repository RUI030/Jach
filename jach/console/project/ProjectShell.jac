"""The project page: header, run picker, the run buttons, the tabs, and one drawer on the right (a task, the run panel, or the assistant).
It owns the page's state and refreshes every few seconds. The open task and its run are in the address (?run=<id>&task=<id>),
so a task can be linked to and Back closes it; ?assistant=1 opens the assistant on the requirement."""
import from "react" { useEffect }
import from "@jac/runtime" { Link, useLocation, useNavigate }
import from ..projects.model {
    ProjectSummary, RunSummary, RunDetail, FileInfo, ArchBox, SessionView, FileView, TestsView, SpecRow, Launch, TaskView, TaskRow, SpecDraft, CommitRow
}
import from ..projects.store { list_projects, get_run, get_files, get_architecture, get_session, get_file_view, get_tests, list_specs }
import from ..projects.launch { list_launches, stop_launch }
import from ..projects.specs { get_spec, save_spec, list_changes, create_change, delete_spec }
import from ..projects.task_detail { get_task }
import from .Timeline { TaskProgress }
import from .bits { StatusPill, PickButton, emit }
import from .OverviewTab { OverviewTab }
import from .ArchitectureTab { ArchitectureTab }
import from .FileMapTab { FileMapTab }
import from .PlanTab { PlanTab }
import from .TasksTab { TasksTab }
import from .SessionsTab { SessionsTab }
import from .FilesTab { FilesTab }
import from .TestsTab { TestsTab }
import from .RunPanel { RunPanel }
import from .ChangesTab { RequirementTab, ChangesTab }
import from .HistoryTab { HistoryTab }
import from ..projects.history { get_history, merge_run }
import from .TaskDrawer { TaskDrawer }

glob SPEC_TABS: list[tuple[str, str]] = [("spec", "Requirement"), ("changes", "Changes")];
glob TABS: list[tuple[str, str]] = [
    ("overview", "Overview"), ("arch", "Architecture"), ("map", "File map"), ("plan", "Plan"),
    ("tasks", "Tasks"), ("sessions", "Sessions"), ("files", "Files"), ("tests", "Tests & E2E")
];

"""One value of a query string (?a=1&b=2), or an empty string. The console's ids need no decoding."""
def query_value(search: str, key: str) -> str {
    for part in search.replace("?", "").split("&") {
        kv = part.split("=");
        if len(kv) == 2 and kv[0] == key { return kv[1]; }
    }
    return "";
}

"""A run in the run picker."""
def run_label(r: RunSummary, latest: bool) -> str {
    return r.run + (" (latest)" if latest else "") + " · " + r.outcome + (" · change: " + r.spec_title if r.is_change else "");
}

"""The project page for one project id."""
def:pub ProjectShell(projectId: str) -> JsxElement {
    has project: ProjectSummary | None = None,
        runId: str = "",
        tab: str = "overview",
        detail: RunDetail | None = None,
        files: list[FileInfo] = [],
        arch: list[ArchBox] = [],
        sessionId: str = "",
        session: SessionView | None = None,
        filePath: str = "",
        fileVersion: int = -1,
        fileView: FileView | None = None,
        tests: TestsView | None = None,
        launches: list[Launch] = [],
        specs: list[SpecRow] = [],
        taskId: str = "",
        taskView: TaskView | None = None,
        spec: SpecDraft | None = None,
        history: list[CommitRow] = [],
        mergeNote: str = "",
        changes: list[SpecDraft] = [],
        changeId: str = "",
        panel: str = "",
        runMode: str = "",
        saving: bool = False,
        tick: int = 0,
        missing: bool = False,
        failed: str = "";

    def bump() { tick = int(new(Date).getTime()); }  # jac:ignore[W2001]
    loc = useLocation();
    nav = useNavigate();

    """Take the open task and its run from the address."""
    def read_address() {
        search = str(loc.search);
        t = query_value(search, "task");
        r = query_value(search, "run");
        taskId = t;
        if t { panel = ""; }
        if r { runId = r; }
        # Buttons from the assistant land here: ?tab=, ?file=, ?change=, ?panel=new|resume|change.
        want_tab = query_value(search, "tab");
        if want_tab { tab = want_tab; }
        f = query_value(search, "file");
        if f { filePath = decodeURIComponent(f); fileVersion = -1; fileView = None; tab = "files"; }
        c = query_value(search, "change");
        if c { changeId = c; if not want_tab and not query_value(search, "panel") { tab = "changes"; } }
        want_panel = query_value(search, "panel");
        if want_panel in ["new", "resume", "change"] { runMode = want_panel; panel = "run"; emit("jach-drawer"); }
        if query_value(search, "assistant") == "1" { tab = "spec"; emit("jach-assistant", {"scope": "page"}); }
    }
    useEffect(lambda { read_address(); }, [loc.search]);

    # Tell the layout's assistant what this page shows.
    useEffect(lambda {
        emit("jach-focus", {"project": projectId, "tab": tab, "run": (detail.summary.run if detail is not None else runId),
                            "task": taskId, "file": (filePath if tab == "files" else ""), "change": (changeId if tab == "changes" else "")});
    }, [projectId, tab, runId, detail, taskId, filePath, changeId]);
    def on_changed(e: any) { bump(); }
    def on_assistant(e: any) { panel = ""; if taskId { close_task(); } }
    useEffect(lambda {
        window.addEventListener("jach-changed", on_changed);
        window.addEventListener("jach-assistant-open", on_assistant);
        return lambda {
            window.removeEventListener("jach-changed", on_changed);
            window.removeEventListener("jach-assistant-open", on_assistant);
        };
    }, [taskId]);

    useEffect(lambda {
        bump();
        timer = setInterval(lambda { bump(); }, 3000);
        return lambda { clearInterval(timer); };
    }, []);

    async can with entry {
        specs = await list_specs(0);
    }

    async can with (tick, projectId, runId, tab, sessionId, filePath, fileVersion, taskId) entry {
        # The first read waits for a fresh stamp, so a project created a moment ago is not missed by a cached list.
        if tick == 0 { return; }
        try {
            launches = await list_launches(tick);
            found: ProjectSummary | None = None;
            for p in await list_projects(tick) { if p.id == projectId { found = p; } }
            project = found;
            missing = found is None;
            if found is None { return; }
            spec = await get_spec(projectId, tick);
            if tab == "history" and found.folder { history = await get_history(projectId, tick); }
            changes = await list_changes(projectId, tick);
            if len(found.runs) == 0 {
                detail = None;
                if tab not in ["spec", "changes"] { tab = "spec"; }
                failed = "";
                return;
            }
            rid = runId if runId else found.runs[len(found.runs) - 1].run;
            got = await get_run(rid, tick);
            detail = got;
            if tab == "arch" { arch = await get_architecture(rid, tick); }
            got_files: list[FileInfo] = [];
            if tab == "map" or tab == "files" {
                got_files = await get_files(rid, tick);
                files = got_files;
            }
            if tab == "sessions" or tab == "tasks" {
                sid = sessionId;
                if not sid and got is not None and len(got.summary.sessions) > 0 {
                    sid = got.summary.sessions[len(got.summary.sessions) - 1].id;
                }
                if sid { session = await get_session(rid, sid, tick); }
            }
            if tab == "files" {
                fp = filePath;
                if not fp {
                    for f in got_files { if not fp and not f.scaffold and f.path.endswith(".jac") { fp = f.path; } }
                }
                if fp { fileView = await get_file_view(rid, fp, fileVersion, tick); }
            }
            if tab == "tests" { tests = await get_tests(rid, tick); }
            if taskId { taskView = await get_task(rid, taskId, tick); }
            failed = "";
        } except Exception as err {
            failed = str(err);
        }
    }

    def pick_tab(v: str) { tab = v; bump(); }
    def pick_run(e: ChangeEvent) {
        runId = e.target.value;
        taskView = None;
        nav(str(loc.pathname) + "?run=" + str(e.target.value));
        sessionId = "";
        session = None;
        filePath = "";
        fileVersion = -1;
        fileView = None;
    }
    """The run shown now (the picked one, else the latest)."""
    def shown_run() -> str {
        if detail is not None { return detail.summary.run; }
        return runId;
    }
    def open_task(tid: str) {
        rid = shown_run();
        nav(str(loc.pathname) + "?" + ("run=" + rid + "&" if rid else "") + "task=" + tid);
    }
    def close_task() {
        rid = shown_run();
        nav(str(loc.pathname) + ("?run=" + rid if rid else ""));
    }
    def open_session(sid: str) { sessionId = sid; session = None; tab = "sessions"; }
    def session_from_task(sid: str) { close_task(); open_session(sid); }
    def pick_session(sid: str) { sessionId = sid; session = None; }
    def pick_file(p: str) { filePath = p; }
    def open_file(p: str) { filePath = p; fileVersion = -1; fileView = None; tab = "files"; }
    def file_from_task(p: str) { close_task(); open_file(p); }

    """j and k step through the tasks while the drawer is open; Esc closes it."""
    def on_key(e: KeyboardEvent) {
        if not taskId or detail is None { return; }
        tag = str(e.target.tagName);
        if tag in ["INPUT", "TEXTAREA", "SELECT"] { return; }
        rows: list[TaskRow] = detail.summary.tasks;
        idx = -1;
        for (i, x) in enumerate(rows) { if x.id == taskId { idx = i; } }
        if e.key == "Escape" { close_task(); }
        elif e.key == "j" and idx >= 0 and idx < len(rows) - 1 { open_task(rows[idx + 1].id); }
        elif e.key == "k" and idx > 0 { open_task(rows[idx - 1].id); }
    }
    useEffect(lambda {
        window.addEventListener("keydown", on_key);
        return lambda { window.removeEventListener("keydown", on_key); };
    }, [taskId, detail]);
    def path_changed(p: str) { filePath = p; fileVersion = -1; fileView = None; }
    def pick_version(v: int) { fileVersion = v; }
    def launched(lid: str) { runId = ""; panel = ""; tab = "overview"; bump(); }

    """Open one drawer on the right; a task drawer closes first."""
    def open_panel(which: str) {
        if taskId { close_task(); }
        panel = which;
        emit("jach-drawer");
    }
    def close_panel() { panel = ""; }
    def open_run(mode: str) { runMode = mode; open_panel("run"); }
    def pick_new_run(e: MouseEvent) { open_run("new"); }
    def pick_resume(e: MouseEvent) { open_run("resume"); }
    """Open the layout's assistant on a spec of this page: the requirement, or a change request."""
    def open_chat(sid: str) {
        if sid != projectId { changeId = sid; tab = "changes"; } else { tab = "spec"; }
        emit("jach-assistant", {"scope": "page"});
    }
    def pick_assistant(e: MouseEvent) { emit("jach-assistant", {"scope": "project"}); }
    def pick_changes(e: MouseEvent) { tab = "changes"; bump(); }
    async def do_merge(rid: str) -> None {
        mergeNote = "Merging…";
        mergeNote = await merge_run(projectId, rid);
        bump();
    }
    def merge_it(rid: str) { do_merge(rid); }
    def spec_changed() { bump(); }

    async def save_it(d: SpecDraft) -> None {
        saving = True;
        got = await save_spec(d);
        saving = False;
        if got is not None and got.kind == "base" { spec = got; }
        bump();
    }
    def save_draft(d: SpecDraft) { save_it(d); }

    async def new_change() -> None {
        cid = await create_change(projectId, "");
        if cid {
            changeId = cid;
            changes = await list_changes(projectId, 0);
            open_chat(cid);
        }
    }
    def make_change() { new_change(); }
    def pick_change(cid: str) { changeId = cid; }
    def run_change(cid: str) { changeId = cid; open_run("change"); }
    async def remove_change(cid: str) -> None {
        await delete_spec(cid);
        changeId = "";
        changes = await list_changes(projectId, 0);
    }
    def drop_change(cid: str) { remove_change(cid); }

    async def stop_running(lid: str) -> None {
        await stop_launch(lid);
        bump();
    }

    if missing {
        return <div className="grid gap-3"><Link to="/" className="text-sm text-blue-600">← Projects</Link><p>{"No project named " + projectId + "."}</p></div>;
    }
    if project is None or (detail is None and len(project.runs) > 0) {
        return <div className="grid gap-3"><Link to="/" className="text-sm text-blue-600">← Projects</Link><p className="text-sm text-muted-foreground">Reading the runs…</p></div>;
    }

    run: RunSummary | None = detail.summary if detail is not None else None;
    latest = project.runs[len(project.runs) - 1].run if len(project.runs) > 0 else "";
    newest_first: list[RunSummary] = [];
    for r in project.runs { newest_first = [r] + newest_first; }
    passed_base: RunSummary | None = None;
    if run is not None and run.outcome == "passed" { passed_base = run; }
    else { for r in project.runs { if r.outcome == "passed" { passed_base = r; } } }
    running: Launch | None = None;
    for l in launches { if l.alive and run is not None and l.run == run.run { running = l; } }
    can_resume = run is not None and run.outcome in ["stopped", "failed"] and running is None;
    shown_session = sessionId if sessionId else (session.id if session is not None else "");
    shown_path = filePath if filePath else (fileView.path if fileView is not None else "");
    run_change_spec: SpecDraft | None = None;
    for c in changes { if c.id == changeId { run_change_spec = c; } }
    panel_problems: list[str] = (run_change_spec.problems if run_change_spec is not None else []) if runMode == "change" else (spec.problems if spec is not None else []);
    if runMode == "new" and project.built { panel_problems = panel_problems + ["This project is already built on its main branch: add features with a change request (Changes tab)."]; }
    tabs = SPEC_TABS + (TABS if len(project.runs) > 0 else []) + ([("history", "History")] if project.folder else []);
    def stop_it(e: MouseEvent) { if running is not None { stop_running(running.id); } }

    # Leave room for the open drawer, so the header's buttons stay visible beside it.
    room = "xl:pr-[624px]" if taskId else ("md:pr-[440px] xl:pr-[500px]" if panel != "" else "");
    <div className={"grid min-w-0 grid-cols-[minmax(0,1fr)] gap-4 " + room}>
        <div className="text-sm text-muted-foreground"><Link to="/" className="text-blue-600 hover:underline">Projects</Link>{" / " + project.id}</div>
        <div className="flex flex-wrap items-start gap-x-4 gap-y-3">
            <div className="grid min-w-0 gap-2">
                <div className="flex flex-wrap items-center gap-2">
                    <h1 className="text-xl font-bold">{project.title}</h1>
                    {if project.level > 0 { <span className="rounded border px-1.5 font-mono text-xs text-muted-foreground">{"L" + str(project.level) + (" · " + project.difficulty if project.difficulty else "")}</span> }}
                    {if project.mine { <span className="rounded border border-blue-200 bg-blue-50 px-1.5 text-xs text-blue-700">mine</span> }}
                    {if run is not None and run.live { <StatusPill status="running" label="live" /> }}
                </div>
                {if run is not None { <TaskProgress tasks={run.tasks} /> } else { <span className="text-sm text-muted-foreground">Not built yet.</span> }}
                {if project.folder {
                    <span className="flex min-w-0 flex-wrap items-center gap-2 font-mono text-xs text-muted-foreground">
                        <span className="min-w-0 truncate" title={project.folder}>{project.folder}</span>
                        <a href={"vscode://file" + project.folder} className="rounded border px-1.5 py-0.5 font-sans hover:bg-muted">Open folder in VS Code</a>
                    </span>
                }}
            </div>
            <span className="flex-1"></span>
            <div className="grid min-w-0 max-w-full grid-cols-[minmax(0,1fr)] gap-2">
                <div className="flex flex-wrap justify-end gap-2">
                    {if running is not None { <button type="button" onClick={stop_it} className="rounded-md border px-3 py-1.5 text-sm text-red-700 hover:bg-red-50">Stop run</button> }}
                    <button type="button" onClick={pick_assistant} className="rounded-md border px-3 py-1.5 text-sm hover:bg-muted">Assistant</button>
                    {if len(project.runs) > 0 { <button type="button" onClick={pick_changes} className="rounded-md border px-3 py-1.5 text-sm hover:bg-muted">Change request</button> }}
                    {if can_resume { <button type="button" onClick={pick_resume} aria-pressed={panel == "run" and runMode == "resume"} className="rounded-md border px-3 py-1.5 text-sm hover:bg-muted">Resume</button> }}
                    <button type="button" onClick={pick_new_run} aria-pressed={panel == "run" and runMode == "new"} className="rounded-md bg-primary px-3 py-1.5 text-sm font-medium text-primary-foreground">New run</button>
                </div>
                {if run is not None {
                    <select value={run.run} onChange={pick_run} aria-label="Run shown" className="max-w-full justify-self-end rounded-md border bg-card px-2 py-1.5 font-mono text-xs">
                        {for r in newest_first { <option key={r.run} value={r.run}>{run_label(r, r.run == latest)}</option> }}
                    </select>
                }}
            </div>
        </div>
        {if failed { <div className="rounded-md border border-red-200 bg-red-50 px-3 py-2 text-sm text-red-700">{"Could not read the run: " + failed}</div> }}
        <nav className="flex gap-1 overflow-x-auto border-b pb-1">
            {for (key, label) in tabs { <PickButton key={key} value={key} label={label} active={tab == key} onPick={pick_tab} extra="shrink-0 whitespace-nowrap" /> }}
        </nav>
        {if tab == "history" { <HistoryTab commits={history} folder={project.folder} message={mergeNote} onMerge={merge_it} /> }}
        {if tab == "spec" { <RequirementTab spec={spec} saving={saving} onSave={save_draft} onAsk={open_chat} /> }}
        {if tab == "changes" {
            <ChangesTab changes={changes} selected={changeId} base={passed_base} saving={saving} onPick={pick_change} onNew={make_change}
                onSave={save_draft} onAsk={open_chat} onRun={run_change} onDelete={drop_change} />
        }}
        {if detail is not None and run is not None {
            <>
                {if tab == "overview" { <OverviewTab detail={detail} project={project} /> }}
                {if tab == "arch" { <ArchitectureTab boxes={arch} /> }}
                {if tab == "map" { <FileMapTab files={files} selected={filePath} onPick={pick_file} onOpen={open_file} /> }}
                {if tab == "plan" { <PlanTab detail={detail} /> }}
                {if tab == "tasks" { <TasksTab tasks={run.tasks} sessions={run.sessions} selected={taskId} onOpen={open_task} /> }}
                {if tab == "sessions" { <SessionsTab sessions={run.sessions} selected={shown_session} view={session} onPick={pick_session} /> }}
                {if tab == "files" { <FilesTab files={files} path={shown_path} view={fileView} onPath={path_changed} onVersion={pick_version} /> }}
                {if tab == "tests" {
                    if tests is not None { <TestsTab tests={tests} /> }
                    else { <p className="text-sm text-muted-foreground">Reading tests…</p> }
                }}
                {if taskId {
                    <TaskDrawer taskId={taskId} view={taskView} tasks={run.tasks} onGo={open_task} onClose={close_task}
                        onSession={session_from_task} onFile={file_from_task} />
                }}
            </>
        }}
        {if panel == "run" {
            <RunPanel key={runMode + changeId} mode={runMode} project={project} run={(passed_base if runMode == "change" else run)} change={run_change_spec}
                problems={panel_problems} launches={launches} onClose={close_panel} onLaunched={launched} />
        }}
    </div>
}
