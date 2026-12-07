"""Jach actions and UI labels for the 17 rebuild tasks after TaskBoard, ShopFront and Conduit (decided 2026-12-07).

Same rules as build_specs.py: steps check only behaviour spec.md states, with data that differs from acceptance.md,
and the UI-label appendix names what the steps touch. Logins of seeded users are read from the seed files here, so
the passwords live only in those files. Expected numbers are computed from the seeds.
Step verbs used beyond the first batch: drag (with `@ x,y` drop spots), draw, type, as (second browser), open_from.
"""
import json, pathlib, re

HERE = pathlib.Path(__file__).parent


def seed(task, name):
    return json.loads((HERE / task / name).read_text())


def act(name, *steps):
    return {"name": name, "steps": [list(s) for s in steps]}


def login(user, pw, field="Username", button="Log in", path="/login"):
    return [("open", path), ("fill", field, user), ("fill", "Password", pw), ("click", button)]


def signup(user, pw, path="/signup", button="Create account"):
    return [("open", path), ("fill", "Username", user), ("fill", "Password", pw), ("click", button)]


AUTH = ('Log in: inputs "Username" and "Password", button "Log in", link "Sign up". Sign up: inputs "Username" and "Password", '
        'button "Create account"; the sign-up page is at /signup and the login page at /login. A "Log out" button is on every '
        'logged-in page. ')
LABEL_NOTE = " An input's label may be its <label> text, its placeholder or its aria-label."

# ---------------------------------------------------------------- ProjectHub
_ph = seed("projecthub", "projecthub.json")
_ph_pw = {u["username"]: u["password"] for u in _ph["users"]}
_ph_outsider = next(u["username"] for u in _ph["users"] if not u["is_admin"]
                    and all(u["username"] != p["lead"] and u["username"] not in p["members"] for p in _ph["projects"]))
_web = next(p for p in _ph["projects"] if p["id"] == "web")
_admin = next(u["username"] for u in _ph["users"] if u["is_admin"])
_web_inprog = [t["title"] for t in _ph["tasks"] if t["project"] == "web" and t["status"] == "in_progress"]
_web_todo = [t["title"] for t in _ph["tasks"] if t["project"] == "web" and t["status"] == "todo"]

PROJECTHUB = dict(
    app="ProjectHub", seed=["projecthub/projecthub.json"],
    labels="""Log in: inputs "Username" and "Password", button "Log in", link "Sign up". The nav bar links read "Dashboard",
"Projects", "Admin" and "Log out". A project page is at /projects/<id> (the id from projecthub.json); each project card's name
is a link to it. On a project page the status tabs read "All", "To do", "In progress" and "Done"; the title search is an
input "Search tasks"; "New task" opens the task form with inputs "Title", "Description", "Status", "Priority", "Assignee",
"Due date" and a "Save task" button.""" + LABEL_NOTE,
    actions=[
        act("outsider sees no project", *login(_ph_outsider, _ph_pw[_ph_outsider]), ("click", "Projects"),
            ("expect_not", _web["name"]), ("open", "/projects/web"), ("expect", "You do not have access to this project")),
        act("lead filters and adds a task", *login(_web["lead"], _ph_pw[_web["lead"]]), ("click", "Projects"), ("click", _web["name"]),
            ("click", "In progress"), ("expect", _web_inprog[0]), ("expect_not", _web_todo[0]), ("click", "All"),
            ("click", "New task"), ("fill", "Title", "Compress hero images"), ("fill", "Priority", "high"), ("click", "Save task"),
            ("fill", "Search tasks", "hero"), ("expect", "Compress hero images"), ("expect_not", _web_todo[0])),
        act("admin panel", *login(_admin, _ph_pw[_admin]), ("click", "Admin"), ("expect", _ph_outsider),
            ("click", "Log out"), *login(_ph_outsider, _ph_pw[_ph_outsider]), ("open", "/admin"), ("expect", "Access denied")),
        act("kept after restart", *login(_web["lead"], _ph_pw[_web["lead"]]), ("open", "/projects/web"), ("expect", "Compress hero images")),
    ])

# ---------------------------------------------------------------- OrderUp (moderator login is stated in spec.md itself)
_mod = ("mod@orderup.example", "Mod-pass-123!")
ORDERUP = dict(
    app="OrderUp",
    labels="""Login: inputs "Email" and "Password", button "Log in". Moderator home: a "Create invite" button; each unused invite
in the list has a link "Register with this invite". Register: inputs "Owner name", "Email", "Password", "Restaurant name" and a
"Register" button; after registering the admin is logged in. The admin's nav links read "Kitchen", "Dashboard", "Menu", "Staff",
"Tables" and "Log out". Menu: "Add item" opens inputs "Name", "Category", "Price", "Description" and a "Save item" button.
Tables: input "Table label", button "Add table"; each table shows a link "Open customer menu" to /t/<code>. Customer menu: each
item has an "Add" button; the cart's button is "Send order". Kitchen cards have buttons "Start preparing", "Cancel", "Mark ready"
and "Clear".""" + LABEL_NOTE,
    actions=[
        act("invite to live order", *login(*_mod, field="Email"), ("click", "Create invite"), ("click", "Register with this invite"),
            ("fill", "Owner name", "Ines Duarte"), ("fill", "Email", "ines@tasca.test"), ("fill", "Password", "Tasca-pass-9!"),
            ("fill", "Restaurant name", "Tasca Ines"), ("click", "Register"), ("click", "Menu"), ("click", "Add item"),
            ("fill", "Name", "Caldo verde"), ("fill", "Category", "Soups"), ("fill", "Price", "6.50"), ("click", "Save item"),
            ("expect", "Caldo verde"), ("click", "Tables"), ("fill", "Table label", "Table 9"), ("click", "Add table"),
            ("expect", "Table 9"), ("click", "Open customer menu"), ("expect", "Tasca Ines"), ("click", "Add"), ("click", "Add"),
            ("expect", "13.00"), ("click", "Send order"), ("expect", "Received"),
            ("as", "B"), *login("ines@tasca.test", "Tasca-pass-9!", field="Email"), ("click", "Kitchen"), ("expect", "Table 9"),
            ("click", "Start preparing"), ("as", "A"), ("expect", "Being prepared"),
            ("as", "B"), ("click", "Mark ready"), ("as", "A"), ("expect", "Ready")),
        act("wrong password", *login("ines@tasca.test", "not-the-pass", field="Email"), ("expect_not", "Kitchen")),
        act("kept after restart", *login("ines@tasca.test", "Tasca-pass-9!", field="Email"), ("click", "Dashboard"), ("expect", "13.00"),
            ("click", "Menu"), ("expect", "Caldo verde")),
    ])

# ---------------------------------------------------------------- NoteGraph (no accounts)
_notes = seed("notegraph", "notes.json")["notes"]
def _links(c):
    return {m.strip().lower() for m in re.findall(r"\[\[([^\]]+)\]\]", c)}
_sun_back = [n["title"] for n in _notes if "sun" in _links(n["content"]) and n["title"] != "Sun"]
NOTEGRAPH = dict(
    app="NoteGraph", seed=["notegraph/notes.json"],
    labels="""The list's search box is an input "Search notes"; the "+" button has the aria-label "New note". Each note in the list
shows its title as a clickable element. Editor: the title is an input "Note title", the content a textarea "Note content",
the mode buttons read "Edit" and "Preview", and the save marker reads "Saving…" or "Saved". In Preview, each link chip's text
is the linked title. In the graph, each note's circle (or its group) has the aria-label "Graph node <title>". The backlinks
heading reads "Linked from N".""" + LABEL_NOTE,
    actions=[
        act("search", ("open", "/"), ("fill", "Search notes", "plasma"), ("expect", "Star"), ("expect_not", "Pluto")),
        act("graph and backlinks", ("open", "/"), ("click", "Graph node Sun"), ("expect", f"Linked from {len(_sun_back)}"),
            ("expect", _sun_back[0]), ("expect", _sun_back[-1])),
        act("missing link becomes a note", ("open", "/"), ("click", "Pluto"), ("click", "Edit"),
            ("fill", "Note content", "A dwarf planet, often next to a [[Comet Tail]]."), ("expect", "Saved"),
            ("click", "Preview"), ("click", "Comet Tail"), ("expect", "Linked from 1"), ("expect", "Pluto")),
        act("rename rewrites links", ("open", "/"), ("click", "Mars"), ("fill", "Note title", "Red Planet"), ("expect", "Saved"),
            ("click", "Solar System"), ("click", "Preview"), ("expect", "Red Planet"), ("reload",), ("expect", "Red Planet")),
        act("kept after restart", ("open", "/"), ("expect", "Red Planet"), ("expect", "Comet Tail"), ("expect_not", "Mars")),
    ])

# ---------------------------------------------------------------- LogicSim
LOGICSIM = dict(
    app="LogicSim",
    labels=AUTH + """My circuits: "New circuit" opens an input "Circuit name" and a "Create" button; each circuit's name is a link to
its editor. Editor: the palette entries read "Switch", "Button", "Clock", "LED", "AND", "OR", "XOR", "NOT" and "7-segment";
the drawing area has the aria-label "Circuit canvas". A new part's label is its kind and a number, e.g. "Switch 1",
"Switch 2", "AND 1", "LED 1", and the part has that label as its aria-label. Each port has the aria-label "<part label> out"
for an output and "<part label> in 1", "<part label> in 2", … for inputs ("LED 1 in" for a part with one input). The buttons
read "Run", "Stop", "Fit" and "Truth table". In Run mode each LED shows its label and "on" or "off", e.g. "LED 1 on".""" + LABEL_NOTE,
    actions=[
        act("wire an AND gate and run it", *signup("ivo", "ivo-pass-77"), ("click", "New circuit"), ("fill", "Circuit name", "Gate check"),
            ("click", "Create"), ("click", "Gate check"),
            ("drag", "Switch", "Circuit canvas @ 0.15,0.3"), ("drag", "Switch", "Circuit canvas @ 0.15,0.7"),
            ("drag", "AND", "Circuit canvas @ 0.5,0.5"), ("drag", "LED", "Circuit canvas @ 0.85,0.5"),
            ("drag", "Switch 1 out", "AND 1 in 1"), ("drag", "Switch 2 out", "AND 1 in 2"), ("drag", "AND 1 out", "LED 1 in"),
            ("expect", "Saved"), ("click", "Run"), ("expect", "LED 1 off"), ("click", "Switch 1"), ("expect", "LED 1 off"),
            ("click", "Switch 2"), ("expect", "LED 1 on"), ("click", "Stop")),
        act("output to output is refused", *login("ivo", "ivo-pass-77"), ("click", "Gate check"), ("drag", "Switch 1 out", "Switch 2 out"),
            ("click", "Run"), ("click", "Switch 1"), ("expect", "LED 1 off")),
        act("private circuits", *signup("una", "una-pass-77"), ("expect_not", "Gate check")),
        act("kept after restart", *login("ivo", "ivo-pass-77"), ("click", "Gate check"), ("click", "Run"), ("expect", "LED 1"),
            ("click", "Switch 1"), ("click", "Switch 2"), ("expect", "LED 1 on")),
    ])

# ---------------------------------------------------------------- SchemaDraw
_sql_ok = """CREATE TABLE authors (
  id INT PRIMARY KEY,
  name VARCHAR(120) NOT NULL
);
CREATE TABLE books (
  id INT PRIMARY KEY,
  title VARCHAR(200) NOT NULL,
  author_id BIGINT REFERENCES authors(id)
);"""
_sql_bad = """CREATE TABLE loans (
  id INT PRIMARY KEY,
  member_id INT REFERENCES members(id)
);"""
SCHEMADRAW = dict(
    app="SchemaDraw", seed=["schemadraw/shop.sql"],
    labels=AUTH + """My diagrams: "New diagram" (input "Diagram name", button "Create"); "Import SQL" opens a textarea "SQL text", a
"Preview import" button that shows "N tables, M columns, K foreign keys", and an "Import" button; each diagram's name is a link
to its editor. Import names the new diagram "Imported diagram". Editor: each table box has the aria-label "table <name>" and each
column row the aria-label "<table>.<column>"; the validation badge reads "Score N" with the counts; buttons read "Auto layout",
"Fit" and "Export SQL".""" + LABEL_NOTE,
    actions=[
        act("import and validate", *signup("tess", "tess-pass-77"), ("click", "Import SQL"), ("fill", "SQL text", _sql_ok),
            ("click", "Preview import"), ("expect", "2 tables"), ("click", "Import"), ("click", "Imported diagram"),
            ("expect", "authors"), ("expect", "books"), ("expect", "Score 85")),
        act("draw a foreign key", *login("tess", "tess-pass-77"), ("click", "Imported diagram"),
            ("drag", "books.title", "authors.name"), ("expect", "Score 70"), ("click", "Export SQL"), ("expect", "ALTER TABLE")),
        act("bad import names the line", *login("tess", "tess-pass-77"), ("click", "Import SQL"), ("fill", "SQL text", _sql_bad),
            ("click", "Preview import"), ("expect", "line")),
        act("private diagrams", *signup("vik", "vik-pass-77"), ("expect_not", "Imported diagram")),
        act("kept after restart", *login("tess", "tess-pass-77"), ("click", "Imported diagram"), ("expect", "authors"),
            ("expect", "Score 70")),
    ])

# ---------------------------------------------------------------- FlowBuilder
FLOWBUILDER = dict(
    app="FlowBuilder",
    labels=AUTH + """My pipelines: "New pipeline" (input "Pipeline name", button "Create"); each name is a link to its editor and
each row has a "Runs" link. Editor: palette entries read "Input", "Text", "LLM", "Transform" and "Output"; the canvas has the
aria-label "Pipeline canvas". Each node's fields are labelled with its id: "<id> variable", "<id> value", "<id> template",
"<id> operation", "<id> name" (e.g. "input-1 variable", "text-1 template", "output-1 name"); a Transform's operation starts as
Uppercase. Handles have the aria-labels "<id> out" and "<id> in <name>" (Text: the template variable; LLM: "system", "prompt";
Transform and Output: "value"). Buttons read "Validate", "Run" and "Fit".""" + LABEL_NOTE,
    actions=[
        act("build, validate and run", *signup("flo", "flo-pass-77"), ("click", "New pipeline"), ("fill", "Pipeline name", "Echo chain"),
            ("click", "Create"), ("click", "Echo chain"),
            ("drag", "Input", "Pipeline canvas @ 0.12,0.5"), ("drag", "Text", "Pipeline canvas @ 0.38,0.5"),
            ("drag", "Transform", "Pipeline canvas @ 0.62,0.5"),
            ("fill", "input-1 variable", "subject"), ("fill", "input-1 value", "jac graphs"),
            ("fill", "text-1 template", "about {{ subject }}!"), ("drag", "input-1 out", "text-1 in subject"),
            ("drag", "text-1 out", "transform-1 in value"), ("click", "Validate"), ("expect", "Output"),
            ("drag", "Output", "Pipeline canvas @ 0.88,0.5"), ("fill", "output-1 name", "loud"),
            ("drag", "transform-1 out", "output-1 in value"), ("click", "Validate"), ("expect", "Valid: 4 nodes, 3 wires"),
            ("click", "Run"), ("expect", "ABOUT JAC GRAPHS!")),
        act("cycle is refused", *login("flo", "flo-pass-77"), ("click", "Echo chain"), ("drag", "Text", "Pipeline canvas @ 0.5,0.15"),
            ("fill", "text-2 template", "{{x}}"), ("drag", "text-2 out", "transform-1 in value"), ("click", "Validate"), ("expect", "text-2")),
        act("private pipelines", *signup("gus", "gus-pass-77"), ("expect_not", "Echo chain")),
        act("kept after restart", *login("flo", "flo-pass-77"), ("click", "Runs"), ("expect", "succeeded"), ("expect", "ABOUT JAC GRAPHS!")),
    ])

# ---------------------------------------------------------------- FamilyTree
_fam = seed("familytree", "family.json")
_fown = _fam["owner"]
_pp = {p["id"]: p for p in _fam["people"]}
def _full(pid):
    return f'{_pp[pid]["first_name"]} {_pp[pid]["last_name"]}'
_linda_parents = [_pp[r["parent"]]["first_name"] for r in _fam["parents"] if r["child"] == "linda"]
FAMILYTREE = dict(
    app="FamilyTree", seed=["familytree/family.json"],
    labels=AUTH + """The header links read "Families", "Tree", "People", "Relationships" and "Events"; the owner also sees "Settings".
Each family on the Families page is a link with its name. On the Tree, each card has the aria-label of the person's full name,
and the bar's button reads "View profile". Relationships: inputs "Person A" and "Person B" (a full name), button "Find"; the
answer reads "<B> is <A>'s <label>" with first names. Settings: input "Username", a "Role" choice (owner, editor, viewer), button
"Add member". An editor or owner sees an "Add person" button on People; a viewer does not.""" + LABEL_NOTE,
    actions=[
        act("tree and profile", *login(_fown["username"], _fown["password"]), ("click", _fam["family"]), ("click", "Tree"),
            ("click", _full("linda")), ("click", "View profile"), ("expect", _linda_parents[0]), ("expect", _linda_parents[1])),
        act("kinship", *login(_fown["username"], _fown["password"]), ("click", _fam["family"]), ("click", "Relationships"),
            ("fill", "Person A", _full("olivia")), ("fill", "Person B", _full("linda")), ("click", "Find"),
            ("expect", "Linda is Olivia's Aunt")),
        act("viewer cannot edit", *signup("pia", "pia-pass-77"), ("expect_not", _fam["family"]),
            ("as", "B"), *login(_fown["username"], _fown["password"]), ("click", _fam["family"]), ("click", "Settings"),
            ("fill", "Username", "pia"), ("fill", "Role", "viewer"), ("click", "Add member"), ("expect", "pia"),
            ("as", "A"), ("reload",), ("click", _fam["family"]), ("click", "People"), ("expect", _full("walter")),
            ("expect_not", "Add person")),
        act("kept after restart", *login("pia", "pia-pass-77"), ("expect", _fam["family"])),
    ])

# ---------------------------------------------------------------- SketchPad
SKETCHPAD = dict(
    app="SketchPad",
    labels=AUTH + """My drawings: "New drawing" opens an input "Drawing name" and a "Create" button; each drawing's name is a link to
its editor and its row shows the count as "1 element" or "N elements". Editor: the drawing surface (canvas or SVG) has the
aria-label "Drawing canvas"; tool buttons are named "Hand", "Select", "Rectangle", "Ellipse", "Line", "Arrow", "Pencil", "Text";
"Undo", "Redo", "Zoom in", "Zoom out" buttons; a "Sketchy" switch; the zoom percentage is shown as e.g. "100%"; the save marker reads "Saving…" or
"Saved"; a "My drawings" link goes back.""" + LABEL_NOTE,
    actions=[
        act("draw two elements", *signup("ada", "ada-pass-77"), ("click", "New drawing"), ("fill", "Drawing name", "Floor plan"),
            ("click", "Create"), ("click", "Floor plan"), ("press", "3"), ("draw", "Drawing canvas", "0.2,0.2 0.45,0.5"),
            ("press", "7"), ("draw", "Drawing canvas", "0.6,0.6 0.7,0.65 0.8,0.6 0.9,0.7"), ("press", "5"),
            ("draw", "Drawing canvas", "0.1,0.8 0.4,0.9"), ("click", "Undo"), ("wait", "3"), ("expect", "Saved"),
            ("click", "My drawings"), ("expect", "2 elements")),
        act("zoom", *login("ada", "ada-pass-77"), ("click", "Floor plan"), ("click", "Zoom in"), ("expect", "110%"),
            ("click", "110%"), ("expect", "100%"), ("click", "My drawings"), ("expect", "2 elements")),
        act("own drawings only", *signup("bea", "bea-pass-77"), ("expect_not", "Floor plan"), ("click", "Log out"),
            *login("ada", "wrong-pass-00"), ("expect", "Wrong username or password")),
        act("kept after restart", *login("ada", "ada-pass-77"), ("expect", "Floor plan"), ("expect", "2 elements")),
    ])

# ---------------------------------------------------------------- LiveBoard (no accounts)
LIVEBOARD = dict(
    app="LiveBoard",
    labels="""Start page: Create a room has an input "Your name" and a "Create room" button; Join a room has inputs "Name" and
"Room code" and a "Join" button. Room page: "Online: N"; the board (a canvas) has the aria-label "Whiteboard", and under it a
small counter reads "Strokes: N" with the number of strokes on the board; buttons "Undo my last stroke" and "Clear board"; the
chat input is "Message" with a "Send" button.""" + LABEL_NOTE,
    actions=[
        act("live board and chat", ("open", "/"), ("fill", "Your name", "ana"), ("click", "Create room"), ("expect", "Online: 1"),
            ("as", "B"), ("open_from", "A"), ("fill", "Name", "bo"), ("click", "Join"), ("expect", "Online: 2"),
            ("as", "A"), ("expect", "bo joined"), ("expect", "Online: 2"), ("draw", "Whiteboard", "0.2,0.3 0.4,0.5 0.6,0.3"),
            ("expect", "Strokes: 1"), ("as", "B"), ("expect", "Strokes: 1"), ("fill", "Message", "nice curve"), ("press", "Enter"),
            ("as", "A"), ("expect", "nice curve"), ("as", "B"), ("click", "Undo my last stroke"), ("as", "A"), ("wait", "2"),
            ("expect", "Strokes: 1"), ("click", "Undo my last stroke"), ("as", "B"), ("expect", "Strokes: 0")),
        act("same browser after a long restart", ("open", "/"), ("fill", "Your name", "eli"), ("click", "Create room"),
            ("draw", "Whiteboard", "0.3,0.3 0.5,0.6"), ("fill", "Message", "before the restart"), ("press", "Enter"),
            ("expect", "Strokes: 1"), ("restart", "15"), ("reload",), ("expect", "Strokes: 1"), ("expect", "before the restart"),
            ("expect", "Online: 1"), ("fill", "Message", "after the restart"), ("press", "Enter"), ("expect", "after the restart")),
        act("name taken", ("open", "/"), ("fill", "Your name", "cy"), ("click", "Create room"), ("as", "B"), ("open_from", "A"),
            ("fill", "Name", "cy"), ("click", "Join"), ("expect", "That name is taken in this room")),
        act("unknown code", ("open", "/"), ("fill", "Name", "dee"), ("fill", "Room code", "ZZ9ZZ9"), ("click", "Join"),
            ("expect", "No room with code ZZ9ZZ9")),
    ])

# ---------------------------------------------------------------- CodeRoom
_probs = seed("coderoom", "problems.json")["problems"]
_hard = [p["title"] for p in _probs if p["difficulty"] == "Hard"]
_easy = [p["title"] for p in _probs if p["difficulty"] == "Easy"]
CODEROOM = dict(
    app="CodeRoom", seed=["coderoom/problems.json"],
    labels=AUTH + """Home: a "Create a room" button; Join a room has an input "Room code" and a "Join" button; "My rooms" lists rooms as
links. Room page: tabs "Problem" and "Problem list"; difficulty filter buttons "Easy", "Medium", "Hard"; the title search is an
input "Search problems"; each problem's title is clickable. The editor has the aria-label "Code editor" (clicking it focuses
it); the chat input is "Message".""" + LABEL_NOTE,
    actions=[
        act("pick a problem and pair", *signup("kai", "kai-pass-77"), ("click", "Create a room"), ("click", "Problem list"),
            ("click", "Hard"), ("expect", _hard[0]), ("expect_not", _easy[0]), ("click", _hard[-1]), ("expect", _hard[-1]),
            ("as", "B"), *signup("lee", "lee-pass-77"), ("open_from", "A"), ("expect", _hard[-1]),
            ("click", "Code editor"), ("type", "total = 41 + 1"), ("as", "A"), ("expect", "total = 41 + 1"),
            ("click", "Code editor"), ("press", "End"), ("type", " # alpha"), ("as", "B"), ("click", "Code editor"),
            ("press", "Home"), ("type", "beta = 2; "), ("wait", "3"), ("expect", "alpha"), ("expect", "beta = 2"),
            ("as", "A"), ("expect", "alpha"), ("expect", "beta = 2"),
            ("as", "B"), ("reload",), ("click", "Code editor"), ("press", "End"), ("type", " # gamma"), ("as", "A"), ("expect", "gamma"),
            ("fill", "Message", "try two pointers"), ("press", "Enter"), ("as", "B"), ("expect", "try two pointers"),
            ("as", "C"), *signup("mo", "mo-pass-777"), ("open_from", "A"), ("expect", "Room is full")),
        act("edits after a reload and a long restart", *login("kai", "kai-pass-77"), ("click", "Create a room"),
            ("click", "Code editor"), ("type", "first = 1"), ("wait", "2"), ("reload",), ("click", "Code editor"), ("press", "End"),
            ("type", " # second"), ("wait", "2"), ("restart", "15"), ("reload",), ("expect", "first = 1"), ("expect", "second"),
            ("click", "Code editor"), ("press", "End"), ("type", " # third"), ("wait", "2"), ("reload",), ("expect", "third")),
        act("kept after restart", *login("kai", "kai-pass-77"), ("expect", _hard[-1]), ("click", _hard[-1]),
            ("expect", "try two pointers")),
    ])

# ---------------------------------------------------------------- LivePoll
LIVEPOLL = dict(
    app="LivePoll",
    labels="""Join page (home): inputs "Room code" and "Name", a "Join" button and a "Host" link to the host login. Host log in:
inputs "Username" and "Password", button "Log in", link "Sign up"; sign up has the same inputs and a "Create account" button.
My rooms: a "Create room" button; each room shows its code and an "Open console" link. Host console: a "Join link" link to
/?code=XXXX, a textarea "Question" and a textarea "Options" (one per line), buttons "Ask" and "Reveal results". Each option is a
button with the option's text.""" + LABEL_NOTE,
    actions=[
        act("ask, vote, reveal", ("open", "/"), ("click", "Host"), ("click", "Sign up"), ("fill", "Username", "hal"),
            ("fill", "Password", "hal-pass-77"), ("click", "Create account"), ("click", "Create room"), ("click", "Open console"),
            ("click", "Join link"), ("as", "B"), ("open_from", "A"), ("fill", "Name", "pat"), ("click", "Join"),
            ("expect", "Waiting for the host"), ("as", "A"), ("open", "/"), ("click", "Host"), ("fill", "Username", "hal"),
            ("fill", "Password", "hal-pass-77"), ("click", "Log in"), ("click", "Open console"), ("expect", "1 joined"),
            ("fill", "Question", "Best season?"), ("fill", "Options", "Spring\nAutumn\n\nWinter"), ("click", "Ask"),
            ("as", "B"), ("expect", "Best season?"), ("click", "Autumn"), ("expect", "Vote counted, waiting for reveal"),
            ("expect_not", "100%"), ("as", "A"), ("expect", "100%"), ("click", "Reveal results"), ("as", "B"), ("expect", "100%")),
        act("bad code", ("open", "/"), ("fill", "Room code", "QQ77"), ("fill", "Name", "rex"), ("click", "Join"),
            ("expect", "No room with code QQ77")),
        act("kept after restart", ("open", "/"), ("click", "Host"), ("fill", "Username", "hal"), ("fill", "Password", "hal-pass-77"),
            ("click", "Log in"), ("click", "Open console"), ("expect", "Best season?"), ("expect", "Autumn")),
    ])

# ---------------------------------------------------------------- ChatLine
CHATLINE = dict(
    app="ChatLine",
    labels="""Sign up (at /signup): inputs "Username", "Email", "Password", "Confirm password", button "Sign up". Log in (at
/login): inputs "Username" and "Password", button "Log in". The avatar page shows 8 choices with the aria-labels "Avatar 1" to
"Avatar 8" and a "Set as profile picture" button. Chat page: each contact shows its username; the unread badge reads "N new";
the contact search is an input "Search contacts"; the message box is an input "Type a message"; "Log out".""" + LABEL_NOTE,
    actions=[
        act("sign-up rules", ("open", "/signup"), ("fill", "Username", "mira"), ("fill", "Email", "mira@chat.test"),
            ("fill", "Password", "mira-pass-77"), ("fill", "Confirm password", "mira-pass-78"), ("click", "Sign up"),
            ("expect", "Passwords do not match"), ("fill", "Confirm password", "mira-pass-77"), ("click", "Sign up"),
            ("click", "Avatar 3"), ("click", "Set as profile picture"), ("expect", "Welcome, mira!")),
        act("live message and unread", ("open", "/signup"), ("fill", "Username", "noel"), ("fill", "Email", "noel@chat.test"),
            ("fill", "Password", "noel-pass-77"), ("fill", "Confirm password", "noel-pass-77"), ("click", "Sign up"),
            ("click", "Avatar 5"), ("click", "Set as profile picture"), ("expect", "Welcome, noel!"),
            ("as", "B"), *login("mira", "mira-pass-77"), ("click", "noel"), ("fill", "Type a message", "lunch at noon?"),
            ("press", "Enter"), ("as", "A"), ("expect", "1 new"), ("expect", "lunch at noon?"), ("click", "mira"),
            ("expect_not", "1 new"), ("fill", "Type a message", "sure"), ("press", "Enter"), ("as", "B"), ("expect", "sure")),
        act("private conversations", ("open", "/signup"), ("fill", "Username", "oz_k"), ("fill", "Email", "oz@chat.test"),
            ("fill", "Password", "oz-pass-777"), ("fill", "Confirm password", "oz-pass-777"), ("click", "Sign up"),
            ("click", "Avatar 1"), ("click", "Set as profile picture"), ("open", "/chat/mira"), ("expect_not", "lunch at noon?")),
        act("kept after restart", *login("noel", "noel-pass-77"), ("click", "mira"), ("expect", "lunch at noon?"), ("expect", "sure")),
    ])

# ---------------------------------------------------------------- CharacterChat
_chars = seed("characterchat", "characters.json")
_chars = _chars if isinstance(_chars, list) else _chars.get("characters", [])
_chef = next(c["name"] for c in _chars if c["id"] == "lumi")
CHARACTERCHAT = dict(
    app="CharacterChat", seed=["characterchat/characters.json"],
    labels=AUTH + """Main page: buttons "New chat" and "Manage characters"; the picker lists characters by name; the composer is a
textarea "Message". Manage characters: "Create character" opens inputs "Name", "Description", "Persona", "Greeting", the 8 emoji
as buttons, and a "Save" button; each own character has "Edit", "Publish" or "Unpublish", and "Delete".""" + LABEL_NOTE,
    actions=[
        act("stream a mock reply", *signup("cleo", "cleo-pass-77"), ("click", "New chat"), ("click", _chef),
            ("fill", "Message", "what is for dinner"), ("press", "Enter"),
            ("expect", f"{_chef} received your message (4 words): what is for dinner"), ("reload",), ("expect", "what is for dinner")),
        act("publish a character", *login("cleo", "cleo-pass-77"), ("click", "Manage characters"), ("click", "Create character"),
            ("fill", "Name", "Captain Nibble"), ("fill", "Persona", "A cheerful pirate who loves bits."), ("click", "🚀"),
            ("click", "Save"), ("click", "Publish"), ("click", "Create character"), ("fill", "Name", "Draft Dora"),
            ("fill", "Persona", "Not ready yet."), ("click", "Save"),
            ("as", "B"), *signup("dax", "dax-pass-77"), ("click", "New chat"), ("expect", "Captain Nibble"), ("expect_not", "Draft Dora"),
            ("click", "Captain Nibble"), ("expect", "Hi! I am Captain Nibble.")),
        act("kept after restart", *login("cleo", "cleo-pass-77"), ("expect", "what is for dinner"), ("click", "Manage characters"),
            ("expect", "Draft Dora")),
    ])

# ---------------------------------------------------------------- MoneyTrack
_mt = seed("moneytrack", "transactions.json")
_mu = _mt["user"]
_bean = [t for t in _mt["transactions"] if "bean" in t["description"].lower()]
_bean_total = sum(t["amount"] for t in _bean)
_cat_used = next(c["name"] for c in _mt["categories"] if c["type"] == "expense" and any(t["category"] == c["name"] for t in _mt["transactions"]))
MONEYTRACK = dict(
    app="MoneyTrack", seed=["moneytrack/transactions.json"],
    labels=AUTH + """The sidebar links read "Dashboard", "Transactions", "Categories" and "Settings". Transactions: filter inputs
"Search description", "Type", "Category", "From date", "To date", "Min amount", "Max amount" and buttons "Apply" and "Reset";
"Add transaction" opens inputs "Date", "Description", "Amount", "Category" and a "Save" button. Categories: each row has "Edit",
"Delete" and "Merge"; "Add category" opens inputs "Name", "Type" and a "Save" button.""" + LABEL_NOTE,
    actions=[
        act("filter summary", *login(_mu["username"], _mu["password"]), ("click", "Transactions"), ("fill", "Search description", "BEAN"),
            ("click", "Apply"), ("expect", f"{len(_bean)} transactions"), ("expect", f"${_bean_total:,.2f}")),
        act("add a transaction", *login(_mu["username"], _mu["password"]), ("click", "Transactions"), ("click", "Add transaction"),
            ("fill", "Date", "2026-11-03"), ("fill", "Description", "Bike repair"), ("fill", "Amount", "0"), ("fill", "Category", "Transport"),
            ("click", "Save"), ("expect", "greater than 0"), ("fill", "Amount", "42.50"), ("click", "Save"), ("expect", "Bike repair"),
            ("expect", "-$42.50")),
        act("category in use", *login(_mu["username"], _mu["password"]), ("click", "Categories"), ("click", "Delete"),
            ("expect", "Merge")),
        act("new user starts empty", *signup("nat", "nat-pass-77"), ("click", "Transactions"), ("expect", "0 transactions")),
        act("kept after restart", *login(_mu["username"], _mu["password"]), ("click", "Transactions"),
            ("fill", "Search description", "bike"), ("click", "Apply"), ("expect", "Bike repair")),
    ])

# ---------------------------------------------------------------- Planner
_pl = seed("planner", "planner.json")
_pu = _pl["user"]
PLANNER = dict(
    app="Planner", seed=["planner/planner.json"],
    labels=AUTH + """Inbox: the quick-add box is an input "Quick add" (Enter adds); each inbox task shows its title. Calendar: tabs
"Day", "Week", "Month"; buttons "Previous", "Today", "Next"; the date picker is an input "Go to date" (YYYY-MM-DD). In Day and
Week, each 15-minute slot of the grid has the aria-label "slot YYYY-MM-DD HH:MM" and each task block shows its title and its
times as "HH:MM–HH:MM". The inbox panel has the aria-label "Inbox".""" + LABEL_NOTE,
    actions=[
        act("quick add to inbox", *login(_pu["username"], _pu["password"]), ("fill", "Quick add", "Buy stamps p1 @errand 20m"),
            ("press", "Enter"), ("expect", "Buy stamps"), ("expect", "errand"), ("fill", "Quick add", "p2 @x"), ("press", "Enter"),
            ("expect_not", "@x")),
        act("drag inbox task onto the calendar", *login(_pu["username"], _pu["password"]), ("click", "Week"),
            ("fill", "Go to date", "2027-03-10"), ("press", "Enter"), ("drag", "Buy stamps", "slot 2027-03-10 14:00"),
            ("expect", "14:00–14:20"), ("reload",), ("click", "Week"), ("fill", "Go to date", "2027-03-10"), ("press", "Enter"),
            ("expect", "14:00–14:20")),
        act("kept after restart", *login(_pu["username"], _pu["password"]), ("click", "Day"), ("fill", "Go to date", "2027-03-10"),
            ("press", "Enter"), ("expect", "Buy stamps"), ("expect", "14:00–14:20")),
    ])

# ---------------------------------------------------------------- FormBuilder
_fb = seed("formbuilder", "forms.json")
_fu = _fb["user"]
_form = _fb["forms"][0]
_q1 = _form["questions"][0]
FORMBUILDER = dict(
    app="FormBuilder", seed=["formbuilder/forms.json"],
    labels=AUTH + """My forms: "New form"; each form has links "Edit", "Results" and "Open public link" (which opens /f/<form id> in the same tab). Builder: input "Form title";
"Add question" then a type button ("Choice", "Text", "Rating", "Emoji"); each question card has an input "Question title";
a "Save" button. Answer page: buttons "Back" and "Next" ("Submit" on the last step). Results: the total reads "N responses";
tabs "Summary" and "Individual"; Individual reads "Response K of N" with "Previous" and "Next".""" + LABEL_NOTE,
    actions=[
        act("results of the seeded form", *login(_fu["username"], _fu["password"]), ("expect", _form["title"]), ("click", "Results"),
            ("expect", f"{len(_form['responses'])} responses"), ("click", "Individual"),
            ("expect", f"Response 1 of {len(_form['responses'])}")),
        act("public answer page", *login(_fu["username"], _fu["password"]), ("click", "Open public link"),
            ("as", "B"), ("open_from", "A"), ("expect", _q1["title"]), ("click", "Next"),
            ("expect", _q1["title"])),
        act("build a form", *login(_fu["username"], _fu["password"]), ("click", "New form"), ("fill", "Form title", "Lunch poll"),
            ("click", "Add question"), ("click", "Text"), ("fill", "Question title", "Favourite dish?"), ("click", "Save"),
            ("click", "My forms"), ("expect", "Lunch poll")),
        act("kept after restart", *login(_fu["username"], _fu["password"]), ("expect", "Lunch poll"), ("expect", _form["title"])),
    ])

# ---------------------------------------------------------------- SheetGrid
SHEETGRID = dict(
    app="SheetGrid",
    labels=AUTH + """My spreadsheets: a "New" button, a search input "Search spreadsheets"; each title is a link. Spreadsheet: the
title is an input "Spreadsheet title"; every cell has the aria-label of its name ("A1", "B3", …) and is focusable; the formula
bar is an input "Formula bar"; "Add sheet" adds a tab; toolbar buttons "Bold", "Italic", "Clear formatting"; a "My
spreadsheets" link goes back.""" + LABEL_NOTE,
    actions=[
        act("formulas update", *signup("sol", "sol-pass-77"), ("click", "New"), ("fill", "Spreadsheet title", "Groceries plan"), ("press", "Enter"),
            ("click", "A1"), ("press", "Enter"), ("type", "12"), ("press", "Enter"), ("press", "Enter"), ("type", "30"), ("press", "Enter"),
            ("click", "A3"), ("press", "Enter"), ("type", "=SUM(A1:A2)/4"), ("press", "Enter"), ("expect", "10.5"),
            ("click", "A1"), ("press", "Delete"), ("press", "Enter"), ("type", "2"), ("press", "Enter"), ("expect", "8"),
            ("click", "B1"), ("press", "Enter"), ("type", "=A1/(A2-30)"), ("press", "Enter"), ("expect", "#DIV/0!"),
            ("click", "B2"), ("press", "Enter"), ("type", "=B2+1"), ("press", "Enter"), ("expect", "#CYCLE!")),
        act("sheets", *login("sol", "sol-pass-77"), ("click", "Groceries plan"), ("click", "Add sheet"), ("expect", "Sheet2"),
            ("click", "Sheet2"), ("expect_not", "10.5"), ("expect_not", "#DIV/0!")),
        act("own spreadsheets only", *signup("tia", "tia-pass-77"), ("expect_not", "Groceries plan")),
        act("kept after restart", *login("sol", "sol-pass-77"), ("fill", "Search spreadsheets", "GROC"), ("click", "Groceries plan"),
            ("expect", "#DIV/0!"), ("expect", "Sheet2")),
    ])

TASKS17 = {
    # frontend-heavy first: the order is the queue order
    "notegraph": NOTEGRAPH, "schemadraw": SCHEMADRAW, "sketchpad": SKETCHPAD, "flowbuilder": FLOWBUILDER,
    "liveboard": LIVEBOARD, "sheetgrid": SHEETGRID, "logicsim": LOGICSIM, "coderoom": CODEROOM, "livepoll": LIVEPOLL,
    "chatline": CHATLINE, "planner": PLANNER, "formbuilder": FORMBUILDER, "moneytrack": MONEYTRACK,
    "characterchat": CHARACTERCHAT, "familytree": FAMILYTREE, "orderup": ORDERUP, "projecthub": PROJECTHUB,
}
