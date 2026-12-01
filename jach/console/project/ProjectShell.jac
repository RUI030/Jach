"""The project page: header, run picker, run controls, the eight tabs and the task drawer. It owns the page's state and refreshes every few seconds.
The open task and its run are in the address (?run=<id>&task=<id>), so a task can be linked to and Back closes it."""
import from "react" { useEffect }
import from "@jac/runtime" { Link, useLocation, useNavigate }
import from ..projects.model {
    ProjectSummary, RunSummary, RunDetail, FileInfo, ArchBox, SessionView, FileView, TestsView, SpecRow, Launch, TaskView, TaskRow
}
import from ..projects.store { list_projects, get_run, get_files, get_architecture, get_session, get_file_view, get_tests, list_specs }
import from ..projects.launch { list_launches }
import from ..projects.task_detail { get_task }
import from .Timeline { TaskProgress }
import from .bits { StatusPill, PickButton }
import from .OverviewTab { OverviewTab }
import from .ArchitectureTab { ArchitectureTab }
import from .FileMapTab { FileMapTab }
import from .PlanTab { PlanTab }
import from .TasksTab { TasksTab }
import from .SessionsTab { SessionsTab }
import from .FilesTab { FilesTab }
import from .TestsTab { TestsTab }
import from .RunControls { RunControls }
import from .TaskDrawer { TaskDrawer }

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
        if r { runId = r; }
    }
    useEffect(lambda { read_address(); }, [loc.search]);

    useEffect(lambda {
        timer = setInterval(lambda { bump(); }, 3000);
        return lambda { clearInterval(timer); };
    }, []);

    async can with entry {
        specs = await list_specs(0);
    }

    async can with (tick, projectId, runId, tab, sessionId, filePath, fileVersion, taskId) entry {
        try {
            launches = await list_launches(tick);
            found: ProjectSummary | None = None;
            for p in await list_projects(tick) { if p.id == projectId { found = p; } }
            project = found;
            missing = found is None;
            if found is None { return; }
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

    def pick_tab(v: str) { tab = v; }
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
    def launched(lid: str) { runId = ""; bump(); }

    if missing {
        return <div className="grid gap-3"><Link to="/" className="text-sm text-blue-600">← Projects</Link><p>{"No project named " + projectId + "."}</p></div>;
    }
    if project is None or detail is None {
        return <div className="grid gap-3"><Link to="/" className="text-sm text-blue-600">← Projects</Link><p className="text-sm text-muted-foreground">Reading the runs…</p></div>;
    }

    run = detail.summary;
    latest = project.runs[len(project.runs) - 1].run;
    newest_first: list[RunSummary] = [];
    for r in project.runs { newest_first = [r] + newest_first; }
    shown_session = sessionId if sessionId else (session.id if session is not None else "");
    shown_path = filePath if filePath else (fileView.path if fileView is not None else "");

    <div className={"grid gap-4 " + ("xl:pr-[624px]" if taskId else "")}>
        <div className="text-sm text-muted-foreground"><Link to="/" className="text-blue-600 hover:underline">Projects</Link>{" / " + project.id}</div>
        <div className="flex flex-wrap items-start gap-4">
            <div className="grid gap-2">
                <div className="flex flex-wrap items-center gap-2">
                    <h1 className="text-xl font-bold">{project.title}</h1>
                    <span className="rounded border px-1.5 font-mono text-xs text-muted-foreground">{"L" + str(project.level) + (" · " + project.difficulty if project.difficulty else "")}</span>
                    {if run.live { <StatusPill status="running" label="live" /> }}
                </div>
                <TaskProgress tasks={run.tasks} />
            </div>
            <span className="flex-1"></span>
            <div className="grid justify-items-end gap-2">
                <select value={run.run} onChange={pick_run} className="max-w-full rounded-md border bg-card px-2 py-1.5 font-mono text-xs">
                    {for r in newest_first { <option key={r.run} value={r.run}>{run_label(r, r.run == latest)}</option> }}
                </select>
                <RunControls project={project} run={run} specs={specs} launches={launches} onLaunched={launched} />
            </div>
        </div>
        {if failed { <div className="rounded-md border border-red-200 bg-red-50 px-3 py-2 text-sm text-red-700">{"Could not read the run: " + failed}</div> }}
        <nav className="flex gap-1 overflow-x-auto border-b pb-1">
            {for (key, label) in TABS { <PickButton key={key} value={key} label={label} active={tab == key} onPick={pick_tab} /> }}
        </nav>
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
    </div>
}
