"""The Files tab: a project file's current text, or any recorded version with the lines that step added and removed."""
import from ..projects.model { FileInfo, FileView, DiffLine }
import from .bits { Panel }
import from .FileTree { FileTree }

"""One line of the file."""
def:pub CodeLine(ln: DiffLine) -> JsxElement {
    tone = "bg-emerald-50" if ln.kind == "+" else ("bg-red-50 text-red-800" if ln.kind == "-" else ("bg-muted text-muted-foreground" if ln.kind == "@" else ""));
    <div className={"grid grid-cols-[44px_16px_minmax(0,1fr)] " + tone}>
        <span className="select-none pr-2 text-right text-muted-foreground">{str(ln.no) if ln.no > 0 else ""}</span>
        <span className="select-none text-muted-foreground">{ln.kind if ln.kind in ["+", "-"] else ""}</span>
        <span className="whitespace-pre-wrap break-all">{ln.text if ln.text else " "}</span>
    </div>
}

"""A button for one recorded version of the file."""
def:pub VersionButton(index: int, label: str, active: bool, onPick: Callable[[int], None]) -> JsxElement {
    def handle(e: MouseEvent) { onPick(index); }
    <button type="button" onClick={handle}
        className={"rounded-md border px-2 py-1 font-mono text-[11px] " + ("border-primary bg-primary text-primary-foreground" if active else "hover:bg-muted")}>
        {label}
    </button>
}

"""The Files tab: the file tree on the left, the file on the right."""
def:pub FilesTab(files: list[FileInfo], path: str, view: FileView | None, onPath: Callable[[str], None], onVersion: Callable[[int], None]) -> JsxElement {
    def show_current(e: MouseEvent) { onVersion(-1); }
    <div className="grid gap-4 lg:grid-cols-[280px_minmax(0,1fr)]">
        <div className="rounded-lg border bg-card p-2 lg:sticky lg:top-4 lg:self-start">
            <FileTree files={files} selected={path} onFile={onPath} />
        </div>
        <div className="grid min-w-0 content-start gap-3">
            {if view {
                <div className="flex flex-wrap items-center gap-2">
                    <span className="min-w-0 flex-1 truncate font-mono text-sm font-semibold">{view.path}</span>
                    {if view.abs {
                        <a href={"vscode://file" + view.abs} title={view.abs} className="rounded-md border px-2 py-1 text-xs hover:bg-muted">Open in VS Code</a>
                    }}
                </div>
            }}
            {if view and len(view.versions) > 0 {
                <div className="flex flex-wrap items-center gap-1.5">
                    <span className="text-xs text-muted-foreground">Version:</span>
                    <button type="button" onClick={show_current}
                        className={"rounded-md border px-2 py-1 text-xs " + ("border-primary bg-primary text-primary-foreground" if view.version < 0 else "hover:bg-muted")}>Current</button>
                    {for (i, label) in enumerate(view.versions) {
                        <VersionButton key={str(i)} index={i} label={label} active={view.version == i} onPick={onVersion} />
                    }}
                </div>
            }}
            {if view {
                <Panel title={("Current text" if view.version < 0 else view.versions[view.version] + " (changes from the version before)")}>
                    <div className="overflow-x-auto rounded bg-muted/50 py-2 font-mono text-xs leading-5">
                        {for (i, ln) in enumerate(view.lines) { <CodeLine key={str(i)} ln={ln} /> }}
                    </div>
                </Panel>
            }}
            {if not view { <p className="text-sm text-muted-foreground">Pick a file in the tree.</p> }}
        </div>
    </div>
}
