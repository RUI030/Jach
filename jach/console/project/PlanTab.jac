"""The Plan tab: the steps of the run in order (PLAN, TESTS, each task, E2E) with what each one delivers, and how the plan was written."""
import from ..projects.model { RunDetail, TaskRow, SessionRow }
import from .bits { Panel, StatusPill, Tag, joined }
import from .ArchitectureTab { task_tone }

"""One step of the plan as a card."""
def:pub PlanStep(title: str, subtitle: str, status: str, tone: str, lines: list[str]) -> JsxElement {
    <div className={"min-w-[190px] rounded-lg border-2 bg-card p-3 " + tone}>
        <div className="flex items-center gap-2">
            <span className="font-mono text-sm font-bold">{title}</span>
            <span className="flex-1"></span>
            <StatusPill status={status} />
        </div>
        <div className="mt-1 text-sm">{subtitle}</div>
        {for ln in lines { <div key={ln} className="mt-1 break-words font-mono text-[11px] text-muted-foreground">{ln}</div> }}
    </div>
}

"""An arrow between steps."""
def:pub Arrow() -> JsxElement {
    <div className="grid shrink-0 place-items-center px-1 text-muted-foreground">→</div>
}

"""The status of a step from its last session, or pending."""
def step_status(sessions: list[SessionRow], key: str) -> str {
    st = "pending";
    for s in sessions { if s.id == key or s.id.startswith(key + "-") { st = s.outcome; } }
    return st;
}

"""The Plan tab."""
def:pub PlanTab(detail: RunDetail) -> JsxElement {
    s = detail.summary;
    plan_turns = 0;
    tests_turns = 0;
    for x in s.sessions {
        if x.id == "PLAN" { plan_turns = x.turns; }
        if x.id == "TESTS" { tests_turns = x.turns; }
    }
    n_tests = 0;
    for t in s.tasks { n_tests = n_tests + len(t.tests); }
    <div className="grid gap-4">
        <Panel title="Plan">
            <div className="overflow-x-auto">
                <div className="flex min-w-max items-stretch gap-1 pb-1">
                    <PlanStep title="PLAN" subtitle={str(len(s.tasks)) + " tasks"} status={step_status(s.sessions, "PLAN")} tone="border-border" lines={[str(plan_turns) + " turns"]} />
                    <Arrow />
                    <PlanStep title="TESTS" subtitle={str(n_tests) + " unit tests"} status={step_status(s.sessions, "TESTS")} tone="border-border" lines={[str(tests_turns) + " turns"]} />
                    {for t in s.tasks {
                        <div key={t.id} className="flex items-stretch gap-1">
                            <Arrow />
                            <PlanStep title={t.id} subtitle={t.title} status={t.status} tone={task_tone(t.id)}
                                lines={[("after " + joined(t.depends_on, ", ")) if len(t.depends_on) > 0 else "no prerequisite",
                                        "implements " + (joined(t.implements, ", ") if len(t.implements) > 0 else "—"),
                                        "attempts " + str(t.attempts)]} />
                        </div>
                    }}
                    <Arrow />
                    <PlanStep title="E2E" subtitle={"tests " + (s.tests if s.tests else "—")} status={"passed" if s.outcome == "passed" else ("failed" if s.outcome == "failed" else "pending")} tone="border-border" lines={[s.where]} />
                </div>
            </div>
        </Panel>
        <div className="grid gap-4 lg:grid-cols-2">
            <Panel title="What each task proves">
                <div className="grid gap-3">
                    {for t in s.tasks {
                        <div key={t.id} className={"border-l-4 pl-3 " + task_tone(t.id)}>
                            <div className="text-sm font-semibold">{t.id + " " + t.title}</div>
                            <div className="text-xs text-muted-foreground">{str(len(t.tests)) + " unit tests · " + str(len(t.actions)) + " browser actions"}</div>
                        </div>
                    }}
                    {if len(s.tasks) == 0 { <p className="text-sm text-muted-foreground">No plan yet.</p> }}
                </div>
            </Panel>
            <Panel title="How the plan was written">
                <div className="grid gap-1">
                    {for line in detail.plan_turns {
                        <div key={line} className="flex gap-2 text-sm">
                            <Tag text={line.split("|")[0]} />
                            <span className="flex-1">{line.split("|")[1]}</span>
                            <StatusPill status={line.split("|")[2]} />
                        </div>
                    }}
                    {if len(detail.plan_turns) == 0 { <p className="text-sm text-muted-foreground">No plan step in this run.</p> }}
                </div>
            </Panel>
        </div>
    </div>
}
