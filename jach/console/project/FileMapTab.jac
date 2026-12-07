"""The File map tab: every project file with its purpose, declarations, owning task and the last step that changed it."""
import from ..projects.model { FileInfo, Decl }
import from .bits { Panel, StatusPill }
import from .ArchitectureTab { task_tone }

"""One file in the tree; pressing it shows its details."""
def:pub FileRow(f: FileInfo, active: bool, onPick: Callable[[str], None]) -> JsxElement {
    def handle(e: MouseEvent) { onPick(f.path); }
    <button type="button" onClick={handle}
        className={"grid w-full grid-cols-[minmax(0,1fr)_auto_auto] items-center gap-2 rounded px-2 py-1 text-left font-mono text-xs " + ("bg-muted" if active else "hover:bg-muted/60") + (" opacity-50" if f.scaffold else "")}>
        <span className="truncate">{f.path}</span>
        <span>{f.owner if f.owner else ""}</span>
        <span className="tabular-nums text-muted-foreground">{str(f.lines)}</span>
    </button>
}

"""One declaration with its description, edged in its task's color."""
def:pub DeclRow(d: Decl) -> JsxElement {
    <div className={"border-l-4 py-1 pl-3 " + task_tone(d.owner)}>
        <div className="break-words font-mono text-xs">{d.sig}</div>
        {if d.desc { <div className="text-xs text-muted-foreground">{d.desc}</div> }}
    </div>
}

"""The File map tab."""
def:pub FileMapTab(files: list[FileInfo], selected: str, onPick: Callable[[str], None], onOpen: Callable[[str], None]) -> JsxElement {
    cur: FileInfo | None = None;
    for f in files { if f.path == selected { cur = f; } }
    if cur is None and len(files) > 0 {
        for f in files { if cur is None and not f.scaffold { cur = f; } }
    }
    def open_current(e: MouseEvent) { if cur { onOpen(cur.path); } }
    <div className="grid gap-4 lg:grid-cols-[minmax(0,1fr)_minmax(0,1.2fr)]">
        <Panel title="project/">
            <div className="grid gap-0.5">
                {for f in files { <FileRow key={f.path} f={f} active={cur is not None and f.path == cur.path} onPick={onPick} /> }}
                {if len(files) == 0 { <p className="text-sm text-muted-foreground">This run has no project folder.</p> }}
            </div>
        </Panel>
        {if cur {
            <Panel title={cur.path} right={<StatusPill status="pending" label="scaffold" /> if cur.scaffold else <span className="font-mono text-xs">{cur.owner}</span>}>
                <div className="grid gap-3">
                    <p className="text-sm">{cur.desc if cur.desc else "No description."}</p>
                    <div className="grid grid-cols-[110px_minmax(0,1fr)] gap-1 text-sm">
                        <span className="text-muted-foreground">lines</span><span className="font-mono text-xs">{str(cur.lines)}</span>
                        <span className="text-muted-foreground">last change</span><span className="font-mono text-xs">{cur.last_change if cur.last_change else "—"}</span>
                    </div>
                    {if len(cur.decls) > 0 {
                        <div className="grid gap-2">
                            <div className="text-[11px] font-medium uppercase tracking-wider text-muted-foreground">Declarations</div>
                            {for d in cur.decls { <DeclRow key={d.name} d={d} /> }}
                        </div>
                    }}
                    <div><button type="button" onClick={open_current} className="rounded-md border px-3 py-1.5 text-sm hover:bg-muted">Open in Files</button></div>
                </div>
            </Panel>
        }}
    </div>
}
