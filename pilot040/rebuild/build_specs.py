"""Turn the rebuild handoff's spec.md files into Jach task specs (rebuild/<task>.json).

Rules (decided 2026-12-06):
- goal = spec.md with {APP} and {STACK} filled, the closing "tell me the command" line dropped (the harness starts the app),
  then a short UI-label appendix (the names the browser actions use; spec.md does not name its inputs), then the
  Jac-native paragraph from the handoff.
- actions = only behaviour spec.md itself states, with data that differs from acceptance.md (never shown to the model).
- acceptance.md stays tester-only; it is graded after the run, outside Jach.
Usage: python build_specs.py   (writes rebuild-<task>.json next to this file for all 20 tasks; the other 17 are in tasks17.py)
"""
import json, pathlib, re
from tasks17 import TASKS17, _mod

HERE = pathlib.Path(__file__).parent
SHARED = (HERE / "shared.md").read_text()
STACK = ("Jac. The project was just created with `jac create --use jac-shadcn` (a full-stack Jac web app with Tailwind and "
         "the jac-shadcn components in `components/ui/`; dependencies installed). Use the jac-shadcn components for the UI.")
NATIVE = re.search(r"## Jac-native paragraph.*?```text\n(.*?)```", SHARED, re.S).group(1).strip()


# Live updates (decided with the user 2026-12-07): the specs only ask for "within N seconds", which polling the whole state
# meets; the review found every live app polling. Tasks with live behaviour get this paragraph after the UI labels.
PUSH = {
    "two-way": ("**Live updates.** Push changes from the server; do not poll the whole state. For a live room where every "
                "client sends and receives, use a WebSocket walker: `@restspec(protocol=APIProtocol.WEBSOCKET)` on an `async walker`, "
                "with `broadcast=True` to reach every connected client (`jac guide jac-sv-deploy`, WebSockets; client side: "
                "`jac guide jac-cl-js-interop`, WebSocket recipe). A broadcast reaches every client connected to that walker, so put the "
                "room in each message and let each page keep only its own room's. Send each change on its own, not the whole state."),
    "one-way": ("**Live updates.** Push changes from the server; do not poll the whole state. Stream them from an endpoint "
                "that reports a generator (server-sent events; `jac guide jac-sv-streaming`, including how the browser reads "
                "the stream), or use a WebSocket walker (`jac guide jac-sv-deploy`, WebSockets)."),
}
LIVE = {"liveboard": "two-way", "coderoom": "two-way", "chatline": "two-way", "livepoll": "one-way", "orderup": "one-way",
        "formbuilder": "one-way", "characterchat": "one-way", "flowbuilder": "one-way"}


# Seed accounts (decided 2026-12-07): Jac 0.40 documents no way for app code to create accounts, so "on first start the app
# creates the user" sent models searching for one (8 of Sol's 14 failed rebuilds stalled at T01 or the plan on it). The harness
# now signs these accounts up through /user/register before every browser check, and the spec says how the app learns who they are.
def _load(task, name):
    return json.loads((HERE / task / name).read_text())


def _acc(u):
    return {k: u[k] for k in ("username", "email", "password") if k in u}


ACCOUNTS = {
    "moneytrack": [_acc(_load("moneytrack", "transactions.json")["user"])],
    "planner": [_acc(_load("planner", "planner.json")["user"])],
    "formbuilder": [_acc(_load("formbuilder", "forms.json")["user"])],
    "familytree": [_acc(_load("familytree", "family.json")["owner"])],
    "conduit": [_acc(u) for u in _load("conduit", "conduit.json")["users"]],
    "shopfront": [_acc(_load("shopfront", "shopfront.json")["admin"])],
    "projecthub": [_acc(u) for u in _load("projecthub", "projecthub.json")["users"]],
    "orderup": [{"email": _mod[0], "password": _mod[1]}],
}
SEEDED = ("**Seed accounts.** Jac has no function for app code to create accounts: accounts come only from sign-up "
          "(`jacSignup`, the server's `/user/register`), so the test setup signs the seed accounts up before the app is used. "
          "On the server, identity is the root: an endpoint cannot look up the caller's name. Right after login the page tells "
          "the server who it is through a login-only endpoint such as `save_profile(username)` that keeps the name in a profile "
          "node on that user's root (`jac guide jac-cl-auth`, `jac guide jac-sv-multi-user`); seed data that belongs to that user "
          "is given to them there, once. Seed data other users or visitors see goes in `root.shared` (or is granted), loaded once "
          "the first time it is needed.")


def goal(task: str, app: str, labels: str) -> str:
    spec = (HERE / task / "spec.md").read_text()
    spec = spec.replace("{APP}", app).replace("{STACK}", STACK)
    spec = re.sub(r"\n*When you are done, tell me the exact command\(s\) to start the app and the URL to open\.\s*$", "", spec)
    live = f"\n\n{PUSH[LIVE[task]]}" if task in LIVE else ""
    seeded = f"\n\n{SEEDED}" if task in ACCOUNTS else ""
    return f"{spec.strip()}\n\n**UI labels.** {labels.strip()}{live}{seeded}\n\n{NATIVE}"


def act(name, *steps):
    return {"name": name, "steps": [list(s) for s in steps]}


def login(user, pw, field="Username"):
    return [("open", "/login"), ("fill", field, user), ("fill", "Password", pw), ("click", "Log in")]


TASKS = {
    "taskboard": dict(
        app="TaskBoard", level=7,
        labels="""The login page has inputs labelled "Username" and "Password", a "Log in" button and a "Sign up" link. The sign-up
page has inputs "Username" and "Password" and a "Create account" button. On Boards, "New board" opens an input "Board title" and a
"Create" button. On a board, "+ Add column" opens an input "Column title"; "+ Add a card" opens an input "Card title"; the filter
box is an input labelled "Filter cards". Each board on the Boards page is a link whose text is the board title. An input's label may
be its <label> text or its placeholder.""",
        actions=[
            act("sign up rules", ("open", "/"), ("expect_url", "/login"), ("click", "Sign up"), ("fill", "Username", "rin"),
                ("fill", "Password", "1234567"), ("click", "Create account"), ("expect", "8 characters"),
                ("fill", "Password", "rin-pass-77"), ("click", "Create account"), ("expect", "New board"), ("click", "Log out"),
                ("expect_url", "/login")),
            act("new board has three columns", *login("rin", "rin-pass-77"), ("click", "New board"), ("fill", "Board title", "Trip prep"),
                ("click", "Create"), ("expect", "Trip prep"), ("click", "Trip prep"), ("expect_url", "/boards/"),
                ("expect", "To Do"), ("expect", "In Progress"), ("expect", "Done")),
            act("cards and filter", *login("rin", "rin-pass-77"), ("click", "Trip prep"), ("click", "+ Add a card"),
                ("fill", "Card title", "Pack bags"), ("press", "Enter"), ("fill", "Card title", "Print tickets"), ("press", "Enter"),
                ("press", "Escape"), ("expect", "Pack bags"), ("expect", "Print tickets"), ("reload",), ("expect", "Print tickets"),
                ("fill", "Filter cards", "TICKETS"), ("expect", "Print tickets"), ("expect_not", "Pack bags")),
            act("another user sees nothing of rin's", ("open", "/"), ("click", "Sign up"), ("fill", "Username", "otto"),
                ("fill", "Password", "otto-pass-77"), ("click", "Create account"), ("expect", "New board"), ("expect_not", "Trip prep")),
            act("kept after restart", *login("rin", "rin-pass-77"), ("expect", "Trip prep"), ("click", "Trip prep"),
                ("expect", "Pack bags"), ("expect", "Print tickets")),
        ]),
    "shopfront": dict(
        app="ShopFront", level=7, seed=["shopfront/shopfront.json"],
        labels="""The top bar's cart link reads "Cart (N)" with N the total quantity. Log in: inputs "Email" and "Password", button
"Log in", link "Sign up". Sign up: inputs "Name", "Email", "Password", button "Create account". The catalogue search box is an input
labelled "Search products". Checkout: inputs "Name", "Address", "City", "Postal code" and a "Place order" button; the cart page has a
"Checkout" button. Each product's name is a link to its product page. An input's label may be its <label> text or its placeholder.""",
        actions=[
            act("guest catalogue", ("open", "/"), ("expect", "Desk Lamp"), ("expect", "Out of stock"),
                ("fill", "Search products", "lamp"), ("expect", "Desk Lamp"), ("expect_not", "Smart Watch")),
            act("sign up and cart", ("open", "/"), ("click", "Sign up"), ("fill", "Name", "Rae Lin"), ("fill", "Email", "rae@shop.test"),
                ("fill", "Password", "rae-pass-77"), ("click", "Create account"), ("expect", "Cart (0)"),
                ("fill", "Search products", "lamp"), ("click", "Add to cart"), ("expect", "Cart (1)"), ("click", "Cart (1)"),
                ("expect", "Desk Lamp"), ("expect", "35.00")),
            act("checkout", *login("rae@shop.test", "rae-pass-77", "Email"), ("click", "Cart (1)"), ("click", "Checkout"),
                ("fill", "Name", "Rae Lin"), ("fill", "Address", "1 Harbor Rd"), ("fill", "City", "Ann Arbor"), ("fill", "Postal code", "48104"),
                ("click", "Place order"), ("expect", "Cart (0)"), ("click", "Orders"), ("expect", "Desk Lamp")),
            act("kept after restart", *login("rae@shop.test", "rae-pass-77", "Email"), ("click", "Orders"), ("expect", "Desk Lamp"),
                ("click", "Products"), ("fill", "Search products", "lamp"), ("click", "Desk Lamp"), ("expect", "11 left")),
        ]),
    "conduit": dict(
        app="Conduit", level=7, seed=["conduit/conduit.json"],
        labels="""Sign in: inputs "Email" and "Password", button "Sign in". Sign up: inputs "Username", "Email", "Password", button
"Sign up". Editor: inputs "Article Title", "What's this article about?", "Write your article (in markdown)" and "Enter tags", button
"Publish Article". Comment form: input "Write a comment...", button "Post Comment". An input's label may be its <label> text or its
placeholder.""",
        actions=[
            act("guest global feed", ("open", "/"), ("expect", "Global Feed"), ("expect", "Vacuum and bloat"),
                ("expect", "January 12, 2026"), ("expect_not", "Container queries in practice"), ("expect_not", "Your Feed")),
            act("follow feed", ("open", "/login"), ("fill", "Email", "maya@conduit.example"), ("fill", "Password", "conduit-pass-1"),
                ("click", "Sign in"), ("expect", "New Article"), ("click", "Your Feed"), ("expect", "Vacuum and bloat"),
                ("expect_not", "Writing error messages")),
            act("write and comment", ("open", "/login"), ("fill", "Email", "maya@conduit.example"), ("fill", "Password", "conduit-pass-1"),
                ("click", "Sign in"), ("click", "New Article"), ("fill", "Article Title", "Tables in Markdown!"),
                ("fill", "What's this article about?", "Pipes and dashes"), ("fill", "Write your article (in markdown)", "Use **pipes** to split cells."),
                ("click", "Publish Article"), ("expect_url", "/article/tables-in-markdown"), ("expect", "pipes"), ("expect_not", "**pipes**"),
                ("fill", "Write a comment...", "Handy, thanks"), ("click", "Post Comment"), ("expect", "Handy, thanks")),
            act("kept after restart", ("open", "/article/tables-in-markdown"), ("expect", "Tables in Markdown!"), ("expect", "Handy, thanks"),
                ("expect", "Sign in or sign up to add comments")),
        ]),
}

for task, t in TASKS17.items():
    TASKS[task] = dict(t, level=7)

# Actions share one browser between server restarts: every action but the last ends logged out, so the next starts clean.
LOGOUT = {"taskboard": [("click", "Log out")], "shopfront": [("click", "Log out")], "conduit": [("click", "Settings"), ("click", "Log out")]}
for task, t in TASKS.items():
    for a in (t["actions"][:-1] if task in LOGOUT else []):
        steps = a["steps"]
        if any(st[0] == "click" and st[1] in ("Log in", "Sign in", "Create account") for st in steps) and steps[-1] != ["click", "Log out"]:
            steps += [list(x) for x in LOGOUT[task]]
    spec = {"id": f"rebuild-{task}", "level": t["level"], "difficulty": "rebuild", "title": t["app"],
            "inspired_by": "see handoff", "goal": goal(task, t["app"], t["labels"]), "writes": [],
            "seed_files": t.get("seed", []), "accounts": ACCOUNTS.get(task, []), "actions": t["actions"]}
    (HERE / f"rebuild-{task}.json").write_text(json.dumps(spec, indent=1, ensure_ascii=False) + "\n")
    print(task, len(spec["goal"]), "chars goal,", len(spec["actions"]), "actions,", sum(len(a["steps"]) for a in spec["actions"]), "steps")
