"""The assistant: a chat about one spec (a project's requirement or a change request) with the model chosen on the Settings page.
It asks what the user wants, a few questions at a time, and writes the answers into the spec's fixed format, which the page
shows and the user can also edit by hand. Each chat is kept in runs/.console/chats/<spec id>.json."""
import os;
import re;
import json;
import time;
import from .model { ChatView, ChatMsg, SpecDraft }
import from .store { runs_dir, spec_file }
import from .specs { spec_location, to_draft, from_draft, write_json, get_spec }
import from .keys { load_settings, saved_keys }
import from .llm { chat }

glob HISTORY = 30;

def chat_file(spec_id: str) -> str {
    d = os.path.join(runs_dir(), ".console", "chats");
    os.makedirs(d, exist_ok=True);
    return os.path.join(d, spec_id + ".json");
}

def load_msgs(spec_id: str) -> list[dict[str, any]] {
    try { return json.loads(open(chat_file(spec_id)).read()); } except Exception { return []; }
}

def save_msgs(spec_id: str, rows: list[dict[str, any]]) {
    tmp = chat_file(spec_id) + ".tmp";
    with open(tmp, "w") as f { f.write(json.dumps(rows, indent=1, ensure_ascii=False)); }
    os.replace(tmp, chat_file(spec_id));
}

glob FORMAT: str = """A project spec is JSON:
{"title": "Shopping list", "level": 2,
 "goal": "Turn the page into a shopping list. The page has a text input with the placeholder \\"Item\\", a button labelled \\"Add\\", and the list of stored items. Items are stored on the server as `Item` nodes connected to root, with a field `name: str`. Each item in the list has a button labelled \\"Remove NAME\\", where NAME is the item name. Clicking Add stores the item and shows it. Clicking a Remove button deletes that item from the server and from the list. Stored items are shown when the page loads.",
 "actions": [
  {"name": "add two", "steps": [["open", "/"], ["fill", "Item", "Eggs"], ["click", "Add"], ["expect", "Remove Eggs"], ["fill", "Item", "Rice"], ["click", "Add"], ["expect", "Remove Rice"]]},
  {"name": "remove one", "steps": [["open", "/"], ["click", "Remove Eggs"], ["expect_not", "Remove Eggs"], ["expect", "Remove Rice"]]},
  {"name": "removal is kept", "steps": [["open", "/"], ["expect", "Remove Rice"], ["expect_not", "Remove Eggs"]]}]}

The goal is what a coding model will build: a Jac full-stack web app (server functions plus one or more pages). Write it so it can be built and checked:
- Name every visible label exactly, in quotes: input placeholders, button labels, headings and texts the checks look for.
- Say what is stored on the server and must survive a reload, naming the node types and their fields with types, such as `Item` nodes connected to root with `name: str` and `done: bool`.
- Say what each button does, and what the page shows when it loads.
- Keep it small: one feature or one page per sentence or two. Level is 1 (one feature) to 6 (login and data per user).

Actions are browser checks, run in order on one copy of the app and one data store; the server restarts before the last action.
- Every action starts with ["open", "/"] (or another path).
- Steps: ["open", "/path"], ["click", "<label>"], ["fill", "<label or placeholder>", "<text>"], ["press", "<key>"], ["wait", "<seconds>"], ["expect", "<text on the page>"], ["expect_not", "<text>"], ["expect_url", "<path start>"], ["reload"].
- A label is the visible text or placeholder of an element. Expect only text the goal promises, exactly as the goal writes it.
- Check what matters: data kept after a reload or the restart, order, removed things gone. The last action should check that the data is still there.""";

glob CHANGE_FORMAT: str = """A change request changes a finished app. It is JSON:
{"title": "Item quantities",
 "goal": "Each item now has a quantity. A new item starts at 1. Each item is shown as \\"NAME xQUANTITY\\", such as \\"Rice x1\\", and next to it a button labelled \\"More NAME\\" adds one to its quantity on the server. Quantities are kept when the page loads again. The `Item` node gets a field `quantity: int`.",
 "actions": [{"name": "more rice", "steps": [["open", "/"], ["expect", "Rice x1"], ["click", "More Rice"], ["expect", "Rice x2"]]}],
 "retire": ["add two"]}
- goal says only what changes, with exact labels and node fields, as in a project spec.
- actions are the NEW browser checks. They run after the old checks that are not retired, on the same data, so they may expect data the old checks left. Each one must fail on the old app.
- retire names the old checks that are no longer true after the change (for a removal or a changed label); keep it empty when every old check still holds.""";

"""The instructions the assistant gets each turn, with the spec as it is now (the user may have edited it by hand)."""
def system_for(d: SpecDraft) -> str {
    now: dict[str, any] = from_draft(d, {});
    shown = {k: now[k] for k in (["title", "goal", "actions", "retire"] if d.kind == "change" else ["title", "level", "goal", "actions"]) if k in now};
    intro = ("You help someone describe a small web app so that a coding model can build it and browser checks can prove it works. "
             if d.kind == "base" else
             "You help someone describe a change to a web app that is already built, so that a coding model can make the change and browser checks can prove it. ");
    steps = ("Work step by step, asking at most two short questions per reply:\n"
             + ("1. What the app is for and who uses it.\n2. What is on the page: inputs, buttons, lists, and their exact labels.\n"
                + "3. What is kept on the server and must still be there after a reload.\n4. Then propose the browser checks.\n"
                if d.kind == "base" else
                "1. What should change, as the user would see it.\n2. Exact new labels and texts, and new stored fields.\n"
                + "3. Which old behaviour stops being true.\n4. Then propose the new browser checks.\n")
             + "Fill in the spec as soon as you know enough, and improve it as the user answers; do not wait for every detail. "
             + "Suggest sensible defaults instead of asking about small things. When the user asks for a change to the spec, make it. "
             + "If the user already gave a full description, write the whole spec at once and ask them to check it.\n");
    base = "";
    if d.kind == "change" {
        b = spec_file(d.base);
        base = ("\nThe app as it is now (its project spec):\n" + json.dumps({"goal": b.get("goal", ""), "actions": b.get("actions", [])}, ensure_ascii=False)
                + "\nIts old checks, by name: " + ", ".join([str(a.get("name", "")) for a in b.get("actions", [])]) + "\n");
    }
    return (intro + steps + "\n" + (CHANGE_FORMAT if d.kind == "change" else FORMAT) + "\n" + base
            + "\nThe spec as it is now:\n" + json.dumps(shown, ensure_ascii=False)
            + "\n\nAnswer with one JSON object and nothing else: {\"reply\": \"<your message to the user>\", \"spec\": <the whole updated spec, or null when it does not change>}. "
            + "Write the reply in the language the user writes in, short and friendly, in plain text with no Markdown, JSON or code; the page shows the spec on the left, beside this chat. "
            + "Keep every label, placeholder and text inside the spec in English unless the user asks for another language in the app itself.");
}

"""The reply text and the spec object from the model's answer; a reply that is not JSON is taken as plain text."""
def read_answer(text: str) -> tuple[str, dict | None] {
    t: str = text.strip();
    t = re.sub(r"^```(?:json)?\s*|\s*```$", "", t);
    a = t.find("{");
    b = t.rfind("}");
    if a < 0 or b <= a { return (text.strip(), None); }
    ans: dict[str, any] = {};
    try { ans = json.loads(t[a:b + 1]); } except Exception { return (text.strip(), None); }
    if not isinstance(ans, dict) { return (text.strip(), None); }
    spec = ans.get("spec");
    return (str(ans.get("reply", "") or ""), spec if isinstance(spec, dict) else None);
}

"""Whether a spec from the model has the shape the editor can take."""
def well_formed(spec: dict) -> bool {
    acts = spec.get("actions", []);
    if not isinstance(acts, list) { return False; }
    for a in acts {
        if not isinstance(a, dict) or not isinstance(a.get("steps", []), list) { return False; }
        steps: list = a.get("steps", []);
        for s in steps { if not isinstance(s, list) or not s { return False; } }
    }
    return isinstance(spec.get("goal", ""), str);
}

def view_of(spec_id: str, error: str = "") -> ChatView {
    rows = load_msgs(spec_id);
    return ChatView(spec_id=spec_id, messages=[ChatMsg(role=str(r["role"]), text=str(r["text"]), at=float(r.get("at", 0.0)), changed=bool(r.get("changed", False))) for r in rows],
                    spec=get_spec(spec_id, 0), model=str(load_settings().get("assistant_model", "")), error=error);
}

"""The chat about a spec. `stamp` only defeats the client's read cache."""
def:pub get_chat(spec_id: str, stamp: int) -> ChatView {
    return view_of(spec_id);
}

"""Send the assistant a message about a spec it may edit; returns the chat with its answer and the spec as the answer left it."""
def:pub send_chat(spec_id: str, text: str) -> ChatView {
    (path, mine) = spec_location(spec_id);
    if not path { return view_of(spec_id, "There is no spec named " + spec_id + "."); }
    if not mine { return view_of(spec_id, "This is a benchmark project, so its requirement cannot be changed here. Start a change request instead."); }
    model = str(load_settings().get("assistant_model", ""));
    if not model { return view_of(spec_id, "Choose the assistant's model on the Settings page first."); }
    rows = load_msgs(spec_id);
    if text.strip() { rows.append({"role": "user", "text": text.strip(), "at": time.time()}); }
    save_msgs(spec_id, rows);
    old: dict[str, any] = json.loads(open(path).read());
    d = to_draft(spec_id, old, path, mine);
    msgs = [{"role": r["role"], "content": r["text"]} for r in rows[-HISTORY:] if r["role"] in ["user", "assistant"]];
    if not msgs { msgs = [{"role": "user", "content": "Hello. Start by asking me what I want."}]; }
    try {
        r = chat(model, system_for(d), msgs, 8000, 0.4, saved_keys(), 600);
    } except Exception as err {
        return view_of(spec_id, "The assistant could not answer: " + str(err)[:400]);
    }
    (reply, spec) = read_answer(str(r["text"]));
    reply = reply.replace("**", "");
    changed = False;
    if spec is not None and well_formed(spec) {
        merged = dict(old);
        for k in ["title", "goal", "actions", "retire", "level"] {
            if k in spec and not (k == "level" and d.kind == "change") and not (k == "retire" and d.kind == "base") { merged[k] = spec[k]; }
        }
        merged["id"] = spec_id;
        if json.dumps(merged, sort_keys=True) != json.dumps(old, sort_keys=True) {
            write_json(path, merged);
            changed = True;
        }
    }
    rows.append({"role": "assistant", "text": reply if reply else "(The assistant gave no message.)", "at": time.time(), "changed": changed});
    save_msgs(spec_id, rows);
    return view_of(spec_id);
}

"""Forget a spec's chat (the spec stays as it is)."""
def:pub clear_chat(spec_id: str) -> ChatView {
    save_msgs(spec_id, []);
    return view_of(spec_id);
}
