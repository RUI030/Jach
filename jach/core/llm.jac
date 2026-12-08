"""One chat call to any model the harness or the console can use, named by a model spec:

  http://127.0.0.1:8791            a llama.cpp llama-server (its OpenAI-style /v1/chat/completions)
  openai:<model>                   the OpenAI API (OPENAI_API_KEY; OPENAI_BASE_URL for another OpenAI-style server)
  anthropic:<model>                the Claude API (ANTHROPIC_API_KEY), e.g. anthropic:claude-opus-5-5
  claude-cli:<model>               `claude -p` with the signed-in Claude Code account, e.g. claude-cli:sonnet
  codex-cli or codex-cli:<model>   `codex exec` with the signed-in Codex account

Keys come from `keys` when given, else from the environment. The console links this file as jach/console/projects/llm.jac."""
import os;
import json;
import shutil;
import subprocess;
import tempfile;
import time;
import from urllib.request { Request, urlopen }
import from urllib.error { HTTPError }

glob DEFAULT_MODELS: dict[str, str] = {"openai": "gpt-5.1", "anthropic": "claude-opus-5-5", "claude-cli": "sonnet", "codex-cli": ""};

"""The kind of a model spec: llama, openai, anthropic, claude-cli or codex-cli; empty when it is none of them."""
def spec_kind(spec: str) -> str {
    s = spec.strip();
    if s.startswith("http://") or s.startswith("https://") { return "llama"; }
    kind = s.split(":", 1)[0];
    return kind if kind in DEFAULT_MODELS else "";
}

"""The model id after the kind, or the kind's default."""
def spec_model(spec: str) -> str {
    s = spec.strip();
    kind = spec_kind(s);
    if kind == "llama" { return ""; }
    m = s.split(":", 1)[1].strip() if ":" in s else "";
    return m if m else DEFAULT_MODELS.get(kind, "");
}

def key_of(keys: dict, name: str) -> str {
    return str(keys.get(name, "") or os.environ.get(name, "") or "");
}

"""POST JSON and read JSON; an HTTP error is raised with the server's own message."""
def post_json(url: str, body: dict, headers: dict, timeout: int) -> dict[str, any] {
    req = Request(url, data=json.dumps(body).encode(), headers={"Content-Type": "application/json", **headers});
    try {
        return json.loads(urlopen(req, timeout=timeout).read());
    } except HTTPError as e {
        detail = "";
        try { detail = e.read().decode(errors="replace")[:600]; } except Exception { }
        raise RuntimeError(f"{url} answered {e.code}: {detail}");
    }
}

"""Messages and a system text as one transcript, for the command-line models, which take a single prompt."""
def as_transcript(system: str, messages: list[dict]) -> str {
    if len(messages) == 1 and messages[0]["role"] == "user" { return str(messages[0]["content"]); }
    parts = [f"[{m['role']}]\n{m['content']}" for m in messages];
    return "\n\n".join(parts) + "\n\n[assistant]\n";
}

def run_claude_cli(model: str, system: str, prompt: str, timeout: int) -> dict {
    if not shutil.which("claude") { raise RuntimeError("the claude command was not found; install Claude Code and sign in"); }
    cmd = ["claude", "-p", "--model", model, "--tools", "", "--system-prompt", system, "--no-session-persistence",
           "--strict-mcp-config", "--output-format", "json"];
    p = subprocess.run(cmd, input=prompt, capture_output=True, text=True, timeout=timeout, cwd=tempfile.gettempdir());
    try { r = json.loads(p.stdout); } except Exception { raise RuntimeError("claude -p failed: " + (p.stdout + p.stderr)[-500:]); }
    if r.get("is_error") { raise RuntimeError("claude -p: " + str(r.get("result", ""))[:500]); }
    u: dict = r.get("usage", {}) or {};
    return {"text": str(r.get("result", "")), "in": int(u.get("input_tokens", 0) or 0), "out": int(u.get("output_tokens", 0) or 0), "truncated": False};
}

def run_codex_cli(model: str, system: str, prompt: str, timeout: int) -> dict {
    if not shutil.which("codex") { raise RuntimeError("the codex command was not found; install Codex and sign in"); }
    work = tempfile.mkdtemp(prefix="jach-codex-");
    out_file = os.path.join(work, "last.txt");
    cmd = ["codex", "exec", "-s", "read-only", "-C", work, "--skip-git-repo-check", "--ephemeral", "-o", out_file];
    if model { cmd += ["-m", model]; }
    # JACH_CODEX_EFFORT=low|medium|high: Codex reasoning effort for this run (its config default otherwise).
    if os.environ.get("JACH_CODEX_EFFORT", "") { cmd += ["-c", "model_reasoning_effort=" + os.environ["JACH_CODEX_EFFORT"]]; }
    # Not "do not read any file: everything you need is below": Sol took that as a ban on the transcript's own `read` tool and
    # answered in prose asking for files (150 refused replies, decided 2026-12-07). Only its own shell is off limits.
    note = ("Do not run shell commands or open files in your own folder: it is empty and is not the project. The project is read "
        + "and changed only through the tool calls of the transcript below (`list`, `read`, `search`, `edit`, ...): writing a "
        + "<tool_call> in your answer is how you call them, and their results come back in the next turn. Reply with the text "
        + "of your answer only.\n\n");
    # The prompt goes on stdin (`-`): one argv string is capped at 128 KiB on Linux, and a preloaded reference passes that.
    p = subprocess.run(cmd + ["-"], input=system + "\n\n" + note + prompt, capture_output=True, text=True, timeout=timeout);
    text = open(out_file).read() if os.path.isfile(out_file) else "";
    shutil.rmtree(work, ignore_errors=True);
    if not text { raise RuntimeError("codex exec gave no answer: " + (p.stdout + p.stderr)[-500:]); }
    return {"text": text, "in": 0, "out": 0, "truncated": False};
}

"""One reply from the model a spec names. `messages` are {role: user|assistant, content: str}.
Returns {text, in, out, truncated}; raises RuntimeError with a readable reason when the call fails."""
def chat(spec: str, system: str, messages: list[dict], max_tokens: int = 8000, temperature: float = 0.6, keys: dict = {}, timeout: int = 900) -> dict {
    kind = spec_kind(spec);
    model = spec_model(spec);
    if kind == "llama" {
        body: dict = {"messages": [{"role": "system", "content": system}] + messages, "max_tokens": max_tokens, "temperature": temperature};
        r = post_json(spec.strip().rstrip("/") + "/v1/chat/completions", body, {}, timeout);
        c: dict = r["choices"][0];
        u: dict = r.get("usage", {}) or {};
        msg: dict = c["message"];
        return {"text": str(msg.get("content", "") or ""), "in": int(u.get("prompt_tokens", 0) or 0),
                "out": int(u.get("completion_tokens", 0) or 0), "truncated": c.get("finish_reason") == "length"};
    }
    if kind == "openai" {
        key = key_of(keys, "OPENAI_API_KEY");
        base = (str(keys.get("OPENAI_BASE_URL", "") or os.environ.get("OPENAI_BASE_URL", "")) or "https://api.openai.com/v1").rstrip("/");
        if not key and "api.openai.com" in base { raise RuntimeError("no OpenAI API key: add one on the Settings page"); }
        # Reasoning models refuse a temperature, so none is sent.
        body: dict = {"model": model, "messages": [{"role": "system", "content": system}] + messages, "max_completion_tokens": max_tokens};
        r = post_json(base + "/chat/completions", body, {"Authorization": f"Bearer {key}"} if key else {}, timeout);
        c: dict = r["choices"][0];
        u: dict = r.get("usage", {}) or {};
        msg: dict = c["message"];
        return {"text": str(msg.get("content", "") or ""), "in": int(u.get("prompt_tokens", 0) or 0),
                "out": int(u.get("completion_tokens", 0) or 0), "truncated": c.get("finish_reason") == "length"};
    }
    if kind == "anthropic" {
        key = key_of(keys, "ANTHROPIC_API_KEY");
        if not key { raise RuntimeError("no Claude API key: add one on the Settings page"); }
        # Current Claude models refuse temperature and choose their own thinking, so neither is sent.
        body: dict = {"model": model, "max_tokens": max_tokens, "system": system, "messages": messages};
        r = post_json("https://api.anthropic.com/v1/messages", body, {"x-api-key": key, "anthropic-version": "2023-06-01"}, timeout);
        if r.get("stop_reason") == "refusal" { raise RuntimeError("the Claude model declined this request"); }
        blocks: list[dict[str, any]] = r.get("content", []);
        text = "".join([str(b.get("text", "")) for b in blocks if b.get("type") == "text"]);
        u: dict = r.get("usage", {}) or {};
        return {"text": text, "in": int(u.get("input_tokens", 0) or 0), "out": int(u.get("output_tokens", 0) or 0),
                "truncated": r.get("stop_reason") == "max_tokens"};
    }
    if kind == "claude-cli" { return run_claude_cli(model, system, as_transcript(system, messages), timeout); }
    if kind == "codex-cli" { return run_codex_cli(model, system, as_transcript(system, messages), timeout); }
    raise RuntimeError(f"unknown model `{spec}`: use a llama-server address, openai:<model>, anthropic:<model>, claude-cli:<model> or codex-cli");
}

"""Whether each command-line model is installed: {claude-cli: bool, codex-cli: bool}."""
def clis -> dict {
    return {"claude-cli": bool(shutil.which("claude")), "codex-cli": bool(shutil.which("codex"))};
}
