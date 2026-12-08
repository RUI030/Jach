# Review: CodeRoom built by Claude Sonnet (Jac 0.40.2), compared with gpt-6-sol

Run: `runs/20261207-071311-sonnet` (harness: 20/20 tests, both browser actions passed).
Compared with: `runs/20261207-055006-luna-solretry` (Sol), reviewed in `review-batch1.md` section 3.

Reviewer scope: code quality, spec coverage and fit with Jac conventions. Rubric: `rebuild/JAC_NATIVE_REVIEW.md`,
0.40.2 column. Conventions were checked against `jac guide` from the jac040 binary (jac-sv-auth,
jac-sv-multi-user, jac-cl-routing, jac-sv-deploy, reference/persistence, reference/config). I ran `jac check`
on the whole program, on a copy under the session scratchpad. I did not start the app. Every runtime claim
below comes from reading the code, and claims I could not check without running it are marked "(not run)".
Paths are relative to `project/`. Generated `components/ui/` is excluded.

Files reviewed: `server.jac` (442 lines), `ot.jac` (180), `ot.test.jac` (154), `main.jac`, `frontend.jac`,
`pages/layout.jac`, `pages/login.jac`, `pages/signup.jac`, `pages/(auth)/index.jac` (73),
`pages/(auth)/room/[code].jac` (198), `components/{AuthForm,ProblemPanel,CodeEditor,ChatPanel}.jac`
(72 / 160 / 249 / 64), and `jac.toml`.

**Overview:** this is a real working design. It uses CodeMirror 6 from npm, with line numbers and syntax
highlighting. It has a correct OT core (tested over every pair of single edits), a Jupiter-style client with
one op in flight plus a buffer of pending ops, view objs everywhere, and a sensible component split. Its
weaknesses are smaller:
- Live updates come from 400 ms polling of a growing state.
- Remote cursors are not transformed.
- Two endpoints do not check presence.
- The display name comes from the client.
- The Ping scaffold is still there.

---

## 1. Rubric

Score key: 2 = the Jac way, 1 = partly, 0 = not the Jac way or missing, n/a.

| ID | Score | Reason |
|---|---|---|
| A1 | 2 | `Profile`, `Problem`, `Room`, `Doc`, `Seat` and `Message` are nodes (`server.jac:22-76`). The globals are constants only (`:16-19`). The graph persists, and nothing is stored in Python or a database library. |
| A2 | 2 | Typed edges `Solving`, `HasDoc`, `Seated`, `Holds`, `Posted` (`:78-82`). "My rooms" follows root `->:Holds:->` Seat `<-:Seated:<-` Room (`:226-227`). `Seat` is a real presence entity (colour, tabs, cursor, here; `:61-68`), not an id-pair join node. The minor cost: `Message.author` is a plain string, with no edge to its author (`:72`). |
| A3 | 2 | `jid()` is used for problem, message and seat ids (`:179`, `:400`, `:393`). There are no node-id counters. `rev`/`seq` are OT revision numbers, which is a legitimate use. The tab id is `str(Math.random())`, a session id that is new on every load (`[code].jac:31`). Find-by-id uses a jid loop instead of `jobj` (`:278-279`), which is a style issue only. |
| A4 | n/a | No hierarchy. |
| A5 | 1 | Nodes are typed, but the op type is `list[any]` (`:49`, `:316`), where `list[int \| str]` would fit. `difficulty`, `language` and `status` are stringly-typed enums (`:30`, `:40`, `:122`). `jac check` reports about 77 W1037 `any` warnings in app code, mostly CodeMirror interop. |
| B1 | 2 | Every room endpoint is `def:protect` (`:194-431`). Helpers are plain `def` (`:133-186`), and `ot.jac` is plain `def` on purpose, shared by client and server (`ot.jac:3`). The leftover `def:pub ping` is scored under E3. |
| B2 | 2 | No walkers, and nothing recursive. Functions are the right shape. |
| B3 | n/a | |
| B4 | 2 | Only view objs reach the client: `ProblemView`, `RoomSummary`, `Person`, `ChatLine`, `RoomState`, `Change` (`:84-131`). No raw nodes. |
| B5 | 1 | Validated: language (`:292`), blank chat (`:433`), presence for chat and edits (`:332`, `:437`), and op length, where an op that does not span the doc raises ValueError and the reply is a reset (`:368`). Not validated: `choose_problem` and `set_language` have no presence or capacity check (`:273-298`). `set_name` takes any string (`:194`). Chat length is not capped. |
| C1 | 2 | Built-in auth: `jacSignup` → `jacLogin` (`AuthForm.jac:25,31`) and `jacLogout` (`layout.jac:15`). |
| C2 | 1 | Data is scoped by `root` (`Holds` and `my_seat`, `:149-157`), and no endpoint takes a user id. But the display name is supplied by the client: `set_name(name)` stores whatever the client sends (`:194-200`, `AuthForm.jac:36`). Chat ownership (`mine`) is then decided by comparing that name string (`:405`). |
| C3 | 2 | Shared data uses `root.shared ++>` plus a `grant` at creation, with a level chosen and documented per type: Room, Doc and Seat get WRITE, Problem gets CONNECT, Message gets READ (`:1-8`, `:209-213`, `:163`, `:170`, `:264`). This matches jac-sv-multi-user. Seat needs WRITE because the other person's sync marks a stale seat as left (`:322-327`). |
| C4 | 1 | Edits and chat are refused on the server unless the caller is present (`:332-334`, `:437`). Problem and language changes are not: a third person, or someone who has left, can call `choose_problem` or `set_language` with only the code (`:273-298`). The client hides the whole room when full (`[code].jac:169-177`). Better than Sol, where nothing was gated. |
| C5 | 2 | Signup → login → `set_name`, each awaited. The server's signup error is shown (`AuthForm.jac:26-27`), and so is "Wrong username or password" (`:33`). There is no try/except around network failures. |
| D1 | 2 | Server functions are imported as stubs and awaited. `leave_room` on pagehide is deliberately fire-and-forget (`[code].jac:125-128`). |
| D2 | 2 | `pages/(auth)/index.jac` and `pages/(auth)/room/[code].jac`, plus a root `layout.jac`, as jac-cl-routing describes. Return-to-room: the layout saves the room path while logged out (`layout.jac:10-12`), and the login form navigates back to it (`AuthForm.jac:37-39`) (not run). |
| D3 | 1 | Changes become visible on the next 400 ms poll. The language is set optimistically (`[code].jac:157`), so a poll already in flight can briefly flip it back. The polling itself is the rubric's anti-pattern ("Polling every 500 ms when the spec asks for live updates"). |
| D4 | 2 | The server is the source of truth. `localStorage` holds only the personal font size (`CodeEditor.jac:155,221`), which the spec asks for. `sessionStorage` holds only the after-login path. |
| D5 | 2 | A stateful shell (`RoomPage`, 198 lines) passes props and callbacks to `ProblemPanel`, `CodeEditor` and `ChatPanel`. `AuthForm` is shared by login and signup. No `.impl.jac`. The sync state is a `Ref` of a stringly-keyed dict (`[code].jac:29-42`), and the selects and tab buttons are raw HTML or Buttons rather than shadcn Select and Tabs, which were not installed. |
| E1 | 1 | `jac check` on the whole program: 0 errors. Warnings: about 97 W1037 (about 20 of them in generated ui), W2003 for unused `iterChanges` lambda parameters (harmless, the callback signature requires them), W6002/W6004 for JS idioms in interop code, and a W1100 for "react" that comes from my symlinked node_modules. The warnings are understood but there are not few of them. |
| E2 | 2 | No `jac:ignore`. |
| E3 | 1 | The Ping demo is still there: `def:pub ping` (`server.jac:188-191`), its import in `main.jac:4`, and a dead `frontend.jac` that `main.jac` never imports. |

**Jac-native score: 35/42 = 0.83** (21 applicable items). Sol scored 24/42 = 0.57.

---

## 2. Checks for the anti-patterns found in Sol's builds

**1. Identity from the client: present, mild.**
- `set_name(name: str)` stores the name the client sends as the caller's Profile name. It sets the name only
  the first time and never renames (`server.jac:193-200`). The client sends the login username
  (`AuthForm.jac:36`).
- A crafted first call by a new account could claim any display name, such as `alice`. That name then
  appears in the people list and in chat, and the real alice would see that account's messages as her own,
  because `mine = m.author == seat.name` (`:405`).
- No endpoint takes a username to filter data. Seats, rooms and chat permission all come from `root`
  (`:149-157`, `:437`).
- I found no server-side "current username" accessor in the 0.40 guides (only REST `/user/me`), so this is a
  workaround, but its trust boundary is weak.
- Sol, by contrast, passed `username` into every endpoint.

**2. Last-write-wins sync: absent. This is a real OT design.**
- `ot.jac`: ops are retain/insert/delete lists, with `apply_op`, `transform` (tie goes to `a`) and `compose`.
- The server (`sync_room`, `server.jac:351-373`) transforms the incoming op against every change since the
  client's `rev`, with history winning ties. It then applies the op, appends `Change(tab, seq, op)` to a capped
  history (500 entries), and dedupes resends by `(tab, seq)`.
- The client (`[code].jac:48-118`) keeps one op in flight (`sent`) and composes new typing into `pending`
  (`:145-149`).

Trace of both people typing before a sync arrives:
1. A has `pA` and B has `pB`, both made on revision r.
2. A's tick sends `pA` at r. The server applies it, giving r+1.
3. B's tick sends `pB` at r. The server computes `pB' = T(pA, pB)` with `pA` winning ties, applies it, giving
   r+2, and replies with `[pA, pB']`.
4. On B, `pA` is from another tab, so it is transformed against `sent` (`T(pA, pB)` gives `pA'`, and `sent`
   becomes `pB'`) and then against `pending`. The result is applied without being echoed back (`remoteMark`).
5. B's own change arrives as an ack and clears `sent` (`:57-61`).
6. On A's next tick, `pA` is its own ack and `pB'` is transformed against A's `pending`. That `pending` will
   later be transformed on the server against `pB'`, with `pB'` winning ties, so both sides use the same
   tie-break.

The two sides converge. On the server, concurrent `sync_room` calls are serialized by the runtime's
SERIALIZABLE transaction and replay-on-conflict (reference/persistence "Concurrent writes",
`[serve] on_conflict = "retry"`). The docstring's "Jac replays the losing request" (`:6-7`) is therefore
accurate. `Room.joins` is bumped only to force a conflict between two simultaneous joins (`:37`, `:347`).

Edit ids on reload: no problem. The tab id is new on every page load (`[code].jac:31`). The first sync uses
`rev = -1`, which forces a full reset (`server.jac:352`), so ids from before a reload cannot collide (this
was Sol's bug).

Remaining edge cases:
- A reset (op rejected, or more than 500 revisions behind) silently drops local unsent edits
  (`[code].jac:51-54`).
- Characters outside the BMP, such as emoji, are refused by a transaction filter so that JS and Python
  lengths agree (`CodeEditor.jac:38-61`). That is correct but silent.

**3. Raw nodes returned: absent.** All endpoint return types are objs or primitives (`server.jac:84-131`,
`:189-431`). Note: Sol also returned raw nodes in CodeRoom (`list_problems -> list[Problem]`,
`create_room -> Room`, `find_room -> Room | None`, `send_message -> ChatMessage | None`, Sol
`server.jac:218-235,415`). The earlier review's B4 = 2 for Sol missed this.

**4. Polling instead of server push: present.**
- Each open room tab calls `sync_room` every 400 ms (`[code].jac:124`), skipping a tick while a call is in
  flight (`:87`).
- Every call is a write transaction. It updates the caller's Seat (tabs, cursor) and may mark the other seat
  as left.
- Every call reads: a linear scan of all rooms in `root.shared` (`find_room`, `:133-140`), all seats, the
  caller's seats across all rooms (`my_seat`, `:150`), and the whole chat.
- Every reply contains: the edit changes since `rev` (incremental, which is good), and also the full problem
  (statement and examples), the people, and the **entire chat history** (`:379-408`). The payload grows with
  the chat, and is sent 2.5 times a second per tab.
- No WebSocket or SSE. In fairness, the 0.40 WebSocket walker's `broadcast=True` fans out to every client of
  that walker, not per room (jac-sv-deploy line 79), so a per-room channel takes more work.
- Presence freshness is 1.5 s (`:18`). Hidden tabs have their timers throttled: about 1/s at first, and
  Chrome's intensive throttling can drop chained timers to about 1/min after 5 min hidden. So a backgrounded
  tab can be marked "left", then "joined" again, which spams chat and briefly frees the seat for a third
  person (not run).

**5. Leftover scaffold: present.**
- `def:pub ping` (`server.jac:188-191`) is an anonymous endpoint, still imported in `main.jac:4`.
- `frontend.jac` (the Ping page) is dead code that nothing imports.

**6. Endpoints never called: absent, apart from `ping`.**
- `leave_room` is called on `pagehide` and on unmount (`[code].jac:125-135`).
- Every other endpoint is used: `set_name` in AuthForm; `create_room`, `room_exists` and `my_rooms` on Home;
  the rest on the room page.
- Dead data: `Seat.anchor` and `Person.anchor` are stored and returned, but never drawn.

**7. Design bent to pass the harness: absent.**
- CodeMirror renders real DOM text, so `expect "total = 41 + 1"` passes without an echo element.
- `aria-label="Code editor"` is set on the content element (`CodeEditor.jac:183`), as the spec asks.
- I found nothing that exists only for a check.

**8. Spec items declared done but missing or partial:**

| Item | State | Evidence |
|---|---|---|
| Remote cursors with names | Partial | Coloured bar plus name label (`CodeEditor.jac:118-143`). Offsets are the sender's local position, which includes their unsent ops. They are drawn untransformed and only once per poll, as DOM injected into `scrollDOM` rather than a CodeMirror decoration. They lag or sit off by a few characters during interleaved typing, and settle when typing stops (acceptance #32) (not run). |
| Line numbers | Done | `basicSetup` (`CodeEditor.jac:2,179`). |
| Syntax highlighting | Done | `@codemirror/lang-*` (`CodeEditor.jac:6-9,23-34`) and `jac.toml:25-33`. The language switches through a Compartment (`:203-210`). |
| Tag filter | Done | Tag buttons, any-of match, combined with difficulty (`ProblemPanel.jac:58-67,88-91`). Search requires every word to be in the title (`:95`). |
| "left" messages | Done | Stale seat (`server.jac:322-327`) or `leave_room` (`:423-426`). |
| Capacity on every action | Partial | Edits and chat are gated (`:332`, `:437`); `choose_problem` and `set_language` are not (`:273-298`). |
| Return to room after login | Done (not run) | `layout.jac:10-12`, `AuthForm.jac:37-39`. |
| Chat HH:MM, own messages on the right | Done | `ChatPanel.jac:3-8,39-41`. "Mine" is decided by name string (see check 1). No auto-scroll to the newest message. |
| Load problems "on first start" | Partial | Loaded lazily by the first `list_problems` call (`server.jac:245-267`). Concurrent first calls converge through replay. |
| Personal font size 12–24 | Done | `CodeEditor.jac:155,219-222,237-245`. |
| Coloured people badges, same user in two tabs counted once | Done | `ChatPanel.jac:25-33`; seat per user with a map of tabs (`server.jac:342`). |

**9. Component split: good.** The room page is a 198-line stateful shell. Problem, editor and chat are
separate components with typed props and callbacks, and AuthForm is reused for login and signup, as
jac-cl-organization describes. No file is oversized. CodeEditor (249 lines) is mostly CodeMirror interop
helpers at module level. Sol's room was one 192-line page with no components and raw HTML controls.

---

## 3. Data model

- `root.shared` holds `Problem` nodes (granted CONNECT) and `Room` nodes (granted WRITE).
- `Room` links to:
  - `-[HasDoc]->` one `Doc`, holding the text, `rev`, `base_rev` and a capped `history: list[Change]` op log;
  - `-[Solving]->` at most one `Problem` (the edge is replaced on change, `:280-281`);
  - `-[Posted]->` `Message` nodes (READ);
  - `-[Seated]->` `Seat` nodes, one per user per room, kept after they leave.
- Each user's root has `Profile` (display name) and `-[Holds]->` their Seats. "My rooms" walks Holds to
  Seated.
- Room `code` is a random 6-letter string, checked unique by a scan (`:204-207`).
- Compared with acceptance.md's "Jac mechanisms": problems are shared nodes (tags as a list, which is
  allowed); the room is shared with its doc, a revision/op log and Message nodes; there is a per-user
  "been in" link; access is protect-only; built-in auth; `pages/room/[code]`; an npm editor through
  `jac.toml`. Everything matches except the live channel (polling instead of WebSocket or streaming).
- The op log is a capped list field on `Doc`, not nodes. That is a reasonable choice for keystroke-rate data,
  and it avoids Sol's replay-the-whole-log cost.

## 4. Live mechanism

A single combined call (`sync_room`) handles presence, edit upload and download, and the read of problem,
language, people, cursors and chat, every 400 ms. Edits are sent as incremental op changes. Everything else
is sent as a full snapshot.
- Editing is correct OT: tested at the core, serialized by the runtime on the server, and with the standard
  one-op-in-flight transform on the client.
- Join and leave come from tab heartbeats (1.5 s freshness) plus `leave_room` on `pagehide`. `pagehide` fires
  a plain async call, not `keepalive` or `sendBeacon`, so it may not arrive. The 1.5 s heartbeat timeout is
  the fallback.
- Weak points: the full chat is resent on every poll; cursors are untransformed; the heartbeat is tight
  against throttling of background tabs; and each poll is a write, so the two users' polls can conflict in
  SERIALIZABLE (each reads the other's seat and writes its own) and get replayed. That costs work but stays
  correct.

## 5. Client structure

- `main.jac` re-exports the endpoints. Routing has `pages/layout.jac` (header with Log out and the
  return-to-room memory), `login` and `signup` (thin wrappers over AuthForm), `(auth)/index` (Home) and
  `(auth)/room/[code]` (the shell).
- Components: `ProblemPanel` (tabs, filters, search, statement with backtick code spans, examples in `<pre>`),
  `CodeEditor` (CodeMirror view and Compartments for language and font, a transaction filter, op extraction,
  remote apply, cursor overlay), `ChatPanel`.
- The OT functions are imported from the same `ot.jac` on both sides, a nice use of Jac codespaces.
- Weak points: the sync state lives in an untyped `Ref` dict (`[code].jac:29-42`); there are no error or
  loading states beyond "Room is full" or "No room"; and Home does not catch errors from `create_room`.

## 6. Tests

- `ot.test.jac` has 20 tests (the harness's 20/20).
- They are meaningful for the riskiest piece. They include an exhaustive check that every pair of single
  edits converges and that neither side's inserted text is lost (`ot.test.jac:108-121`), and an exhaustive
  check of `compose` against sequential application (`:144-155`).
- Not covered at all: the server endpoints (capacity, presence, dedupe, transform-on-server, the reset path)
  and the client's `receive()` transform against `sent` and `pending`.
- The model did write `server.test.jac` twice. The harness refused it both times with "tests are frozen"
  (events seq 118 and 225), even though the file did not exist. So the missing server tests are a harness
  artifact, not a model omission.
- The browser actions in `spec.json` do not include interleaved typing, so the merge was never checked end to
  end.

## 7. Verdict for SFT: **keep with caveats**

This is the first CodeRoom in the pilot whose hard part (concurrent editing) is actually solved, and solved
in a way an SFT student should learn from:
- the typed OT module is shared by client and server;
- the server relies on the runtime's conflict replay;
- view objs are returned;
- shared data uses `root.shared` and `grant`, with levels justified;
- routing uses `(auth)`;
- components are well split.

Before including it, patch or annotate these:
1. Remove `def:pub ping`, its `main.jac` import, and `frontend.jac`.
2. Add the presence check from `send_message` to `choose_problem` and `set_language`.
3. Treat the `set_name` display-name trust as a known weakness. At least, do not decide `mine` by name: mark
   messages through a `Seat` or root link, for example a `Wrote` edge from the Seat.

Note also that the live transport is 400 ms full-state polling. If the SFT set should teach WebSocket or SSE,
pair this sample with one that does. Do not present this one as the model answer for live updates.

---

## 8. Sol vs Sonnet

| Point | Sol (gpt-6-sol) | Sonnet |
|---|---|---|
| 1. Identity from the client | **Present**: `username` parameter on enter, leave, cursor, edit and chat | **Mild**: only the display name, via `set_name`; data scoped by root |
| 2. Last-write-wins edit sync; ids reset on reload | **Present**: diff against a snapshot re-sends the other person's edits as deletes; op ids reset on reload | **Absent**: real OT with transform on both sides; tab id new on each load plus a reset on first sync |
| 3. Raw nodes returned | **Present** (partly): `list[Problem]`, `Room`, `ChatMessage` | **Absent**: view objs only |
| 4. Polling instead of push | **Present**: 700 ms; replays the full op log per call; `after_sequence` ignored | **Present**: 400 ms; incremental ops, but full chat, problem and people each time |
| 5. Leftover Ping scaffold | **Present** | **Present** |
| 6. Endpoints never called | **Present**: `leave_room` | **Absent**: `leave_room` is used; only `ping` is unused |
| 7. Design bent for the harness | **Present**: `<pre>` echo of the textarea | **Absent** |
| 8. Spec items missing | Many: no cursors, line numbers, highlighting, tag filter, "left", HH:MM or own-right chat; return-to-room dead; capacity only in the people list | Few: cursors untransformed; capacity not checked on problem and language; lazy seeding |
| 9. Component split | One 192-line page, no components | Shell plus 3 panels plus AuthForm |
| Jac-native score | 24/42 = 0.57 | 35/42 = 0.83 |
| Verdict | Drop | Keep with caveats |
