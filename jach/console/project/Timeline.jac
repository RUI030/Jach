"""The run timeline (Scaffold, Plan, Tests, Implement, E2E, Done) in a small and a large form, and the task progress bar.
A step lights up green once it is done; the line is green up to the last step done; a stuck step is red; the rest is grey."""
import from ..projects.model { Phase, TaskRow }

"""How many leading steps are done (the green line ends at the last of them)."""
def:pub done_through(phases: list[Phase]) -> int {
    last = -1;
    for (i, p) in enumerate(phases) {
        if p.state != "done" { break; }
        last = i;
    }
    return last;
}

"""Classes for a small timeline dot."""
def dot_classes(state: str) -> str {
    if state == "done" { return "bg-emerald-500 border-emerald-500 ring-4 ring-emerald-100"; }
    if state == "failed" { return "bg-red-500 border-red-500 ring-4 ring-red-100"; }
    if state == "skip" { return "bg-card border-border border-dashed"; }
    return "bg-card border-muted-foreground/30";
}

"""One cell of the small timeline: a dot with the line on both sides."""
def:pub TimelineCell(phase: Phase, index: int, count: int, lit_through: int) -> JsxElement {
    left = "bg-transparent" if index == 0 else ("bg-emerald-500" if index <= lit_through else "bg-border");
    right = "bg-transparent" if index == count - 1 else ("bg-emerald-500" if index < lit_through else "bg-border");
    <div className="flex h-5 items-center" title={phase.name + ": " + phase.state + (" · " + phase.meta if phase.meta else "")}>
        <div className={"h-0.5 flex-1 " + left}></div>
        <div className={"h-3 w-3 shrink-0 rounded-full border-2 " + dot_classes(phase.state)}></div>
        <div className={"h-0.5 flex-1 " + right}></div>
    </div>
}

"""The step names above a column of small timelines."""
def:pub TimelineHeader() -> JsxElement {
    <div className="grid min-w-[384px] grid-cols-6">
        {for n in ["Scaffold", "Plan", "Tests", "Implement", "E2E", "Done"] {
            <span key={n} className="text-center text-xs font-medium text-muted-foreground whitespace-nowrap">{n}</span>
        }}
    </div>
}

"""The small timeline: one row of six dots."""
def:pub MiniTimeline(phases: list[Phase]) -> JsxElement {
    lit = done_through(phases);
    <div className="grid min-w-[384px] grid-cols-6">
        {for (i, p) in enumerate(phases) {
            <TimelineCell key={p.name} phase={p} index={i} count={len(phases)} lit_through={lit} />
        }}
    </div>
}

"""Classes for a large timeline ring and its core."""
def ring_classes(state: str) -> str {
    if state == "done" { return "border-emerald-500 ring-[6px] ring-emerald-100"; }
    if state == "failed" { return "border-red-500 ring-[6px] ring-red-100"; }
    return "border-border";
}

def core_classes(state: str) -> str {
    if state == "done" { return "bg-emerald-500"; }
    if state == "failed" { return "bg-red-500"; }
    return "bg-border";
}

def name_classes(state: str) -> str {
    if state == "done" { return "text-foreground"; }
    if state == "failed" { return "text-red-600"; }
    return "text-muted-foreground";
}

"""A task id chip colored by the task's status."""
def:pub TaskChip(task: TaskRow) -> JsxElement {
    tone = "bg-emerald-50 text-emerald-700" if task.status == "passed" else ("bg-red-50 text-red-700" if task.status == "stalled" else "bg-muted text-muted-foreground");
    <span title={task.title + ": " + task.status} className={"rounded px-1.5 font-mono text-[11px] " + tone}>{task.id}</span>
}

"""The label of one large-timeline step: its name, its numbers, and for Implement the task chips."""
def:pub StepLabel(phase: Phase, tasks: list[TaskRow], top: bool) -> JsxElement {
    <div className={"flex flex-col items-center gap-0.5 px-2 text-center " + ("justify-end pb-2" if top else "justify-start pt-2")}>
        {if not top { <span className={"h-3 w-0.5 " + ("bg-emerald-400" if phase.state == "done" else "bg-border")}></span> }}
        <span className={"text-base font-semibold " + name_classes(phase.state)}>{phase.name}</span>
        <span className="font-mono text-xs text-muted-foreground whitespace-nowrap">{phase.meta if phase.meta else "—"}</span>
        {if phase.name == "Implement" and len(tasks) > 0 {
            <span className="mt-1 flex flex-wrap justify-center gap-1">
                {for t in tasks { <TaskChip key={t.id} task={t} /> }}
            </span>
        }}
        {if top { <span className={"mt-1 h-3 w-0.5 " + ("bg-emerald-400" if phase.state == "done" else "bg-border")}></span> }}
    </div>
}

"""The large timeline of the Overview tab: rings on a line, names alternating above and below."""
def:pub BigTimeline(phases: list[Phase], tasks: list[TaskRow]) -> JsxElement {
    lit = done_through(phases);
    <div className="overflow-x-auto">
        <div className="grid min-w-[840px] grid-cols-6 grid-rows-[110px_80px_130px]">
            {for (i, p) in enumerate(phases) {
                <div key={"t" + p.name} className="row-start-1 flex" style={{"gridColumn": str(i + 1)}}>
                    {if i % 2 == 0 { <div className="flex w-full justify-center"><StepLabel phase={p} tasks={tasks} top={True} /></div> }}
                </div>
            }}
            {for (i, p) in enumerate(phases) {
                <div key={"n" + p.name} className="row-start-2 flex items-center" style={{"gridColumn": str(i + 1)}}>
                    <div className={"h-0.5 flex-1 " + ("bg-transparent" if i == 0 else ("bg-emerald-500" if i <= lit else "bg-border"))}></div>
                    <div className={"grid h-14 w-14 shrink-0 place-items-center rounded-full border-2 bg-card " + ring_classes(p.state)}>
                        <div className={"grid h-8 w-8 place-items-center rounded-full border-2 bg-card " + ("border-emerald-500" if p.state == "done" else ("border-red-500" if p.state == "failed" else "border-border"))}>
                            <div className={"h-4 w-4 rounded-full " + core_classes(p.state)}></div>
                        </div>
                    </div>
                    <div className={"h-0.5 flex-1 " + ("bg-transparent" if i == len(phases) - 1 else ("bg-emerald-500" if i < lit else "bg-border"))}></div>
                </div>
            }}
            {for (i, p) in enumerate(phases) {
                <div key={"b" + p.name} className="row-start-3 flex" style={{"gridColumn": str(i + 1)}}>
                    {if i % 2 == 1 { <div className="flex w-full justify-center"><StepLabel phase={p} tasks={tasks} top={False} /></div> }}
                </div>
            }}
        </div>
    </div>
}

"""One segment per task (green passed, red stalled, grey pending) and the count done."""
def:pub TaskProgress(tasks: list[TaskRow]) -> JsxElement {
    total = len(tasks);
    done = len([t for t in tasks if t.status == "passed"]);
    if total == 0 {
        return <div className="grid min-w-[140px] gap-1"><div className="h-2 rounded bg-muted"></div><span className="text-xs text-muted-foreground">no task list</span></div>;
    }
    <div className="grid min-w-[140px] gap-1">
        <div className="flex h-2 gap-0.5">
            {for t in tasks {
                <span key={t.id} title={t.id + ": " + t.status}
                    className={"flex-1 rounded-sm " + ("bg-emerald-500" if t.status == "passed" else ("bg-red-500" if t.status == "stalled" else "bg-muted"))}></span>
            }}
        </div>
        <span className="text-xs text-muted-foreground tabular-nums"><span className="font-semibold text-foreground">{str(done) + "/" + str(total)}</span>{" tasks · " + str(round(done * 100 / total)) + "%"}</span>
    </div>
}
