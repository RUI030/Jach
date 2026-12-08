# Shared prompt parts

## {STACK}, Jac arm
Jac. The project was just created with `jac create --use jac-shadcn` (a full-stack Jac web app with Tailwind and every jac-shadcn component in `components/ui/`; dependencies installed); `AGENTS.md` comes from that scaffold. Use the jac-shadcn components for the UI.

## {STACK}, non-Jac arm (React + FastAPI)
React (Vite, TypeScript) frontend in `frontend/` and FastAPI (Python) backend in `backend/`. Both were just created: `frontend/` by `shadcn init -t vite` with Tailwind and every shadcn/ui component in `frontend/src/components/ui/` (`npm install` done), and `backend/` with a minimal FastAPI app in `main.py` and a virtualenv in `backend/.venv` (fastapi and uvicorn installed). Use the shadcn/ui components for the UI.

## Jac-native paragraph (append after the spec, Jac arm only)
```text
Build this app the Jac way, not as a React + REST + SQL app translated into Jac. For each feature, first decide what it
does (who owns the data, who may see it, how things relate), then use the Jac mechanism made for it:
- Accounts and login: Jac's built-in user system (jacSignup / jacLogin / jacLogout / jacIsLoggedIn on the client, the
  server's /user endpoints). Do not write your own user table, password hashing, or JWT code.
- Each user's private data: nodes connected to `root` inside endpoints that require login. The logged-in user is
  implied by `root`; do not pass or store user ids to filter data.
- Data other users must see: `root.shared` and `grant(...)` (or `__jac_access__` on the node type); one specific
  user: `allow_root`. Do not fake shared data with an anonymous `:pub` endpoint.
- Relationships (follows, likes, membership, tags, parent/child, links between items): typed `edge`s, with `has`
  fields where the relationship carries data. Do not store lists of ids in node fields.
- Trees and graphs (folders, threads, mind maps, diagrams, dependencies): nodes and edges, and a walker that
  `visit`s along edges for anything recursive (subtree delete, path, totals). Plain list reads and single-node edits
  are typed `def` endpoints, not walkers.
- Ids: `jid(node)` and `jobj(id)`. Do not invent counters or uuid fields.
- Client to server: import the server functions in the client and `await` them; they return typed objects. Do not
  call `fetch`/axios on /function or /walker URLs.
- Pages: file-based routing in `pages/` (`[param].jac` for URL parameters, `layout.jac` for the shared shell, the
  `(auth)` group for pages that need login).
- No Python web frameworks, ORMs or databases (FastAPI, Flask, SQLAlchemy, sqlite3), and no in-memory globals as
  storage: the graph is the database and it persists across restarts.
Use a Jac feature only where it fits the job; plain code is fine where Jac adds nothing.
```

## Version note, Jac 0.36.1
# You are writing Jac 0.36.1

- Serve: `jac start main.jac` (start it in the background, or with a timeout). Check: `jac check main.jac`.
- Endpoints: `def:pub` = anyone; plain `def` or `def:priv` = logged-in caller on their own `root`. Skill `jac-sv-auth`.
- Name every endpoint in `main.jac`'s import list, or calls fail with 405. Skill `jac-fullstack-patterns`.
- Known bug: a list read right after a write can be stale. Have the writer return the fresh list
  (`return [root -->][?:Item];`) and use that.
- Known bug: a handler made inside a JSX `for` loop sees the last row. Put each row in its own component and pass the
  row as a prop.
- `jacSignup` returns a dict: check `result["success"]`. Skill `jac-cl-auth`.
- Several pages: `pages/` routing, and `app(children)` must render `children`. Skill `jac-cl-routing`.
- Shared or cross-user data: skill `jac-sv-multi-user`. Graph shape: `jac-node-edge-patterns`, `jac-walker-patterns`.
- More: `jac guide <topic>`.

## Version note, Jac 0.40.2
# You are writing Jac 0.40.2

- Read skill `jac-040-uplift` first. The other skills describe 0.36; where they disagree, the uplift skill wins.
- Serve: `jac run --serve main.jac` (`jac start` is gone). Type errors stop `jac run`, so run `jac check main.jac` first.
- Endpoints: `def:pub` = anyone; `def:protect` = logged-in caller on their own `root`. Plain `def` is not an endpoint.
- Reserved words cannot be names: write `has text: str`, not `has entry: str` (also `default`, `test`, `exit`, `by`, `sem`,
  `static`, `graph`). Uplift section 3.
- Give types their arguments: `list[str]`, not `list`. Give edges endpoints: `edge Follows: User --> User {}`.
- `jacSignup` returns a `SignupResult`: check `result.success`, then `jacLogin` before calling `def:protect`.
  Passwords may not contain the username or email. Uplift section 5.
- No `::py::` blocks: put Python in a `.py` file and import it.
- Several pages: skill `jac-cl-routing`. Shared or cross-user data: `jac-sv-multi-user`. Graph shape:
  `jac-node-edge-patterns`, `jac-walker-patterns`.
- More: `jac guide <topic>`.
