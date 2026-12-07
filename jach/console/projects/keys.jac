"""Where the console keeps its model settings and API keys: runs/.console/settings.json, readable by this user only."""
import os;
import json;
import from .store { runs_dir }
import from .llm { clis }

glob KEY_NAMES: list[str] = ["OPENAI_API_KEY", "ANTHROPIC_API_KEY", "OPENAI_BASE_URL"];

def settings_file -> str {
    d = os.path.join(runs_dir(), ".console");
    os.makedirs(d, exist_ok=True);
    return os.path.join(d, "settings.json");
}

"""The saved settings, with defaults: the assistant uses Claude Code's signed-in account when `claude` is installed."""
def load_settings -> dict[str, any] {
    try { d = json.loads(open(settings_file()).read()); } except Exception { d = {}; }
    if not d.get("assistant_model") {
        d["assistant_model"] = "claude-cli:sonnet" if clis()["claude-cli"] else "";
    }
    if "keys" not in d { d["keys"] = {}; }
    return d;
}

def save_settings_file(d: dict[str, any]) {
    p = settings_file();
    tmp = p + ".tmp";
    with open(tmp, "w") as f { f.write(json.dumps(d, indent=1)); }
    os.chmod(tmp, 0o600);
    os.replace(tmp, p);
}

"""The saved API keys (and OpenAI base address), for model calls and for the runs the console starts."""
def saved_keys -> dict[str, str] {
    k = load_settings()["keys"];
    return {n: str(k.get(n, "")) for n in KEY_NAMES if k.get(n)};
}
