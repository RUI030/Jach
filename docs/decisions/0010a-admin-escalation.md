# 0010a: Admin escalation

- **Status:** Accepted, 2026-11-12
- **Layer:** flow control
- **Builds on:** [0004](0004-sdlc-phases-and-gates.md) section 3, [0006](0006-tool-set.md) section 6, [0010](0010-stall-detection.md)

## The ladder

```mermaid
flowchart LR
    W[Work] -->|stall| F[Fresh]
    F -->|stall| A[Advise]
    A -->|stall| T[Takeover]
    T -->|fixed| W
    T -->|5 failures| X[Failed]
    F -->|pass| W
    A -->|pass| W
```

| Rung | Who acts | What happens | Ends when |
|---|---|---|---|
| Work | Small model | Normal loop | Step passes, or a stall signal of 0010 fires |
| Fresh | Small model | New session on the same step. Context: task card, current files, current first error, earlier attempts as folded lines. | Step passes, or stall |
| Advise | Admin writes, small model acts | The admin writes one hint: where the problem is and what to look at. No code. | Step passes, or stall |
| Takeover | Admin | The admin edits until the current step's check passes, then stops. | Step passes, or the admin has 5 failures |
| Failed | Harness | The task is marked failed. The run continues with tasks that do not depend on it. | |

- Each rung is tried once. The stall counters start from zero on every rung.
- The admin is a large model called through an API. The provider is a setting.
- The admin sees the same context the small model had, may unfold anything, and has a shell.
- After a takeover the small model continues from the next step.

## Settings and limits

| Setting | Value |
|---|---|
| Admin failures before the task is marked failed | 5 |
| Admin calls per run | No limit at first. The count is logged per run; a limit is set after the first batch of runs. |

## Training data

Rules are in 0006 section 6 and 0012 section 4: the admin's fix becomes an ordinary assistant turn, replayed as small-model tool calls; hints and `stuck` calls are removed from every rendered view.

## Teacher takeover (decided 2026-11-20)

The trajectories are written by JacLLM, the student. Claude has three jobs only: watch for loops, decide when a new session starts, and take over the replies the student keeps getting wrong. This section is the third; the first two are the supervisor, still to build.

- **When.** Where the student would stall in a session (five failures, or the context over the step limit), the session does not end; the teacher takes the wheel. `JACH_TEACHER` names the teacher's model server; `tools/teacher_server.py` serves Codex (or a Claude model) there.
- **Same context.** The harness renders the same view into the same prompt and sends it to the teacher. The teacher sees where the student struggled. It is told only to continue the transcript as its assistant, never that it is a teacher.
- **Hand back.** The teacher writes replies until one has no failed call and a check in it passes (`test`, `browse` or `submit`); a passing `submit` ends the task. Then the student's failure count is reset and the student writes the next reply. The student is not told either: in its history the teacher's replies are its own.
- **Limits.** Up to 6 replies per takeover and 2 takeovers per session. A teacher that does not get a check to pass ends the session as stalled (`teacher`).
- **Log.** Each reply event carries its actor, `model` or `teacher`; `takeover` and `handback` events mark the switches. Nothing else in the rendered views tells them apart. `samples.jac` keeps the actor as metadata and weights a teacher's reply like any other.
- **Not the teacher's job: a wrong frozen test.** The teacher works through the same tools, so a `.test.jac` stays frozen for it too. If it could edit a test, the student's history would hold a successful test edit, and training would teach the habit the freeze exists to prevent. A wrong test is fixed outside the history by the admin or the supervisor (as 0012 section 4 drops admin hints from samples); level5-splitter run 20261119-235829 is the first such case.
- The older Takeover rung above (the admin edits files with its own tools until the gate passes) stays for that and for anything the teacher cannot do; its edits are not in the student's history.
