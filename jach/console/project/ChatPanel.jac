"""The assistant panel: a chat on the right about one spec (the project's requirement or a change request).
The assistant asks what the user wants and writes it into the spec, which the page shows beside the chat."""
import from "react" { useEffect, useRef }
import from "@jac/runtime" { Link }
import from ..projects.model { ChatView, ChatMsg }
import from ..projects.chat { get_chat, send_chat, clear_chat }

"""One chat bubble."""
def:pub Bubble(m: ChatMsg) -> JsxElement {
    mine = m.role == "user";
    <div className={"flex " + ("justify-end" if mine else "justify-start")}>
        <div className={"max-w-[85%] whitespace-pre-wrap break-words rounded-lg px-3 py-2 text-sm leading-6 " + ("bg-primary text-primary-foreground" if mine else "border bg-muted/40")}>
            {m.text}
            {if m.changed { <div className="mt-1 text-xs font-medium text-emerald-700">Updated the spec</div> }}
        </div>
    </div>
}

"""The panel. `onChanged` is called when an answer changed the spec, so the page can show it."""
def:pub ChatPanel(specId: str, specTitle: str, kind: str, onClose: Callable[[], None], onChanged: Callable[[], None]) -> JsxElement {
    has view: ChatView | None = None,
        text: str = "",
        pending: str = "",
        busy: bool = False,
        error: str = "";
    endRef = useRef(None);

    async can with (specId) entry {
        view = None;
        error = "";
        view = await get_chat(specId, int(new(Date).getTime()));  # jac:ignore[W2001]
    }

    useEffect(lambda {
        if endRef.current { endRef.current.scrollIntoView({"block": "end"}); }
    }, [view, pending, busy]);

    async def send(msg: str) -> None {
        busy = True;
        pending = msg;
        error = "";
        text = "";
        try {
            got = await send_chat(specId, msg);
            view = got;
            error = got.error;
            last = got.messages[len(got.messages) - 1] if len(got.messages) > 0 else None;
            if last is not None and last.changed { onChanged(); }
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
    def start(e: MouseEvent) { send(""); }
    async def wipe() -> None { view = await clear_chat(specId); }
    def clear(e: MouseEvent) { wipe(); }
    def shut(e: MouseEvent) { onClose(); }

    msgs: list[ChatMsg] = view.messages if view is not None else [];
    model = view.model if view is not None else "";
    intro = ("Tell me about the app you want: what it is for and what someone does on the page. I will write the requirement and the browser checks, and ask about anything missing."
             if kind == "base" else
             "Tell me what should change in this app. I will write the change request: what changes, the new checks, and which old checks no longer hold.");

    <aside aria-label="Assistant" className="fixed inset-y-0 right-0 z-30 grid w-full grid-cols-[minmax(0,1fr)] grid-rows-[auto_minmax(0,1fr)_auto] border-l bg-card shadow-2xl sm:w-[420px] xl:w-[480px]">
        <header className="grid min-w-0 gap-0.5 border-b px-4 py-3">
            <div className="flex items-center gap-2">
                <h2 className="shrink-0 text-base font-semibold">Assistant</h2>
                <span className="min-w-0 flex-1 truncate text-sm text-muted-foreground">{("Requirement · " if kind == "base" else "Change request · ") + specTitle}</span>
                {if len(msgs) > 0 { <button type="button" onClick={clear} title="Start the chat over (the spec stays)" className="shrink-0 whitespace-nowrap rounded-md border px-2 py-1 text-xs hover:bg-muted">New chat</button> }}
                <button type="button" onClick={shut} title="Close" className="grid h-8 w-8 shrink-0 place-items-center rounded-md border hover:bg-muted">✕</button>
            </div>
            <span className="text-xs text-muted-foreground">
                {("Model: " + model + " · ") if model else ""}
                <Link to="/settings" className="text-blue-600 hover:underline">{"change" if model else "Choose a model in Settings"}</Link>
            </span>
        </header>
        <div className="grid min-w-0 content-start gap-3 overflow-y-auto overflow-x-hidden px-4 py-4">
            <Bubble m={ChatMsg(role="assistant", text=intro)} />
            {for (i, m) in enumerate(msgs) { <Bubble key={str(i)} m={m} /> }}
            {if pending { <Bubble m={ChatMsg(role="user", text=pending)} /> }}
            {if busy { <p className="text-sm text-muted-foreground">The assistant is writing…</p> }}
            {if error { <p className="rounded-md border border-red-200 bg-red-50 px-3 py-2 text-sm text-red-700">{error}</p> }}
            <div ref={endRef}></div>
        </div>
        <footer className="grid gap-2 border-t p-3">
            <textarea value={text} onChange={typed} onKeyDown={on_key} rows={3} disabled={busy}
                placeholder={"Describe the app you want…" if kind == "base" else "Describe what should change…"}
                className="resize-none rounded-md border bg-background px-2 py-1.5 text-sm" />
            <div className="flex items-center gap-2">
                <span className="text-xs text-muted-foreground">Enter sends, Shift+Enter adds a line</span>
                <span className="flex-1"></span>
                {if len(msgs) == 0 and not busy { <button type="button" onClick={start} className="rounded-md border px-3 py-1.5 text-sm hover:bg-muted">Ask me questions</button> }}
                <button type="button" onClick={go} disabled={busy or not text.strip()} className="rounded-md bg-primary px-3 py-1.5 text-sm font-medium text-primary-foreground disabled:opacity-40">Send</button>
            </div>
        </footer>
    </aside>
}
