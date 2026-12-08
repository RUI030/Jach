"""The small model: exact prompt rendering, raw completion, our own tool-call parser (decision 0011)."""
import os;
import json;
import re;
import time;
import from urllib.request { Request, urlopen }
import from llm { chat, spec_kind }
import os;

glob REFERENCE: list[str] = [];

"""JACH_REFERENCE=<file>: Jac docs preloaded for a data-generation run. They go last in the system message, after the
tool list, wrapped in <jac_reference> ... </jac_reference>, so a training export can drop them and leave the rest byte-identical."""
def reference_text -> str {
    path = os.environ.get("JACH_REFERENCE", "");
    if not path { return ""; }
    if not REFERENCE { REFERENCE.append("\n\n" + open(path).read().strip()); }
    return REFERENCE[0];
}

"""POST to the model server. A timeout or a dropped connection is retried three times, after 10, 30 and 90 seconds,
so a busy or restarting server does not end the run; the fourth failure is raised."""
def post(url: str, body: dict) -> dict {
    req = Request(url, data=json.dumps(body).encode(), headers={"Content-Type": "application/json"});
    for wait_s in [10, 30, 90] {
        try { return json.loads(urlopen(req, timeout=600).read()); }
        except (OSError, TimeoutError) as e { print(f"    model server: {e}; retrying in {wait_s} s"); time.sleep(wait_s); }
    }
    return json.loads(urlopen(req, timeout=600).read());
}

"""Render messages and tools through the model's own chat template. A model that is not a llama-server (an API or
command-line model, see llm.jac) gets the same Qwen-style transcript rendered here, and continues it as its assistant."""
def render(server: str, messages: list[dict], tools: list[dict]) -> str {
    if spec_kind(server) != "llama" { return render_local(messages, tools); }
    prompt = post(server + "/apply-template", {"messages": messages, "tools": tools})["prompt"];
    # JACH_THINK=0: a template that opens the reply with <think> gets an empty think block, so the model answers at once.
    if os.environ.get("JACH_THINK", "1") == "0" and prompt.rstrip().endswith("<think>") {
        prompt = prompt.rstrip() + "\n\n</think>\n\n";
    }
    return prompt;
}

"""One tool call in the Qwen XML form the parser reads."""
def call_xml(name: str, args: dict) -> str {
    params = "".join([f"<parameter={k}>\n{v}\n</parameter>\n" for (k, v) in args.items()]);
    return f"<tool_call>\n<function={name}>\n{params}</function>\n</tool_call>";
}

"""The tools as the Qwen3-Coder template lists them in the system message."""
def tools_text(tools: list[dict]) -> str {
    out = "\n\n# Tools\n\nYou have access to the following functions:\n\n<tools>";
    for t in tools {
        f: dict = t["function"];
        out += f"\n<function>\n<name>{f['name']}</name>\n<description>{f.get('description', '')}</description>\n<parameters>";
        params: dict = f.get("parameters", {});
        props: dict = params.get("properties", {});
        for pname in props {
            pdef: dict = props[pname];
            out += f"\n<parameter>\n<name>{pname}</name>\n<type>{pdef.get('type', 'string')}</type>\n<description>{pdef.get('description', '')}</description>\n</parameter>";
        }
        out += f"\n<required>{json.dumps(params.get('required', []))}</required>\n</parameters>\n</function>";
    }
    out += ("\n</tools>\n\nIf you choose to call a function ONLY reply in the following format with NO suffix:\n\n"
            + "<tool_call>\n<function=example_function_name>\n<parameter=example_parameter_1>\nvalue_1\n</parameter>\n</function>\n</tool_call>\n\n"
            + "<IMPORTANT>\nReminder:\n- Function calls MUST follow the specified format: an inner <function=...></function> block must be nested within <tool_call></tool_call> XML tags\n"
            + "- Required parameters MUST be specified\n- You may provide optional reasoning for your function call in natural language BEFORE the function call, but NOT after\n</IMPORTANT>");
    return out;
}

"""Messages in ChatML with Qwen3-Coder's tool format, ending in an open assistant turn."""
def render_local(messages: list[dict], tools: list[dict]) -> str {
    out = "";
    i = 0;
    while i < len(messages) {
        m = messages[i];
        if m["role"] == "system" {
            out += "<|im_start|>system\n" + str(m["content"]) + (tools_text(tools) if tools else "") + reference_text() + "<|im_end|>\n";
        } elif m["role"] == "tool" {
            out += "<|im_start|>user";
            while i < len(messages) and messages[i]["role"] == "tool" {
                out += "\n<tool_response>\n" + str(messages[i]["content"]) + "\n</tool_response>";
                i += 1;
            }
            out += "<|im_end|>\n";
            continue;
        } elif m["role"] == "assistant" {
            calls = "\n".join([call_xml(str(c["function"]["name"]), dict(c["function"]["arguments"])) for c in m.get("tool_calls", [])]);
            body = str(m.get("content", "") or "");
            out += "<|im_start|>assistant\n" + body + ("\n" if body and calls else "") + calls + "<|im_end|>\n";
        } else {
            out += "<|im_start|>" + str(m["role"]) + "\n" + str(m["content"]) + "<|im_end|>\n";
        }
        i += 1;
    }
    return out + "<|im_start|>assistant\n";
}

"""What an API or command-line model is told about the rendered transcript (the same wording the teacher server uses)."""
glob CONTINUE: str = ("The user message is a raw chat transcript in ChatML (<|im_start|>role ... <|im_end|>). "
    + "It ends with an open assistant turn. Write only the text of that assistant turn, as the assistant in the transcript would. "
    + "Make tool calls only in the <tool_call> XML format the transcript's system message describes. "
    + "Those tools are real: write the call and the harness runs it on the project and shows its result in the next user turn. "
    + "This is the only way to read, search or change the project; your own working folder is empty and is not the project, "
    + "and you have no other tools. When you need a file, call `read` or `list`; never ask for files to be pasted. "
    + "Stop after the tool calls of this one turn; never write tool results or a next turn. "
    + "The project is a Jac web app: every line of code you write is Jac, not Python and not JavaScript or React. "
    + "Use the Jac syntax that the system message's guides and the files in the transcript show.");

"""Rewrite tool calls an API model wrote in its own <invoke name=X><parameter name=Y> form into the Qwen form."""
def to_qwen(text: str) -> str {
    text = re.sub(r'<invoke name="([^"]+)">', r'<function=\1>', text);
    text = text.replace("</invoke>", "</function>");
    text = re.sub(r'<parameter name="([^"]+)">', r'<parameter=\1>\n', text);
    # An API model sometimes closes a call with </tool_call> and leaves out </function>; close it, so the call runs and the
    # logged reply (a training sample) is in the exact format the system message asks for.
    return re.sub(r'(<function=[^>\s]+>(?:(?!</function>|<function=).)*?)\s*</tool_call>', '\\1\n</function>\n</tool_call>', text, flags=re.S);
}

def complete(server: str, prompt: str, max_tokens: int, temperature: float = 0.2, dry: bool = False) -> dict {
    if spec_kind(server) != "llama" {
        empty = 0;
        for wait_s in [10, 30, 90, 0] {
            # JACH_TEACHER set: after two empty replies in a row (gpt-6-luna under `codex exec` sometimes ends a long turn
            # with no message), this one reply comes from the teacher's model instead, and the log says so.
            use = os.environ.get("JACH_TEACHER", "") if empty >= 2 and os.environ.get("JACH_TEACHER", "") else server;
            if use != server { print(f"    model {server}: empty twice; this reply comes from {use}"); }
            try {
                r = chat(use, CONTINUE, [{"role": "user", "content": prompt}], max_tokens, temperature);
                return {"text": to_qwen(str(r["text"]).split("<|im_end|>")[0]), "out_tokens": r["out"], "prompt_tokens": r["in"], "truncated": r["truncated"]};
            } except Exception as e {
                if not wait_s { raise e; }
                empty = empty + 1 if "gave no answer" in str(e) else 0;
                print(f"    model {server}: {e}; retrying in {wait_s} s");
                time.sleep(2 if "gave no answer" in str(e) else wait_s);
            }
        }
    }
    body = {"prompt": prompt, "n_predict": max_tokens, "temperature": temperature, "cache_prompt": True, "stop": ["<|im_end|>"]};
    if dry { body.update({"dry_multiplier": 0.8, "dry_base": 1.75, "dry_allowed_length": 6, "dry_penalty_last_n": 2048}); }
    r = post(server + "/completion", body);
    return {"text": r.get("content", ""), "out_tokens": r.get("tokens_predicted", 0), "prompt_tokens": r.get("tokens_evaluated", 0),
            "truncated": bool(r.get("truncated", False)) or r.get("stop_type", "") == "limit"};
}

"""Parse every Qwen XML tool call in a reply, in order. Never raises. A call is `<function=name>...</function>`,
with or without its `<tool_call>` wrapper. Calls are read up to the first problem: a `<tool_call>` block that holds
no function, or a function that is never closed; `error` names it, or says there was no call at all.
A parameter ends at `</parameter>`, or at the next `<parameter=` when the closing tag is missing."""
def parse_calls(text: str) -> dict {
    body = text.split("</think>")[-1];
    calls: list[dict] = [];
    error = "";
    for m in re.finditer(r"<tool_call>(?!\s*<function=)|<function=([^>\s]+)>(.*?)(</function>|$)", body, re.S) {
        n = len(calls) + 1;
        if m.group(1) is None { error = f"tool call {n} is not in the <function=name> format"; break; }
        if not m.group(3) { error = f"tool call {n} is cut off or not closed"; break; }
        args: dict = {};
        for p in re.finditer(r"<parameter=([^>\s]+)>\n?(.*?)\n?(?=</parameter>|<parameter=|$)", m.group(2), re.S) {
            args[p.group(1)] = p.group(2);
        }
        calls.append({"tool": m.group(1), "args": args});
    }
    if not error and not calls { error = "no tool call in the reply"; }
    return {"calls": calls, "error": error};
}

"""True when the text ends in the same block of lines repeated several times (a runaway)."""
def is_repeating(text: str) -> bool {
    lines = [ln for ln in text.split("\n") if ln.strip()];
    if len(lines) < 30 { return False; }
    for size in range(1, 13) {
        block = lines[-size:];
        reps = 1;
        while len(lines) >= size * (reps + 1) and lines[-size * (reps + 1):-size * reps] == block { reps += 1; }
        if reps >= 4 { return True; }
    }
    return False;
}
