# Pilot decisions (Jac 0.40 trajectory data)

Only the decisions that matter. Times are America/Detroit. Newest last.

## 2026-12-06 (evening, with the user)

- **Docs for the preamble come from `jac guide` of the pinned jac 0.40.2 binary**, not from ~/.claude/skills (0.36). In 0.40 the auth semantics changed (`def:protect` is the logged-in endpoint; plain `def`/`def:priv` are private). The old skills still compile but would teach the wrong exposure.
- **Preamble placement**: `<jac_reference>` (16 guides, about 45k tokens) goes last in the system message, after the tool list. Training drops it with `strip_reference()`. It is excluded from the step-token budget.
- **The harness stays on jac 0.36; every `jac` it spawns is 0.40.** The spawned jac goes through a per-lane wrapper with its own `JAC_CACHE_HOME`, so each lane has its own Postgres cluster and runtime cache, and lane ports are 10 apart. Porting Jach itself to 0.40 would cost hours of type fixes.
- **Generation runs with `JACH_TUNED=1` and `JACH_PLAN=1`.** The prompt then matches what the trained student will see, minus the reference.
- **0.40 fixes in Jach**: `jac run --no-dev`; the new test-output format; module-style entry-point; `--pypi` for installs; `:protect` in the regexes; `# jac:ignore[E2087]` for planned declarations; closing a missing `</function>`; the Codex prompt goes on stdin; the write tool creates missing folders.
- **Lean testing** (branch `jach-lean`, user asked): a submit runs only the task's own tests. A task with no actions of its own runs no browser actions. The full suite and every action run once, at the end. The finished tasks' actions are still run before a task's own actions, because actions build on the earlier data.
- **Session limits are settable** (`JACH_MAX_TURNS`, `JACH_MAX_FAILURES`, `JACH_STEP_TOKENS`). The defaults are unchanged; `STEP_TOKENS` should follow the student's context length.
- **Rebuild tasks**: the model sees spec.md, a UI-label appendix and the Jac-native paragraph. The browser actions use only behaviour spec.md states, with data different from acceptance.md. acceptance.md never enters the repo or the prompt.
- **The handoff's 0.40.2 note about the `jac-040-uplift` skill is dropped.** That skill is not on this machine, and the guides are already 0.40-correct.
- **Public repo**: the user chose to push everything, rebuild spec.md and seeds included, to RUI030/Jach. acceptance.md and handoff-full.md stay git-ignored.
- **Teachers**: the user's Claude Code usage reached 82%, so the Claude lane stopped (it ended at level 6) and no Claude-CLI runs are planned. Luna (gpt-6-luna) runs first, and Sol (gpt-6-sol) takes over where Luna stalls. If a task still fails, Sol reruns it alone and the log says "luna stalled".
- **RAM**: ramwatch.sh warns at 80% used. At 90% it stops, in order: the reference apps, the OpenAI lanes, the Claude lane.

## Overnight (my calls while the user sleeps)
