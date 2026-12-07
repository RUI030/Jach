"""The console's model settings: the model the assistant chats with, the model new runs use, and API keys.
Kept in runs/.console/settings.json (readable by this user only). The page sees whether a key is saved, never the key."""
import os;
import json;
import from .model { SettingsView, ModelChoice }
import from .keys { KEY_NAMES, load_settings, save_settings_file, saved_keys }
import from .models { servers }
import from .llm { chat, clis, spec_kind }

"""A key as the page may show it: its last four characters."""
def hint(key: str) -> str {
    return ("saved, ends in " + key[-4:]) if key else "";
}

"""The models the pickers offer: running llama-servers, the API models a key is saved for, and the signed-in command-line tools."""
def model_choices -> list[ModelChoice] {
    out: list[ModelChoice] = [];
    for s in servers() {
        if s.state == "exited" { continue; }
        out.append(ModelChoice(spec=s.url, label=(s.alias if s.alias else "llama-server") + " · " + s.url, kind="llama",
                               ready=s.state == "ready", note=("" if s.state == "ready" else "still loading")));
    }
    keys = saved_keys();
    has_openai = bool(keys.get("OPENAI_API_KEY") or os.environ.get("OPENAI_API_KEY") or keys.get("OPENAI_BASE_URL"));
    has_claude = bool(keys.get("ANTHROPIC_API_KEY") or os.environ.get("ANTHROPIC_API_KEY"));
    for m in ["claude-opus-5-5", "claude-sonnet-5-5", "claude-haiku-5-5"] {
        out.append(ModelChoice(spec="anthropic:" + m, label="Claude API · " + m, kind="anthropic", ready=has_claude,
                               note=("" if has_claude else "needs a Claude API key")));
    }
    for m in ["gpt-5.1", "gpt-5.1-mini"] {
        out.append(ModelChoice(spec="openai:" + m, label="OpenAI API · " + m, kind="openai", ready=has_openai,
                               note=("" if has_openai else "needs an OpenAI API key")));
    }
    found = clis();
    for m in ["opus", "sonnet", "haiku"] {
        out.append(ModelChoice(spec="claude-cli:" + m, label="Claude Code account · " + m, kind="claude-cli", ready=found["claude-cli"],
                               note=("" if found["claude-cli"] else "the claude command is not installed")));
    }
    out.append(ModelChoice(spec="codex-cli", label="Codex account · default model", kind="codex-cli", ready=found["codex-cli"],
                           note=("" if found["codex-cli"] else "the codex command is not installed")));
    return out;
}

def to_view(d: dict[str, any]) -> SettingsView {
    k = d["keys"];
    return SettingsView(assistant_model=str(d.get("assistant_model", "")), run_model=str(d.get("run_model", "")),
                        openai_key=hint(str(k.get("OPENAI_API_KEY", ""))), anthropic_key=hint(str(k.get("ANTHROPIC_API_KEY", ""))),
                        openai_base=str(k.get("OPENAI_BASE_URL", "")), choices=model_choices());
}

"""The Settings page. `stamp` only defeats the client's read cache."""
def:pub get_settings(stamp: int) -> SettingsView {
    return to_view(load_settings());
}

"""Save the settings. An empty key keeps the saved one; `clear` names keys to remove (OPENAI_API_KEY, ANTHROPIC_API_KEY)."""
def:pub save_settings(assistant_model: str, run_model: str, openai_key: str, anthropic_key: str, openai_base: str, clear: list[str]) -> SettingsView {
    d = load_settings();
    d["assistant_model"] = assistant_model.strip();
    d["run_model"] = run_model.strip();
    k = d["keys"];
    if openai_key.strip() { k["OPENAI_API_KEY"] = openai_key.strip(); }
    if anthropic_key.strip() { k["ANTHROPIC_API_KEY"] = anthropic_key.strip(); }
    if openai_base.strip() { k["OPENAI_BASE_URL"] = openai_base.strip(); } else { k.pop("OPENAI_BASE_URL", None); }
    for name in clear { k.pop(name, None); }
    save_settings_file(d);
    return to_view(d);
}

"""Send a model one short message and report what happened, so a key or a model name can be checked from the page."""
def:pub test_model(spec: str) -> str {
    if not spec_kind(spec) { return "error: `" + spec + "` is not a model this console knows."; }
    try {
        r = chat(spec, "You are a test. Reply with the single word OK.", [{"role": "user", "content": "Reply with OK."}], 200, 0.2, saved_keys(), 180);
        return "ok: the model replied " + json.dumps(str(r["text"]).strip()[:80]);
    } except Exception as err {
        return "error: " + str(err)[:400];
    }
}
