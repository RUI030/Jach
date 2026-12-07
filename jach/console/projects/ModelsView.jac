"""The Models page: GPU memory, the llama-servers (started here or found running), and a form to start one on a .gguf file.
The harness talks to llama-server's own endpoints, so a run's model server must be a llama-server."""
import from "react" { useEffect }
import from .model { ModelsView, ModelServer, ModelFile, GpuInfo }
import from .models { list_models, start_model, stop_model }
import from ..project.bits { StatusPill, Panel, when, joined }

"""Where the run form remembers its settings in this browser (the same key the run panel uses)."""
glob RUN_SETTINGS_KEY: str = "jach-console-run-settings";

"""One GPU's memory as a bar."""
def:pub GpuBar(g: GpuInfo) -> JsxElement {
    pct = round(g.used_mb * 100 / g.total_mb) if g.total_mb > 0 else 0;
    <div className="grid gap-1">
        <div className="flex items-baseline gap-2 text-sm">
            <span className="font-semibold">{g.name}</span>
            <span className="flex-1"></span>
            <span className="font-mono text-xs text-muted-foreground tabular-nums">{str(round(g.used_mb / 1024, 1)) + " / " + str(round(g.total_mb / 1024, 1)) + " GiB used"}</span>
        </div>
        <div className="h-2 overflow-hidden rounded bg-muted">
            <div className={"h-full " + ("bg-red-500" if pct > 90 else "bg-emerald-500")} style={{"width": str(pct) + "%"}}></div>
        </div>
    </div>
}

"""The status word of a server, shown as a pill."""
def state_label(s: ModelServer) -> str {
    if s.state == "ready" { return "ready"; }
    if s.state == "loading" { return "loading model"; }
    return s.state;
}

def state_tone(s: ModelServer) -> str {
    if s.state == "ready" { return "passed"; }
    if s.state == "loading" { return "running"; }
    if s.state == "exited" { return "stopped"; }
    return "unknown";
}

"""One model server row: its state, address, model, and Use, Stop and output."""
def:pub ServerRow(s: ModelServer, inUse: bool, onUse: Callable[[str], None], onStop: Callable[[str], None]) -> JsxElement {
    has showLog: bool = False;
    def use(e: MouseEvent) { onUse(s.url); }
    def stop(e: MouseEvent) { onStop(s.id); }
    def toggle(e: MouseEvent) { showLog = not showLog; }
    <div className="grid gap-2 border-b px-4 py-3 last:border-0">
        <div className="flex flex-wrap items-center gap-2">
            <StatusPill status={state_tone(s)} label={state_label(s)} />
            <span className="font-mono text-sm font-semibold">{s.url}</span>
            {if inUse { <span className="rounded border border-emerald-200 bg-emerald-50 px-1.5 text-xs text-emerald-700">used for new runs</span> }}
            {if not s.owned { <span className="rounded border px-1.5 text-xs text-muted-foreground">found running, not started here</span> }}
            <span className="flex-1"></span>
            {if s.state == "ready" and not inUse { <button type="button" onClick={use} className="rounded-md border px-2 py-1 text-xs hover:bg-muted">Use for new runs</button> }}
            {if s.owned and s.state != "exited" { <button type="button" onClick={stop} className="rounded-md border px-2 py-1 text-xs text-red-700 hover:bg-red-50">Stop</button> }}
            {if s.owned { <button type="button" onClick={toggle} className="rounded-md border px-2 py-1 text-xs hover:bg-muted">{"Hide output" if showLog else "Output"}</button> }}
        </div>
        <div className="grid gap-0.5 text-xs text-muted-foreground">
            <span className="font-mono break-all text-foreground">{s.alias if s.alias else (s.model if s.model else "model unknown")}</span>
            {if s.owned {
                <span className="font-mono">{"context " + str(s.ctx) + " · GPU layers " + str(s.gpu_layers) + " · pid " + str(s.pid) + " · started " + when(s.started)}</span>
            }}
            {if s.model and s.alias { <span className="font-mono break-all">{s.model}</span> }}
        </div>
        {if showLog { <pre className="max-h-64 overflow-auto rounded bg-muted/50 p-2 font-mono text-[11px] leading-4">{s.log_tail if s.log_tail else "(no output yet)"}</pre> }}
    </div>
}

"""A model file as a choice in the list."""
def file_label(f: ModelFile) -> str {
    return f.name + " · " + str(f.size_gb) + " GB · " + f.folder;
}

"""The Models page."""
def:pub ModelsScreen() -> JsxElement {
    has view: ModelsView | None = None,
        tick: int = 0,
        path: str = "",
        port: str = "",
        ctx: str = "65536",
        layers: str = "99",
        busy: bool = False,
        message: str = "",
        force: bool = False,
        inUse: str = "";

    def bump() { tick = int(new(Date).getTime()); }  # jac:ignore[W2001]
    useEffect(lambda {
        timer = setInterval(lambda { bump(); }, 3000);
        return lambda { clearInterval(timer); };
    }, []);

    """The model server the run form will use, from this browser's saved run settings."""
    def read_in_use() {
        try {
            saved = localStorage.getItem(RUN_SETTINGS_KEY);
            if saved {
                d = JSON.parse(saved);
                inUse = str(d["model_server"] or "");
            }
        } except Exception { }
    }

    async can with (tick) entry {
        got = await list_models(tick);
        view = got;
        read_in_use();
        if not port and got is not None { port = str(got.free_port); }
    }

    def pick_file(e: ChangeEvent) { path = e.target.value; message = ""; force = False; }
    def set_path(e: ChangeEvent) { path = e.target.value; message = ""; force = False; }
    def set_force(e: ChangeEvent) { force = bool(e.target.checked); }
    def set_port(e: ChangeEvent) { port = e.target.value; }
    def set_ctx(e: ChangeEvent) { ctx = e.target.value; }
    def set_layers(e: ChangeEvent) { layers = e.target.value; }

    """Save a server address as the run form's model server."""
    def use(url: str) {
        try {
            saved = localStorage.getItem(RUN_SETTINGS_KEY);
            d = JSON.parse(saved) if saved else {};
            d["model_server"] = url;
            localStorage.setItem(RUN_SETTINGS_KEY, JSON.stringify(d));
        } except Exception { }
        inUse = url;
    }

    async def start() -> None {
        busy = True;
        message = "";
        chosen = path;
        p = int(port) if port else 0;
        got_url = "";
        try {
            started = await start_model(chosen, p, int(ctx) if ctx else 65536, int(layers) if layers else 99);
            if started and started.state == "refused" { message = str(started.log_tail); }
            elif started { got_url = str(started.url); }
        } except Exception as err {
            message = "Could not start: " + str(err);
        }
        busy = False;
        if got_url {
            use(got_url);
            port = "";
            bump();
        } elif not message {
            message = "Not started: pick a .gguf file that exists and a free port, and check that llama-server was found.";
        }
    }
    def go(e: MouseEvent) { start(); }

    async def stop_it(sid: str) -> None {
        await stop_model(sid);
        bump();
    }
    def stop(sid: str) { stop_it(sid); }

    if view is None {
        return <p className="text-sm text-muted-foreground">Looking for model servers and model files…</p>;
    }
    v: ModelsView = view;
    picked: ModelFile | None = None;
    for f in v.files { if f.path == path { picked = f; } }
    free_gb = 0.0;
    for g in v.gpus { free_gb = free_gb + (g.total_mb - g.used_mb) / 1024; }
    # Weights plus about 15% for the context cache at 64k tokens; a model that does not fit spills to the CPU or fails to load.
    too_big = picked is not None and picked.size_gb * 1.15 > free_gb * 1.074 and len(v.gpus) > 0;
    fit_more = int(free_gb * 1.074 / (picked.size_gb * 1.15)) if picked is not None and picked.size_gb > 0 else 0;
    running = [s for s in v.servers if s.state != "exited"];
    ended = [s for s in v.servers if s.state == "exited"];

    <div className="grid gap-4">
        <div className="grid gap-1">
            <h1 className="text-xl font-bold">Models</h1>
            <p className="max-w-prose text-sm text-muted-foreground">The llama-servers runs talk to. Start one on a model file, then press Use for new runs, and the New run form will send runs to it.</p>
        </div>

        {if len(v.gpus) > 0 {
            <Panel title="GPU memory"><div className="grid gap-3">{for (i, g) in enumerate(v.gpus) { <GpuBar key={str(i)} g={g} /> }}</div></Panel>
        }}

        <Panel title={"Model servers (" + str(len(running)) + " running)"} className="[&>div]:p-0">
            {for s in running { <ServerRow key={s.id} s={s} inUse={s.url == inUse} onUse={use} onStop={stop} /> }}
            {if len(running) == 0 {
                <p className="px-4 py-3 text-sm text-muted-foreground">No llama-server is running. Runs started now would fail at their first model call. Start one below.</p>
            }}
            {for s in ended { <ServerRow key={s.id} s={s} inUse={False} onUse={use} onStop={stop} /> }}
        </Panel>

        <Panel title="Start a model server">
            <div className="grid gap-3">
                {if not v.llama {
                    <p className="text-sm text-red-600">llama-server was not found. Put it on PATH or set JACH_LLAMA_SERVER for the console.</p>
                } else {
                    <p className="font-mono text-xs text-muted-foreground break-all">{"llama-server: " + v.llama}</p>
                }}
                <label className="grid gap-1 text-sm">
                    <span className="text-xs text-muted-foreground">{"Model file (" + str(len(v.files)) + " found)"}</span>
                    <select value={path if picked is not None else ""} onChange={pick_file} className="rounded-md border bg-background px-2 py-1.5 font-mono text-xs">
                        <option value="">Choose a .gguf file…</option>
                        {for f in v.files { <option key={f.path} value={f.path}>{file_label(f)}</option> }}
                    </select>
                </label>
                <label className="grid gap-1 text-sm">
                    <span className="text-xs text-muted-foreground">Or a path to a .gguf file</span>
                    <input value={path} onChange={set_path} placeholder="/path/to/model.gguf" className="rounded-md border bg-background px-2 py-1.5 font-mono text-xs" />
                </label>
                <div className="grid gap-3 sm:grid-cols-3">
                    <label className="grid gap-1 text-sm"><span className="text-xs text-muted-foreground">Port</span>
                        <input value={port} onChange={set_port} className="rounded-md border bg-background px-2 py-1.5 font-mono text-sm" /></label>
                    <label className="grid gap-1 text-sm"><span className="text-xs text-muted-foreground">Context (tokens; a step uses up to 32000)</span>
                        <input value={ctx} onChange={set_ctx} className="rounded-md border bg-background px-2 py-1.5 font-mono text-sm" /></label>
                    <label className="grid gap-1 text-sm"><span className="text-xs text-muted-foreground">GPU layers (99 = all)</span>
                        <input value={layers} onChange={set_layers} className="rounded-md border bg-background px-2 py-1.5 font-mono text-sm" /></label>
                </div>
                {if too_big and picked is not None {
                    <div className="grid gap-1.5 rounded-md border border-amber-200 bg-amber-50 px-3 py-2 text-sm text-amber-800">
                        <span>{"This file is " + str(picked.size_gb) + " GB and needs about " + str(round(picked.size_gb * 1.15, 1)) + " GB with its context; the GPU has about " + str(round(free_gb, 1)) + " GiB free. Part of it would run on the CPU (slow), or it would not load. Stop another server first, or lower GPU layers or the context."}</span>
                        <label className="flex items-center gap-2"><input type="checkbox" checked={force} onChange={set_force} /><span>Start anyway</span></label>
                    </div>
                }}
                {if picked is not None and not too_big and len(v.gpus) > 0 {
                    <p className="text-xs text-emerald-700">{"Fits in free GPU memory" + (" (room for about " + str(fit_more) + " servers of this size)" if fit_more > 1 else "") + ". One run at a time per server works best."}</p>
                }}
                {if message { <p className="text-sm text-red-600">{message}</p> }}
                <div className="flex items-center gap-3">
                    <button type="button" onClick={go} disabled={busy or not path or not v.llama or (too_big and not force)}
                        className="rounded-md bg-primary px-3 py-1.5 text-sm font-medium text-primary-foreground disabled:opacity-40">{"Starting…" if busy else "Start server"}</button>
                    <span className="text-xs text-muted-foreground">Runs llama-server with --jinja on 127.0.0.1 only. Loading takes from seconds to a few minutes; the state turns ready when it answers.</span>
                </div>
                <p className="text-xs text-muted-foreground">{"Looked for .gguf files in: " + joined(v.folders, ", ") + ". Add folders with JACH_MODEL_DIRS (separated by ':')."}</p>
            </div>
        </Panel>
    </div>
}
