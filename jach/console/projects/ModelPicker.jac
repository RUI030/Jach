"""A model picker: the models the console knows (running llama-servers, API models, signed-in command-line tools) and a free field for any other."""
import from .model { ModelChoice }

"""One model as a choice in the list."""
def option_label(c: ModelChoice) -> str {
    return c.label + ("" if c.ready else " (" + c.note + ")");
}

"""Kinds in the order the list shows them, with their group names."""
glob GROUPS: list[tuple[str, str]] = [("llama", "On this computer (llama-server)"), ("anthropic", "Claude API"), ("openai", "OpenAI API"),
                                      ("claude-cli", "Claude Code account"), ("codex-cli", "Codex account")];

"""One group of choices."""
def:pub ChoiceGroup(label: str, items: list[ModelChoice]) -> JsxElement {
    <optgroup label={label}>
        {for c in items { <option key={c.spec} value={c.spec} disabled={not c.ready}>{option_label(c)}</option> }}
    </optgroup>
}

"""The picker. An empty value shows `emptyLabel`; a value not in the list shows in the free field."""
def:pub ModelPicker(label: str, value: str, choices: list[ModelChoice], onValue: Callable[[str], None], emptyLabel: str = "Choose a model…", hint: str = "") -> JsxElement {
    has other: bool = False;
    known = [c.spec for c in choices];
    custom = other or (value != "" and value not in known);
    def pick(e: ChangeEvent) {
        v = str(e.target.value);
        if v == "__other" { other = True; return; }
        other = False;
        onValue(v);
    }
    def typed(e: ChangeEvent) { onValue(str(e.target.value)); }
    <label className="grid min-w-0 gap-1 text-sm">
        <span className="text-xs text-muted-foreground">{label}</span>
        <select value={"__other" if custom else value} onChange={pick} className="w-full min-w-0 rounded-md border bg-background px-2 py-1.5 text-sm">
            <option value="">{emptyLabel}</option>
            {for (kind, gl) in GROUPS {
                items = [c for c in choices if c.kind == kind];
                if len(items) > 0 { <ChoiceGroup key={kind} label={gl} items={items} /> }
            }}
            <option value="__other">Other (type an address or model)…</option>
        </select>
        {if custom {
            <input value={value} onChange={typed} placeholder="http://127.0.0.1:8791 or openai:gpt-5.1 or anthropic:claude-opus-5-5"
                className="rounded-md border bg-background px-2 py-1.5 font-mono text-xs" />
        }}
        {if hint { <span className="text-xs text-muted-foreground">{hint}</span> }}
    </label>
}
