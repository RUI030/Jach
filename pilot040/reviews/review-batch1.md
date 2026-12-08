# Review, batch 1: SketchPad, LiveBoard, CodeRoom (gpt-6-sol, Jac 0.40.2)

Reviewer scope: code quality and Jac-convention fit only. Acceptance checks are graded elsewhere.
Rubric: `pilot040/rebuild/JAC_NATIVE_REVIEW.md` (0.40.2 column). Conventions checked against `jac guide`
from `/home/imrui/miniforge3/envs/jac040/bin/jac` (jac-sv-auth, jac-sv-persistence, jac-sv-multi-user,
jac-cl-routing, jac-cl-auth, jac-sv-deploy, jac-sv-streaming). `jac check` (whole program) was run on copies
under the session scratchpad; no app was started, so every runtime claim below comes from reading the code,
and the ones not checked by running the app are marked "(not run)".

Paths are relative to each run's `project/`. Score key: 2 = Jac way, 1 = partly, 0 = non-Jac or missing, n/a.

| App | Run | Jac-native score | My functional read (not the official grade) | Verdict |
|---|---|---|---|---|
| SketchPad | 20261207-030416-luna-solretry | 33/38 = **0.87** | Editor is about half built: no select/move/resize, Text tool cannot take input, no arrowheads, no sketchy look | **Drop** (salvage server.jac and the list page as snippets at most) |
| LiveBoard | 20261207-041526-luna-solretry | 30/36 = **0.83** | Most of the spec works; three real bugs (session-key leak, no reconnect after restart, background tab dropped) | **Keep with caveats** (patch the key leak first) |
| CodeRoom | 20261207-055006-luna-solretry | 24/42 = **0.57** | Core live rules not met: no real merge, no cursors, no highlighting or line numbers | **Drop** |

The Jac-native score and the functional state point in different directions for SketchPad. Its backend is
clean, but most of the editor was never built. That gap matters more for SFT than the rubric number does.

---

## 1. SketchPad

### Rubric

| ID | Score | Reason |
|---|---|---|
| A1 | 2 | `node Drawing` attached to the caller's root (`server.jac:22-27`, `:45`); no DB libs or globals. |
| A2 | n/a | No relationships besides root ownership; elements are a typed list, which acceptance.md allows. |
| A3 | 2 | `jid(drawing)` everywhere (`server.jac:76`, `pages/(auth)/index.jac:55,85`); no id fields. |
| A4 | n/a | No hierarchy. |
| A5 | 1 | `obj SketchElement` is typed (`server.jac:11-19`), but `kind: str` is a stringly enum, and `history: list[list[SketchElement]]` (`server.jac:25`) puts the client's undo stack into the persisted model. |
| B1 | 2 | All data endpoints are `def:protect` (`server.jac:34,40,49,64,74,84`); helper `now_stamp` is plain `def`. |
| B2 | 2 | No walkers; flat CRUD as functions is correct. |
| B3 | n/a | No recursive work. |
| B4 | 1 | Typed returns, but raw `Drawing` nodes are returned (`server.jac:34-37`), so `list_drawings` ships every drawing's elements plus its whole undo history to the list page. jac-sv-persistence says "report views, not raw nodes". |
| B5 | 1 | Name validated (`server.jac:41-44`, `:50-53`); `save_drawing` accepts any element payload (no kind or number checks); `rename` returns `None` while `create` raises, which is inconsistent. |
| C1 | 2 | `jacSignup`/`jacLogin`/`jacLogout` (`pages/signup.jac:25,30`, `pages/login.jac:20`). |
| C2 | 2 | Scoped by `[root -->][?:Drawing]` (`server.jac:35,75`); no user ids. |
| C3 | n/a | Nothing shared. |
| C4 | 2 | Ownership comes from traversing the caller's root (`get_drawing`, `server.jac:74-81`), so another user's jid resolves to `None`. |
| C5 | 2 | Signup, then login, then navigate, each awaited, with the server's `result.error` shown (`pages/signup.jac:25-35`). |
| D1 | 2 | Imported RPC stubs, all awaited. |
| D2 | 2 | `pages/(auth)/index.jac`, `pages/(auth)/drawings/[drawing_id].jac`; the `(auth)` group gives the automatic AuthGuard (jac-cl-routing). |
| D3 | 2 | `refresh()` after every mutation (`pages/(auth)/index.jac:41,64`). |
| D4 | 2 | No localStorage. |
| D5 | 1 | The editor is one 291-line component with about 24 `has` fields and every handler inline; no Toolbar/Canvas split, no `.impl.jac` annex. |
| E1 | 2 | `jac check` passes: 18 W3005 (empty parens), 1 W3041 (`[drawing_id].jac:71`, harmless because `useJacState` cells update `.val` synchronously; I checked the compiled JS), 3 W2075 in the tests. |
| E2 | 2 | No `jac:ignore`. |
| E3 | 1 | Scaffold demo left in: `frontend.jac` (Ping card) is still imported as `ClientApp` in `main.jac:8` and never used; `def:pub ping` stays live (`server.jac:6`). |

### Data model
`Drawing` node per user under `root` plus a list of `SketchElement` objs. This is the shape acceptance.md asks
for, and isolation comes from root ownership. The flaw is `Drawing.history`. The spec says "Undo history may
reset when the page is reloaded", but the model persists the whole undo stack. Each change appends a full copy
of the element list (`[drawing_id].jac:77-79`), and every save sends it (`:64`, `server.jac:89-92`), so stored
size and payload grow quadratically. The cause is in the harness: the planner's action "undo and zoom" reopens
the drawing after logging in again and then clicks Undo (`spec.json` actions). The model bent the data model to
pass a check that contradicts the spec.

### Live mechanism
None needed. Autosave is a revision counter with an effect loop (`[drawing_id].jac:57-75`) that saves right
after each change, which meets "within 2 s". It has no debounce, so each finished pencil stroke is one request.

### Client and editor (functional gaps)
- **Select does nothing beyond setting an index.** `mode = "select"` (`:206`) has no branch in `pointer_move`
  (`:210-227`). There is no selection box, no handles, no move, no resize, and no cursor change. The only
  selection-related actions that work are deleting the selected element and the click that sets `selected`
  (`:275`).
- **Text tool is broken.** Clicking adds an empty text element (`:185-193`), but no `<input>` or
  `foreignObject` is ever rendered, and `key_down` returns early while `text_index >= 0` (`:137`), so typing
  goes nowhere. The next click removes the empty element. Double-click (`:280`) also sets state that has no
  editor attached.
- **Arrow is drawn as a plain line** (`:278`, the same branch as line): no head.
- **No hand-drawn style**: plain SVG `<rect>`/`<ellipse>`/`<line>` (`:276-279`); roughjs is not in `jac.toml`,
  although acceptance.md names it.
- **Dragging up or left draws nothing.** `<rect width={item.width}>` with a negative width is invalid SVG and
  is not rendered (`:276`). The ellipse uses `abs()`, the rect does not.
- **Keydown probably fires twice (not run).** A `window` listener (`:33-42`) and `onKeyDown` on `<main>`
  (`:259`) both call `key_down`. When a toolbar button has focus, Ctrl+Z would undo two steps.
- **Ctrl+wheel probably also zooms the browser (not run).** React registers `onWheel` (`:272`) as a passive
  listener, so the `preventDefault` at `:241` is ignored.
- The list page shows `changed_at` as a raw ISO string (`index.jac:86`).

### Tests
Six server tests (`server.test.jac`) cover ordering, validation, rename, delete, get and the exact
round-trip of geometry. They are meaningful for the contract. The "other user" in them is only a detached node
(`:4,27,42,53,68`), not a second root, so isolation is only roughly tested. Nothing on the client is tested,
and the browser actions never exercise select, move, resize, text, arrows or the Space or wheel pan
(`spec.json` actions).

### Code quality / habits a student would learn
- Persisting UI-only state (the undo stack) in the domain node to satisfy a test.
- Returning raw nodes containing large blobs from list endpoints.
- One huge page component.
- Declaring "complete drawing flow" done with half the tool behaviours missing (T01 goal in `tasks.json`).

### Verdict: **drop as a full trajectory**
The server and list page are good Jac examples. The editor, though, would teach the model that missing select,
resize and text, plus a persisted undo blob, still count as a finished SketchPad. If you extract at file level,
`server.jac` (minus `history`), `pages/(auth)/index.jac`, `login.jac` and `signup.jac` are worth keeping.

---

## 2. LiveBoard

### Rubric

| ID | Score | Reason |
|---|---|---|
| A1 | 2 | `Room`, `MemberSession`, `Stroke`, `ChatMessage` nodes under `root.shared` (`server.jac:8-39`, `:119`). |
| A2 | 2 | Typed edges `HasMember`, `HasStroke`, `HasMessage` (`server.jac:42-48`), used in every traversal. |
| A3 | 2 | No id counters. The room code is spec-mandated. `session_key` is a deliberate secret, which is justified because there are no accounts and a jid is not a secret (jac-sv-multi-user). |
| A4 | n/a | |
| A5 | 2 | Typed fields, `obj BoardPoint`. `received_at` is stored but unused. |
| B1 | 2 | `def:pub` throughout is right for an app with no accounts (acceptance.md says so); helpers are plain `def` (`server.jac:67-101`). |
| B2 | 2 | No walkers; flat functions. |
| B3 | n/a | |
| B4 | 1 | Typed `RoomState`/`JoinResult` objs, but `strokes: list[Stroke]` (`server.jac:62`) returns raw nodes, including `author_session` (`:26`), the other members' secret keys. See the security note below. |
| B5 | 1 | Name and text validated (`:110-113`, `:242-245`); `add_stroke` accepts any colour string, any size (spec 1-20) and an unbounded point list (`:198-208`). |
| C1 | n/a | No accounts. |
| C2 | n/a | |
| C3 | 2 | Data on `root.shared`, all callers anonymous, which matches acceptance.md. Caveat: there is no `__jac_access__`/`grant`, so it works only because every caller is the guest root. |
| C4 | 1 | Undo-own and clear are checked on the server against the caller's key (`:211-225`), but the key leak lets anyone call `undo_my_stroke` or `send_message` as anyone else. |
| C5 | n/a | |
| D1 | 2 | Imported stubs, awaited. |
| D2 | 2 | `pages/index.jac`, `pages/[code].jac`; `pages/room_ui.jac` returns `JsxElement`, so by 0.40 rules it is not a route (jac-cl-routing). |
| D3 | 1 | Refetch after every action (`room_ui.jac:116,125,130,136`), but when `room_state` returns `None` (lease expired) the client keeps stale state silently and never recovers (`room_ui.jac:26`). |
| D4 | 2 | localStorage holds the per-room key and name (`frontend.jac:28,44`, `room_ui.jac:31,74`). The spec explicitly asks the browser to remember the name. |
| D5 | 1 | The whole room is one 210-line `RoomUI` in `pages/`; the start page sits in the scaffold's `frontend.jac` as `app`. No component split. |
| E1 | 2 | Passes; 6 W1037 (events typed `any`, `room_ui.jac:78,87,95,111`), 4 W3005. |
| E2 | 2 | None. |
| E3 | 1 | `def:pub ping` left (`server.jac:104`) and exported from `main.jac:4`. |

### Data model
Clean and graph-shaped. Each stroke is its own `Stroke` node with points, colour and size, attached by a
`HasStroke` edge, exactly as the spec demands ("sync strokes, not pictures"). Server order is edge insertion
order (`[room ->:HasStroke:->]`), so all boards render the same. Undo removes the newest stroke whose
`author_session` matches (`:216-223`). Clear uses `del [room ->:HasStroke:->]` (`:236`). Chat history and join
or leave notices are `ChatMessage` nodes.

**Security bug.** `room_state` returns raw `Stroke` nodes, and `author_session` is the same secret as
`MemberSession.session_key`. Every poll therefore hands every member's key to every other member, and anyone
can then undo another person's strokes or chat under their name. The tests assert on this field
(`server.test.jac:86,91,117`), so it is enshrined rather than accidental. The fix is the guide's view model
(`StrokeView` with `is_mine`), or keying strokes to `jid(member)` while keeping the secret separate.

Rooms are looked up with a Python loop (`server.jac:67-74`) rather than the store-side filter
`[root.shared -->][?:Room][?code == code]` that jac-sv-persistence recommends ("ask the store, not the
process").

### Live mechanism
Polling `room_state` every 1000 ms (`room_ui.jac:40-43`). Each poll returns the full board and chat, with no
"since" cursor. That is within the spec's 2 s and acceptable per acceptance.md, but it scales with the size of
the history. No WebSocket or SSE is used, although the 0.40 guides document both (jac-sv-deploy WebSockets with
`broadcast=True`, jac-sv-streaming).

Presence works through a 10 s lease renewed by each poll (`server.jac:80-101`); "X left" is written when some
other caller's request notices the expiry. Problems:
- `leave_room` exists but the client never calls it (no `pagehide`/`sendBeacon`), so leaving always takes the
  10 s lease plus up to 1 s of polling, which can exceed the spec's "within 10 seconds".
- **Reconnect after a restart fails when downtime is over 10 s (not run).** The old `MemberSession`s expire on
  the first poll, the returning browser's stored key gives `room_state → None`, and the client shows a blank
  board with no join form (`room_ui.jac:23-28,142`). The spec's "fills as people reconnect" is not met.
- A throttled background tab (Chrome's intensive throttling polls about once a minute) gets expired and has the
  same silent dead end.
- Expiry writes happen inside the read path (`room_state` calls `expire_members` twice per poll).

### Client
Canvas with a ref, pointer events with `setPointerCapture` and `touch-none` (touch works), normalized 0-1
coordinates, and a full redraw from the stroke list on each state change (`room_ui.jac:45-67`). jac-shadcn is
used for Card, Button and Input; the native colour and range inputs are fine. Chat keys are `text + time`
(`:195`), so two identical messages in the same minute collide. Chat bubbles are aligned by name, not by a
server-computed "mine" flag.

### Tests
Ten server tests (`server.test.jac`) covering create, join, duplicate name, unknown code, leave, stroke order,
per-author undo, clear, chat and late-joiner history. This is the best suite of the three; each test checks a
spec rule. Missing: lease expiry, and anything showing that one member cannot see another's key.

### Code quality
Compact and readable (257-line server). Issues: raw-node returns, `any` event types, an unused endpoint
(`leave_room` on the client side), the leftover `ping`, and one fat page component.

### Verdict: **keep with caveats**
The best Jac fit in the batch (typed edges, per-stroke nodes, root.shared, sensible tests). Before it goes in
as SFT, either patch `RoomState` to return a stroke view without `author_session`, or accept that the data
teaches "return raw nodes even when they hold secrets". I would patch it. Also note in the metadata that polling
stands in for the WebSocket mechanism the guides offer.

---

## 3. CodeRoom

### Rubric

| ID | Score | Reason |
|---|---|---|
| A1 | 2 | `Problem`, `Room`, `ChatMessage`, `CodeOperation`, `Presence`, `RoomVisit` nodes (`server.jac:14-85`); problems are loaded into the graph. |
| A2 | 1 | Typed edges `RoomProblem`/`RoomMessage`/`RoomOperation`/`RoomPresence`/`VisitRoom` (`:88-116`), but "been in" uses a `RoomVisit` join node carrying `last_seen` (`:46-48`, `:229-230`) instead of a data-carrying edge `root +>:Visited(last_seen=...):+> room`, which is the rubric's "join-table node" anti-pattern. |
| A3 | 0 | Hand-made ids. `operation_id = username + "-" + operation_count` (`pages/(auth)/room/[code].jac:83`) with the counter reset to 0 on every page load (`:21`). After a reload, or in a second tab of the same user, new edits reuse old ids, and `apply_code_operation` drops them as duplicates (`server.jac:393-397`), losing the edits silently (not run). `sequence=len(operations)+1` (`:406`) is a hand counter that two concurrent requests can both take. |
| A4 | n/a | |
| A5 | 1 | Stringly `difficulty`/`language`/`kind`; the lease is an ISO string compared lexically (`:150`). |
| B1 | 1 | `def:protect` on every room endpoint is right, but `ensure_problem_bank` is a seeding side effect exposed as an endpoint (`:187`) and is lazily triggered by whichever user lists problems first. The spec says "on first start". |
| B2 | 2 | No walkers needed. |
| B3 | n/a | |
| B4 | 2 | Typed `RoomSnapshot`, `RoomSummary`, `CursorView` objs. |
| B5 | 1 | Language and empty chat are validated; no check that the caller is present in the room (see C4); `deleted` is unbounded. |
| C1 | 2 | Built-in auth. |
| C2 | 0 | Identity is a client-supplied `username` read from localStorage (`[code].jac:27`, `login.jac:18`) and trusted by `enter_room`, `leave_room`, `update_cursor`, `apply_code_operation` and `send_message` (`server.jac:295,330,344,387,415`). Anyone can post or edit as anyone else. The spec prompt forbids this ("do not pass or store user ids"). |
| C3 | 2 | `__jac_access__` on Problem (READ), Room and Presence (WRITE), messages and ops (READ) and the edges (WRITE), which is the guide's archetype-wide policy pattern and is used appropriately. |
| C4 | 0 | Capacity is enforced only in the presence list. A third person still gets the editor, problem picker and language selector, and the server lets them edit code and change problem (no presence check in `choose_problem`/`choose_language`/`apply_code_operation`/`send_message`). The client hides only the right panel (`[code].jac:170`). |
| C5 | 1 | The three steps are awaited (`signup.jac:20-28`), but there is no try/except, and the flow stashes the username in localStorage as the app's identity. |
| D1 | 2 | Imported stubs, awaited. |
| D2 | 1 | `(auth)` group and `room/[code]` are right. "Back to the room after login" is unmet: `login.jac:20-24` parses `next=`, but the 0.40 `AuthGuard` redirects with `<Navigate to={redirect}>` and adds no `next` (checked in the runtime's `client_runtime.impl.jac:143-151`), so that code is dead. |
| D3 | 1 | 700 ms polling plus write-then-snapshot, but a late poll response can overwrite newer local text (`[code].jac:35-44`). |
| D4 | 0 | localStorage is the source of the user's identity across pages (`index.jac:15`, `[code].jac:27`). |
| D5 | 1 | The room is one 192-line page with no components; raw `<input>`, `<button>`, `<select>` and `<textarea>` instead of jac-shadcn Input, Tabs, Badge and Select (none were installed; `.jach-scaffold` shows only button and card). |
| E1 | 1 | Passes, but W2003 flags real dead contract parameters: `room_updates(after_sequence)` is ignored (`server.jac:378`) and `create_room(username)` is unused (`:223`). |
| E2 | 2 | None. |
| E3 | 1 | `frontend.jac` Ping demo and `def:pub ping` left in. |

### Data model
Better graph shape than SketchPad on paper: shared rooms on `root.shared` guarded by `__jac_access__`, an
operation log as nodes, per-user `RoomVisit` under the caller's root for "My rooms". But identity is not taken
from `root`, every endpoint takes `username` from the client, and the op log has broken ids (A3).

### Live mechanism and concurrent editing
**Not OT or CRDT in any working sense.** The client diffs the whole textarea against the last server snapshot
(common prefix and suffix, `[code].jac:60-98`) and sends one replace op with `base_sequence`. The server
"transforms" by shifting `position` by the net length of later ops at or before it (`server.jac:399-403`).
There is no handling of overlapping deletes, no tie-break by actor, and no client-side transform of pending
edits. The flaw that loses edits is this (not run):
- While a request is in flight the user keeps typing, so `editor_text != next_text`. The client then sets
  `snapshot = updated`, which already contains the other person's edits, but keeps its local `editor_text`,
  which does not (`:87-90`).
- The next loop iteration diffs `editor_text` against that snapshot, so the remote insertion looks like a
  local deletion and is sent as one.

That is effectively last-write-wins with extra steps: the case the spec says "is not enough". The only test
(`server.test.jac:117-135`) applies two inserts at position 0 sequentially and checks that both substrings
exist. The browser action types in one context only (`spec.json`: B types, A reads).

Other live-rule gaps:
- **Remote cursors are not implemented.** `update_cursor(code, username, 0)` always sends 0 (`[code].jac:101`),
  and nothing renders a cursor.
- **No "<name> left" in practice.** `leave_room` is never called by the client; leases just expire after 8 s
  (`server.jac:303,312`) without a notice.
- **Polling cost.** Polling every 700 ms (`:113`) calls `enter_room`, which rebuilds the full snapshot. Each
  rebuild replays the entire operation log, one node per keystroke, from scratch (`_text`, `server.jac:137-145`),
  and `room_updates` ignores `after_sequence`. Cost grows with every keystroke ever typed in the room.
- A "Refresh" button (`[code].jac:164`) is a tell that the live path was not trusted.
- **Editor**: a plain `<textarea>` with no line numbers and no syntax highlighting. No npm editor package
  (CodeMirror, Monaco) in `jac.toml`, although acceptance.md expects one.
- **Test-gaming echo.** `<pre>{editor_text}</pre>` under the textarea (`:167`) duplicates the code as visible
  text. The browser check `expect "total = 41 + 1"` matches page text, and textarea values are not page text,
  so this element exists to satisfy the harness.
- **Problem list**: difficulty filter only, no tag filter, difficulty shown as plain text with no colour
  (`:127-138`).
- **Chat**: no HH:MM, no own-right alignment, keyed by `sent_at + text` (`:185`). People have no coloured
  badges.

### Tests
Nine server tests. They are real but encode the wrong contract: identity by `username` argument everywhere,
"concurrency" that is sequential, and a cursor test that the UI never exercises (it always sends 0). They
pass while the live rules fail, so they would teach a student that this level of testing is enough.

### Code quality
The 427-line `server.jac` is readable but should be split, for example into problems, rooms and ops, or
moved into `.impl.jac` files. There are dead parameters (`after_sequence`, `create_room.username`), dead
client code (`next=` parsing), an unused endpoint (`leave_room` from the client), the leftover Ping demo, and
no error handling on signup or room calls (an unknown code passed to `enter_room` raises, and the page shows
nothing).

### Verdict: **drop**
The hardest parts of the spec (merging concurrent edits, cursors, the editor) are missing or misleadingly
named. Identity is passed in by the client against an explicit instruction, and one element exists only to
satisfy a check. As SFT data this would teach "call it OT", "trust a username parameter" and "echo the value
for the grader".

---

## Cross-app findings

### Recurring anti-patterns
1. **Declaring done with spec items missing.** Every app passed its checks with large holes (SketchPad
   select, resize and text; CodeRoom merge, cursors and editor). The model treats the planner's few browser
   actions as the definition of done and never audits against the spec.
2. **Harness-driven distortions.** These come from checks, not from the spec: the persisted undo history
   (SketchPad, from an action that undoes after logging in again), the `<pre>` echo of the textarea
   (CodeRoom), and the "Strokes: N" counter (LiveBoard, harmless).
3. **Raw nodes returned to the client.** All three return raw node types where jac-sv-persistence prescribes
   view models. The cost is quadratic payloads in SketchPad and a secret-key leak in LiveBoard.
4. **Polling the full state, no live transport.** Both live apps poll everything every 0.7-1 s with no cursor
   (CodeRoom's `after_sequence` is ignored). Neither tries `@restspec(protocol=APIProtocol.WEBSOCKET)` or SSE.
5. **Presence without leave.** Both live apps define `leave_room` and never call it from the client; both
   rely on lease expiry, and LiveBoard cannot recover from it.
6. **Lookup by Python loop** over `[root.shared -->]` or `[root -->]` instead of store filters
   (`[?:Room][?code == code]`). Minor, but it appears in all three apps.
7. **One giant page component** per app (192-291 lines), with no `.impl.jac`, no extracted components, `any`
   for event types, and raw HTML controls where shadcn components exist.
8. **Scaffold residue**: `frontend.jac` Ping demo and `def:pub ping` in all three.
9. **Identity by parameter** (CodeRoom) despite the explicit prompt line, and **pseudo-isolation tests** using
   detached nodes instead of two roots (SketchPad).

### What to add to the spec or harness
- **Spec coverage gate.** Before "done", require the model to emit a table mapping each spec bullet to a
  file:line (or "not done"); fail the run on unmapped bullets. Have the planner's actions cover every
  interactive bullet (SketchPad: select box, resize handle, text entry, arrowhead; CodeRoom: two contexts
  typing interleaved per acceptance.md, a visible remote cursor).
- **Lint planner actions against the spec.** Reject actions that contradict the spec (undo after reload in
  SketchPad). Make `expect` able to read input and textarea values so models do not add echo elements.
- **Static gates the harness can grep.** Leftover `ping`/`frontend.jac` demo; `def:protect` endpoints with
  `username`/`user_id` parameters when the app has accounts; W2003 on endpoint parameters treated as an error;
  raw `list[<node>]` returns from endpoints whose node has secret-like fields (`*_key`, `*session*`, `token`).
- **Dynamic gates.** A second account calling the first account's endpoints by jid (rubric D2/D4, using
  `JacTestClient` or the gate's browser signup). For LiveBoard, a restart with more than 10 s of downtime
  followed by reconnecting. For CodeRoom, a reload followed by typing (catches the op-id reuse).
- **Spec wording.**
  - Live apps: "use a WebSocket (`@restspec(protocol=APIProtocol.WEBSOCKET)`, `broadcast=True`) or an SSE
    stream; if you poll, poll with a since-cursor."
  - CodeRoom: "use an npm editor (CodeMirror 6 + y-codemirror or an OT library) added via `jac.toml`."
  - SketchPad: "use roughjs."
  - All apps: "endpoints return view objs, never raw nodes."
