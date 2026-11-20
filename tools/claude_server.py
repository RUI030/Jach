"""A model server backed by a Claude model, for the teacher (and for trying the harness with Claude as the student).

  python3 tools/claude_server.py <port> <log file> <work dir> <claude model id>

It serves the two endpoints the harness calls. /completion sends the exact rendered prompt to `claude -p` and returns
the assistant turn. /apply-template is passed on to a Qwen-template server (JACH_TEMPLATE_SERVER, default the student's
server on 127.0.0.1:8792), so Claude sees the same prompt the small model sees.
Claude is told only to continue the transcript as its assistant; it is never told it is a teacher."""
import json, os, sys, subprocess, time
from urllib.request import Request, urlopen
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
QWEN = os.environ.get("JACH_TEMPLATE_SERVER", "http://127.0.0.1:8792")
LOG = open(sys.argv[2], "a")
SYSTEM = ("The user message is a raw chat transcript in ChatML (<|im_start|>role ... <|im_end|>). "
          "It ends with an open assistant turn. Write only the text of that assistant turn, as the assistant in the transcript would. "
          "Make tool calls only in the <tool_call> XML format the transcript's system message describes; you have no other tools. "
          "Stop after the tool calls of this one turn; never write tool results or a next turn.")
import re
def to_qwen(text):
    """Claude sometimes writes its own <invoke name=X><parameter name=Y> form; rewrite it to the Qwen form the harness reads."""
    text = re.sub(r'<invoke name="([^"]+)">', r'<function=\1>', text)
    text = text.replace("</invoke>", "</function>")
    text = re.sub(r'<parameter name="([^"]+)">', r'<parameter=\1>\n', text)
    return text
class H(BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def do_POST(self):
        body = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        if self.path == "/apply-template":
            req = Request(QWEN + "/apply-template", data=json.dumps(body).encode(), headers={"Content-Type": "application/json"})
            out = json.loads(urlopen(req, timeout=120).read())
        else:
            t0 = time.time()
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
