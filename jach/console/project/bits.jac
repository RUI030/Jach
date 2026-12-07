"""Small pieces the console's pages share: status pills, pick buttons, panels."""

"""Tailwind classes for a status word: passed/done green, failed/stalled red, running amber, anything else grey."""
def:pub status_classes(status: str) -> str {
    s = status.split(":")[0];
    if s in ["passed", "done", "ok"] { return "bg-emerald-50 text-emerald-700 border-emerald-200"; }
    if s in ["failed", "stalled"] { return "bg-red-50 text-red-700 border-red-200"; }
    if s in ["running", "current", "active"] { return "bg-amber-50 text-amber-700 border-amber-200"; }
    return "bg-muted text-muted-foreground border-border";
}

"""A rounded label showing a status word."""
def:pub StatusPill(status: str, label: str = "") -> JsxElement {
    <span className={"inline-flex items-center gap-1 rounded-full border px-2 py-0.5 text-xs font-medium whitespace-nowrap " + status_classes(status)}>
        {label if label else status}
    </span>
}

"""A button that reports its own value when pressed, so a list of them can share one handler."""
def:pub PickButton(value: str, label: str, active: bool, onPick: Callable[[str], None], extra: str = "") -> JsxElement {
    def handle(e: MouseEvent) { onPick(value); }
    <button type="button" onClick={handle}
        className={"text-left rounded-md px-3 py-1.5 text-sm transition-colors " + ("bg-primary text-primary-foreground" if active else "hover:bg-muted") + " " + extra}>
        {label}
    </button>
}

"""A bordered box with a title row."""
def:pub Panel(title: str = "", right: any = None, children: any = None, className: str = "") -> JsxElement {
    <section className={"rounded-lg border bg-card min-w-0 " + className}>
        {if title {
            <header className="flex items-center gap-2 border-b px-4 py-2.5 text-sm font-semibold">
                <span>{title}</span>
                <span className="flex-1"></span>
                {right}
            </header>
        }}
        <div className="p-4 min-w-0">{children}</div>
    </section>
}

"""A short monospace tag."""
def:pub Tag(text: str, className: str = "") -> JsxElement {
    <span className={"rounded bg-muted px-1.5 py-0.5 font-mono text-xs " + className}>{text}</span>
}

"""Join texts with a separator (client-safe)."""
def:pub joined(items: list[str], sep: str) -> str {
    out = "";
    for (i, x) in enumerate(items) { out = out + (sep if i > 0 else "") + x; }
    return out;
}

"""A list without repeats, in first-seen order."""
def:pub unique(items: list[str]) -> list[str] {
    out: list[str] = [];
    for x in items { if x and x not in out { out = out + [x]; } }
    return out;
}

"""A number as two digits."""
def two(n: float) -> str {
    return ("0" + str(int(n)))[-2:];
}

"""Format seconds since the epoch as MM-DD HH:MM in the viewer's time zone."""
def:pub when(ts: float) -> str {
    if not ts { return "—"; }
    d = new(Date, ts * 1000);  # jac:ignore[W2001]
    return two(d.getMonth() + 1) + "-" + two(d.getDate()) + " " + two(d.getHours()) + ":" + two(d.getMinutes());
}

"""Send a browser event the layout or the page listens for (jach-focus, jach-assistant, jach-changed, jach-drawer, jach-assistant-open)."""
def:pub emit(name: str, detail: any = None) {
    ev = new(CustomEvent, name, {"detail": detail});  # jac:ignore[E1053,W2001]
    window.dispatchEvent(ev);  # jac:ignore[E1030]
}
