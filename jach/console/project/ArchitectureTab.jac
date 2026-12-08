"""The Architecture tab: the app the run built, in four layers (client, entry, server, graph), each box framed in its task's color."""
import from ..projects.model { ArchBox }
import from .bits { Panel, joined }

glob LAYERS: list[tuple[str, str]] = [("client", "Client (browser)"), ("entry", "Entry"), ("server", "Server"), ("graph", "Graph")];
glob TASK_TONES: dict[str, str] = {
    "T01": "border-blue-500", "T02": "border-orange-500", "T03": "border-teal-500", "T04": "border-pink-500",
    "T05": "border-lime-600", "T06": "border-sky-400", "T07": "border-amber-500", "T08": "border-rose-400",
    "TESTS": "border-violet-500"
};

"""The border color of a task: T01 blue, T02 orange, and so on; TESTS violet; no task grey."""
def:pub task_tone(owner: str) -> str {
    if owner in TASK_TONES { return TASK_TONES[owner]; }
    return "border-slate-400" if owner else "border-border";
}

"""One box: a file or node type, with its declarations and what it calls."""
def:pub ArchCard(box: ArchBox) -> JsxElement {
    <div className={"rounded-md border-2 bg-card p-3 " + task_tone(box.owner)}>
        <div className="flex items-center gap-2">
            <span className="font-mono text-sm font-semibold">{box.title}</span>
            <span className="flex-1"></span>
            {if box.owner { <span className="font-mono text-[11px] text-muted-foreground">{box.owner}</span> }}
        </div>
        <ul className="mt-1.5 grid gap-0.5">
            {for it in box.items { <li key={it} className="break-words font-mono text-xs text-muted-foreground">{it}</li> }}
        </ul>
        {if len(box.calls) > 0 {
            <div className="mt-2 text-xs">{"→ " + joined(box.calls, ", ")}</div>
        }}
    </div>
}

"""The Architecture tab."""
def:pub ArchitectureTab(boxes: list[ArchBox]) -> JsxElement {
    # A loop, not bits.unique: Jac 0.36 compiles that call here into a server call (a Promise), which crashed the tab.
    owners: list[str] = [];
    for b in boxes { if b.owner and b.owner not in owners { owners = owners + [b.owner]; } }
    <div className="grid gap-4">
        <Panel title="System architecture" right={
            <span className="flex flex-wrap gap-3 text-xs text-muted-foreground">
                {for o in owners { <span key={o} className="flex items-center gap-1"><span className={"inline-block h-3 w-3 rounded-sm border-2 " + task_tone(o)}></span>{o}</span> }}
            </span>
        }>
            <div className="overflow-x-auto">
                <div className="grid min-w-[880px] grid-cols-4 gap-4">
                    {for (key, label) in LAYERS {
                        <div key={key} className="grid content-start gap-3 rounded-lg bg-muted/60 p-3">
                            <div className="text-[11px] font-medium uppercase tracking-wider text-muted-foreground">{label}</div>
                            {for b in boxes { if b.layer == key { <ArchCard key={b.id} box={b} /> } }}
                            {if len([b for b in boxes if b.layer == key]) == 0 { <div className="text-xs text-muted-foreground">nothing yet</div> }}
                        </div>
                    }}
                </div>
            </div>
        </Panel>
        <p className="text-xs text-muted-foreground">Built from the project files: each Jac file's declarations and descriptions, its imports of other project files (→), and the node and edge types with their fields. Box colors follow the task that implements most of the file's declarations.</p>
    </div>
}
