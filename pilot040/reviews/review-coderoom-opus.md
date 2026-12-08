# Review: CodeRoom built by Claude Opus (Jac 0.40.2), compared with Sonnet and gpt-6-sol

Run: `runs/20261207-083751-opus` (harness: both browser actions passed; 5/5 OT `test` blocks in `server.jac`
pass, and the harness's "0/5" was a harness bug).
Compared with: `review-coderoom-sonnet.md` (Sonnet, 35/42) and `review-batch1.md` section 3 (Sol, 24/42, with
the Sonnet review's correction that Sol also returned raw nodes).

Reviewer scope: code quality, spec coverage and fit with Jac conventions. Rubric: `rebuild/JAC_NATIVE_REVIEW.md`,
0.40.2 column. Conventions were checked against `jac guide` from the jac040 binary (jac-cl-routing,
jac-sv-auth, jac-walker-patterns, jac-sv-endpoints, jac-sv-deploy). I ran these on a copy under the session
scratchpad:
- `jac check` on the whole program: 0 errors.
- `jac test server.jac`: 5 passed.
- A probe test of my own, which also passed:
  - every pair of single ops on `"abcde"` (inserts, deletes of every length, both tie-breaks) converges under
    `transform_ops`;
  - 3000 random pairs of `diff_ops` sequences converge.

I did not start the app. Runtime claims that come only from reading the code are marked "(not run)". Paths
are relative to `project/`, and the generated `components/ui/` is excluded.

Files reviewed:
- `server.jac` (747 lines, including the 5 tests)
- `frontend.jac` (386 lines: ProblemPanel, CodeEditor, PeoplePanel and a tokenizer)
- `main.jac`
- `pages/layout.jac`, `pages/login.jac`, `pages/signup.jac`
- `pages/(auth)/index.jac` (78 lines) and `pages/(auth)/room/[code].jac` (184 lines)
- `jac.toml`
- the trajectory: `events.jsonl` and `tasks.json`

**Overview.** This is a real working design, close to Sonnet's in quality but different in shape.

Strengths:
- Real OT. The server transforms incoming ops against an op log of `Edit` nodes. The client rebases on the
  server snapshot, so it converges by construction.
- A data-carrying `Visited(at)` edge from the user's root, which is exactly the shape acceptance.md asks for.
- `jobj` for find-by-id.
- One real walker (`sync_room`) that `visit`s, with a typed `has reports` channel.
- Cursors are transformed on the server. Chat is fetched incrementally.
- No `localStorage`.
- Very few check warnings.

Weaknesses:
- The editor is hand-rolled (a transparent textarea over a tokenized `<pre>`) instead of an npm editor.
- 300 ms polling that sends the full text and the raw `Problem` node on every tick.
- The `Edit` log is never trimmed and is scanned on every tick.
- No idempotency when a request is retried.
- The display name comes from the client and can be overwritten at any time, and presence is keyed by that
  name.
- Chat, problem and language changes are not gated by presence.
- The `ping` scaffold is still there.

---

## 1. Rubric

Score key: 2 = the Jac way, 1 = partly, 0 = not the Jac way or missing, n/a.

| ID | Score | Reason |
|---|---|---|
| A1 | 2 | `Profile`, `ProblemBank`, `Problem`, `Room`, `Edit`, `Member` and `ChatMsg` are nodes (`server.jac:67-144`). The globals are constants only (`:200-202`). The graph persists. |
| A2 | 2 | Typed edges: `HoldsBank`, `HoldsRoom`, `InBank`, `ShowsProblem`, `HasEdit`, `HasMember`, `HasMessage`, and the data-carrying `Visited(at)` from the user's root to the room (`:146-198`, used at `:439-448`, `:617-634`). This is the best "been in" model of the three builds. Weak point: `Member` is tied to its user by a `username` string, not by an edge from that user's root (`:121-131`, `:486`). That is scored under C2. |
| A3 | 2 | `jid(p)` on the client and `jobj(problem_id)` plus an `isinstance` check on the server (`[code].jac:131`, `server.jac:580-583`). This follows the guide; Sonnet used a jid loop. `Room.version` and `chat_seq` are protocol sequence numbers for OT and incremental chat, not hand-made ids. `Problem.pid` is the id from the file. |
| A4 | n/a | No hierarchy. |
| A5 | 1 | Ops are a typed `TextOp` obj and `list[TextOp]` (`:21-26`), better than Sonnet's `list[any]`. But the kinds are strings: op `kind` "insert"/"delete", chat `kind` "msg"/"system", `status` "ok"/"missing"/"full", and `difficulty`/`language` (`:22`, `:41`, `:47`, `:84`, `:100`). Only 4 W1037 warnings in app code. |
| B1 | 2 | Every room endpoint is `def:protect` and every helper is plain `def`. The OT functions are plain `def` and are imported by the client (`[code].jac:7-8`, `frontend.jac:4`). Nits: `current_username` (`:407`) is exposed as an endpoint and imported in `main.jac:4`, but only the server calls it. Seeding happens lazily inside `list_problems` (`:389-393`), the same as Sonnet. `ping` is scored under E3. |
| B2 | 2 | `sync_room` is a `walker:protect` that finds the room from Root, `visit [room]`, and does the work in `with Room entry` (`:637-697`). It uses the typed report channel `has reports: list[RoomUpdate] = []`, which jac-walker-patterns recommends. Everything else is a function. A `def:protect` would have done the same job, but the walker is a legitimate shape. |
| B3 | n/a | |
| B4 | 1 | `RoomUpdate`, `Person`, `ChatLine` and `RoomSummary` are view objs. But `list_problems -> list[Problem]` returns raw nodes (`:389`), and `RoomUpdate.problem: Problem \| None` (`:53`, `:528-538`) puts the whole node, with statement and examples, into every 300 ms sync reply. The client depends on the raw node for `jid(p)`. Same score as Sol's raw-node B4 in batch 1. |
| B5 | 1 | Validated: blank chat (`:607-610`), language (`:593`), problem id type (`:581`). Op positions are clamped (`:205-213`), so a malformed op cannot crash the server. Not validated: no presence or capacity check on `set_problem`, `set_language`, `send_message` or `leave_room` (`:575-614`). `save_profile` takes any string, including an empty one (`:396`). Chat length is not capped. |
| C1 | 2 | Built-in auth: `jacSignup` → `jacLogin` → `save_profile` (`signup.jac:44-58`), `jacLogin` (`login.jac:33`), `jacLogout` (`layout.jac:15`). |
| C2 | 1 | Data is scoped by root: `Profile` and `Visited` hang off `root`, and no endpoint takes a user id. But the display name comes from the client: `save_profile(username)` overwrites `Profile.username` on every call (`server.jac:396-404`). Every room action then keys on that name: Member lookup (`:486`, `:565`, `:690`), chat author (`:611`) and "mine" (`frontend.jac:368`). This is worse than Sonnet's set-once `set_name` (see check 1). |
| C3 | 2 | `root.shared` plus archetype-wide `__jac_access__` on nodes and edges, with READ for the bank and its edges, CONNECT for Problem, and WRITE for Room and Member, which the other user's prune has to write (`:72-193`). Nit: `Edit`, `ChatMsg` and their edges are WRITE although they are never changed after creation, so READ would be the least level (`:110-118`, `:134-144`). |
| C4 | 1 | Capacity is enforced on the server in `join_room` and on every `sync_room` through `admit` (`:551`, `:660-663`), so a third person cannot edit. `set_problem`, `set_language` and `send_message` have no presence check, so anyone logged in who knows the code can change the problem or language, or chat. Sonnet at least gated chat. |
| C5 | 2 | Signup → login → `save_profile`, each awaited. The server's signup error is shown (`signup.jac:49-51`). A failed login shows "Wrong username or password", and the call is inside a try (`login.jac:32-39`). |
| D1 | 2 | Server functions are imported as stubs and awaited, and the walker is called with `root spawn` (`[code].jac:73`). `leave_room` on unmount and the `do_*` handlers are fire-and-forget, so their errors are silently dropped. |
| D2 | 2 | `pages/(auth)/index.jac` and `pages/(auth)/room/[code].jac` (automatic AuthGuard) plus a root `layout.jac`. Return-to-room: the layout renders before the guard and sends a logged-out user to `/login?next=<path>` (`layout.jac:19-21`); login navigates to `next` (`login.jac:9-19,41`). This fixes the gap batch 1 found with the bare AuthGuard (not run for a deep link while logged out; T02's browser action only checks login → Home). The query string is parsed by hand, twice, because `URLSearchParams` failed type checking (trajectory T01-1 m8); the guide's answer is `new(URLSearchParams, ...)`. |
| D3 | 1 | Polling every 300 ms. Problem and language are set optimistically (`[code].jac:134-146`), so a sync already in flight can briefly flip them back. This is the rubric's polling anti-pattern. |
| D4 | 2 | The server is the source of truth, and there is no `localStorage` or `sessionStorage` at all. Font size is page state only, so it resets on reload. |
| D5 | 1 | A stateful shell (`RoomPage`, 184 lines) passes props to three components. But all three, plus a 100-line tokenizer, sit in one 386-line file still named `frontend.jac` from the scaffold, rather than in `components/`. Login and signup duplicate the query helper (`login.jac:9`, `signup.jac:9`) instead of sharing a form. Tags and the language selector are raw `<button>` and `<select>` elements. |
| E1 | 2 | `jac check` on the whole program: 0 errors. In app code, about 24 warnings: 9 W3005 (empty parentheses), 4 W3037 (`-> None`), 4 W1037 (`any`), one W3030 (8 props on CodeEditor), one W2003, and a W1100 for "react" caused by my symlinked node_modules. Sonnet had about 77 W1037. |
| E2 | 2 | No `jac:ignore`. |
| E3 | 1 | `def:pub ping` is still in `server.jac:9-12` and imported in `main.jac:4`. The Ping page in `frontend.jac` was replaced by real components, so there is no dead page. |

**Jac-native score: 34/42 = 0.81** (21 applicable items). Sonnet 35/42 = 0.83; Sol 24/42 = 0.57.

---

## 2. The nine anti-pattern checks

**1. Identity from the client: present, moderate (worse than Sonnet, better than Sol).**
- `signup.jac:58` sends the typed username to `save_profile`, which stores it under the caller's root and
  overwrites it on every call (`server.jac:396-404`). `current_username()` reads it back for every room action
  (`:546`, `:564`, `:611`, `:659`).
- Presence is keyed by that string (`admit`, `:486`; `leave_room`, `:565`; the cursor update, `:690`).
- So any account can call `save_profile("alice")` once and then:
  - share alice's `Member` (her presence, colour and cursor);
  - count as alice for capacity, which lets a third account into a full room;
  - post chat that alice's client shows on the right as her own (not run).
- No endpoint takes a username parameter (Sol's bug), and `my_rooms` is scoped by root.
- Fix: make the name set-once (or read it from the auth profile), and link `Member` to the user's root with an
  edge instead of a name.

**2. Last-write-wins vs real merge: absent. This is real OT, with a rebase on the server snapshot.**

How it works:
- The server (`sync_room`, `:664-684`) gathers every `Edit` node with `version > base_version` and concatenates
  their ops.
- It runs `transform_ops(mine, server_ops, False)`, applies the transformed `mine`, stores it as a new `Edit`
  node, and returns `theirs` (the server ops transformed past `mine`) together with the full `room.text`.
- The client (`[code].jac:65-111`) keeps one request in flight (`busy`). It sends `diff_ops(confirmed, sent)`.
- On reply it computes `pending = diff_ops(sent, now_local)` (typing done while the request was in flight),
  transforms `pending` against `upd.ops`, and sets `local = apply_ops(upd.text, pending')` (`:88-99`).
- So the client always adopts the server's text plus its own unsent typing, and convergence does not depend on
  the client applying remote ops correctly.

Trace of both people typing before a sync arrives:
1. A has `a` and B has `b`, both on version v.
2. A's tick commits `a` as v+1.
3. B's tick sends `b` at base v. The server transforms `b` against `a`, commits `b'` as v+2, and replies with
   `theirs = a'` and `text = base·a·b'`.
4. B had typed `p` during the flight. B computes `p' = T(p, a')` and shows `base·a·b'·p'`. The next tick sends
   `diff(base·a·b', local)` at v+2.
5. A's next tick gets `theirs = b'` (`a` is already in A's `confirmed`) and the same rebase happens on A's
   side. Both sides end on the server text.

Mismatched tie-breaks: the client puts pending first, `True` (`:90`), and the server puts incoming second,
`False` (`:675`). This only changes the order of equal-position inserts, not convergence, because the client
re-diffs the actual texts before sending. TP1 holds in my exhaustive single-op probe and the random diff-pair
probe.

Edit ids across reloads: no problem. There are no client op ids. A reload calls `join_room`, which returns
fresh `text` and `version`. Two tabs of the same user each keep their own base, and the server returns every
edit after that base, including the other tab's, so this is also correct.

Remaining defects:
- **No idempotency.** If the reply is lost after the server committed the edit (the exception path sets
  `upd = None`, `[code].jac:83-85`), the next tick resends the same diff at the old base. The server transforms
  it against its own committed copy and **inserts the text twice** (not run). Sonnet dedupes by `(tab, seq)`.
- Ops are prefix/suffix diffs of 300 ms windows (`server.jac:285-307`). When text repeats (typing "a" next to
  an "a"), the guessed position can differ from the intended one. Nothing is lost, but concurrent inserts can
  land on the wrong side of each other.
- **The `Edit` log is never trimmed.** One node per committed sync, and every tick loads all `HasEdit`
  neighbours to filter by version (`:665-668`). The cost of a tick grows with the room's whole editing
  history (not run). Sonnet capped its history at 500.

**3. Raw nodes returned: present, partly.**
- `list_problems -> list[Problem]` (`:389`).
- `RoomUpdate.problem: Problem | None` (`:53`), filled from `[room ->:ShowsProblem:->]` (`:528-538`). The full
  node (statement and examples) goes out on every 300 ms sync.
- Every other return is a view obj.

**4. Polling instead of server push: present.**
- Each room tab spawns `sync_room` every 300 ms (`[code].jac:113-122`) and skips a tick while a request is in
  flight.
- Every call is a write transaction: `admit` updates `last_seen`, `prune_members` may write, and the cursor is
  written.
- Every call reads:
  - a linear scan of all rooms in `root.shared` (`find_room`, `:428-436`);
  - every `Edit` node;
  - every `ChatMsg` node, filtered in Python by `seq` (`:520-523`);
  - every `Member`.
- Every reply contains the **full room text** (`:535`) plus transformed ops, the full Problem node and the
  people. Chat is incremental (`chat_after`), which beats Sonnet's full chat on every poll.
- No WebSocket or SSE, and the trajectory never opened jac-sv-streaming or jac-sv-deploy.
- Presence:
  - Freshness is 10 s (`:474`), much more tolerant of throttled background tabs than Sonnet's 1.5 s.
  - Pruning runs only inside someone's sync, so "left" appears at 10 s plus up to one tick. That is
    borderline against acceptance #37 ("within 10 s").
  - `leave_room` runs only on React unmount (`[code].jac:115-120`), which a tab close does not trigger, and
    there is no `pagehide`.
  - Leaving the room in one of two same-user tabs (SPA navigation) marks the user absent ("bob left"). The
    other tab's next tick re-admits them ("bob joined") (not run).

**5. Leftover scaffold: present.** `def:pub ping` (`server.jac:9-12`) is still imported in `main.jac:4`. The Ping
page in `frontend.jac` was replaced.

**6. Endpoints never called from the client: present, mild.**
- `ping` is never called.
- `current_username` is exposed as `def:protect` and imported in `main.jac`, but only the server calls it.
- Every other endpoint is used, including `leave_room` (on unmount) and `room_exists` (Home join).
- Dead field: `RoomUpdate.code` is never read on the client.

**7. Design bent to pass the harness: absent.**
- The editor is a transparent `<textarea aria-label="Code editor">` over an `aria-hidden` `<pre>` that renders
  the tokenized, highlighted text (`frontend.jac:299-312`). This is the standard overlay-editor technique. The
  `<pre>` is the visible rendering, not an extra echo.
- It does put the code into the page text, which makes `expect "total = 41 + 1"` pass. Unlike Sol's echo,
  though, it does a real job.
- Nothing else looks check-shaped.

**8. Spec items:**

| Item | State | Evidence |
|---|---|---|
| Remote cursors with names | Mostly done | A coloured bar and name label (`frontend.jac:313-324`). The server transforms the sender's cursor over concurrent ops (`server.jac:685-694`), which Sonnet does not do. The receiver draws it on its local text without transforming it past its own pending typing. The position is `col × 0.6em`, a monospace approximation, so tabs and wide glyphs drift (not run). The receiver's own caret is transformed through remote edits (`frontend.jac:237-251`). |
| Line numbers | Done | Own gutter (`frontend.jac:293-297`). |
| Syntax highlighting | Done, crude | Hand-written tokenizer with keyword lists for each language (`frontend.jac:17-77`). No block comments and no multi-line strings. No npm editor, which acceptance.md expects ("an npm code editor component added through `jac.toml`"). |
| Tag filter | Done | Any-of tag toggles combined with difficulty (difficulty is multi-select) and title-word search (`frontend.jac:107-130`, `:196-225`). |
| "left" messages | Done, borderline timing | Prune at more than 10 s (`server.jac:471-481`) or `leave_room` on unmount. No `pagehide`. |
| Capacity on every action | Partial | Join and edits are gated; problem, language and chat are not (`:575-614`). |
| Return to room after login | Done (not run) | `layout.jac:19-21`, `login.jac:9-19,41`. Signup also carries `next`. |
| Chat HH:MM, own messages on the right | Done, with caveats | `PeoplePanel` (`frontend.jac:365-378`), auto-scrolls to the newest message (`:336-341`). The time is formatted on the server in the **server's** timezone (`server.jac:340-342`). "Mine" is decided by name string. |
| Load problems "on first start" | Partial | Lazy, on the first `list_problems`; the `ProblemBank.loaded` flag makes it idempotent (`:353-386`). |
| Personal font size 12–24 | Done | Not persisted across reloads (`[code].jac:156-158`, `frontend.jac:283-287`). |
| Same user in two tabs counted once | Done | One `Member` per username. Left/joined flicker when one tab navigates away. |

**9. Component split: adequate, weaker than Sonnet's.**
- The room page is a 184-line stateful shell with three prop-driven components.
- But the components live in one 386-line `frontend.jac` (the scaffold's filename), together with the
  tokenizer and keyword tables.
- Login and signup are two near-copies, sharing neither a form nor a helper.
- No file is a monolith. Sol had one 192-line page with no components; Sonnet had a shell plus four component
  files.

---

## 3. Data model

- `root.shared`:
  - `-[HoldsBank]->` `ProblemBank` (READ, `loaded` flag) `-[InBank]->` `Problem` nodes (CONNECT, `order` =
    position in the file);
  - `-[HoldsRoom]->` `Room` (WRITE: `code`, `text`, `version`, `language`, `chat_seq`, `updated_at`).
- Each `Room` links to:
  - `-[ShowsProblem]->` at most one `Problem`, replaced on change (`:584-585`);
  - `-[HasEdit]->` `Edit` nodes (version, author name, transformed ops): the op log;
  - `-[HasMember]->` `Member` nodes (username, colour, cursor, `last_seen`, `present`), kept after a user leaves;
  - `-[HasMessage]->` `ChatMsg` nodes (seq, author name, text, kind, epoch time).
- Each user's root has a `Profile` (display name) and `-[Visited(at)]->` edges to rooms. "My rooms" walks
  Visited and sorts by the edge's `at` (`:617-634`).
- The room code is a random 6-letter string, checked unique by a scan (`:416-425`).
- Against acceptance.md's "Jac mechanisms":
  - Problems in a shared place, loaded from the file: yes.
  - Shared Room with the document, an op log and Message nodes: yes. The op log is nodes, not Sonnet's capped
    list.
  - A per-user "been in" edge: yes. This is the best match of the three builds.
  - `pages/room/[code]` and built-in auth: yes.
  - The live channel (WebSocket or streaming) and the npm editor: missing.

## 4. Live mechanism

- One combined walker call every 300 ms handles presence, edit upload and download, cursor, people, problem,
  language and new chat lines.
- Editing is correct OT with a rebase on the server snapshot. It is simpler than Sonnet's Jupiter client, and
  convergence holds by construction, because the client re-derives its pending ops from text.
- Server-side writes rely on the runtime's serialized transactions with replay on conflict, the same as
  Sonnet. Each tick is a write, so the two users' ticks can conflict and get replayed (correct, but extra work).
- Costs:
  - the full text, the raw Problem and all people go out on every tick;
  - all Edit, ChatMsg and Member nodes are loaded on every tick;
  - the Edit log grows without bound.
- Correctness gap: a retry after a lost reply duplicates the edit, because the request carries no id.

## 5. Client structure

- `main.jac` re-exports the endpoints and the `app` wrapper.
- `pages/layout.jac` is the shell: header, Log out, and a logged-out redirect that carries `next`.
- `pages/login.jac` and `pages/signup.jac` are the auth forms.
- `pages/(auth)/index.jac` is Home: create, join, My rooms.
- `pages/(auth)/room/[code].jac` is the stateful shell: join on mount, the tick, and handlers.
- `frontend.jac` holds the components:
  - `ProblemPanel`: tabs as Buttons, filters, search, statement with backtick code spans, examples in `<pre>`;
  - `CodeEditor`: the overlay editor, gutter, tokenizer, caret transform, cursor overlay, language select and
    font buttons;
  - `PeoplePanel`: badges, chat, Enter-to-send.
- The OT functions live in `server.jac` and are imported into client code. This is the same shared-code idea as
  Sonnet's `ot.jac`, but it means the client bundle depends on the server module (`[placement.pins]` pins
  `frontend` and `pages.*` to the client, `jac.toml:38-40`).
- Sync state lives in several `useRef`s (`[code].jac:27-33`), which is clearer than Sonnet's stringly-keyed
  Ref dict.
- Weak points:
  - no error or loading state beyond the join card;
  - `handle_create` and `do_join` have no error handling;
  - the textarea is `overflow-hidden` with `absolute inset-0`, so very long lines may clip the caret (not
    run).

## 6. Tests

- Five `test` blocks inside `server.jac` (`:699-748`), all passing:
  - `apply_op` clamping;
  - the `diff_ops` round trip;
  - `transform_pos`;
  - one same-line insert convergence;
  - four hand-picked concurrent pairs, including overlapping deletes and multi-op diffs.
- They cover the riskiest pure code, but by examples, not exhaustively. My exhaustive and random probes found
  no counterexample, so the core is sound.
- Not covered:
  - the endpoints: capacity, presence, prune, transform on the server;
  - the client rebase in `tick`;
  - the retry duplicate.
- The browser actions have B type while A watches, never interleaved typing, so the merge was never checked end
  to end.

## 7. Trajectory and the 2-task plan

Turns: 23 in 24 minutes, made up of PLAN 7, T01-1 10, T01-2 3 and T02 3.

**Planning (6 minutes).**
- The first plan had seven tasks. It was refused because it named functions that were not declared yet.
- Opus then wrote declaration stubs for every file during the plan step (eight writes in one turn).
- Next, six tasks were refused because a parameter was named `new`, a JavaScript reserved word.
- Opus then collapsed the plan to two tasks, saying "Only two browser actions exist, and the checker wants
  every task proven by one".
- So the 2-task plan was shaped by the harness, not by the domain.

**Effect on training value.**
- **T01-1 did all of the implementation.** Its turns:
  - a 25.6K-character `server.jac` write after about 4 minutes of silent reasoning;
  - a 10.9K fix;
  - 9.8K of pages;
  - a 25.7K `frontend.jac` write;
  - a 9K room page;
  - a passing browser run.
- **That same session ends `stalled:step-tokens`** (seq 114), even though its last browser run was ok.
- **T01-2** (3 turns: list, read 8 files, submit) and **T02** (3 turns: list, read 2 files, submit) contain no
  code changes. T02's login page had already been written in T01-1.
- So the "passed" sessions teach "read and submit", and the session that actually builds the app is labelled
  stalled.
- The visible narration is a single line before each huge write ("Now let me write the server bodies."). There
  is almost no step-by-step reasoning or incremental verification to learn from.
- What T01-1 does show:
  - reacting to check errors: E1053 on `URLSearchParams`, which it worked around rather than fixing the
    guide's way; E2023, a redundant slot brace;
  - spotting a real bug itself: a doubled report in `locate`.
- Under `fold = failures-only`, check whether T01-1 is kept at all.

## 8. What Opus did that neither Sonnet nor Sol did

**Good**
- A data-carrying `Visited(at)` edge from the user's root, the shape acceptance.md recommends.
- `jobj` with a type check for find-by-id.
- A real `visit`ing walker with a typed `has reports` channel.
- The op log stored as `Edit` nodes, and a client rebase on the server snapshot. It is simpler than Jupiter and
  converges by construction.
- Remote cursors transformed on the server, and the local caret transformed through remote edits.
- Incremental chat (`chat_after`) and auto-scroll.
- No browser storage at all.
- The fewest check warnings of the three.
- A 10 s presence window instead of Sonnet's fragile 1.5 s.

**Bad**
- A hand-rolled editor and tokenizer instead of CodeMirror via `jac.toml`.
- The full text and the raw Problem node sent on every 300 ms tick.
- An unbounded Edit log scanned on every tick.
- No retry idempotency.
- A display name that can be overwritten at any time, used as the presence key.
- Chat not gated (Sonnet gated it).
- Chat times in the server's timezone.
- `frontend.jac` used as a component bucket.
- The query-string parser duplicated instead of `new(URLSearchParams, ...)`.

## 9. Verdict for SFT: **keep with caveats (the code); re-segment or drop the trajectory as recorded**

**The code** is a good second CodeRoom sample, of the same quality as Sonnet's and complementary to it:
- different but correct OT (snapshot rebase vs Jupiter);
- a better graph model for "My rooms";
- a real walker;
- view objs for most returns.

Before including it, patch:
1. Remove `def:pub ping` and its import in `main.jac`. Make `current_username` a plain `def`.
2. Make the name set-once (or take it from the auth profile). Key `Member` by an edge from the user's root, not
   by a name. Decide `mine` on the server.
3. Gate `set_problem`, `set_language` and `send_message` on presence, as `admit` does.
4. Return a `ProblemView` instead of the raw `Problem`, both in `list_problems` and in `RoomUpdate`.
5. Add a client tab id and sequence number so a retried sync is not applied twice. Compact or prune old `Edit`
   nodes.

As with Sonnet, do not present it as the model answer for live transport (it polls) or for the editor (no npm
editor).

**The trajectory** is weak as recorded:
- The real work sits in a session labelled stalled, made of four very large writes.
- The two passing sessions are read-and-submit only.
- If it is used, merge T01-1 and T01-2 into one successful episode and drop T02. Otherwise use only the final
  code, for example as a distillation target.

---

## 10. Sol vs Sonnet vs Opus

| Point | Sol (gpt-6-sol) | Sonnet | Opus |
|---|---|---|---|
| 1. Identity from the client | **Present**: `username` parameter on enter, leave, cursor, edit and chat | **Mild**: display name set once by `set_name`; data scoped by root | **Moderate**: `save_profile(name)` can overwrite the name at any time, and presence (`Member`), chat author and "mine" all key on it; data scoped by root |
| 2. LWW edit sync; ids reset on reload | **Present**: snapshot diff re-sends remote edits as deletes; op ids reset on reload | **Absent**: Jupiter OT with tab id and seq; reset on first sync | **Absent**: server-side OT over an `Edit` node log plus a client rebase on the server snapshot; no client ids, so reloads are safe. **But a retried sync is applied twice.** |
| 3. Raw nodes returned | **Present**: `list[Problem]`, `Room`, `ChatMessage` | **Absent** | **Present** (partly): `list[Problem]`, and `RoomUpdate.problem` on every tick |
| 4. Polling instead of push | **Present**: 700 ms, replays the full op log | **Present**: 400 ms, full chat each time | **Present**: 300 ms, full text and Problem each time, chat incremental, Edit log scanned in full |
| 5. Leftover Ping scaffold | **Present** | **Present** | **Present** (endpoint only) |
| 6. Endpoints never called | **Present**: `leave_room` | **Absent** apart from `ping` | **Mild**: `ping`, and `current_username` exposed but only called by the server |
| 7. Design bent for the harness | **Present**: `<pre>` echo | **Absent** | **Absent**: the `<pre>` is the real highlighting layer |
| 8. Spec items missing | Many | Few: untransformed cursors; problem and language not gated; lazy seed | Few: no npm editor (crude highlighting); problem, language and chat not gated; "left" at about 10 s; server-timezone times; lazy seed |
| 9. Component split | One 192-line page | Shell plus 3 panels plus AuthForm, one file each | Shell plus 3 panels, all in one 386-line `frontend.jac`; login and signup duplicated |
| Jac-native score | 24/42 = 0.57 | 35/42 = 0.83 | 34/42 = 0.81 |
| Turns / minutes | 43 / 16 | 34 / 22 | 23 / 24 |
| Verdict | Drop | Keep with caveats | Keep the code with caveats; the trajectory needs re-segmenting (the real work is in a stalled session) |
