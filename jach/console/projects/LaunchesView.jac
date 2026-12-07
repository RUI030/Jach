"""The Launches page: the runs the console started, whether each is still going, and its latest output."""
import from "react" { useEffect }
import from "@jac/runtime" { Link }
import from .model { Launch }
import from .launch { list_launches, stop_launch }
import from ..project.bits { StatusPill, when }

"""One launch with its command, its run and the end of its output."""
def:pub LaunchCard(l: Launch, onStop: Callable[[str], None]) -> JsxElement {
    def handle(e: MouseEvent) { onStop(l.id); }
    <div className="grid gap-2 rounded-lg border bg-card p-4">
        <div className="flex flex-wrap items-center gap-2">
            <span className="font-mono text-sm font-semibold">{l.id}</span>
            <StatusPill status={"running" if l.alive else "stopped"} label={"running" if l.alive else "ended"} />
            <span className="text-sm">{l.kind + " · " + l.spec}</span>
            <span className="flex-1"></span>
            {if l.run { <span className="font-mono text-xs">{"run " + l.run}</span> }}
            <span className="font-mono text-xs text-muted-foreground">{when(l.started)}</span>
            {if l.alive { <button type="button" onClick={handle} className="rounded-md border px-2 py-1 text-xs hover:bg-muted">Stop</button> }}
        </div>
        <div className="break-all font-mono text-[11px] text-muted-foreground">{l.command}</div>
        <pre className="max-h-64 overflow-auto whitespace-pre-wrap rounded bg-muted p-2 font-mono text-[11px] leading-4">{l.log_tail if l.log_tail else "(no output yet)"}</pre>
    </div>
}

"""The Launches page, refreshed every few seconds."""
def:pub LaunchesView() -> JsxElement {
    has launches: list[Launch] = [],
        tick: int = 0,
        loaded: bool = False;

    def bump() { tick = int(new(Date).getTime()); }  # jac:ignore[W2001]

    useEffect(lambda {
        timer = setInterval(lambda { bump(); }, 3000);
        return lambda { clearInterval(timer); };
    }, []);

    async can with [tick] entry {
        launches = await list_launches(tick);
        loaded = True;
    }

    async def stop(lid: str) -> None {
        await stop_launch(lid);
        bump();
    }
    def on_stop(lid: str) { stop(lid); }

    <div className="grid gap-4">
        <h1 className="text-xl font-bold">Launches</h1>
        <p className="text-sm text-muted-foreground">Runs started from this console. Runs started from the command line appear under Projects only.</p>
        {for l in launches { <LaunchCard key={l.id} l={l} onStop={on_stop} /> }}
        {if loaded and len(launches) == 0 { <p className="text-sm text-muted-foreground">Nothing started yet. Open a project and press New run.</p> }}
    </div>
}
