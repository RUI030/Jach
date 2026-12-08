# Console to-do (handoff, 2026-12-07)

State at handoff: everything up to 7727c16 is on `origin/console` and `origin/main`. Nothing is running
(the console, its Postgres and the headless Chrome were stopped). See README.md for how the console works.

## Waiting on the user

1. **Which comes next.** The user has not chosen yet:
   - **Simplify the UI.** The user wants it "as simple as possible, not Jira with buttons everywhere."
     - A user view: chat first, with a few plain status lines.
     - A developer view: the tabs, tasks and trajectories.
     - Merge tabs and cut buttons.
     - (Recommended first, so later features have a place to go.)
   - **Live chat with running agents.**
     - Each run gets `runs/<run>/inbox.jsonl`, which the harness injects before each model turn.
     - Add an Agents page listing what is running.
     - Add an assistant tool, "message this run", so the user can tell the butler to talk to an agent.
     - One executing agent at a time is fine.
2. Whether to commit/push the two test projects in `jach/tasks/user/` (reading-list, expense-book). They were left uncommitted on purpose.

## Discussed, not started

3. **GitHub integration.** Create the repo for a git project, and open one PR per change request, with evidence in the PR.
4. **MCP server.** Expose the assistant's tools (`projects/assistant.jac`: find_projects, project_status, run_detail, task_detail, list_files, read_file, read_spec, write_spec, create_change, create_project) so other agents can drive the page.
5. **Per-step screenshot evidence.**
   - Keep `jac browse`: a screenshot takes ~0.25 s and ~10–20 KB.
   - Save it always-on to `runs/<run>/evidence/`, and show it in the task drawer.
   - Use agent-browser only if video or HAR is needed.
6. **vLLM support.** Later; it matters once several agents run at once.
   - The harness needs llama-server's `/completion` + `/apply-template`.
   - Non-llama specs go through `render_local` in `jach/core/model.jac`.

## Done since the handoff (2026-12-07)

- **Re-entry** (docs/decisions/0017-re-entry-jach-md.md): every project has a `JACH.md` (title and requirements, Notes kept, Status and Map rewritten by the harness; the Map comes from the Jac compiler with signatures and who uses what, cached by commit, rewritten per `JACH_BRIEF_REFRESH`, default on each new commit) at the head of each card; in a git project a new build or change request first finishes the newest leftover run (`gitproj.leftover`, `JACH_LEFTOVER=skip` to leave it).
- Ideas not done: show JACH.md on the project page (today only through the file tree); let the assistant read and edit Notes.

## Known problems

7. ~~**Empty launch logs.**~~ Fixed 2026-12-07: `jac run` buffered a redirected stdout even with `PYTHONUNBUFFERED=1`; `cli.jac` now sets line buffering.
8. **API-key model paths are untested.** The `openai:` and `anthropic:` specs in `jach/core/llm.jac` have never been run. The user must enter keys in Settings themselves; never type keys for them.
9. **The reading-list run 20261206-211656 stalled.** It used claude-cli:haiku, stopped on T01 with 7/12 tests and failed e2e. Resume it with a stronger model.

## Testing notes

- Test under an isolated HOME, because `~/.cache/jac/pg` holds PG18 data and jac 0.36.1 needs PG19.
- Start the console from `jach/console`:

  ```
  HOME=<isolated home> CLAUDE_CONFIG_DIR=~/.claude CODEX_HOME=~/.codex \
  JACBROWSER_CHROME=~/.cache/ms-playwright/chromium-1248/chrome-linux64/chrome \
  JACH_LLAMA_SERVER=~/.unsloth/llama.cpp/build/bin/llama-server \
  JACH_MODEL_DIRS=~/.cache/huggingface/hub:~/.unsloth/studio/exports:~/Documents/Jaseci/JacLLM/JacLLM/output/model \
  jac start main.jac --port 8780 --host 127.0.0.1
  ```

- Git projects live in `$HOME/jach-projects/<id>`, which is inside the isolated HOME.
- To restart only the console, use `kill -INT <console pid>`. Stopping the whole shell also kills the runs it launched.
