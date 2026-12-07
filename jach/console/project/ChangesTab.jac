"""The Requirement and Changes tabs: the project's spec, and its change requests, each in the spec editor.
A change request is a change to an app a run already built: what changes, new browser checks, and the old checks it retires."""
import from ..projects.model { SpecDraft, RunSummary }
import from .SpecEditor { SpecEditor }
import from .bits { StatusPill }

"""The Requirement tab."""
def:pub RequirementTab(spec: SpecDraft | None, saving: bool, onSave: Callable[[SpecDraft], None], onAsk: Callable[[str], None]) -> JsxElement {
    def ask(e: MouseEvent) { if spec is not None { onAsk(spec.id); } }
    if spec is None { return <p className="text-sm text-muted-foreground">Reading the requirement…</p>; }
    <div className="grid gap-3">
        <div className="flex flex-wrap items-center gap-2 rounded-lg border bg-card px-4 py-3">
            <p className="min-w-0 flex-1 text-sm text-muted-foreground">
                {"What the app must do, and the browser checks that prove it. Every run builds from this." if spec.editable else "What the app must do, and the browser checks that prove it."}
            </p>
            {if spec.editable { <button type="button" onClick={ask} className="rounded-md border px-3 py-1.5 text-sm hover:bg-muted">Write it with the assistant</button> }}
        </div>
        <div className="rounded-lg border bg-card p-4"><SpecEditor spec={spec} onSave={onSave} saving={saving} /></div>
    </div>
}

"""One change request in the list."""
def:pub ChangeItem(c: SpecDraft, selected: bool, onPick: Callable[[str], None]) -> JsxElement {
    def pick(e: MouseEvent) { onPick(c.id); }
    <button type="button" onClick={pick} aria-current={selected}
        className={"grid w-full gap-0.5 rounded-md border px-3 py-2 text-left hover:border-muted-foreground " + ("border-primary ring-1 ring-primary" if selected else "bg-card")}>
        <span className="flex items-center gap-2">
            <span className="min-w-0 flex-1 truncate text-sm font-semibold">{c.title if c.title else "(untitled change)"}</span>
            {if len(c.problems) > 0 { <StatusPill status="stopped" label="draft" /> } else { <StatusPill status="passed" label="ready" /> }}
        </span>
        <span className="truncate text-xs text-muted-foreground">{c.goal if c.goal else "Not written yet."}</span>
        <span className="text-xs text-muted-foreground">{str(len(c.actions)) + " new checks · " + str(len(c.retire)) + " retired" + ("" if c.editable else " · benchmark")}</span>
    </button>
}

"""The Changes tab."""
def:pub ChangesTab(changes: list[SpecDraft], selected: str, base: RunSummary | None, saving: bool,
                   onPick: Callable[[str], None], onNew: Callable[[], None], onSave: Callable[[SpecDraft], None],
                   onAsk: Callable[[str], None], onRun: Callable[[str], None], onDelete: Callable[[str], None]) -> JsxElement {
    shown: SpecDraft | None = None;
    for c in changes { if c.id == selected { shown = c; } }
    if shown is None and len(changes) > 0 { shown = changes[0]; }
    def new_one(e: MouseEvent) { onNew(); }
    def ask(e: MouseEvent) { if shown is not None { onAsk(shown.id); } }
    def run_it(e: MouseEvent) { if shown is not None { onRun(shown.id); } }
    def drop(e: MouseEvent) { if shown is not None and window.confirm("Delete this change request? Its file is removed.") { onDelete(shown.id); } }
    <div className="grid gap-3">
        <div className="flex flex-wrap items-center gap-2 rounded-lg border bg-card px-4 py-3">
            <p className="min-w-0 flex-1 text-sm text-muted-foreground">
                A change request changes an app a run already built: describe what changes, and the browser checks that prove it. Running it copies the built app and makes the change.
            </p>
            <button type="button" onClick={new_one} className="rounded-md bg-primary px-3 py-1.5 text-sm font-medium text-primary-foreground">New change request</button>
        </div>
        {if len(changes) == 0 {
            <p className="text-sm text-muted-foreground">No change requests yet. Press New change request and tell the assistant what should change.</p>
        } else {
            <div className="grid gap-3 lg:grid-cols-[280px_minmax(0,1fr)]">
                <div className="grid content-start gap-2">
                    {for c in changes { <ChangeItem key={c.id} c={c} selected={shown is not None and c.id == shown.id} onPick={onPick} /> }}
                </div>
                {if shown is not None {
                    <div className="grid content-start gap-3 rounded-lg border bg-card p-4">
                        <div className="flex flex-wrap items-center gap-2">
                            <span className="font-mono text-xs text-muted-foreground">{shown.id}</span>
                            <span className="flex-1"></span>
                            {if shown.editable { <button type="button" onClick={ask} className="rounded-md border px-3 py-1.5 text-sm hover:bg-muted">Edit with the assistant</button> }}
                            {if shown.editable { <button type="button" onClick={drop} className="rounded-md border px-3 py-1.5 text-sm text-red-700 hover:bg-red-50">Delete</button> }}
                            <button type="button" onClick={run_it} disabled={base is None or len(shown.problems) > 0}
                                title={("Needs a passed run of the project to change" if base is None else "")}
                                className="rounded-md bg-primary px-3 py-1.5 text-sm font-medium text-primary-foreground disabled:opacity-40">Run this change</button>
                        </div>
                        {if base is None { <p className="text-xs text-amber-700">A change runs on a finished app: this project has no passed run yet.</p> }
                         else { <p className="text-xs text-muted-foreground">{"Runs on the app of run " + base.run + " (the latest passed run)."}</p> }}
                        <SpecEditor spec={shown} onSave={onSave} saving={saving} />
                    </div>
                }}
            </div>
        }}
    </div>
}
