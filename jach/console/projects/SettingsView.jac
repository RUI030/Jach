"""The Settings page: the assistant's model, the default model for new runs, and API keys."""
import from .model { SettingsView, ModelChoice }
import from .settings { get_settings, save_settings, test_model }
import from .ModelPicker { ModelPicker }
import from ..project.bits { Panel }

"""A password field for an API key, with what is saved now and a Remove button."""
def:pub KeyField(label: str, saved: str, value: str, placeholder: str, onValue: Callable[[str], None], onRemove: Callable[[], None]) -> JsxElement {
    def typed(e: ChangeEvent) { onValue(str(e.target.value)); }
    def remove(e: MouseEvent) { onRemove(); }
    <label className="grid gap-1 text-sm">
        <span className="text-xs text-muted-foreground">{label}</span>
        <div className="flex gap-2">
            <input type="password" autoComplete="off" value={value} onChange={typed} placeholder={("Saved. Type a new key to replace it" if saved else placeholder)}
                className="min-w-0 flex-1 rounded-md border bg-background px-2 py-1.5 font-mono text-xs" />
            {if saved { <button type="button" onClick={remove} className="rounded-md border px-2 py-1 text-xs text-red-700 hover:bg-red-50">Remove</button> }}
        </div>
        <span className="text-xs text-muted-foreground">{saved if saved else "not saved"}</span>
    </label>
}

"""The Settings page."""
def:pub SettingsScreen() -> JsxElement {
    has view: SettingsView | None = None,
        assistant: str = "",
        runModel: str = "",
        openaiKey: str = "",
        anthropicKey: str = "",
        openaiBase: str = "",
        clear: list[str] = [],
        busy: bool = False,
        saved: str = "",
        testing: str = "",
        testResult: str = "";

    async can with entry {
        got = await get_settings(0);
        view = got;
        assistant = got.assistant_model;
        runModel = got.run_model;
        openaiBase = got.openai_base;
    }

    def set_assistant(v: str) { assistant = v; saved = ""; }
    def set_run(v: str) { runModel = v; saved = ""; }
    def set_openai(v: str) { openaiKey = v; saved = ""; }
    def set_anthropic(v: str) { anthropicKey = v; saved = ""; }
    def set_base(e: ChangeEvent) { openaiBase = str(e.target.value); saved = ""; }
    def drop_openai() { clear = clear + ["OPENAI_API_KEY"]; save(); }
    def drop_anthropic() { clear = clear + ["ANTHROPIC_API_KEY"]; save(); }

    async def save() -> None {
        busy = True;
        got = await save_settings(assistant, runModel, openaiKey, anthropicKey, openaiBase, clear);
        view = got;
        openaiKey = "";
        anthropicKey = "";
        clear = [];
        busy = False;
        saved = "Saved.";
    }
    def go_save(e: MouseEvent) { save(); }

    async def test(spec: str) -> None {
        testing = spec;
        testResult = "";
        r = await test_model(spec);
        testResult = spec + ": " + r;
        testing = "";
    }
    def test_assistant(e: MouseEvent) { if assistant { test(assistant); } }
    def test_run(e: MouseEvent) { if runModel { test(runModel); } }

    if view is None { return <p className="text-sm text-muted-foreground">Reading settings…</p>; }
    v: SettingsView = view;
    choices: list[ModelChoice] = v.choices;

    <div className="grid max-w-3xl gap-4">
        <div className="grid gap-1">
            <h1 className="text-xl font-bold">Settings</h1>
            <p className="text-sm text-muted-foreground">Which models the console uses. Keys stay on this computer, in runs/.console/settings.json, and are passed to the runs the console starts.</p>
        </div>
        <Panel title="Models">
            <div className="grid gap-4">
                <div className="grid gap-2">
                    <ModelPicker label="Assistant (the chat that writes requirements and change requests)" value={assistant} choices={choices} onValue={set_assistant}
                        hint="A strong model works best here; it only writes the requirement and the checks, not the app." />
                    <div><button type="button" onClick={test_assistant} disabled={not assistant or testing != ""} className="rounded-md border px-2 py-1 text-xs hover:bg-muted disabled:opacity-40">{"Testing…" if testing and testing == assistant else "Test this model"}</button></div>
                </div>
                <div className="grid gap-2">
                    <ModelPicker label="Default model for new runs (the model that writes the app)" value={runModel} choices={choices} onValue={set_run} emptyLabel="None: pick it in each run"
                        hint="The run form starts with this model; you can still change it per run." />
                    <div><button type="button" onClick={test_run} disabled={not runModel or testing != ""} className="rounded-md border px-2 py-1 text-xs hover:bg-muted disabled:opacity-40">{"Testing…" if testing and testing == runModel else "Test this model"}</button></div>
                </div>
                {if testResult { <p className={"break-all text-sm " + ("text-emerald-700" if ": ok:" in testResult else "text-red-600")}>{testResult}</p> }}
            </div>
        </Panel>
        <Panel title="API keys">
            <div className="grid gap-4">
                <KeyField label="Claude API key (ANTHROPIC_API_KEY)" saved={v.anthropic_key} value={anthropicKey} placeholder="sk-ant-…" onValue={set_anthropic} onRemove={drop_anthropic} />
                <KeyField label="OpenAI API key (OPENAI_API_KEY)" saved={v.openai_key} value={openaiKey} placeholder="sk-…" onValue={set_openai} onRemove={drop_openai} />
                <label className="grid gap-1 text-sm">
                    <span className="text-xs text-muted-foreground">OpenAI-style server address (optional, OPENAI_BASE_URL), for another provider with the same API</span>
                    <input value={openaiBase} onChange={set_base} placeholder="https://api.openai.com/v1" className="rounded-md border bg-background px-2 py-1.5 font-mono text-xs" />
                </label>
                <p className="text-xs text-muted-foreground">Without keys you can still use a llama-server from the Models page, or the Claude Code and Codex accounts this computer is signed in to.</p>
            </div>
        </Panel>
        <div className="flex items-center gap-3">
            <button type="button" onClick={go_save} disabled={busy} className="rounded-md bg-primary px-3 py-1.5 text-sm font-medium text-primary-foreground disabled:opacity-40">{"Saving…" if busy else "Save settings"}</button>
            {if saved { <span className="text-sm text-emerald-700">{saved}</span> }}
        </div>
    </div>
}
