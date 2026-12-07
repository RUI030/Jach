"""The History tab of a git project: its commits (the scaffold, the tests, each task, spec edits, run records), and run branches not merged."""
import from ..projects.model { CommitRow }
import from .bits { Panel, when }

"""One commit."""
def:pub CommitLine(c: CommitRow) -> JsxElement {
    <div className="grid grid-cols-[70px_minmax(0,1fr)_auto] items-baseline gap-3 border-b px-4 py-2 text-sm last:border-0">
        <span className="font-mono text-xs text-muted-foreground">{c.sha}</span>
        <span className="min-w-0">
            <span className="font-medium">{c.title}</span>
            {if c.run { <span className="ml-2 font-mono text-[11px] text-muted-foreground">{"run " + c.run}</span> }}
        </span>
        <span className="whitespace-nowrap font-mono text-xs text-muted-foreground">{c.author + " · " + when(c.when)}</span>
    </div>
}

"""An unmerged run branch, with Merge when its run passed."""
def:pub BranchItem(c: CommitRow, onMerge: Callable[[str], None]) -> JsxElement {
    def merge(e: MouseEvent) { onMerge(c.run); }
    <div className="grid gap-0.5">
        <span className="flex items-center gap-2 px-4 pt-2">
            <span className="font-mono text-xs">{c.branch}</span>
            <span className="text-xs text-muted-foreground">{"passed, not merged" if c.passed else "did not pass"}</span>
            <span className="flex-1"></span>
            {if c.passed { <button type="button" onClick={merge} className="rounded-md border px-2 py-0.5 text-xs hover:bg-muted">Merge into main</button> }}
        </span>
        <CommitLine c={c} />
    </div>
}

"""The tab."""
def:pub HistoryTab(commits: list[CommitRow], folder: str, message: str, onMerge: Callable[[str], None]) -> JsxElement {
    main = [c for c in commits if c.branch == "main"];
    other = [c for c in commits if c.branch != "main"];
    <div className="grid gap-4">
        <p className="text-sm text-muted-foreground">{"The project is a git repository at " + folder + ". Each run works on its own branch (jach/run-<id>); the scaffold, the tests and each task that passes are commits, and a run that passes is merged here."}</p>
        {if message { <p className="rounded-md border bg-muted/40 px-3 py-2 text-sm">{message}</p> }}
        <Panel title={"Commits (" + str(len(main)) + ")"} className="[&>div]:p-0">
            {for c in main { <CommitLine key={c.sha} c={c} /> }}
            {if len(main) == 0 { <p className="px-4 py-3 text-sm text-muted-foreground">No commits yet.</p> }}
        </Panel>
        {if len(other) > 0 {
            <Panel title="Run branches not merged" className="[&>div]:p-0">
                {for c in other { <BranchItem key={c.branch} c={c} onMerge={onMerge} /> }}
            </Panel>
        }}
    </div>
}
