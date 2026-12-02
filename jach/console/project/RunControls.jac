"""The buttons that start a new run, resume the chosen run, start a change request, or stop a running launch, with the form for the run settings."""
import from "@jac/runtime" { Link }
import from ..projects.model { ProjectSummary, RunSummary, SpecRow, Launch, ModelServer }
import from ..projects.models { list_model_servers }
import from ..projects.launch { start_run, resume_run, change_request, stop_launch }

"""Where the settings form remembers its last values in this browser."""
glob SETTINGS_KEY: str = "jach-console-run-settings";

"""A labelled text field."""
def:pub Field(label: str, value: str, placeholder: str, onValue: Callable[[str], None]) -> JsxElement {
    def handle(e: ChangeEvent) { onValue(e.target.value); }
    <label className="grid gap-1 text-sm">
        <span className="text-xs text-muted-foreground">{label}</span>
        <input value={value} placeholder={placeholder} onChange={handle} className="rounded-md border bg-background px-2 py-1.5 font-mono text-sm" />
    </label>
}

"""A labelled checkbox."""
def:pub Check(label: str, checked: bool, onValue: Callable[[bool], None]) -> JsxElement {
    def handle(e: ChangeEvent) { onValue(bool(e.target.checked)); }
    <label className="flex items-center gap-2 text-sm">
        <input type="checkbox" checked={checked} onChange={handle} />
        <span>{label}</span>
    </label>
}

"""A button that names its action."""
def:pub ActionButton(label: str, value: str, primary: bool, disabled: bool, onPick: Callable[[str], None]) -> JsxElement {
    def handle(e: MouseEvent) { onPick(value); }
    <button type="button" onClick={handle} disabled={disabled}
        className={"rounded-md px-3 py-1.5 text-sm font-medium disabled:opacity-40 " + ("bg-primary text-primary-foreground" if primary else "border bg-card hover:bg-muted")}>
        {label}
    </button>
}

"""A ready model server offered for the model server field."""
def:pub ServerPick(s: ModelServer, onPick: Callable[[str], None]) -> JsxElement {
    def handle(e: MouseEvent) { onPick(s.url); }
    <button type="button" onClick={handle} className="rounded-md border px-2 py-0.5 font-mono text-xs hover:bg-muted">
        {"Use " + s.url + (" (" + s.alias + ")" if s.alias else "")}
    </button>
}

"""Under the model server field: whether a llama-server answers at the address, and the ready ones to pick from."""
def:pub ServerHint(current: str, servers: list[ModelServer], onPick: Callable[[str], None]) -> JsxElement {
    ready = [s for s in servers if s.state == "ready"];
    loading = [s for s in servers if s.state == "loading"];
    addr = current if current else "http://127.0.0.1:8791";
    ok = False;
    for s in ready { if s.url == addr.rstrip("/") { ok = True; } }
    if ok { return <p className="text-xs text-emerald-700">{"A llama-server is ready at " + addr + "."}</p>; }
    <div className="grid gap-1.5">
        <p className="text-xs text-amber-700">
            {("No ready llama-server answers at " + addr + "." if len(ready) > 0 or len(loading) > 0 else "No llama-server is running, so the run would fail at its first model call. ")}
            {if len(loading) > 0 { <span>{" " + str(len(loading)) + " still loading."}</span> }}
            {if len(ready) == 0 { <span>{" "}<Link to="/models" className="text-blue-600 underline">Start one on the Models page</Link>.</span> }}
        </p>
        {if len(ready) > 0 { <div className="flex flex-wrap gap-1.5">{for s in ready { <ServerPick key={s.id} s={s} onPick={onPick} /> }}</div> }}
    </div>
}

"""The run buttons and the settings form."""
def:pub RunControls(project: ProjectSummary, run: RunSummary | None, specs: list[SpecRow], launches: list[Launch], onLaunched: Callable[[str], None]) -> JsxElement {
    has mode: str = "",
        model_server: str = "",
        teacher: str = "",
        attempts: str = "2",
        plan: bool = True,
        tuned: bool = False,
        change_spec: str = "",
        busy: bool = False,
        message: str = "",
        servers: list[ModelServer] = [];

    can with entry {
        try {
            saved = localStorage.getItem(SETTINGS_KEY);
            if saved {
                d = JSON.parse(saved);
                model_server = str(d["model_server"] or "");
                teacher = str(d["teacher"] or "");
                attempts = str(d["attempts"] or "2");
            }
        } except Exception { }
    }

    changes = [s for s in specs if s.kind == "change" and s.base == project.id];
    running: Launch | None = None;
    for l in launches { if l.alive and run is not None and l.run == run.run { running = l; } }
    can_resume = run is not None and run.outcome in ["stopped", "failed"] and running is None;
    can_change = run is not None and run.outcome == "passed" and len(changes) > 0;

    async def load_servers() -> None {
        got = await list_model_servers(int(new(Date).getTime()));  # jac:ignore[W2001]
        servers = got;
        if not model_server {
            for s in got { if not model_server and s.state == "ready" { model_server = s.url; } }
        }
    }

    def pick_mode(v: str) {
        if mode != v { load_servers(); }
        mode = "" if mode == v else v;
        message = "";
        if v == "change" and not change_spec and len(changes) > 0 { change_spec = changes[0].id; }
    }
    def set_server(v: str) { model_server = v; }
    def set_teacher(v: str) { teacher = v; }
    def set_attempts(v: str) { attempts = v; }
    def set_plan(v: bool) { plan = v; }
    def set_tuned(v: bool) { tuned = v; }
    def pick_change(e: ChangeEvent) { change_spec = e.target.value; }
    def cancel(e: MouseEvent) { mode = ""; }

    async def submit() -> None {
        busy = True;
        message = "";
        try {
            localStorage.setItem(SETTINGS_KEY, JSON.stringify({"model_server": model_server, "teacher": teacher, "attempts": attempts}));
        } except Exception { }
        n = int(attempts) if attempts else 0;
        launched: Launch | None = None;
        try {
            if mode == "new" { launched = await start_run(project.id, model_server, teacher, n, plan, tuned); }
            elif mode == "resume" and run is not None { launched = await resume_run(run.run, model_server, teacher, n, tuned); }
            elif mode == "change" and run is not None { launched = await change_request(run.run, change_spec, model_server, teacher, n, tuned); }
        } except Exception as err {
            message = "Could not start: " + str(err);
        }
        busy = False;
        if launched {
            mode = "";
            onLaunched(launched.id);
        } elif not message {
            message = "The harness refused this run: check the spec and the chosen run.";
        }
    }

    async def stop() -> None {
        if running is not None {
            busy = True;
            await stop_launch(running.id);
            busy = False;
            onLaunched(running.id);
        }
    }

    def go(v: str) { submit(); }
    def halt(v: str) { stop(); }

    title = {"new": "New run of " + project.id, "resume": "Resume " + (run.run if run is not None else ""), "change": "Change request on " + (run.run if run is not None else "")};

    <div className="grid gap-3">
        <div className="flex flex-wrap items-center gap-2">
            {if running is not None { <ActionButton label="Stop run" value="stop" primary={False} disabled={busy} onPick={halt} /> }}
            <ActionButton label="Resume" value="resume" primary={False} disabled={not can_resume} onPick={pick_mode} />
            <ActionButton label="Change request" value="change" primary={False} disabled={not can_change} onPick={pick_mode} />
            <ActionButton label="New run" value="new" primary={True} disabled={False} onPick={pick_mode} />
        </div>
        {if mode {
            <div className="grid gap-3 rounded-lg border bg-card p-4 shadow-sm">
                <div className="font-semibold">{title[mode]}</div>
                {if mode == "change" {
                    <label className="grid gap-1 text-sm">
                        <span className="text-xs text-muted-foreground">Change spec</span>
                        <select value={change_spec} onChange={pick_change} className="rounded-md border bg-background px-2 py-1.5 text-sm">
                            {for s in changes { <option key={s.id} value={s.id}>{s.id + " · " + s.title}</option> }}
                        </select>
                    </label>
                }}
                <div className="grid gap-3 md:grid-cols-3">
                    <div className="grid content-start gap-1.5">
                        <Field label="Model server (JACH_MODEL_SERVER)" value={model_server} placeholder="http://127.0.0.1:8791" onValue={set_server} />
                        <ServerHint current={model_server} servers={servers} onPick={set_server} />
                    </div>
                    <Field label="Teacher server (JACH_TEACHER)" value={teacher} placeholder="none" onValue={set_teacher} />
                    <Field label="Sessions per task (JACH_ATTEMPTS)" value={attempts} placeholder="2" onValue={set_attempts} />
                </div>
                <div className="flex flex-wrap gap-4">
                    {if mode == "new" { <Check label="Plan first (JACH_PLAN=1)" checked={plan} onValue={set_plan} /> }}
                    <Check label="Model trained on this Jac version (JACH_TUNED=1)" checked={tuned} onValue={set_tuned} />
                </div>
                {if message { <div className="text-sm text-red-600">{message}</div> }}
                <div className="flex gap-2">
                    <ActionButton label={"Starting…" if busy else "Start"} value="go" primary={True} disabled={busy} onPick={go} />
                    <button type="button" onClick={cancel} className="rounded-md border px-3 py-1.5 text-sm hover:bg-muted">Cancel</button>
                </div>
                <p className="text-xs text-muted-foreground">Runs `jac run jach/core/cli.jac` in the repository with these settings. Empty fields keep the harness defaults. The run shows up here within a few seconds.</p>
            </div>
        }}
    </div>
}
