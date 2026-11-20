"""A model server backed by a large model, for the teacher.

  python3 tools/teacher_server.py <port> <log file> <work dir> <model>
<model> is `codex` or `codex:<model id>` for Codex (`codex exec`, read-only sandbox, no commands), or a Claude model id.

It serves the two endpoints the harness calls. /completion sends the exact rendered prompt to `claude -p` and returns
the assistant turn. /apply-template is passed on to a Qwen-template server (JACH_TEMPLATE_SERVER, default the student's
server on 127.0.0.1:8792), so Claude sees the same prompt the small model sees.
It is told to continue the transcript as its assistant and to write Jac; it is never told it is a teacher."""
import json, os, sys, subprocess, time
from urllib.request import Request, urlopen
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
QWEN = os.environ.get("JACH_TEMPLATE_SERVER", "http://127.0.0.1:8792")
LOG = open(sys.argv[2], "a")
SYSTEM = ("The user message is a raw chat transcript in ChatML (<|im_start|>role ... <|im_end|>). "
          "It ends with an open assistant turn. Write only the text of that assistant turn, as the assistant in the transcript would. "
          "Make tool calls only in the <tool_call> XML format the transcript's system message describes; you have no other tools. "
          "Stop after the tool calls of this one turn; never write tool results or a next turn. "
          "The project is a Jac web app (jaclang 0.36.1): every line of code you write is Jac, not Python and not JavaScript or React. "
          "Use the Jac syntax that the system message's guides and the files in the transcript show.")
CODEX_NOTE = ("Do not run any command or read any file: everything you need is in the transcript below. "
              "Reply with the text of the next assistant turn only.\n\n")
import re
def to_qwen(text):
    """Claude sometimes writes its own <invoke name=X><parameter name=Y> form; rewrite it to the Qwen form the harness reads."""
    text = re.sub(r'<invoke name="([^"]+)">', r'<function=\1>', text)
    text = text.replace("</invoke>", "</function>")
    text = re.sub(r'<parameter name="([^"]+)">', r'<parameter=\1>\n', text)
    return text
def codex_turn(prompt):
    """One assistant turn from Codex: a read-only sandbox in an empty folder, nothing kept, the last message as the reply."""
    empty = os.path.join(sys.argv[3], "codex-cwd")
    os.makedirs(empty, exist_ok=True)
    out_file = os.path.join(sys.argv[3], f"codex-last-{os.getpid()}-{time.time_ns()}.txt")
    cmd = ["codex", "exec", "-s", "read-only", "-C", empty, "--skip-git-repo-check", "--ephemeral", "-o", out_file]
    if ":" in sys.argv[4]:
        cmd += ["-m", sys.argv[4].split(":", 1)[1]]
    p = subprocess.run(cmd + [SYSTEM + "\n\n" + CODEX_NOTE + prompt], capture_output=True, text=True, timeout=900, stdin=subprocess.DEVNULL)
    text = open(out_file).read() if os.path.isfile(out_file) else ""
    if os.path.isfile(out_file):
        os.remove(out_file)
    return text, ({} if text else {"error": (p.stdout + p.stderr)[-500:]})
class H(BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def do_POST(self):
        body = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        if self.path == "/apply-template":
            req = Request(QWEN + "/apply-template", data=json.dumps(body).encode(), headers={"Content-Type": "application/json"})
            out = json.loads(urlopen(req, timeout=120).read())
        else:
            t0 = time.time()
            if sys.argv[4].startswith("codex"):
                text, usage = codex_turn(body["prompt"])
            else:
                p = subprocess.run(["claude", "-p", "--model", sys.argv[4], "--tools", "", "--system-prompt", SYSTEM,
                                    "--no-session-persistence", "--strict-mcp-config", "--output-format", "json"],
                                   input=body["prompt"], capture_output=True, text=True, timeout=900, cwd=sys.argv[3])
                try:
                    r = json.loads(p.stdout); text = r.get("result", ""); usage = r.get("usage", {})
                except Exception:
                    text = ""; usage = {"error": (p.stdout + p.stderr)[-500:]}
            text = to_qwen(text.split("<|im_end|>")[0])
            LOG.write(json.dumps({"secs": round(time.time() - t0), "prompt_chars": len(body["prompt"]), "usage": usage, "text": text}) + "\n"); LOG.flush()
            out = {"content": text, "tokens_predicted": usage.get("output_tokens", 0), "tokens_evaluated": usage.get("input_tokens", 0), "truncated": False, "stop_type": "eos"}
        data = json.dumps(out).encode()
        self.send_response(200); self.send_header("Content-Type", "application/json"); self.send_header("Content-Length", str(len(data))); self.end_headers(); self.wfile.write(data)
ThreadingHTTPServer(("127.0.0.1", int(sys.argv[1])), H).serve_forever()
