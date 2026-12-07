"""The spec editor: a project's requirement or a change request in its fixed form (title, goal, browser checks, retired checks).
The user's own specs can be edited here or through the assistant; benchmark specs are shown read-only."""
import from ..projects.model { SpecDraft, ActionDraft, StepDraft }
import from .bits { joined }

glob VERBS: list[tuple[str, str]] = [
    ("open", "open page"), ("click", "click"), ("fill", "type into"), ("press", "press key"), ("wait", "wait (s)"),
    ("expect", "expect text"), ("expect_not", "expect no text"), ("expect_url", "expect address"), ("reload", "reload page")
];

"""A copy of a spec, so edits do not touch the one the page read until they are saved."""
def copy_spec(d: SpecDraft) -> SpecDraft {
    return SpecDraft(id=d.id, kind=d.kind, title=d.title, goal=d.goal, level=d.level, base=d.base,
                     actions=[ActionDraft(name=a.name, steps=[StepDraft(verb=s.verb, target=s.target, value=s.value) for s in a.steps]) for a in d.actions],
                     retire=[r for r in d.retire], base_actions=d.base_actions, editable=d.editable, path=d.path, problems=d.problems, updated=d.updated);
}

"""A step as one line of text, for the read-only view."""
def:pub step_text(s: StepDraft) -> str {
    if s.verb == "fill" { return "fill " + s.target + " | " + s.value; }
    if s.verb == "reload" { return "reload"; }
    return s.verb + " " + s.target;
}

"""One editable step."""
def:pub StepRow(step: StepDraft, index: int, editable: bool, onChange: Callable[[], None], onRemove: Callable[[int], None]) -> JsxElement {
    def set_verb(e: ChangeEvent) { step.verb = str(e.target.value); onChange(); }
    def set_target(e: ChangeEvent) { step.target = str(e.target.value); onChange(); }
    def set_value(e: ChangeEvent) { step.value = str(e.target.value); onChange(); }
    def remove(e: MouseEvent) { onRemove(index); }
    if not editable {
        return <li className="font-mono text-xs">{step_text(step)}</li>;
    }
    <li className="grid grid-cols-[110px_minmax(0,1fr)_minmax(0,1fr)_28px] items-center gap-1.5">
        <select value={step.verb} onChange={set_verb} aria-label="Step" className="rounded border bg-background px-1 py-1 text-xs">
            {for (v, label) in VERBS { <option key={v} value={v}>{label}</option> }}
        </select>
        {if step.verb == "reload" { <span></span> } else {
            <input value={step.target} onChange={set_target} aria-label="Label or path"
                placeholder={"/" if step.verb == "open" else ("seconds" if step.verb == "wait" else ("Enter" if step.verb == "press" else "label or text"))}
                className="min-w-0 rounded border bg-background px-1.5 py-1 font-mono text-xs" />
        }}
        {if step.verb == "fill" {
            <input value={step.value} onChange={set_value} aria-label="Text to type" placeholder="text to type" className="min-w-0 rounded border bg-background px-1.5 py-1 font-mono text-xs" />
        } else { <span></span> }}
        <button type="button" onClick={remove} title="Remove step" className="grid h-6 w-6 place-items-center rounded text-muted-foreground hover:bg-muted hover:text-red-700">✕</button>
    </li>
}

"""One browser check with its steps."""
def:pub ActionCard(action: ActionDraft, index: int, editable: bool, retired: bool, onChange: Callable[[], None], onRemove: Callable[[int], None]) -> JsxElement {
    def set_name(e: ChangeEvent) { action.name = str(e.target.value); onChange(); }
    def add_step(e: MouseEvent) {
        action.steps.append(StepDraft(verb=("open" if len(action.steps) == 0 else "expect"), target=("/" if len(action.steps) == 0 else "")));
        onChange();
    }
    def drop_step(i: int) { action.steps.pop(i); onChange(); }
    def remove(e: MouseEvent) { onRemove(index); }
    <div className={"grid gap-2 rounded-md border p-3 " + ("opacity-50" if retired else "")}>
        <div className="flex items-center gap-2">
            <span className="font-mono text-xs text-muted-foreground">{str(index + 1) + "."}</span>
            {if editable {
                <input value={action.name} onChange={set_name} aria-label="Check name" placeholder="name of this check"
                    className="min-w-0 flex-1 rounded border bg-background px-1.5 py-1 text-sm font-semibold" />
            } else { <span className="flex-1 text-sm font-semibold">{action.name}</span> }}
            {if editable { <button type="button" onClick={remove} className="rounded border px-2 py-0.5 text-xs text-red-700 hover:bg-red-50">Remove check</button> }}
        </div>
        <ol className="grid gap-1 pl-5">
            {for (i, s) in enumerate(action.steps) { <StepRow key={str(i)} step={s} index={i} editable={editable} onChange={onChange} onRemove={drop_step} /> }}
        </ol>
        {if editable { <div><button type="button" onClick={add_step} className="rounded border px-2 py-0.5 text-xs hover:bg-muted">+ Step</button></div> }}
    </div>
}

"""An old check of the base project, with a box to retire it in a change request."""
def:pub RetireBox(name: str, checked: bool, editable: bool, onToggle: Callable[[str], None]) -> JsxElement {
    def toggle(e: ChangeEvent) { onToggle(name); }
    <label className="flex items-center gap-2 text-sm">
        <input type="checkbox" checked={checked} disabled={not editable} onChange={toggle} />
        <span className={"line-through text-muted-foreground" if checked else ""}>{name}</span>
    </label>
}

"""The editor. `onSave` gets the edited copy; the page saves it and passes the stored spec back in."""
def:pub SpecEditor(spec: SpecDraft, onSave: Callable[[SpecDraft], None], saving: bool = False) -> JsxElement {
    has draft: SpecDraft | None = None,
        seen: float = -1.0,
        dirty: bool = False,
        rev: int = 0;

    # Take the stored spec when it changes (a save, or the assistant), unless there are unsaved edits.
    if (draft is None or spec.updated != seen or draft.id != spec.id) and not (dirty and draft is not None and draft.id == spec.id) {
        draft = copy_spec(spec);
        seen = spec.updated;
        dirty = False;
    }
    d: SpecDraft = draft if draft is not None else spec;
    editable = spec.editable;

    def changed() { dirty = True; rev = rev + 1; }
    def set_title(e: ChangeEvent) { d.title = str(e.target.value); changed(); }
    def set_goal(e: ChangeEvent) { d.goal = str(e.target.value); changed(); }
    def set_level(e: ChangeEvent) { d.level = int(e.target.value); changed(); }
    def add_action(e: MouseEvent) {
        d.actions.append(ActionDraft(name="", steps=[StepDraft(verb="open", target="/")]));
        changed();
    }
    def drop_action(i: int) { d.actions.pop(i); changed(); }
    def toggle_retire(name: str) {
        if name in d.retire { d.retire = [r for r in d.retire if r != name]; } else { d.retire = d.retire + [name]; }
        changed();
    }
    def save(e: MouseEvent) { dirty = False; onSave(d); }
    def discard(e: MouseEvent) { draft = copy_spec(spec); dirty = False; }

    <div className="grid gap-4">
        {if not editable {
            <p className="rounded-md border bg-muted/40 px-3 py-2 text-xs text-muted-foreground">{"A benchmark spec (" + spec.path + "): shown here, changed only in the repository."}</p>
        }}
        <div className="grid gap-3 sm:grid-cols-[minmax(0,1fr)_200px]">
            <label className="grid min-w-0 gap-1 text-sm">
                <span className="text-xs text-muted-foreground">Title</span>
                <input value={d.title} onChange={set_title} disabled={not editable} className="rounded-md border bg-background px-2 py-1.5 text-sm disabled:opacity-80" />
            </label>
            {if d.kind == "base" {
                <label className="grid min-w-0 gap-1 text-sm">
                    <span className="text-xs text-muted-foreground">Level</span>
                    <select value={str(d.level)} onChange={set_level} disabled={not editable} className="w-full min-w-0 rounded-md border bg-background px-2 py-1.5 text-sm">
                        <option value="0">not set</option>
                        <option value="1">1 · one feature</option>
                        <option value="2">2 · create, list, delete</option>
                        <option value="3">3 · one page, shared state</option>
                        <option value="4">4 · linked data</option>
                        <option value="5">5 · several pages</option>
                        <option value="6">6 · login, data per user</option>
                    </select>
                </label>
            }}
        </div>
        <label className="grid gap-1 text-sm">
            <span className="text-xs text-muted-foreground">{"What changes (the coding model reads this)" if d.kind == "change" else "Requirement (the coding model reads this)"}</span>
            <textarea value={d.goal} onChange={set_goal} disabled={not editable} rows={7}
                placeholder={"Describe what the app does, with the exact labels of inputs and buttons and what is stored on the server." if d.kind == "base" else "Describe what changes, with exact new labels and stored fields."}
                className="rounded-md border bg-background px-2 py-1.5 text-sm leading-6 disabled:opacity-80" />
        </label>
        <div className="grid gap-2">
            <div className="flex items-baseline gap-2">
                <span className="text-sm font-semibold">{("New browser checks" if d.kind == "change" else "Browser checks") + " (" + str(len(d.actions)) + ")"}</span>
                <span className="text-xs text-muted-foreground">{"Run in order on one copy of the app; the server restarts before the last one." if d.kind == "base" else "Run after the old checks that are kept, on the same data."}</span>
            </div>
            {for (i, a) in enumerate(d.actions) { <ActionCard key={str(i) + "-" + str(rev)} action={a} index={i} editable={editable} retired={False} onChange={changed} onRemove={drop_action} /> }}
            {if len(d.actions) == 0 { <p className="text-sm text-muted-foreground">No checks yet. The assistant proposes them, or add one by hand.</p> }}
            {if editable { <div><button type="button" onClick={add_action} className="rounded-md border px-2 py-1 text-xs hover:bg-muted">+ Check</button></div> }}
        </div>
        {if d.kind == "change" and len(d.base_actions) > 0 {
            <div className="grid gap-1.5">
                <span className="text-sm font-semibold">Old checks no longer true after this change</span>
                <span className="text-xs text-muted-foreground">Ticked checks are retired; the others still run before the new ones.</span>
                {for n in d.base_actions { <RetireBox key={n} name={n} checked={n in d.retire} editable={editable} onToggle={toggle_retire} /> }}
            </div>
        }}
        {if len(spec.problems) > 0 and not dirty {
            <div className="grid gap-1 rounded-md border border-amber-200 bg-amber-50 px-3 py-2 text-sm text-amber-800">
                <span className="font-semibold">Before a run can start:</span>
                {for (i, p) in enumerate(spec.problems) { <span key={str(i)}>{"· " + p}</span> }}
            </div>
        }}
        {if editable {
            <div className="sticky bottom-0 flex items-center gap-2 border-t bg-card py-2">
                <button type="button" onClick={save} disabled={not dirty or saving} className="rounded-md bg-primary px-3 py-1.5 text-sm font-medium text-primary-foreground disabled:opacity-40">{"Saving…" if saving else "Save"}</button>
                {if dirty { <button type="button" onClick={discard} className="rounded-md border px-3 py-1.5 text-sm hover:bg-muted">Discard edits</button> }}
                <span className="text-xs text-muted-foreground">{"Unsaved edits" if dirty else ("Saved in " + spec.path)}</span>
            </div>
        }}
    </div>
}
