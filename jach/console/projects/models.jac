"""Start, watch and stop llama.cpp model servers (`llama-server`) for the harness, which needs llama-server's own /completion and /apply-template endpoints.
Servers the console started are kept in runs/.console/models.json, each one's output in runs/.console/models/<id>.log.
Settings (environment of the console): JACH_LLAMA_SERVER (the llama-server binary), JACH_MODEL_DIRS (extra folders to look for .gguf files, separated by ':')."""
import os;
import re;
import json;
import time;
import shutil;
import signal;
import socket;
import subprocess;
import from urllib.request { urlopen }
import from .model { ModelFile, ModelServer, GpuInfo, ModelsView }
import from .launch { PROCS, is_alive, console_dir }

"""Ports probed for llama-servers the console did not start."""
glob PROBE_PORTS: list[int] = [8791, 8792, 8793, 8794, 8796, 8797, 8798, 8799, 8080];
"""Model files found, and when (the folders are walked at most every 30 seconds)."""
glob FILE_CACHE: dict[str, any] = {"at": 0.0, "files": []};

"""The llama-server binary: JACH_LLAMA_SERVER, else the one on PATH, else a usual build folder; empty when none is found."""
def llama_binary() -> str {
    env = os.environ.get("JACH_LLAMA_SERVER", "");
    if env and os.path.isfile(env) { return env; }
    found = shutil.which("llama-server");
    if found { return found; }
    home = os.path.expanduser("~");
    for p in [os.path.join(home, ".unsloth", "llama.cpp", "build", "bin", "llama-server"), os.path.join(home, "llama.cpp", "build", "bin", "llama-server")] {
        if os.path.isfile(p) { return p; }
    }
    return "";
}

"""The folders searched for .gguf files: JACH_MODEL_DIRS, then the usual download and export folders."""
def model_folders() -> list[str] {
    home = os.path.expanduser("~");
    extra = [p for p in os.environ.get("JACH_MODEL_DIRS", "").split(":") if p];
    usual = [os.path.join(home, ".cache", "huggingface", "hub"), os.path.join(home, ".cache", "llama.cpp"), os.path.join(home, "models"),
             os.path.join(home, ".unsloth", "studio", "exports"), os.path.join(home, ".lmstudio", "models")];
    allf = extra + usual;
    return [p for p in allf if os.path.isdir(p)];
}

"""Whether a .gguf file is a chat model (not a vision projector, draft head, speech model or LoRA adapter)."""
def is_chat_model(name: str) -> bool {
    low = name.lower();
    for bad in ["mmproj", "mtp-", "whisper", "adapter", "lora", "embed"] { if bad in low { return False; } }
    return True;
}

"""Every chat model .gguf file in the model folders, largest folder first by name; split files list only their first part."""
def model_files() -> list[ModelFile] {
    if time.time() - float(FILE_CACHE["at"]) < 30 { return FILE_CACHE["files"]; }
    out: list[ModelFile] = [];
    seen: list[str] = [];
    for top in model_folders() {
        for (base, dirs, files) in os.walk(top, followlinks=True) {
            dirs[:] = [d for d in dirs if not d.startswith(".")];
            for f in files {
                if not f.endswith(".gguf") or not is_chat_model(f) { continue; }
                if re.search(r"-0000[2-9]-of-|-000[1-9]\d-of-", f) { continue; }
                full = os.path.join(base, f);
                real = os.path.realpath(full);
                if real in seen { continue; }
                try { size = os.path.getsize(real); } except Exception { continue; }
                if size < 100 * 1024 * 1024 { continue; }
                seen.append(real);
                # A Hugging Face cache path names its repository: models--owner--name/snapshots/<hash>/file.
                m = re.search(r"models--([^/]+)--([^/]+)/", full);
                folder = (m.group(1) + "/" + m.group(2)) if m else os.path.basename(base);
                out.append(ModelFile(path=full, name=f[:-5], folder=folder, size_gb=round(size / 1e9, 1)));
            }
        }
    }
    out = sorted(out, key=lambda (f: ModelFile) -> str { return f.folder.lower() + "/" + f.name.lower(); });
    FILE_CACHE["at"] = time.time();
    FILE_CACHE["files"] = out;
    return out;
}

"""Memory of each NVIDIA GPU, from nvidia-smi; empty when there is none."""
def gpus() -> list[GpuInfo] {
    try {
        r = subprocess.run(["nvidia-smi", "--query-gpu=name,memory.used,memory.total", "--format=csv,noheader,nounits"],
                           capture_output=True, text=True, timeout=5);
    } except Exception { return []; }
    out: list[GpuInfo] = [];
    for ln in r.stdout.strip().split("\n") {
        parts = [p.strip() for p in ln.split(",")];
        if len(parts) == 3 and parts[1].isdigit() and parts[2].isdigit() {
            out.append(GpuInfo(name=parts[0], used_mb=int(parts[1]), total_mb=int(parts[2])));
        }
    }
    return out;
}

"""Whether something accepts connections on a local port."""
def port_open(port: int) -> bool {
    try {
        with socket.create_connection(("127.0.0.1", port), timeout=0.3) { return True; }
    } except Exception { return False; }
}

"""What a llama-server on a port says: ready, loading (503 while the model loads), or unknown when it does not answer as one."""
def health(port: int) -> str {
    try {
        body = json.loads(urlopen(f"http://127.0.0.1:{port}/health", timeout=1).read());
        return "ready" if body.get("status") == "ok" else "loading";
    } except Exception as err {
        return "loading" if "503" in str(err) else "unknown";
    }
}

"""The model file a llama-server on a port has loaded (from /props), or an empty string."""
def served_model(port: int) -> str {
    try {
        props = json.loads(urlopen(f"http://127.0.0.1:{port}/props", timeout=1).read());
        return str(props.get("model_path", "") or "");
    } except Exception { return ""; }
}

def models_file() -> str {
    return os.path.join(console_dir(), "models.json");
}

def load_servers() -> list[dict[str, any]] {
    try { return json.loads(open(models_file()).read()); } except Exception { return []; }
}

def save_servers(rows: list[dict[str, any]]) {
    tmp = models_file() + ".tmp";
    with open(tmp, "w") as f { f.write(json.dumps(rows, indent=1)); }
    os.replace(tmp, models_file());
}

"""The last lines of a model server's output."""
def server_log(server_id: str, lines: int = 25) -> str {
    p = os.path.join(console_dir(), "models", server_id + ".log");
    try { text = open(p, errors="replace").read()[-20000:]; } except Exception { return ""; }
    return "\n".join(text.split("\n")[-lines:]);
}

def to_server(row: dict[str, any]) -> ModelServer {
    alive = is_alive(row);
    port = int(row.get("port", 0) or 0);
    state = (health(port) if alive else "exited");
    if alive and state == "unknown" { state = "loading"; }
    return ModelServer(id=row["id"], url=f"http://127.0.0.1:{port}", port=port, model=str(row.get("model", "")), alias=str(row.get("alias", "")),
                       ctx=int(row.get("ctx", 0) or 0), gpu_layers=int(row.get("gpu_layers", 0) or 0), pid=int(row.get("pid", 0) or 0),
                       state=state, owned=True, started=float(row.get("started", 0.0) or 0.0), command=str(row.get("command", "")),
                       log_tail=server_log(row["id"]));
}

"""Every model server: the ones the console started (newest first; exited ones from the last day), then llama-servers found on the usual ports."""
def servers() -> list[ModelServer] {
    out: list[ModelServer] = [];
    used: list[int] = [];
    for row in reversed(load_servers()) {
        s = to_server(row);
        if s.state == "exited" and time.time() - s.started > 86400 { continue; }
        out.append(s);
        if s.state != "exited" { used.append(s.port); }
    }
    for port in PROBE_PORTS {
        if port in used or not port_open(port) { continue; }
        state = health(port);
        if state == "unknown" { continue; }
        path = served_model(port);
        out.append(ModelServer(id=f"port-{port}", url=f"http://127.0.0.1:{port}", port=port, model=path,
                               alias=os.path.basename(path)[:-5] if path.endswith(".gguf") else "", state=state, owned=False));
    }
    return out;
}

"""The first port from 8791 up that nothing listens on."""
def free_port() -> int {
    taken = [int(r.get("port", 0) or 0) for r in load_servers() if is_alive(r)];
    for port in range(8791, 8890) {
        if port not in taken and not port_open(port) { return port; }
    }
    return 0;
}

"""Everything the Models page shows. `stamp` only defeats the client's read cache."""
def:pub list_models(stamp: int) -> ModelsView {
    return ModelsView(servers=servers(), files=model_files(), gpus=gpus(), llama=llama_binary(), folders=model_folders(), free_port=free_port());
}

"""Only the model servers (for the run form, which needs no file scan)."""
def:pub list_model_servers(stamp: int) -> list[ModelServer] {
    return servers();
}

"""A start that did not happen: state refused, and the reason in log_tail."""
def refused(reason: str) -> ModelServer {
    return ModelServer(id="", state="refused", log_tail=reason);
}

"""Start llama-server on a .gguf file, on 127.0.0.1 only. When the file, the port or the binary is not usable, the result's state is refused and log_tail says why."""
def:pub start_model(path: str, port: int, ctx: int, gpu_layers: int) -> ModelServer | None {
    llama = llama_binary();
    # Check the name as given: a Hugging Face cache file is a symlink to a blob with no extension.
    full = os.path.abspath(os.path.expanduser(path.strip()));
    if not llama { return refused("llama-server was not found: put it on PATH or set JACH_LLAMA_SERVER."); }
    if not full.endswith(".gguf") or not os.path.isfile(full) { return refused(f"No .gguf file at {full}."); }
    if port < 1024 or port > 65535 { return refused(f"Port {port} is not between 1024 and 65535."); }
    if port_open(port) { return refused(f"Something already listens on port {port}."); }
    if ctx < 2048 { ctx = 65536; }
    alias = os.path.basename(path.strip())[:-5];
    server_id = time.strftime("%Y%m%d-%H%M%S") + f"-{port}";
    cmd = [llama, "-m", full, "--alias", alias, "--jinja", "-c", str(ctx), "-ngl", str(gpu_layers), "--host", "127.0.0.1", "--port", str(port)];
    folder = os.path.join(console_dir(), "models");
    os.makedirs(folder, exist_ok=True);
    logf = open(os.path.join(folder, server_id + ".log"), "w");
    shown = " ".join(cmd);
    logf.write(f"$ {shown}\n");
    logf.flush();
    proc = subprocess.Popen(cmd, stdin=subprocess.DEVNULL, stdout=logf, stderr=subprocess.STDOUT, start_new_session=True);
    PROCS[server_id] = proc;
    row = {"id": server_id, "model": path.strip(), "alias": alias, "port": port, "ctx": ctx, "gpu_layers": gpu_layers,
           "pid": proc.pid, "started": time.time(), "command": shown};
    rows = load_servers();
    rows.append(row);
    save_servers(rows);
    return to_server(row);
}

"""Stop a model server the console started (SIGINT, then SIGTERM, then SIGKILL)."""
def:pub stop_model(server_id: str) -> ModelServer | None {
    for r in load_servers() {
        if r["id"] != server_id { continue; }
        for sig in [signal.SIGINT, signal.SIGTERM, signal.SIGKILL] {
            if not is_alive(r) { break; }
            try { os.killpg(int(r["pid"]), sig); } except Exception { }
            waited = 0.0;
            while is_alive(r) and waited < 8.0 { time.sleep(0.25); waited += 0.25; }
        }
        return to_server(r);
    }
    return None;
}
