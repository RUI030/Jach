"""A project's files as a folder tree, with a search box above it that filters by name or path."""
import from ..projects.model { FileInfo }
import from .bits { joined }

"""One row of the tree: a folder or a file, indented by depth."""
obj TreeRow {
    has key: str,
        label: str,
        depth: int = 0,
        folder: bool = False,
        open: bool = True,
        file: FileInfo | None = None;
}

"""The rows to show: every folder on the way to a shown file, then the file; folders the user closed hide what is under them.
While searching, only files whose path contains the text are shown, with every folder open."""
def tree_rows(files: list[FileInfo], query: str, closed: list[str]) -> list[TreeRow] {
    q = query.strip().lower();
    shown = [f for f in files if not q or q in f.path.lower()];
    rows: list[TreeRow] = [];
    seen: list[str] = [];
    for f in shown {
        parts = f.path.split("/");
        hidden = False;
        for (i, name) in enumerate(parts) {
            if i >= len(parts) - 1 { break; }
            folder = joined(parts[0:i + 1], "/");
            if not hidden and folder not in seen {
                seen = seen + [folder];
                rows = rows + [TreeRow(key="d:" + folder, label=name, depth=i, folder=True, open=(bool(q) or folder not in closed))];
            }
            if not q and folder in closed { hidden = True; }
        }
        if not hidden { rows = rows + [TreeRow(key="f:" + f.path, label=parts[len(parts) - 1], depth=len(parts) - 1, file=f)]; }
    }
    return rows;
}

"""One row."""
def:pub TreeLine(row: TreeRow, selected: str, onFile: Callable[[str], None], onFolder: Callable[[str], None]) -> JsxElement {
    def press(e: MouseEvent) {
        if row.folder { onFolder(row.key[2:]); }
        elif row.file is not None { onFile(row.file.path); }
    }
    active = row.file is not None and row.file.path == selected;
    pad = str(8 + row.depth * 14) + "px";
    <button type="button" onClick={press} title={row.file.path if row.file is not None else row.key[2:]} aria-current={active}
        style={{"paddingLeft": pad}}
        className={"flex w-full items-center gap-1.5 rounded py-1 pr-2 text-left font-mono text-xs " + ("bg-primary text-primary-foreground" if active else "hover:bg-muted")}>
        <span className="w-3 shrink-0 text-muted-foreground">{("▾" if row.open else "▸") if row.folder else ""}</span>
        <span className={"min-w-0 flex-1 truncate " + ("font-semibold" if row.folder else "") + (" opacity-60" if row.file is not None and row.file.scaffold and not active else "")}>{row.label + ("/" if row.folder else "")}</span>
        {if row.file is not None and row.file.owner { <span className={"shrink-0 text-[10px] " + ("" if active else "text-muted-foreground")}>{row.file.owner}</span> }}
    </button>
}

"""The tree with its search box."""
def:pub FileTree(files: list[FileInfo], selected: str, onFile: Callable[[str], None]) -> JsxElement {
    has query: str = "",
        closed: list[str] = [];
    def typed(e: ChangeEvent) { query = str(e.target.value); }
    def toggle(folder: str) {
        if folder in closed { closed = [c for c in closed if c != folder]; } else { closed = closed + [folder]; }
    }
    def on_key(e: KeyboardEvent) {
        if e.key == "Enter" {
            rows = [r for r in tree_rows(files, query, closed) if r.file is not None];
            if len(rows) > 0 and rows[0].file is not None { onFile(rows[0].file.path); }
        }
        if e.key == "Escape" { query = ""; }
    }
    rows = tree_rows(files, query, closed);
    count = len([r for r in rows if r.file is not None]);
    <div className="grid min-w-0 content-start gap-2">
        <input value={query} onChange={typed} onKeyDown={on_key} placeholder="Search files by name or path" aria-label="Search files"
            className="w-full rounded-md border bg-background px-2 py-1.5 text-sm" />
        <div className="text-xs text-muted-foreground">{str(count) + " of " + str(len(files)) + " files" + (" · Enter opens the first" if query else "")}</div>
        <nav aria-label="Files" className="grid max-h-[70vh] content-start overflow-y-auto">
            {for r in rows { <TreeLine key={r.key} row={r} selected={selected} onFile={onFile} onFolder={toggle} /> }}
            {if count == 0 { <p className="px-2 py-3 text-sm text-muted-foreground">No file matches.</p> }}
        </nav>
    </div>
}
