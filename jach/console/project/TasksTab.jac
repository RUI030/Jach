"""The Tasks tab: one card per task with its goal, what it implements, its proof, and a button per attempt."""
import from ..projects.model { TaskRow, SessionRow }
import from .bits { StatusPill, Tag }
import from .ArchitectureTab { task_tone }

"""A button for one session of a task, opening it in the Sessions tab."""
def:pub AttemptButton(s: SessionRow, onOpen: Callable[[str], None]) -> JsxElement {
    def handle(e: MouseEvent) { onOpen(s.id); }
    <button type="button" onClick={handle} className="inline-flex items-center gap-2 rounded-md border px-2 py-1 text-xs hover:bg-muted">
        <span className="font-mono font-semibold">{s.id}</span>
        <StatusPill status={s.outcome} />
        <span className="font-mono text-muted-foreground">{str(s.turns) + "t/" + str(s.failures) + "f"}</span>
    </button>
}

"""A small heading inside a card."""
def:pub Label(text: str) -> JsxElement {
    <div className="text-[11px] font-medium uppercase tracking-wider text-muted-foreground">{text}</div>
}

"""One task card."""
def:pub TaskCard(t: TaskRow, sessions: list[SessionRow], onOpen: Callable[[str], None]) -> JsxElement {
    mine = [s for s in sessions if s.task == t.id];
    <div className={"grid content-start gap-2 rounded-lg border border-l-4 bg-card p-4 " + task_tone(t.id)}>
        <div className="flex flex-wrap items-center gap-2">
            <span className="font-mono font-bold">{t.id}</span>
            <span className="font-semibold">{t.title}</span>
            <span className="flex-1"></span>
            <StatusPill status={t.status} />
        </div>
        <p className="text-sm">{t.goal}</p>
        {if len(t.implements) > 0 {
            <Label text="Implements" />
            <div className="flex flex-wrap gap-1">{for n in t.implements { <Tag key={n} text={n} /> }}</div>
        }}
        {if len(t.depends_on) > 0 {
            <Label text="After" />
            <div className="flex flex-wrap gap-1">{for n in t.depends_on { <Tag key={n} text={n} /> }}</div>
        }}
        {if len(t.tests) > 0 {
            <Label text={"Proof · unit tests (" + str(len(t.tests)) + ")"} />
            <ul className="list-disc pl-5 text-xs">{for n in t.tests { <li key={n}>{n}</li> }}</ul>
        }}
        {if len(t.actions) > 0 {
            <Label text={"Proof · browser actions (" + str(len(t.actions)) + ")"} />
            <ul className="list-disc pl-5 text-xs">{for n in t.actions { <li key={n}>{n}</li> }}</ul>
        }}
        {if t.note { <p className="text-xs text-muted-foreground">{t.note}</p> }}
        <Label text={"Attempts · " + str(t.attempts)} />
        <div className="flex flex-wrap gap-1.5">
            {for s in mine { <AttemptButton key={s.id} s={s} onOpen={onOpen} /> }}
            {if len(mine) == 0 { <span className="text-xs text-muted-foreground">not started</span> }}
        </div>
    </div>
}

"""The Tasks tab."""
def:pub TasksTab(tasks: list[TaskRow], sessions: list[SessionRow], onOpen: Callable[[str], None]) -> JsxElement {
    <div className="grid gap-4 lg:grid-cols-2">
        {for t in tasks { <TaskCard key={t.id} t={t} sessions={sessions} onOpen={onOpen} /> }}
        {if len(tasks) == 0 { <p className="text-sm text-muted-foreground">This run has no task list yet.</p> }}
    </div>
}
