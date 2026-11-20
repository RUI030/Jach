# 0007: Fold and unfold

- **Status:** Accepted, 2026-11-12. **Amended the same day: see section 10, which overrides sections 1, 2 and 5 where they differ.**
- **Layer:** context assembly
- **Builds on:** [0005](0005-task-format.md) (context resets per task; steps fold when they pass), [0006](0006-tool-set.md) (`unfold`)

## Principles

1. **Nothing is ever deleted.** Every message is stored in full with a stable id. Folding changes only what the model is shown.
2. **The harness folds; the model unfolds.** No language model writes a summary, at any level. Fold text is filled into fixed templates from the structured result of each tool (section 3). The only model-written text in a fold is the task's `goal`, which was written in Plan before the work started.
3. **No compaction.** There is no step that rewrites the whole history.

Why the harness and not the model:

| Evidence | Source |
|---|---|
| Untrained model-driven folding scored below a plain agent | [context-folding-foldgrpo](../knowledge/context-management/context-folding-foldgrpo.md) |
| The weakest model tested failed at managing its own memory | [memgpt](../knowledge/context-management/memgpt.md) |
| Hiding old tool results by rule matched LLM summaries on solve rate | [jetbrains-complexity-trap](../knowledge/context-management/jetbrains-complexity-trap.md) |
| A failed call left in context is copied by small models | [feedback-that-backfires](../knowledge/stuck-in-a-loop/feedback-that-backfires.md) |

This departs from the method in [context-folding-for-coding-agent-harnesses](../knowledge/context-management/context-folding-for-coding-agent-harnesses.md), where the model chooses what to fold and writes the summary. We keep its other invariants: stable ids, stored sources, recoverable lineage, protected content.

## 1. Three levels

```mermaid
flowchart LR
    F[Full] -->|superseded or old| L[Line]
    L -->|step passes| B[Block]
    B -->|task ends| C[Card]
    L -.->|unfold| F
    B -.->|unfold| L
    C -.->|unfold| B
```

| Level | Covers | Shown to the model as | Example |
|---|---|---|---|
| Full | One tool call and its result | The original text | |
| Line | One tool call and its result | One line with an id | `[m12] edit tasks.impl.jac -> check failed: E1053 line 14` |
| Block | One finished step | A few lines with an id | `[s3] Server step passed. Wrote tasks.impl.jac. Implemented AddTask, ListTasks. 3 attempts. Errors met: E1053 (wrong argument type).` |
| Card | One finished task | Its id, title, status and the `goal` sentence from the task card. All implementation detail is hidden. | `[T03] passed. Add a task: store a new task and show it in the list.` |

## 2. When a turn goes from Full to Line

Every tool call ends with a status set by the harness: `ok`, `failed` or `refused`.

| Status | Set when |
|---|---|
| `ok` | The tool ran and, for a file change, the checks are clean; for `test` and `browse`, everything passed |
| `failed` | The tool ran but a check, a test or an `expect` failed; or the tool itself returned an error |
| `refused` | Validation stopped the call (tool not allowed, path outside the task, repeat of a failed call) |

Folding rules:

| Rule | Reason |
|---|---|
| A `failed` or `refused` turn is folded as soon as the model makes its next call. Only the newest failure is ever shown in full. | The model needs the current error to fix it. Older errors take space and invite copying. The line still says what was called and that it failed. |
| A `read` or `write` of a file that has since been read or written again is folded | Only the newest view of a file is true |
| An `ok` result of `guide`, `lookup`, `map`, `search`, `test` or `browse` older than the last *K* turns is folded | Old output is rarely needed again |
| The model's reasoning is removed from every turn once its tool call has been made | It is stored for the log, not shown again. The Ornith template keeps all earlier reasoning by default ([chat-templates](../research/chat-templates.md)), so training trajectories must be rendered the same way as run time: earlier turns with an empty think block. |

- *K* is not guessed. The harness starts with all `ok` turns Full inside a step and we lower *K* from measurement (tokens per step against pass rate). The published best values differ by harness (10 and 58 in the two measured in the JetBrains study), so no outside number transfers.
- Reasoning that runs away is a separate problem, handled by a budget on generation (decisions 10 and 15), not by folding.

## 3. How a line is generated

No text is composed. Each tool returns two things: the full result for the model, and a record with fixed fields. One function renders any record as a line.

```
[id] <tool> <target> -> <status>[: <code> <message>]
```

| Field | Filled from |
|---|---|
| `id` | Message id assigned when the turn is stored |
| `tool` | Tool name |
| `target` | The tool's main parameter (table below) |
| `status` | `ok`, `failed`, `refused` |
| `code` | First error code from the compiler, or a fixed reason word from the harness |
| `message` | The compiler's own message for that error, copied as is, first line only, cut at a fixed length |

- **No line numbers in a folded line.** The file has changed since, so an old line number points at the wrong code. Line numbers appear only in the live, unfolded error.
- **No source code in a folded line.** The message says what was wrong; the failed code itself is what small models copy.

| Tool | `target` | On failure | Example |
|---|---|---|---|
| `read` | path | `not-found` | `[m4] read tasks.jac -> ok` |
| `write` | path | first check error | `[m9] write tasks.impl.jac -> failed: E1053 Cannot assign str to int` |
| `edit` | path | first check error, or `old-not-found`, `old-not-unique`, `no-change` | `[m12] edit tasks.impl.jac -> failed: old-not-found` |
| `search` | the text | none | `[m5] search "Add" -> ok (3 hits)` |
| `lookup`, `map`, `guide` | name, path or topic | `unknown` | `[m6] lookup AddTask -> ok (walker, planned)` |
| `install` | package names | `install-error` and the installer's first error line | `[m2] install lucide-react -> ok` |
| `test` | test names, or `all` | first failing test and its assertion message | `[m15] test all -> failed: test_toggle_task expected True, got False (2 of 3 pass)` |
| `browse` | action name | first failing step, plus the first page error if any | `[m20] browse "add a task" -> failed: expect "Buy milk"; POST /walker/AddTask 405` |
| `add_task`, `drop_task`, `pick` | task id | failing plan check | `[m3] add_task T03 -> ok` |
| `submit` | step or phase | first failing gate item | `[m22] submit Server -> ok` |
| `unfold` | the id | `unknown-id` | `[m18] unfold m9 -> ok` |

A block is rendered the same way from the step's records: files written, names implemented, number of `failed` turns, the distinct error codes met with their messages, final status.

## 4. What is never folded

| Item | Where it sits |
|---|---|
| System prompt and the tools of the phase | Top |
| The current task card and step | Top |
| Signatures the task uses (from the graph) | Top |
| The newest content of each file in the task's `writes` | In place, at its latest read or write |
| The current first error | Last tool result |

## 5. Layout of one request

```mermaid
flowchart LR
    S[Fixed] --> C[Cards]
    C --> B[Blocks]
    B --> L[Lines]
    L --> R[Recent]
```

| Part | Content | Changes |
|---|---|---|
| Fixed | System prompt, tools | Per phase |
| Cards | Current task card; one line per finished task | Per task |
| Blocks | Finished steps of this task | Per step |
| Lines | Folded turns of the current step | Grows at its end |
| Recent | Full turns | Every turn |

The order is oldest and most stable first. A fold only ever changes text near the end, so the server's prompt cache stays valid for everything before it. This matters on a local server, where re-reading a long prompt costs seconds.

## 6. Unfold

- `unfold(id)` takes any id shown in a line, block or card.
- The content comes back as an ordinary tool result at the end of the context. History is not re-expanded in place, so the cache is kept.
- One level at a time: a card gives its blocks, a block gives its lines, a line gives the full turn.
- Output is bounded. A long turn is returned in part, with the range to ask for next.
- The unfolded result is itself folded later by the rules of section 2.

Risk: the model may never call `unfold`. It rarely loaded documentation on its own (3 of 12 tasks), and the source article saw no spontaneous recovery. Two answers: the lines and blocks carry the facts most often needed, so unfold is rarely required; and the training trajectories must contain correct uses of `unfold`.

## 7. Measured from the start

Tokens per request and per step; number of folds; `unfold` calls and whether the next action used the result; files re-read after their turn was folded (a sign the fold hid something needed).

## 8. Decided in discussion (2026-11-12)

- No model-written summaries or notes. The task `goal` is the card text.
- A finished task shows only that it is done and what it was for.
- Failures are folded; the model sees the call and its status, and opens the detail only with `unfold`. The newest failure stays in full.
- Reasoning is not kept in history.

## 9. Hand-over text

The model writes no comment when a task finishes or when another session takes over.

| Moment | What the next context gets | Written by |
|---|---|---|
| Task finished | The card line; the code and passing checks are the record | Harness |
| Fresh restart of a step | Task card, current file contents, the current first error, the folded lines of earlier attempts | Harness |
| Admin steps in | The same, plus the right to unfold everything, including the stored reasoning | Harness |
| `stuck` or `replan` | The same, plus the `reason` the model gave in the call | Model (one parameter) |

The model's running theory of the bug is deliberately not carried over: a fresh start works because the stale theory is gone.

## 9. Training view

Training trajectories are rendered with the same rules, so the model learns in the context it will see at run time: `ok` calls in full, earlier failures as one line.

## 10. Amendment: start with failures only

Reason: training cost. If the context changes shape at every turn, every model turn needs its own training sample, each re-reading a long, mostly repeated context for one reply ([0012](0012-run-log-format.md) section 4). The less the context is rewritten, the more turns one sample can cover.

What is active now, inside one session (one task):

| Rule | State |
|---|---|
| A `failed` or `refused` turn is folded to a line when the model makes its next call | **Active** |
| Context resets at each task; finished tasks appear as cards | **Active** |
| Superseded reads and writes of a file are folded | Deferred |
| `ok` results older than *K* turns are folded | Deferred |
| A finished step is folded to a block | Deferred |
| Reasoning is removed from earlier turns | **Withdrawn.** Reasoning stays, as the Ornith template renders it. Runaway reasoning is stopped by a budget on generation. |

Deferred rules are switched on only when measurement shows a session running out of room or the model being misled by stale content.

Also added: **the context never shows who acted.**

- A fix made by the admin is shown as an ordinary assistant turn.
- A `stuck` call, its result, and any admin hint are removed from the view once the step moves on.
- This holds at run time and in training samples alike, so the model learns the correct action directly and never learns that help exists in the history.

## 11. Harness v1: failures-only folding, no `unfold` (decided 2026-11-20)

The folding of section 10 is frozen as the context format of harness v1, the version training data is made with. v1 has no `unfold` tool, and the Block and Card levels of section 1 are not built.

Why:

- Measured on 156 sessions (Haiku, levels 1 to 6 and three change requests, 2026-11-19): none went over 32k tokens, the step limit; 2 went over 24k, and both were sessions stuck in a loop, not sessions short of room. Loops are the supervisor's job, not folding's.
- Only failed calls are folded, and a folded line keeps the error. Everything else the model may want again is a file it can `read`.
- A tool added later changes the tool list in every prompt, so data made before it no longer matches what the model is served. Leaving `unfold` out now keeps v1 data valid.

Revisit if the JacLLM pilot shows sessions that pass 32k while they are making progress.
