"""The Projects page: one row per project with its latest run's timeline, task progress and last activity."""
import from "react" { useEffect }
import from "@jac/runtime" { useNavigate }
import from .model { ProjectSummary, RunSummary, Launch }
import from .store { list_projects }
import from .launch { list_launches }
import from .specs { create_project }
import from ..project.Timeline { MiniTimeline, TimelineHeader, TaskProgress }
import from ..project.bits { StatusPill, PickButton, when }

"""A project row with no run yet: what it needs next."""
def:pub NewProjectCells(project: ProjectSummary) -> JsxElement {
    <>
        <td className="px-4 py-3 align-middle text-center text-xs text-muted-foreground">Not built yet: describe it with the assistant, then press New run.</td>
        <td className="px-4 py-3 align-middle text-xs text-muted-foreground">no runs</td>
        <td className="px-4 py-3 align-middle font-mono text-xs tabular-nums">{when(project.created)}</td>
    </>
}

"""One project row; pressing it opens the project."""
def:pub ProjectRow(project: ProjectSummary, onOpen: Callable[[str], None]) -> JsxElement {
    r: RunSummary | None = project.runs[len(project.runs) - 1] if len(project.runs) > 0 else None;
    changes = len([x for x in project.runs if x.is_change]);
    def handle(e: MouseEvent) { onOpen(project.id); }
    <tr onClick={handle} className="cursor-pointer border-b last:border-0 hover:bg-muted/50">
        <td className="px-4 py-3 align-middle">
            <div className="flex items-center gap-2 font-semibold">
                {project.title}
                {if project.level > 0 { <span className="rounded border px-1.5 font-mono text-[11px] font-normal text-muted-foreground">{"L" + str(project.level)}</span> }}
                {if project.mine { <span className="rounded border border-blue-200 bg-blue-50 px-1.5 text-[11px] font-normal text-blue-700">mine</span> }}
                {if r is not None and r.live { <StatusPill status="running" label="live" /> }}
            </div>
            <div className="font-mono text-xs text-muted-foreground">
                {project.id}
                {if changes > 0 { <span>{" · +" + str(changes) + " change request" + ("s" if changes > 1 else "")}</span> }}
            </div>
        </td>
        {if r is not None {
            <>
                <td className="px-4 py-3 align-middle">
                    <MiniTimeline phases={r.phases} />
                    <div className="mt-1 text-center text-xs text-muted-foreground">{r.where}</div>
                </td>
                <td className="px-4 py-3 align-middle"><TaskProgress tasks={r.tasks} /></td>
                <td className="px-4 py-3 align-middle font-mono text-xs tabular-nums">
                    {when(r.ended)}
                    <div className="text-muted-foreground">{str(len(project.runs)) + " run" + ("s" if len(project.runs) > 1 else "")}</div>
                </td>
            </>
        } else { <NewProjectCells project={project} /> }}
    </tr>
}

"""A count with its label."""
def:pub Stat(value: int, label: str) -> JsxElement {
    <div className="rounded-lg border bg-card px-4 py-3">
        <div className="text-2xl font-bold tabular-nums">{str(value)}</div>
        <div className="text-xs text-muted-foreground">{label}</div>
    </div>
}

"""The Projects page, refreshed every few seconds so live runs move on their own."""
def:pub ProjectsView() -> JsxElement {
    has projects: list[ProjectSummary] = [],
        launches: list[Launch] = [],
        filter: str = "all",
        tick: int = 0,
        loaded: bool = False,
        creating: bool = False,
        newTitle: str = "",
        busy: bool = False,
        failed: str = "";
    navigate = useNavigate();

    def bump() { tick = int(new(Date).getTime()); }  # jac:ignore[W2001]

    useEffect(lambda {
        bump();
        timer = setInterval(lambda { bump(); }, 4000);
        return lambda { clearInterval(timer); };
    }, []);

    async can with [tick] entry {
        if tick == 0 { return; }
        try {
            launches = await list_launches(tick);
            projects = await list_projects(tick);
            failed = "";
        } except Exception as err {
            failed = str(err);
        }
        loaded = True;
    }

    def open_project(pid: str) { navigate("/p/" + pid); }
    def toggle_new(e: MouseEvent) { creating = not creating; }
    def set_title(e: ChangeEvent) { newTitle = e.target.value; }

    """Create an empty project and open it with the assistant."""
    async def create() -> None {
        busy = True;
        pid = await create_project(newTitle);
        busy = False;
        if pid { navigate("/p/" + pid + "?assistant=1"); }
    }
    def go_create(e: MouseEvent) { create(); }
    def on_title_key(e: KeyboardEvent) { if e.key == "Enter" and newTitle.strip() { create(); } }
    def pick_filter(v: str) { filter = v; }

    built = [p for p in projects if len(p.runs) > 0];
    attention = [p for p in built if p.runs[len(p.runs) - 1].outcome != "passed"];
    live = [p for p in built if p.runs[len(p.runs) - 1].live];
    changed = [p for p in projects if len([r for r in p.runs if r.is_change]) > 0];
    mine = [p for p in projects if p.mine];
    shown = projects;
    if filter == "attention" { shown = attention; }
    elif filter == "live" { shown = live; }
    elif filter == "changes" { shown = changed; }
    elif filter == "mine" { shown = mine; }

    <div className="grid gap-4">
        <div className="flex flex-wrap items-center gap-3">
            <h1 className="text-xl font-bold">Projects</h1>
            <span className="flex-1"></span>
            <span className="text-xs text-muted-foreground">Refreshes every 4 s</span>
            <button type="button" onClick={toggle_new} aria-expanded={creating}
                className="rounded-md bg-primary px-3 py-1.5 text-sm font-medium text-primary-foreground">New project</button>
        </div>
        {if creating {
            <div className="grid gap-2 rounded-lg border bg-card p-4">
                <div className="font-semibold">New project</div>
                <p className="text-sm text-muted-foreground">Give it a name. It starts empty; the assistant then asks what the app should do and writes the requirement and the browser checks with you.</p>
                <div className="flex flex-wrap gap-2">
                    <input autoFocus={True} value={newTitle} onChange={set_title} onKeyDown={on_title_key} placeholder="Reading list"
                        className="min-w-[240px] flex-1 rounded-md border bg-background px-2 py-1.5 text-sm" />
                    <button type="button" onClick={go_create} disabled={busy or not newTitle.strip()}
                        className="rounded-md bg-primary px-3 py-1.5 text-sm font-medium text-primary-foreground disabled:opacity-40">{"Creating…" if busy else "Create and open"}</button>
                    <button type="button" onClick={toggle_new} className="rounded-md border px-3 py-1.5 text-sm hover:bg-muted">Cancel</button>
                </div>
            </div>
        }}
        {if failed { <div className="rounded-md border border-red-200 bg-red-50 px-3 py-2 text-sm text-red-700">{"Could not read runs: " + failed}</div> }}
        <div className="grid grid-cols-2 gap-3 md:grid-cols-4">
            <Stat value={len(projects)} label="projects" />
            <Stat value={len(built) - len(attention)} label="latest run passed" />
            <Stat value={len(attention)} label="need attention" />
            <Stat value={len(live)} label="running now" />
        </div>
        <div className="flex flex-wrap gap-1">
            <PickButton value="all" label="All" active={filter == "all"} onPick={pick_filter} />
            <PickButton value="mine" label="My projects" active={filter == "mine"} onPick={pick_filter} />
            <PickButton value="attention" label="Need attention" active={filter == "attention"} onPick={pick_filter} />
            <PickButton value="live" label="Running" active={filter == "live"} onPick={pick_filter} />
            <PickButton value="changes" label="Has change requests" active={filter == "changes"} onPick={pick_filter} />
        </div>
        <div className="overflow-x-auto rounded-lg border bg-card">
            <table className="w-full min-w-[980px] border-collapse text-sm">
                <thead>
                    <tr className="border-b text-left text-xs uppercase tracking-wide text-muted-foreground">
                        <th className="px-4 py-2 font-medium">Project</th>
                        <th className="w-[420px] px-4 py-2 font-medium normal-case tracking-normal"><TimelineHeader /></th>
                        <th className="px-4 py-2 font-medium">Progress</th>
                        <th className="px-4 py-2 font-medium">Updated</th>
                    </tr>
                </thead>
                <tbody>
                    {for p in shown { <ProjectRow key={p.id} project={p} onOpen={open_project} /> }}
                </tbody>
            </table>
            {if loaded and len(shown) == 0 { <p className="p-6 text-center text-sm text-muted-foreground">No projects here yet. Start a run from a project page, or run the harness from the command line.</p> }}
            {if not loaded { <p className="p-6 text-center text-sm text-muted-foreground">Reading runs…</p> }}
        </div>
    </div>
}
