"""The Projects page: one row per project with its latest run's timeline, task progress and last activity."""
import from "react" { useEffect }
import from "@jac/runtime" { useNavigate }
import from .model { ProjectSummary, RunSummary, Launch }
import from .store { list_projects }
import from .launch { list_launches }
import from ..project.Timeline { MiniTimeline, TimelineHeader, TaskProgress }
import from ..project.bits { StatusPill, PickButton, when }

"""One project row; pressing it opens the project."""
def:pub ProjectRow(project: ProjectSummary, onOpen: Callable[[str], None]) -> JsxElement {
    r = project.runs[len(project.runs) - 1];
    changes = len([x for x in project.runs if x.is_change]);
    def handle(e: MouseEvent) { onOpen(project.id); }
    <tr onClick={handle} className="cursor-pointer border-b last:border-0 hover:bg-muted/50">
        <td className="px-4 py-3 align-middle">
            <div className="flex items-center gap-2 font-semibold">
                {project.title}
                <span className="rounded border px-1.5 font-mono text-[11px] font-normal text-muted-foreground">{"L" + str(project.level)}</span>
                {if r.live { <StatusPill status="running" label="live" /> }}
            </div>
            <div className="font-mono text-xs text-muted-foreground">
                {project.id}
                {if changes > 0 { <span>{" · +" + str(changes) + " change request" + ("s" if changes > 1 else "")}</span> }}
            </div>
        </td>
        <td className="px-4 py-3 align-middle">
            <MiniTimeline phases={r.phases} />
            <div className="mt-1 text-center text-xs text-muted-foreground">{r.where}</div>
        </td>
        <td className="px-4 py-3 align-middle"><TaskProgress tasks={r.tasks} /></td>
        <td className="px-4 py-3 align-middle font-mono text-xs tabular-nums">
            {when(r.ended)}
            <div className="text-muted-foreground">{str(len(project.runs)) + " run" + ("s" if len(project.runs) > 1 else "")}</div>
        </td>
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
        failed: str = "";
    navigate = useNavigate();

    def bump() { tick = int(new(Date).getTime()); }  # jac:ignore[W2001]

    useEffect(lambda {
        timer = setInterval(lambda { bump(); }, 4000);
        return lambda { clearInterval(timer); };
    }, []);

    async can with [tick] entry {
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
    def pick_filter(v: str) { filter = v; }

    attention = [p for p in projects if p.runs[len(p.runs) - 1].outcome != "passed"];
    live = [p for p in projects if p.runs[len(p.runs) - 1].live];
    changed = [p for p in projects if len([r for r in p.runs if r.is_change]) > 0];
    shown = attention if filter == "attention" else (live if filter == "live" else (changed if filter == "changes" else projects));

    <div className="grid gap-4">
        <div className="flex flex-wrap items-center gap-3">
            <h1 className="text-xl font-bold">Projects</h1>
            <span className="flex-1"></span>
            <span className="text-xs text-muted-foreground">Refreshes every 4 s</span>
        </div>
        {if failed { <div className="rounded-md border border-red-200 bg-red-50 px-3 py-2 text-sm text-red-700">{"Could not read runs: " + failed}</div> }}
        <div className="grid grid-cols-2 gap-3 md:grid-cols-4">
            <Stat value={len(projects)} label="projects" />
            <Stat value={len(projects) - len(attention)} label="latest run passed" />
            <Stat value={len(attention)} label="need attention" />
            <Stat value={len(live)} label="running now" />
        </div>
        <div className="flex flex-wrap gap-1">
            <PickButton value="all" label="All" active={filter == "all"} onPick={pick_filter} />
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
