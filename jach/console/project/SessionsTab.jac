"""The Sessions tab: every session of the run, and the chosen one's card and trajectory."""
import from ..projects.model { SessionRow, SessionView, Turn, CallRow }
import from .bits { StatusPill, Panel }

"""One session in the list; pressing it opens its trajectory."""
def:pub SessionItem(s: SessionRow, active: bool, onPick: Callable[[str], None]) -> JsxElement {
    def handle(e: MouseEvent) { onPick(s.id); }
    <button type="button" onClick={handle} className={"grid w-full gap-0.5 border-b px-3 py-2 text-left last:border-0 " + ("bg-muted" if active else "hover:bg-muted/50")}>
        <span className="flex items-center gap-2">
            <span className="font-mono text-sm font-semibold">{s.id}</span>
            <span className="flex-1"></span>
            <StatusPill status={s.outcome} />
        </span>
        <span className="font-mono text-xs text-muted-foreground">
            {str(s.turns) + " turns · " + str(s.failures) + " failed checks" + (" · " + str(s.teacher_replies) + " by teacher" if s.teacher_replies > 0 else "")}
        </span>
    </button>
}

"""One tool call and the harness's answer; the full answer opens on demand."""
def:pub CallLine(c: CallRow) -> JsxElement {
    has expanded: bool = False;
    def toggle(e: MouseEvent) { expanded = not expanded; }
    bad = c.status in ["failed", "refused", "not-run"];
    <div className="grid gap-0.5">
        <button type="button" onClick={toggle} className="flex flex-wrap items-baseline gap-2 text-left font-mono text-xs">
            <span className="font-semibold">{c.tool}</span>
            <span className="break-all text-muted-foreground">{c.args}</span>
        </button>
        <div className={"pl-4 font-mono text-xs " + ("text-red-600" if bad else "text-emerald-700")}>
            {("✗ " + (c.code + " " if c.code else "") + (c.message if c.message else c.status)) if bad else ("✓ " + (c.result.split(chr(10))[0] if c.result else c.status))}
        </div>
        {if expanded and c.result {
            <pre className="ml-4 max-h-80 overflow-auto whitespace-pre-wrap rounded bg-muted p-2 font-mono text-[11px] leading-4">{c.result}</pre>
        }}
    </div>
}

"""One entry of the trajectory."""
def:pub TurnBlock(t: Turn) -> JsxElement {
    if t.kind != "reply" and t.kind != "harness" {
        tone = "bg-red-50 text-red-700" if t.kind == "stall" else ("bg-amber-50 text-amber-800" if t.kind in ["takeover", "handback", "escalate"] else "bg-muted text-muted-foreground");
        return <div className={"rounded-md px-3 py-2 text-sm font-medium " + tone}>{t.text}</div>;
    }
    <div className="grid grid-cols-[52px_minmax(0,1fr)] gap-3 border-b border-dashed py-2 last:border-0">
        <div className="font-mono text-xs text-muted-foreground">
            {t.id}
            {if t.actor == "teacher" { <div className="mt-0.5 rounded bg-amber-100 px-1 text-[10px] text-amber-800">teacher</div> }}
        </div>
        <div className="grid gap-1.5">
            {if t.text { <p className="text-sm text-muted-foreground">{t.text}</p> }}
            {for (i, c) in enumerate(t.calls) { <CallLine key={str(i)} c={c} /> }}
        </div>
    </div>
}

"""The Sessions tab."""
def:pub SessionsTab(sessions: list[SessionRow], selected: str, view: SessionView | None, onPick: Callable[[str], None]) -> JsxElement {
    has show_card: bool = False;
    def toggle_card(e: MouseEvent) { show_card = not show_card; }
    <div className="grid gap-4 lg:grid-cols-[260px_minmax(0,1fr)]">
        <div className="self-start overflow-hidden rounded-lg border bg-card">
            {for s in sessions { <SessionItem key={s.id} s={s} active={s.id == selected} onPick={onPick} /> }}
            {if len(sessions) == 0 { <p className="p-3 text-sm text-muted-foreground">No sessions yet.</p> }}
        </div>
        {if view {
            <Panel title={view.id} right={<button type="button" onClick={toggle_card} className="rounded-md border px-2 py-1 text-xs hover:bg-muted">{"Hide task card" if show_card else "Show task card"}</button>}>
                <div className="grid gap-2">
                    {if show_card and view.card { <pre className="max-h-96 overflow-auto whitespace-pre-wrap rounded bg-muted p-3 font-mono text-[11px] leading-4">{view.card}</pre> }}
                    {for (i, t) in enumerate(view.turns) { <TurnBlock key={str(i)} t={t} /> }}
                    {if len(view.turns) == 0 { <p className="text-sm text-muted-foreground">Nothing logged yet.</p> }}
                </div>
            </Panel>
        }}
        {if not view { <p className="text-sm text-muted-foreground">Pick a session.</p> }}
    </div>
}
