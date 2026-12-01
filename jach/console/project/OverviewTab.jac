"""The Overview tab: the run's timeline, its numbers, the requirement and how it was run."""
import from ..projects.model { RunDetail, ProjectSummary, RunSummary }
import from .Timeline { BigTimeline }
import from .bits { Panel, StatusPill, when }

"""A number with its label."""
def:pub Figure(value: str, label: str) -> JsxElement {
    <div className="rounded-lg border bg-card px-4 py-3">
        <div className="text-2xl font-bold tabular-nums">{value}</div>
        <div className="text-xs text-muted-foreground">{label}</div>
    </div>
}

"""One label and value line."""
def:pub Fact(label: str, value: str) -> JsxElement {
    <div className="grid grid-cols-[110px_minmax(0,1fr)] gap-2 text-sm">
        <span className="text-muted-foreground">{label}</span>
        <span className="break-words font-mono text-xs leading-5">{value if value else "—"}</span>
    </div>
}

"""One earlier or later run of the same project, in the history list."""
def:pub HistoryRow(r: RunSummary) -> JsxElement {
    <div className="flex flex-wrap items-center gap-2 border-b py-1.5 text-sm last:border-0">
        <span className="font-mono text-xs">{r.run}</span>
        <StatusPill status={r.outcome} />
        {if r.is_change { <span className="text-xs text-muted-foreground">{"change: " + r.spec_title}</span> }}
        <span className="flex-1"></span>
        <span className="font-mono text-xs text-muted-foreground">{r.tests if r.tests else ""}</span>
        <span className="font-mono text-xs text-muted-foreground">{when(r.started)}</span>
    </div>
}

"""The Overview tab."""
def:pub OverviewTab(detail: RunDetail, project: ProjectSummary) -> JsxElement {
    s = detail.summary;
    turns = 0;
    fails = 0;
    teacher = 0;
    for x in s.sessions { turns = turns + x.turns; fails = fails + x.failures; teacher = teacher + x.teacher_replies; }
    minutes = round((s.ended - s.started) / 60);
    newest_first: list[RunSummary] = [];
    for r in project.runs { newest_first = [r] + newest_first; }
    <div className="grid gap-4">
        <Panel title="Progress" right={<span className="text-xs text-muted-foreground">{s.where}</span>}>
            <BigTimeline phases={s.phases} tasks={s.tasks} />
        </Panel>
        <div className="grid grid-cols-2 gap-3 md:grid-cols-5">
            <Figure value={str(len(s.tasks))} label="tasks" />
            <Figure value={str(len(s.sessions))} label="sessions" />
            <Figure value={str(turns)} label="model turns" />
            <Figure value={str(fails)} label="failed checks" />
            <Figure value={str(teacher)} label="teacher replies" />
        </div>
        <div className="grid gap-4 lg:grid-cols-[minmax(0,1.4fr)_minmax(0,1fr)]">
            <Panel title="Requirement">
                <p className="whitespace-pre-wrap text-sm leading-6">{detail.requirement}</p>
            </Panel>
            <Panel title="Run">
                <div className="grid gap-1.5">
                    <Fact label="run" value={s.run} />
                    <Fact label="spec" value={s.spec} />
                    <Fact label="started" value={when(s.started)} />
                    <Fact label="duration" value={str(minutes) + " min"} />
                    <Fact label="jac" value={detail.jac} />
                    <Fact label="model server" value={detail.model_server} />
                    <Fact label="limits" value={detail.limits} />
                    <Fact label="fold" value={detail.fold} />
                    <Fact label="settings" value={detail.settings} />
                    <Fact label="based on" value={s.base_run} />
                    <Fact label="events" value={str(s.events)} />
                </div>
            </Panel>
        </div>
        <Panel title={"Runs of this project (" + str(len(project.runs)) + ")"}>
            <div className="max-h-72 overflow-y-auto">
                {for r in newest_first { <HistoryRow key={r.run} r={r} /> }}
            </div>
        </Panel>
        {if detail.review {
            <Panel title="Review">
                <pre className="whitespace-pre-wrap font-mono text-xs leading-5">{detail.review}</pre>
            </Panel>
        }}
    </div>
}
