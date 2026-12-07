"""The task drawer: one task's goal, neighbours, attempts (each a lit line of stages), why it stopped, its proof and the files it changed. It slides in from the right and leaves the page beside it usable."""
import from ..projects.model { TaskRow, TaskView, Attempt, Phase, UnitProof, ActionProof, ActionStep, TaskFile, ImplRef, FailCount, DiffLine }
import from .bits { StatusPill, joined }
import from .FilesTab { CodeLine }

"""A small section heading with an optional count."""
def:pub DrawerHeading(text: str, count: int = -1) -> JsxElement {
    <h3 className="flex items-baseline gap-2 text-[11px] font-semibold uppercase tracking-wider text-muted-foreground">
        {text}
        {if count >= 0 { <span className="font-mono normal-case tracking-normal">{str(count)}</span> }}
    </h3>
}

"""Classes for a stage dot: green once done, red where it failed, dashed when the task does not need it, grey otherwise."""
def stage_dot(state: str) -> str {
    if state == "done" { return "bg-emerald-500 border-emerald-500 ring-[3px] ring-emerald-100"; }
    if state == "failed" { return "bg-red-500 border-red-500 ring-[3px] ring-red-100"; }
    if state == "skip" { return "bg-card border-border border-dashed"; }
    return "bg-card border-muted-foreground/30";
}

"""How many leading stages are done or not needed (the green line runs to the last of them)."""
def lit_through(stages: list[Phase]) -> int {
    last = -1;
    for (i, s) in enumerate(stages) {
        if s.state != "done" and s.state != "skip" { break; }
        last = i;
    }
    return last;
}

"""One stage of an attempt's line."""
def:pub StageCell(stage: Phase, index: int, count: int, lit: int) -> JsxElement {
    left = "bg-transparent" if index == 0 else ("bg-emerald-500" if index <= lit else "bg-border");
    right = "bg-transparent" if index == count - 1 else ("bg-emerald-500" if index < lit else "bg-border");
    name_tone = "text-foreground" if stage.state == "done" else ("font-semibold text-red-600" if stage.state == "failed" else "text-muted-foreground");
    <div className="grid justify-items-center gap-1" title={stage.name + ": " + stage.state}>
        <div className="flex h-4 w-full items-center">
            <div className={"h-0.5 flex-1 " + left}></div>
            <div className={"h-3 w-3 shrink-0 rounded-full border-2 " + stage_dot(stage.state)}></div>
            <div className={"h-0.5 flex-1 " + right}></div>
        </div>
        <span className={"whitespace-nowrap text-[11px] " + name_tone}>{stage.name}</span>
    </div>
}

"""One attempt: its outcome, its numbers and its line of stages."""
def:pub AttemptCard(a: Attempt, onSession: Callable[[str], None]) -> JsxElement {
    def open_it(e: MouseEvent) { onSession(a.session); }
    lit = lit_through(a.stages);
    <div className="grid gap-2 rounded-lg border p-3">
        <div className="flex flex-wrap items-center gap-2 text-sm">
            <span className="font-mono font-bold">{a.session}</span>
            <StatusPill status={a.outcome.split(":")[0]} />
            {if ":" in a.outcome { <span className="font-mono text-xs text-muted-foreground">{a.outcome}</span> }}
            <span className="text-xs text-muted-foreground">
                {str(a.turns) + " turns · " + str(a.failures) + " failed checks · " + str(a.minutes) + " min" + (" · teacher took over " + str(a.takeovers) + "×" if a.takeovers > 0 else "")}
            </span>
            <span className="flex-1"></span>
            <button type="button" onClick={open_it} className="text-xs text-blue-600 hover:underline">Open session →</button>
        </div>
        <div className="grid grid-cols-5">
            {for (i, s) in enumerate(a.stages) { <StageCell key={s.name} stage={s} index={i} count={len(a.stages)} lit={lit} /> }}
        </div>
    </div>
}

"""A task id with its title and status dot; pressing it shows that task."""
def:pub TaskLink(task: TaskRow, onGo: Callable[[str], None]) -> JsxElement {
    def go(e: MouseEvent) { onGo(task.id); }
    dot = "bg-emerald-500" if task.status == "passed" else ("bg-red-500" if task.status == "stalled" else "bg-muted-foreground/30");
    <button type="button" onClick={go} className="inline-flex items-center gap-1.5 rounded-md border bg-card px-2 py-0.5 text-xs hover:border-muted-foreground">
        <span className={"h-1.5 w-1.5 rounded-full " + dot}></span>
        <span className="font-mono font-semibold">{task.id}</span>
        <span>{task.title}</span>
    </button>
}

"""A name the task implements; pressing it opens its file."""
def:pub ImplLink(item: ImplRef, onFile: Callable[[str], None]) -> JsxElement {
    def go(e: MouseEvent) { if item.path { onFile(item.path); } }
    <button type="button" onClick={go} title={"Open " + item.path if item.path else "Not written yet"}
        className="inline-flex items-center gap-1.5 rounded-md border bg-card px-2 py-0.5 text-xs hover:border-muted-foreground">
        <span className="font-mono font-semibold">{item.name}</span>
        <span className="font-mono text-[11px] text-muted-foreground">{item.path if item.path else "not written"}</span>
    </button>
}

"""A check mark, cross or empty circle for a result."""
def:pub ResultMark(state: str) -> JsxElement {
    good = state in ["passed", "ok"];
    bad = state == "failed";
    <span className={"grid h-4 w-4 shrink-0 place-items-center rounded-full text-[10px] font-bold text-white " + ("bg-emerald-500" if good else ("bg-red-500" if bad else "bg-muted-foreground/25"))}>
        {"✓" if good else ("✕" if bad else "")}
    </span>
}

"""A unit test; its source opens on demand."""
def:pub UnitItem(t: UnitProof, first: bool) -> JsxElement {
    <details open={first} className="border-b last:border-0">
        <summary className="flex cursor-pointer items-center gap-2 px-3 py-1.5 text-sm hover:bg-muted/50">
            <ResultMark state={t.status} />
            <span className="min-w-0 flex-1">{t.name}</span>
            <span className="text-xs text-muted-foreground">{t.status}</span>
        </summary>
        <pre className="overflow-x-auto bg-muted/50 px-3 py-2 font-mono text-xs leading-5">{t.source if t.source else "(source not found in the project's test files)"}</pre>
    </details>
}

"""One step of a browser action."""
def:pub StepRow(s: ActionStep) -> JsxElement {
    tone = "text-red-600 font-medium" if s.state == "failed" else ("text-muted-foreground opacity-70" if s.state == "notrun" else "");
    <li className="grid grid-cols-[16px_84px_minmax(0,1fr)] items-center gap-2 font-mono text-xs">
        <ResultMark state={s.state} />
        <span className={tone}>{s.verb}</span>
        <span className={"break-words " + tone}>{s.value}</span>
        {if s.message { <span className="col-start-3 font-sans text-xs text-red-600">{s.message}</span> }}
    </li>
}

"""A browser action: its steps colored by its last run, and the page at a failure."""
def:pub ActionItem(a: ActionProof, first: bool) -> JsxElement {
    <details open={first} className="border-b last:border-0">
        <summary className="flex cursor-pointer items-center gap-2 px-3 py-1.5 text-sm hover:bg-muted/50">
            <ResultMark state={a.status} />
            <span className="min-w-0 flex-1">{a.name}<span className="font-mono text-xs text-muted-foreground">{" · " + str(len(a.steps)) + " steps" + (" · not run yet" if a.status == "unknown" else "")}</span></span>
        </summary>
        <ol className="grid gap-0.5 bg-muted/50 px-3 py-2">
            {for (i, s) in enumerate(a.steps) { <StepRow key={str(i)} s={s} /> }}
        </ol>
        {if a.page {
            <details className="px-3 pb-2">
                <summary className="cursor-pointer py-1 text-xs text-muted-foreground">Page at failure (accessibility tree)</summary>
                <pre className="max-h-48 overflow-auto rounded border border-dashed p-2 font-mono text-[11px] leading-4">{a.page}</pre>
            </details>
        }}
    </details>
}

"""A file the task changed, with what it changed."""
def:pub FileBlock(f: TaskFile, onFile: Callable[[str], None]) -> JsxElement {
    def go(e: MouseEvent) { onFile(f.path); }
    <div className="border-b last:border-0">
        <div className="flex items-center gap-3 px-3 py-1.5 text-sm">
            <span className="min-w-0 flex-1 font-mono">{f.path}</span>
            <span className="font-mono text-xs text-muted-foreground">{str(f.edits) + " write/edit"}</span>
            <button type="button" onClick={go} className="text-xs text-blue-600 hover:underline">Open in Files →</button>
        </div>
        {if len(f.lines) > 0 {
            <div className="max-h-80 overflow-auto border-t bg-muted/30 py-1 font-mono text-xs leading-5">
                {for (i, ln) in enumerate(f.lines) { <CodeLine key={str(i)} ln={ln} /> }}
            </div>
        }}
    </div>
}

"""A failure message and how often it came back."""
def:pub FailLine(f: FailCount) -> JsxElement {
    <li className="grid grid-cols-[36px_minmax(0,1fr)] gap-2 text-xs">
        <span className="text-right font-mono font-semibold text-red-700">{"×" + str(f.count)}</span>
        <span className="break-words font-mono">{f.text}</span>
    </li>
}

"""The drawer's body for a task whose details have arrived."""
def:pub TaskDetail(view: TaskView, tasks: list[TaskRow], onGo: Callable[[str], None], onSession: Callable[[str], None], onFile: Callable[[str], None]) -> JsxElement {
    t = view.task;
    after: list[TaskRow] = [];
    unblocks: list[TaskRow] = [];
    for x in tasks {
        if x.id in t.depends_on { after = after + [x]; }
        if x.id in view.unblocks { unblocks = unblocks + [x]; }
    }
    <div className="grid content-start gap-5">
        <section className="grid gap-2">
            <DrawerHeading text="Goal" />
            <p className="max-w-prose text-sm">{t.goal}</p>
            <div className="grid grid-cols-[max-content_minmax(0,1fr)] items-center gap-x-3 gap-y-1.5 text-sm">
                <span className="text-xs text-muted-foreground">After</span>
                <div className="flex flex-wrap gap-1.5">
                    {for x in after { <TaskLink key={x.id} task={x} onGo={onGo} /> }}
                    {if len(after) == 0 { <span className="text-xs text-muted-foreground">nothing, it can start first</span> }}
                </div>
                <span className="text-xs text-muted-foreground">Unblocks</span>
                <div className="flex flex-wrap gap-1.5">
                    {for x in unblocks { <TaskLink key={x.id} task={x} onGo={onGo} /> }}
                    {if len(unblocks) == 0 { <span className="text-xs text-muted-foreground">nothing waits on it</span> }}
                </div>
                <span className="text-xs text-muted-foreground">Implements</span>
                <div className="flex flex-wrap gap-1.5">
                    {for x in view.implements { <ImplLink key={x.name} item={x} onFile={onFile} /> }}
                </div>
            </div>
        </section>

        <section className="grid gap-2">
            <DrawerHeading text="Attempts" count={len(view.attempts)} />
            {for a in view.attempts { <AttemptCard key={a.session} a={a} onSession={onSession} /> }}
            {if len(view.attempts) == 0 {
                <p className="rounded-lg border border-dashed px-3 py-2 text-sm text-muted-foreground">
                    {"Not started." + (" It waits for " + joined(t.depends_on, ", ") + "." if len(t.depends_on) > 0 else "")}
                </p>
            }}
        </section>

        {if t.status == "stalled" or (len(view.fails) > 0 and t.status != "passed") {
            <section className="grid gap-2">
                <DrawerHeading text="Why it stopped" />
                <div className="grid gap-1.5 rounded-lg border border-red-200 bg-red-50 px-3 py-2">
                    {if t.note { <div className="text-sm font-semibold text-red-700">{t.note}</div> }}
                    <ul className="grid gap-1">{for (i, f) in enumerate(view.fails) { <FailLine key={str(i)} f={f} /> }}</ul>
                </div>
            </section>
        }}

        <section className="grid gap-2">
            <DrawerHeading text="Proof · unit tests" count={len(view.unit)} />
            {if len(view.unit) > 0 {
                <div className="overflow-hidden rounded-lg border">{for (i, u) in enumerate(view.unit) { <UnitItem key={u.name} t={u} first={i == 0} /> }}</div>
            } else {
                <p className="rounded-lg border border-dashed px-3 py-2 text-sm text-muted-foreground">
                    {"No unit tests of its own. The browser actions below prove it." if len(view.actions) > 0 else "No unit tests listed for this task."}
                </p>
            }}
        </section>

        <section className="grid gap-2">
            <DrawerHeading text="Proof · browser actions" count={len(view.actions)} />
            {if len(view.actions) > 0 {
                <div className="overflow-hidden rounded-lg border">{for (i, a) in enumerate(view.actions) { <ActionItem key={a.name} a={a} first={i == 0} /> }}</div>
            } else {
                <p className="rounded-lg border border-dashed px-3 py-2 text-sm text-muted-foreground">No browser actions for this task.</p>
            }}
        </section>

        <section className="grid gap-2">
            <DrawerHeading text="Files changed" count={len(view.files)} />
            {if len(view.files) > 0 {
                <div className="overflow-hidden rounded-lg border">{for f in view.files { <FileBlock key={f.path} f={f} onFile={onFile} /> }}</div>
            } else {
                <p className="rounded-lg border border-dashed px-3 py-2 text-sm text-muted-foreground">No file changed yet.</p>
            }}
        </section>
    </div>
}

"""The drawer itself: header with previous, next and close, and the task's details below."""
def:pub TaskDrawer(taskId: str, view: TaskView | None, tasks: list[TaskRow], onGo: Callable[[str], None], onClose: Callable[[], None],
                   onSession: Callable[[str], None], onFile: Callable[[str], None]) -> JsxElement {
    idx = -1;
    for (i, x) in enumerate(tasks) { if x.id == taskId { idx = i; } }
    row: TaskRow | None = tasks[idx] if idx >= 0 else None;
    def prev(e: MouseEvent) { if idx > 0 { onGo(tasks[idx - 1].id); } }
    def next(e: MouseEvent) { if idx >= 0 and idx < len(tasks) - 1 { onGo(tasks[idx + 1].id); } }
    def shut(e: MouseEvent) { onClose(); }
    shown = view if view is not None and view.task.id == taskId else None;
    <aside aria-label="Task detail"
        className="fixed inset-y-0 right-0 z-30 grid w-full grid-rows-[auto_minmax(0,1fr)] border-l bg-card shadow-2xl sm:w-[600px]">
        <header className="grid gap-1 border-b px-4 py-3">
            <div className="flex items-center gap-2">
                <span className="font-mono text-base font-bold">{taskId}</span>
                <h2 className="min-w-0 truncate text-base font-semibold">{row.title if row is not None else ""}</h2>
                {if row is not None { <StatusPill status={row.status} /> }}
                <span className="flex-1"></span>
                <button type="button" onClick={prev} disabled={idx <= 0} title="Previous task (k)" className="grid h-8 w-8 place-items-center rounded-md border hover:bg-muted disabled:opacity-40">‹</button>
                <button type="button" onClick={next} disabled={idx < 0 or idx >= len(tasks) - 1} title="Next task (j)" className="grid h-8 w-8 place-items-center rounded-md border hover:bg-muted disabled:opacity-40">›</button>
                <button type="button" onClick={shut} title="Close (Esc)" className="grid h-8 w-8 place-items-center rounded-md border hover:bg-muted">✕</button>
            </div>
        </header>
        <div className="overflow-y-auto px-4 pb-10 pt-4">
            {if shown is not None { <TaskDetail view={shown} tasks={tasks} onGo={onGo} onSession={onSession} onFile={onFile} /> }
             elif row is None { <p className="text-sm text-muted-foreground">{"This run has no task " + taskId + "."}</p> }
             else { <p className="text-sm text-muted-foreground">Reading the task…</p> }}
        </div>
    </aside>
}
