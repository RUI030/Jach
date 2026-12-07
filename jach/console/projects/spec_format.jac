"""The fixed formats of a project spec and a change request, as the assistant is told them, and readers for its answers."""
import re;
import json;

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

