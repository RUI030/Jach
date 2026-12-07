# Jac-native review: prompt addition and grading rubric

When a model rebuilds a real app in Jac, a passing E2E test is not enough. The app must also be **written the Jac way**:
it should use Jac's own mechanisms where they fit, rather than a React + REST + SQL app translated line by line. This
file holds two things:

1. **The prompt paragraph** added to the jac arm's prompt (section 1).
2. **The review rubric** used afterwards (sections 2-5): what to check, how to check it, and how to score it.

Sources: the Jac skills given to the jac arm (`benchmark/baseline/skills`, exported from jac 0.36.1) and the 0.40
changes in `benchmark/jac40/skills-uplift/jac-040-uplift`. Where 0.36 and 0.40 differ, both are given.

> **Pick one Jac version per experiment.** The access tags changed meaning:
>
> | Meaning | 0.36.1 | 0.40.2 |
> |---|---|---|
> | Anyone may call (anonymous runs on the guest graph; a logged-in caller runs on their own root) | `def:pub` / `walker:pub` | `def:pub` / `walker:pub` |
> | Login required, runs on the caller's own root | plain `def`, `def:priv` (`def:protect` is the same) | `def:protect` / `walker:protect` |
> | Not an endpoint | `def _name` | plain `def`, `def:priv` |
>
> Below, **LOGIN-TAG** means plain `def`/`def:priv` on 0.36 and `def:protect` on 0.40.

---

## 1. Prompt paragraph (jac arm)

Append this after the task spec and before the skills paragraph that `run.sh` already adds. Wording is version-neutral;
the skills carry the version-specific syntax.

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

Why each line exists: section 2 lists each rule with the anti-pattern it prevents.

---

## 2. Feature to Jac mechanism map

Use this when writing a spec ("which Jac features does this app exercise?") and when reviewing ("did it use them?").

| App feature | Jac way | Anti-patterns to flag | Skill |
|---|---|---|---|
| Sign up, log in, log out | Built-in auth: `jacSignup` → `jacLogin` → LOGIN-TAG calls (3 awaited steps); `jacLogout()`; `jacIsLoggedIn()` | `node User { has password... }`; `import jwt`, `bcrypt`, `hashlib` for passwords; token stored by hand in `localStorage`; a custom `/login` endpoint | jac-cl-auth, jac-sv-auth |
| Private per-user data | Nodes under `root` in LOGIN-TAG endpoints | `owner_id` / `user_id` fields or parameters used to filter; one global list filtered by user | jac-sv-auth |
| Protected pages | `pages/(auth)/...` group, or an auth check that redirects to login | Pages render private data while logged out; checks only in the UI and never on the server | jac-cl-routing, jac-cl-auth |
| Public or shared data (feed, catalog, board everyone sees) | `root.shared ++> X` plus `grant(x, level=...)` at creation; `__jac_access__` for app-owned public node types; `allroots()` only for admin scans | A `def:pub` "global" graph (anonymous and logged-in callers see different graphs); forgetting `grant` (the other user sees nothing) | jac-sv-multi-user |
| Share with one specific user | `Jac.allow_root(node, UUID(root_id), AccessLevel.X)` | Over-sharing with `grant` to everyone | jac-sv-multi-user |
| Roles (admin, owner, member) | Platform role for the admin portal; app roles as a field on a node in the user's graph, or on the membership edge; checked on the server | Role checked only in the client; role passed in as a parameter | jac-sv-auth, jac-sv-multi-user |
| Relationships (follow, favorite, member of, tagged, assigned to) | Typed `edge` (with `has` fields when it carries data, such as `since` or `role`); edge filters `[a ->:Follows:->]` | `has follower_ids: list[str]`; join-table nodes holding two ids | jac-node-edge-patterns |
| Hierarchy or graph (folders, comment threads, mind map, knowledge tree, diagram, circuit, dependency graph) | Nodes and edges as the structure; a walker with `visit` for recursive work (cascade delete, subtree copy, totals, reachability, layout order), aggregating in an exit ability | Parent ids in fields with recursive Python loops; the whole graph serialized into one JSON string field | jac-walker-patterns, jac-node-edge-patterns |
| Simple CRUD and list reads | `def:pub` or LOGIN-TAG functions with typed returns (`-> list[Task]`) | A walker with one `Root entry` and no `visit` (a "function in walker costume"); `-> dict` everywhere instead of node types | jac-sv-endpoints |
| Ids | `jid(node)` for keys, `jobj(id)` to resolve | `has id: int` counters, uuid fields, Python `id()` | jac-sv-persistence |
| Client calls the server | `import from feature.store { fn, Type }` in the client, then `await fn(...)`; walkers with `root spawn W(...)` | `fetch("/function/...")`, axios; forgetting `await` | jac-fullstack-patterns |
| After a change | Write, then refetch every reader whose data changed | Patching client state by hand and never re-reading (drifts from the server) | jac-fullstack-patterns |
| Several pages | `pages/` routing: `index.jac`, `[slug].jac`, `layout.jac`, `[...notFound].jac` | A manual `<Router>` mixed with `pages/`; a single page that swaps views with `if` and has no URLs | jac-cl-routing |
| State shared across pages (cart, current user, filters) | Server is the source of truth; stateful shell, or `createContext` when distant components need it | `localStorage` as the real store of app data; a `glob` mutated from many components | jac-cl-organization |
| Persistence | The graph (persists automatically, survives restart) | `sqlite3`, SQLAlchemy, Django or FastAPI models, JSON files, an in-memory `glob` list as the database | jac-sv-persistence |
| Live updates (chat, presence) | SSE with `-> Generator` (jac-sv-streaming), or `@restspec(protocol=APIProtocol.WEBSOCKET)` | Polling every 500 ms when the spec asks for live updates | jac-sv-streaming, jac-sv-deploy |
| File upload | `UploadFile` parameter plus `store()` | Base64 strings in node fields for large files | jac-sv-endpoints |
| AI feature (summarize, classify, suggest) | `by llm()` with typed outputs and `sem` strings | Hand-built HTTP calls to an LLM API, parsing JSON from text | jac-by-llm |
| Concurrent or background work | `flow` / `wait`, `async def` | Python `threading` | jac-concurrency |

---

## 3. Review checklist

Score each item **2** (done the Jac way), **1** (partly, or mixed with a non-Jac pattern), **0** (non-Jac pattern, or
missing), or **n/a** (the app has no such feature). Every score needs **evidence**: a file and line, a grep hit, or the
result of a dynamic test from section 4.

### A. Data model and persistence

| ID | Check | Evidence |
|---|---|---|
| A1 | Domain entities are `node`s; nothing stores app data in Python DB libraries, JSON files, or in-memory globals | grep G1, G2; restart test D3 |
| A2 | Relationships are typed `edge`s; edges that carry data use `has` fields | grep G3; read the node and edge declarations |
| A3 | Ids come from `jid`/`jobj`; no hand-made id counters or uuid fields | grep G4 |
| A4 | Hierarchies and graphs are modelled as nodes and edges, not parent-id fields or JSON blobs | read the model; grep G5 |
| A5 | Node fields are typed; no `any` or bare `dict` where a node or obj type fits | `jac check` warnings; read declarations |

### B. Server endpoints and walkers

| ID | Check | Evidence |
|---|---|---|
| B1 | Each endpoint has the right access tag: anonymous reads `:pub`, everything that touches a user's data LOGIN-TAG, helpers not served | read every endpoint; dynamic test D1 |
| B2 | Function vs walker is chosen by whether it traverses: walkers `visit`; single-node CRUD and list reads are functions | grep G6 (walkers without `visit`) |
| B3 | Recursive or graph-wide work uses a walker (or a clear graph traversal), aggregating once in an exit ability rather than reporting per node | read walkers |
| B4 | Endpoints return typed nodes or objs (`-> list[Task]`), not hand-built dicts | grep G7 |
| B5 | Endpoint inputs are validated on the server (for example, empty title or a negative amount is rejected) | dynamic test D5 |

### C. Auth, ownership and sharing

| ID | Check | Evidence |
|---|---|---|
| C1 | Uses the built-in user system; no custom user/password/JWT code | grep G8 |
| C2 | Per-user data is scoped by `root`, never by a user-id parameter or field | grep G9; dynamic test D2 |
| C3 | Shared data uses `root.shared`/`grant`/`allow_root`/`__jac_access__` with the least access level that works | read; dynamic test D2 |
| C4 | Permission checks (owner-only edit and delete, roles) happen on the server, not only by hiding buttons | dynamic test D4 |
| C5 | Signup flow is signup → login → first LOGIN-TAG call, each awaited; failed signup and login show the server's error | read the signup handler; try a bad password |

### D. Client

| ID | Check | Evidence |
|---|---|---|
| D1 | Server calls go through imported RPC stubs, each awaited; no `fetch`/axios to `/function` or `/walker` | grep G10 |
| D2 | Multi-page apps use `pages/` file routing with URL params; protected pages are in `(auth)` or redirect to login | `find pages`; open a deep link while logged out |
| D3 | Write-then-refetch after mutations; no stale lists after an action or a reload | dynamic test D3 |
| D4 | Cross-page state has one owner (shell or context); `localStorage` only for view conveniences | grep G11 |
| D5 | Components are organized (stateful shell, `.impl.jac` annexes for long handlers, one feature per folder) rather than one giant file | `wc -l` on `.jac` files; read the layout |

### E. Toolchain hygiene

| ID | Check | Evidence |
|---|---|---|
| E1 | `jac check` passes with no errors; warnings are few and understood | run `jac check` on the entry |
| E2 | No blanket `# jac:ignore[...]` used to silence real type errors | grep G12 |
| E3 | No leftover scaffold or demo code, scratch files, or a second app copy | `git diff --stat scaffold` |

**Jac-native score** = sum of applicable items ÷ (2 × number of applicable items). Report it beside the functional
score; do not merge them, because an app can be idiomatic and broken, or working and un-Jac-like.

---

## 4. How to check

### Static greps (run in the generated project, excluding `node_modules`, `.jac`, `dist`)

Any hit is a lead to read, not an automatic 0.

| ID | Looks for | Pattern (ripgrep, `-g '*.jac'`) |
|---|---|---|
| G1 | Python DB or web frameworks | `import (from )?(sqlite3\|sqlalchemy\|fastapi\|flask\|django\|peewee\|pymongo)` |
| G2 | Globals used as storage | `^glob .*(=\s*\[\]\|=\s*\{\})` in server modules |
| G3 | Id lists instead of edges | `has \w*_?ids?\s*:\s*list` |
| G4 | Hand-made ids | `has id\s*:\|uuid4\|next_id\|id_counter` |
| G5 | Parent ids or JSON blobs | `has parent(_id)?\s*:\s*str\|json\.dumps\(` in node fields |
| G6 | Walkers that never visit | list `walker` declarations, then check each body for `visit` |
| G7 | Dict-shaped returns | `-> dict` on `def` endpoints |
| G8 | Custom auth | `password\|bcrypt\|hashlib\|jwt\|secret_key` outside client calls to `jacSignup`/`jacLogin` |
| G9 | User-id scoping | `(user_id\|owner_id\|author_id\|username)\s*[:=]` used to filter reads |
| G10 | Raw HTTP to own server | `fetch\(\|axios\|/function/\|/walker/` |
| G11 | Client storage | `localStorage\|sessionStorage` |
| G12 | Silenced checks | `jac:ignore` (count, then read each) |

### Dynamic tests (with the app running from a fresh database)

| ID | Test |
|---|---|
| D1 | Call every LOGIN-TAG endpoint with no token: each must return 401. Call `:pub` reads anonymously: they must not leak private data |
| D2 | Two users, A and B. A creates private data and B must not see it. A creates shared data and B must see it, with the right permissions (read only, or can comment, and so on) |
| D3 | Make changes, reload the page: lists are current. Restart the server: all data is still there |
| D4 | As B, call A's owner-only endpoints directly (edit or delete A's item by `jid`): the server must refuse |
| D5 | Send invalid input (empty, too long, wrong type, negative): the server rejects it with a message, not a 500 |

The existing gate (`jach/core/gate.jac`) already runs the restart check; D1, D2 and D4 need a second account, which
the gate's browser actions can create with the built-in signup.

---

## 5. Beyond Jac idioms: what else to grade

Report three scores per run, kept separate:

1. **Functional**: the spec's acceptance checks or E2E suite (for example, the RealWorld Playwright suite), including
   after a restart.
2. **Jac-native**: section 3 above.
3. **UI quality**, scored by a reviewer subagent from Playwright screenshots of every page, at 1280 px and 390 px:
   - Every page in the spec exists and is reachable by navigation, not only by typed URL
   - Loading, empty and error states exist (no blank screen while fetching; a clear message when a list is empty or a
     call fails)
   - Forms: labels, disabled submit while saving, the server's error shown next to the form
   - Interaction quality where the spec asks for it: drag and drop, hover and floating effects, animated transitions,
     zoom and pan on canvases, keyboard use
   - Layout holds at 390 px with no sideways scroll; text is readable; nothing overlaps
   - The look is consistent across pages (one component set, one spacing scale)

Keep the grading evidence (grep output, dynamic test log, screenshots) in the run directory next to `gate.json`.
