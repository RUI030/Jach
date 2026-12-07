"""The assistant panel: on every page, on the right. Sessions can be reopened, renamed and deleted; a scope switch says what the
assistant works on (this page, this project, everything). Its replies carry buttons that open console pages or files in VS Code.
The page it sits beside tells it what is on screen through the `jach-focus` browser event; it tells the page that a spec changed
with `jach-changed`."""
import from "react" { useEffect, useRef }
import from "@jac/runtime" { Link, useNavigate }
import from ..projects.model { AssistantView, AssistantSession, AssistantMsg, AssistantButton }
import from ..projects.assistant {
    list_assistant_sessions, new_assistant_session, get_assistant_session, rename_assistant_session, delete_assistant_session, send_assistant_message
}
import from .bits { when, joined, emit }

glob SCOPES: list[tuple[str, str]] = [("page", "This page"), ("project", "This project"), ("all", "Everything")];

"""A button under a message."""
def:pub ReplyButton(b: AssistantButton, onOpen: Callable[[str], None]) -> JsxElement {
    def go(e: MouseEvent) { onOpen(b.target); }
    if b.kind == "vscode" {
        return <a href={"vscode://file" + b.target} title={b.target} className="rounded-md border bg-background px-2 py-1 text-xs hover:bg-muted">{b.label}</a>;
    }
    <button type="button" onClick={go} title={b.target} className="rounded-md border bg-background px-2 py-1 text-xs hover:bg-muted">{b.label + " →"}</button>
}

"""One message with its buttons."""
def:pub MessageItem(m: AssistantMsg, onOpen: Callable[[str], None]) -> JsxElement {
    mine = m.role == "user";
    <div className={"grid gap-1.5 " + ("justify-items-end" if mine else "justify-items-start")}>
        <div className={"max-w-[90%] whitespace-pre-wrap break-words rounded-lg px-3 py-2 text-sm leading-6 " + ("bg-primary text-primary-foreground" if mine else "border bg-muted/40")}>
            {m.text}
            {if m.changed { <div className="mt-1 text-xs font-medium text-emerald-700">Changed a spec or created something</div> }}
        </div>
        {if len(m.buttons) > 0 { <div className="flex max-w-[90%] flex-wrap gap-1.5">{for (i, b) in enumerate(m.buttons) { <ReplyButton key={str(i)} b={b} onOpen={onOpen} /> }}</div> }}
        {if len(m.tools) > 0 { <span className="text-[11px] text-muted-foreground">{"Looked at: " + joined(m.tools, ", ")}</span> }}
    </div>
}

"""A session in the list."""
def:pub SessionItem(s: AssistantSession, active: bool, onPick: Callable[[str], None], onDelete: Callable[[str], None], onRename: Callable[[str], None]) -> JsxElement {
    def pick(e: MouseEvent) { onPick(s.id); }
    def drop(e: MouseEvent) { e.stopPropagation(); if window.confirm("Delete this session?") { onDelete(s.id); } }
    def rename(e: MouseEvent) { e.stopPropagation(); onRename(s.id); }
    scope_word = "page" if s.scope == "page" else ("project" if s.scope == "project" else "everything");
    <div className={"grid grid-cols-[minmax(0,1fr)_auto] items-center gap-2 rounded-md border px-3 py-2 " + ("border-primary ring-1 ring-primary" if active else "hover:bg-muted")}>
        <button type="button" onClick={pick} className="grid min-w-0 gap-0.5 text-left">
            <span className="truncate text-sm font-semibold">{s.title if s.title else "New chat"}</span>
            <span className="truncate text-xs text-muted-foreground">{scope_word + (" · " + s.project if s.project and s.scope != "all" else "") + " · " + str(s.count) + " messages · " + when(s.updated)}</span>
        </button>
        <span className="flex gap-1">
            <button type="button" onClick={rename} title="Rename" className="rounded border px-1.5 text-xs hover:bg-background">✎</button>
            <button type="button" onClick={drop} title="Delete" className="rounded border px-1.5 text-xs text-red-700 hover:bg-red-50">✕</button>
        </span>
    </div>
}

"""The panel. `focus` is what the page shows: project, tab, run, task, file and change (empty off a project page)."""
def:pub AssistantPanel(focus: dict, wantScope: str, onClose: Callable[[], None]) -> JsxElement {
    has sid: str = "",
        view: AssistantView | None = None,
        sessions: list[AssistantSession] = [],
        listing: bool = False,
        scope: str = "",
        text: str = "",
        pending: str = "",
        busy: bool = False,
        error: str = "";
    navigate = useNavigate();
    endRef = useRef(None);
    here = str(focus["project"] or "");

    # A project session stays on its own project; otherwise the project is the one on screen.
    kept = view.session.project if view is not None and view.session.project and scope == "project" else "";
    project = kept if kept else here;

    """The scope to use: the one asked for, else the session's, else where the user is."""
    def default_scope() -> str {
        if wantScope { return wantScope if (wantScope == "all" or project) else "all"; }
        return "project" if project else "all";
    }
    if not scope { scope = default_scope(); }
    useEffect(lambda { if wantScope { scope = default_scope(); } }, [wantScope, here]);
    useEffect(lambda { if not project and scope != "all" { scope = "all"; } }, [project]);

    async def load_list() -> None { sessions = await list_assistant_sessions(int(new(Date).getTime())); }  # jac:ignore[W2001]
    def refresh_list() { load_list(); }
    useEffect(lambda { refresh_list(); }, []);
    useEffect(lambda { if endRef.current { endRef.current.scrollIntoView({"block": "end"}); } }, [view, pending, busy]);

    async def open_session(id: str) -> None {
        got = await get_assistant_session(id, int(new(Date).getTime()));  # jac:ignore[W2001]
        if got is not None {
            sid = id;
            view = got;
            scope = got.session.scope if (got.session.scope == "all" or got.session.project or here) else "all";
            listing = False;
        }
    }
    def pick_session(id: str) { open_session(id); }
    async def drop_session(id: str) -> None {
        await delete_assistant_session(id);
        if id == sid { sid = ""; view = None; }
        load_list();
    }
    def delete_session(id: str) { drop_session(id); }
    async def do_rename(id: str) -> None {
        name = window.prompt("Name this session");
        if name {
            got = await rename_assistant_session(id, str(name));
            if got is not None and id == sid { view = got; }
            load_list();
        }
    }
    def rename_session(id: str) { do_rename(id); }
    def new_chat(e: MouseEvent) { sid = ""; view = None; error = ""; listing = False; scope = default_scope(); }
    def toggle_list(e: MouseEvent) { listing = not listing; if listing { load_list(); } }
    def pick_scope(v: str) { scope = v; }

    async def send(msg: str) -> None {
        busy = True;
        pending = msg;
        error = "";
        text = "";
        try {
            id = sid;
            if not id {
                made = await new_assistant_session(scope, project);
                id = made.session.id;
                sid = id;
                view = made;
            }
            got = await send_assistant_message(id, msg, scope, project, str(focus["tab"] or ""), str(focus["run"] or ""),
                                               str(focus["task"] or ""), str(focus["file"] or ""), str(focus["change"] or ""));
            view = got;
            error = got.error;
            last = got.messages[len(got.messages) - 1] if len(got.messages) > 0 else None;
            if last is not None and last.changed { emit("jach-changed"); }
            load_list();
        } except Exception as err {
            error = "Could not reach the assistant: " + str(err);
            text = msg;
        }
        pending = "";
        busy = False;
    }
    def go(e: MouseEvent) { if text.strip() and not busy { send(text); } }
    def typed(e: ChangeEvent) { text = str(e.target.value); }
    def on_key(e: KeyboardEvent) {
        if e.key == "Enter" and not e.shiftKey {
            e.preventDefault();
            if text.strip() and not busy { send(text); }
        }
    }
    def open_target(target: str) { navigate(target); }
    def shut(e: MouseEvent) { onClose(); }

    msgs: list[AssistantMsg] = view.messages if view is not None else [];
    model = view.model if view is not None else "";
    title = view.session.title if view is not None and view.session.title else "New chat";
    hint = {"page": "Works on what this page shows, in " + project + ".", "project": "Works on " + project + ": its requirement, runs and change requests.",
            "all": "Sees all your projects; can create projects."};

    <aside aria-label="Assistant" className="fixed inset-y-0 right-0 z-40 grid w-full grid-cols-[minmax(0,1fr)] grid-rows-[auto_minmax(0,1fr)_auto] border-l bg-card shadow-2xl sm:w-[420px] xl:w-[480px]">
        <header className="grid min-w-0 gap-2 border-b px-4 py-3">
            <div className="flex items-center gap-2">
                <h2 className="shrink-0 text-base font-semibold">Assistant</h2>
                <span className="min-w-0 flex-1 truncate text-sm text-muted-foreground">{title}</span>
                <button type="button" onClick={toggle_list} aria-expanded={listing} className={"shrink-0 rounded-md border px-2 py-1 text-xs " + ("bg-muted" if listing else "hover:bg-muted")}>Sessions</button>
                <button type="button" onClick={new_chat} className="shrink-0 rounded-md border px-2 py-1 text-xs hover:bg-muted">New</button>
                <button type="button" onClick={shut} title="Close" className="grid h-8 w-8 shrink-0 place-items-center rounded-md border hover:bg-muted">✕</button>
            </div>
            <div className="flex items-center gap-1" role="group" aria-label="Scope">
                {for (v, label) in SCOPES {
                    <ScopeButton key={v} value={v} label={label} active={scope == v} disabled={v != "all" and not project} onPick={pick_scope} />
                }}
            </div>
            <span className="text-xs text-muted-foreground">
                {hint[scope] + " " + (("Model: " + model + " · ") if model else "")}
                <Link to="/settings" className="text-blue-600 hover:underline">{"change model" if model else "Settings"}</Link>
            </span>
        </header>
        {if listing {
            <div className="grid min-w-0 content-start gap-2 overflow-y-auto px-4 py-4">
                {for s in sessions { <SessionItem key={s.id} s={s} active={s.id == sid} onPick={pick_session} onDelete={delete_session} onRename={rename_session} /> }}
                {if len(sessions) == 0 { <p className="text-sm text-muted-foreground">No sessions yet.</p> }}
            </div>
        } else {
            <div className="grid min-w-0 content-start gap-3 overflow-y-auto overflow-x-hidden px-4 py-4">
                {if len(msgs) == 0 and not pending {
                    <div className="grid gap-2 rounded-lg border bg-muted/40 px-3 py-2 text-sm leading-6">
                        <span>{"Ask me to find a project, explain why a run failed, describe a new app, or add a feature as a change request." if scope == "all" else "Ask me about this project, change its requirement, write a change request, or explain a failure."}</span>
                        <span className="text-xs text-muted-foreground">I answer with buttons that open the page or the file. Runs start only when you press Start in the run panel.</span>
                    </div>
                }}
                {for (i, m) in enumerate(msgs) { <MessageItem key={str(i)} m={m} onOpen={open_target} /> }}
                {if pending { <MessageItem m={AssistantMsg(role="user", text=pending)} onOpen={open_target} /> }}
                {if busy { <p className="text-sm text-muted-foreground">Working… (looking things up can take a minute)</p> }}
                {if error { <p className="rounded-md border border-red-200 bg-red-50 px-3 py-2 text-sm text-red-700">{error}</p> }}
                <div ref={endRef}></div>
            </div>
        }}
        <footer className="grid gap-2 border-t p-3">
            <textarea value={text} onChange={typed} onKeyDown={on_key} rows={3} disabled={busy}
                placeholder={"Open the reading list project…" if scope == "all" else "Add a rating to each book…"}
                className="resize-none rounded-md border bg-background px-2 py-1.5 text-sm" />
            <div className="flex items-center gap-2">
                <span className="text-xs text-muted-foreground">Enter sends, Shift+Enter adds a line</span>
                <span className="flex-1"></span>
                <button type="button" onClick={go} disabled={busy or not text.strip()} className="rounded-md bg-primary px-3 py-1.5 text-sm font-medium text-primary-foreground disabled:opacity-40">Send</button>
            </div>
        </footer>
    </aside>
}

"""One scope choice."""
def:pub ScopeButton(value: str, label: str, active: bool, disabled: bool, onPick: Callable[[str], None]) -> JsxElement {
    def pick(e: MouseEvent) { onPick(value); }
    <button type="button" onClick={pick} disabled={disabled} aria-pressed={active}
        className={"rounded-md px-2.5 py-1 text-xs disabled:opacity-40 " + ("bg-primary text-primary-foreground" if active else "border hover:bg-muted")}>{label}</button>
}
