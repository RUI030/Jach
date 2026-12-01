"""The Tasks tab: one row per task with its status, goal and numbers; pressing a row opens the task drawer."""
import from ..projects.model { TaskRow, SessionRow }
import from .bits { StatusPill, joined }

"""What proves a task, in a few words."""
def proof_text(t: TaskRow) -> str {
    parts: list[str] = [];
    if len(t.tests) > 0 { parts = parts + [str(len(t.tests)) + " unit tests"]; }
    if len(t.actions) > 0 { parts = parts + [str(len(t.actions)) + " browser actions"]; }
    return joined(parts, " · ") if len(parts) > 0 else "no proof listed";
}

"""One task row."""
def:pub TaskRowItem(t: TaskRow, sessions: list[SessionRow], selected: bool, onOpen: Callable[[str], None]) -> JsxElement {
    def handle(e: MouseEvent) { onOpen(t.id); }
    turns = 0;
    for s in sessions { if s.task == t.id { turns = turns + s.turns; } }
    <button type="button" onClick={handle} aria-current={selected}
        className={"grid w-full grid-cols-[52px_minmax(0,1fr)_auto] items-center gap-x-3 gap-y-0.5 rounded-lg border bg-card px-4 py-2.5 text-left hover:border-muted-foreground " + ("border-primary ring-1 ring-primary" if selected else "")}>
        <span className="font-mono font-bold">{t.id}</span>
        <span className="min-w-0 truncate font-semibold">{t.title}</span>
        <StatusPill status={t.status} />
        <span className="col-start-2 col-end-4 truncate text-sm text-muted-foreground">{t.goal}</span>
        <span className="col-start-2 col-end-4 flex flex-wrap gap-x-3 text-xs text-muted-foreground">
            <span>{str(t.attempts) + (" attempt" if t.attempts == 1 else " attempts")}</span>
            <span>{str(turns) + " turns"}</span>
            <span>{proof_text(t)}</span>
            {if len(t.depends_on) > 0 { <span>{"after " + joined(t.depends_on, ", ")}</span> }}
        </span>
    </button>
}

"""The Tasks tab."""
def:pub TasksTab(tasks: list[TaskRow], sessions: list[SessionRow], selected: str, onOpen: Callable[[str], None]) -> JsxElement {
    <div className="grid gap-2">
        {for t in tasks { <TaskRowItem key={t.id} t={t} sessions={sessions} selected={t.id == selected} onOpen={onOpen} /> }}
        {if len(tasks) == 0 { <p className="text-sm text-muted-foreground">This run has no task list yet.</p> }}
    </div>
}
