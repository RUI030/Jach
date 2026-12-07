"""The run panel: a drawer on the right that starts a new run, resumes a stopped one, or runs a change request,
with the model choice in plain words. It warns before a second run on a local model server that is already busy."""
import from "@jac/runtime" { Link }
import from ..projects.model { ProjectSummary, RunSummary, Launch, SpecDraft, SettingsView, ModelChoice }
import from ..projects.settings { get_settings }
import from ..projects.launch { start_run, resume_run, change_request }
import from ..projects.ModelPicker { ModelPicker }

"""Where the panel remembers its last choices in this browser."""
glob SETTINGS_KEY: str = "jach-console-run-settings";

"""What a mode does, in one sentence."""
def explain(mode: str, project: ProjectSummary, run: RunSummary | None, change: SpecDraft | None) -> str {
    if mode == "new" { return "Builds " + project.title + " from an empty app: the model plans tasks from the requirement, writes tests, writes the code, then the browser checks run."; }
    if mode == "resume" and run is not None { return "Continues run " + run.run + " where it stopped, with its project and task list."; }
    if mode == "change" and change is not None and run is not None {
        return "Copies the app that run " + run.run + " built and makes the change \"" + (change.title if change.title else change.id) + "\" on it; the old checks that are kept run first, then the new ones.";
    }
    return "";
}

"""The panel."""
def:pub RunPanel(mode: str, project: ProjectSummary, run: RunSummary | None, change: SpecDraft | None, problems: list[str], launches: list[Launch],
                 onClose: Callable[[], None], onLaunched: Callable[[str], None]) -> JsxElement {
    has settings: SettingsView | None = None,
        model: str = "",
        teacher: str = "",
        attempts: str = "2",
        plan: bool = True,
        tuned: bool = False,
        anyway: bool = False,
        advanced: bool = False,
        busy: bool = False,
        message: str = "";

    async can with entry {
        got = await get_settings(int(new(Date).getTime()));  # jac:ignore[W2001]
        settings = got;
        saved_model = "";
        try {
            saved = localStorage.getItem(SETTINGS_KEY);
            if saved {
                d = JSON.parse(saved);
                saved_model = str(d["model_server"] or "");
                teacher = str(d["teacher"] or "");
                attempts = str(d["attempts"] or "2");
            }
        } except Exception { }
        model = saved_model if saved_model else got.run_model;
        if not model {
            for c in got.choices { if not model and c.kind == "llama" and c.ready { model = c.spec; } }
        }
    }

    def set_model(v: str) { model = v; anyway = False; }
    def set_teacher(v: str) { teacher = v; }
    def set_attempts(e: ChangeEvent) { attempts = str(e.target.value); }
    def set_plan(e: ChangeEvent) { plan = bool(e.target.checked); }
    def set_tuned(e: ChangeEvent) { tuned = bool(e.target.checked); }
    def set_anyway(e: ChangeEvent) { anyway = bool(e.target.checked); }
    def toggle_adv(e: MouseEvent) { advanced = not advanced; }
    def shut(e: MouseEvent) { onClose(); }

    async def submit() -> None {
        busy = True;
        message = "";
        try { localStorage.setItem(SETTINGS_KEY, JSON.stringify({"model_server": model, "teacher": teacher, "attempts": attempts})); } except Exception { }
        n = int(attempts) if attempts else 0;
        launched: Launch | None = None;
        try {
            if mode == "new" { launched = await start_run(project.id, model, teacher, n, plan, tuned); }
            elif mode == "resume" and run is not None { launched = await resume_run(run.run, model, teacher, n, tuned); }
            elif mode == "change" and run is not None and change is not None { launched = await change_request(run.run, change.id, model, teacher, n, tuned); }
        } except Exception as err {
            message = "Could not start: " + str(err);
        }
        busy = False;
        if launched { onLaunched(launched.id); }
        elif not message { message = "The run was not started: check the spec's problems above and the chosen run."; }
    }
    def go(e: MouseEvent) { submit(); }

    choices: list[ModelChoice] = settings.choices if settings is not None else [];
    chosen: ModelChoice | None = None;
    for c in choices { if c.spec == model { chosen = c; } }
    is_local = model.startswith("http");
    busy_on = [l for l in launches if l.alive and ("JACH_MODEL_SERVER=" + model + " ") in (l.command + " ")];
    blocked = len(problems) > 0 and mode != "resume";
    need_confirm = is_local and len(busy_on) > 0 and not anyway;
    title = {"new": "New run", "resume": "Resume run", "change": "Run change request"};

    <aside aria-label="Run" className="fixed inset-y-0 right-0 z-30 grid w-full grid-cols-[minmax(0,1fr)] grid-rows-[auto_minmax(0,1fr)_auto] border-l bg-card shadow-2xl sm:w-[420px] xl:w-[480px]">
        <header className="flex items-center gap-2 border-b px-4 py-3">
            <h2 className="text-base font-semibold">{title[mode] if mode in title else "Run"}</h2>
            <span className="min-w-0 truncate text-sm text-muted-foreground">{project.title}</span>
            <span className="flex-1"></span>
            <button type="button" onClick={shut} title="Close" className="grid h-8 w-8 place-items-center rounded-md border hover:bg-muted">✕</button>
        </header>
        <div className="grid min-w-0 content-start gap-4 overflow-y-auto overflow-x-hidden px-4 py-4">
            <p className="text-sm leading-6">{explain(mode, project, run, change)}</p>
            {if blocked {
                <div className="grid gap-1 rounded-md border border-amber-200 bg-amber-50 px-3 py-2 text-sm text-amber-800">
                    <span className="font-semibold">{"The change request is not ready:" if mode == "change" else "The requirement is not ready:"}</span>
                    {for (i, p) in enumerate(problems) { <span key={str(i)}>{"· " + p}</span> }}
                </div>
            }}
            <ModelPicker label="Model that writes the code" value={model} choices={choices} onValue={set_model}
                hint={"Runs on this computer." if is_local else ("Calls " + chosen.label + "." if chosen is not None else "")} />
            {if is_local and chosen is None and model {
                <p className="text-xs text-amber-700">No llama-server answers at this address. <Link to="/models" className="text-blue-600 underline">Start one on the Models page</Link>.</p>
            }}
            {if is_local and len(busy_on) > 0 {
                <div className="grid gap-1.5 rounded-md border border-amber-200 bg-amber-50 px-3 py-2 text-sm text-amber-800">
                    <span>{"This model server is already serving a run (" + busy_on[0].id + "). A second run shares it: both get slower and each gets less context. Run one at a time, or start another server on the Models page."}</span>
                    <label className="flex items-center gap-2"><input type="checkbox" checked={anyway} onChange={set_anyway} /><span>Start anyway</span></label>
                </div>
            }}
            <label className="grid gap-1 text-sm">
                <span className="text-xs text-muted-foreground">Tries per task (when a task fails, it is started over this many times)</span>
                <input value={attempts} onChange={set_attempts} inputMode="numeric" className="w-24 rounded-md border bg-background px-2 py-1.5 font-mono text-sm" />
            </label>
            {if mode == "new" {
                <label className="flex items-center gap-2 text-sm"><input type="checkbox" checked={plan} onChange={set_plan} /><span>Plan tasks first (recommended)</span></label>
            }}
            <button type="button" onClick={toggle_adv} aria-expanded={advanced} className="justify-self-start text-sm text-blue-600 hover:underline">{("Hide" if advanced else "Show") + " advanced settings"}</button>
            {if advanced {
                <div className="grid gap-3 rounded-md border p-3">
                    <ModelPicker label="Helper model (writes the next replies when the main model gets stuck; JACH_TEACHER)" value={teacher} choices={choices} onValue={set_teacher} emptyLabel="None" />
                    <label className="flex items-center gap-2 text-sm"><input type="checkbox" checked={tuned} onChange={set_tuned} /><span>The model was trained on this Jac version (JACH_TUNED=1: no guide reading first)</span></label>
                </div>
            }}
            {if message { <p className="text-sm text-red-600">{message}</p> }}
        </div>
        <footer className="flex items-center gap-2 border-t p-3">
            <button type="button" onClick={go} disabled={busy or blocked or not model or need_confirm}
                className="rounded-md bg-primary px-3 py-1.5 text-sm font-medium text-primary-foreground disabled:opacity-40">{"Starting…" if busy else "Start"}</button>
            <button type="button" onClick={shut} className="rounded-md border px-3 py-1.5 text-sm hover:bg-muted">Cancel</button>
            <span className="text-xs text-muted-foreground">The run appears on this page within a few seconds.</span>
        </footer>
    </aside>
}
