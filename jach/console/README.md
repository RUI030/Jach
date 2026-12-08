# jach console

A web console for the harness, written in Jac 0.36.1 (decision 0011). It reads `runs/` and `jach/tasks/` and shows every project, and it can start, resume, change and stop runs. The console and the harness run on Jac 0.36.1; the apps a run builds use Jac 0.40 (`jach/core/jacbin.jac`: found at `~/miniforge3/envs/jac040/bin/jac`, or set `JACH_JAC`), since 0.36 has full-stack bugs.

## Run it

```bash
cd jach/console
jac start main.jac --port 8780 --host 127.0.0.1
```

Open http://localhost:8780/. Keep `--host 127.0.0.1`: the endpoints that start runs have no login, so the console must not be reachable from other machines.

`JACH_REPO=<path>` points the console at another checkout (default: the repository this folder is in).

## What it shows

- **Projects**: one row per project, the most recently active first. A project is the app one task spec describes; its runs include the change requests made on them (`JACH_BASE`). Each row has the latest run's timeline (Scaffold, Plan, Tests, Implement, E2E, Done: green when done, red where it is stuck, grey not reached) and a task progress bar. New project asks for a name, creates a git project (below) and opens it with the assistant; My projects lists these.
- **A project**, for any of its runs (picker below the buttons):
  - Requirement: the spec in its fixed form: title, level, the requirement the coding model reads, and the browser checks (steps as rows: open page, click, type into, expect text, …). The user's own specs are edited here or by the assistant; benchmark specs are read-only. What still stops a run (an empty requirement, no checks, a check that does not start with `open /`) is listed under the editor.
  - Changes: the project's change requests, each in the same editor, with the old checks it retires as boxes. New change request opens the assistant on an empty one; Run this change runs it on the latest passed run.
  - Overview: the large timeline, counts, the requirement, the run's settings and all runs of the project.
  - Architecture: the built app in four layers (client, entry, server, graph), from each file's declarations, its imports of other project files, and the node and edge types. Box colors follow the task that implements the file.
  - File map: every project file with its description, declarations, owning task and the last step that changed it.
  - Plan: PLAN, TESTS, each task and E2E in order, what each task proves, and the `add_task` calls that wrote the plan.
  - Tasks: one row per task with its status, goal and numbers. Pressing a row opens the task drawer on the right; the page moves aside on wide screens so the list stays usable.
- **The task drawer** (`?run=<id>&task=<id>` in the address, so it can be linked; Back closes it; j and k step through the tasks, Esc closes):
  - Goal, the tasks it waits for, the tasks waiting on it, and the names it implements with their files.
  - Attempts: each session as a lit line of stages (Code, Check, Unit tests, Browser, Done): green up to where it got, red where it failed, dashed where the task does not need the stage.
  - Why it stopped: the failure messages of all attempts, counted.
  - Proof: each unit test with its source and last result; each browser action with its spec steps marked by its last run (passed, the failing step and its message, not reached) and the page at the failure.
  - Files changed: each file the task wrote, from before its first change to after its last, with Open in Files.
  - Sessions: each session's task card and trajectory (replies, tool calls and results, stalls, teacher takeovers).
  - Files: a file tree (folders fold; each file shows the task that owns it; scaffold files are dimmed) with a search box on top that filters by name or path (Enter opens the first match). The file shows its current text, or any version recorded by `write`, `edit` or an admin, with the lines that step changed, and Open in VS Code. Versions are rebuilt from `events.jsonl`, starting from `jach/template`.
  - Tests & E2E: the unit tests and browser actions with their last results.
- **The assistant** (Assistant in the left rail, on every page; it stays open while you move between pages): the user's agent on this console, with the model chosen in Settings.
  - Sessions: each conversation is kept in `runs/.console/sessions/<id>.json`; Sessions lists them to reopen, rename or delete, and New starts another.
  - Scope, switched at the top: This page (what is on screen: the requirement, a change request, a run, a task or a file), This project (its requirement, runs and change requests), Everything (all projects in one line each; it can create projects). Only the scope's summary is given up front; the assistant looks up the rest with tools. A project session stays on its project; a page session follows the page.
  - Tools: find projects, project status, run and task detail, list and read files, read and write the user's specs, create change requests, create projects (Everything only). Adding a feature to a built project becomes a change request; to a project not built yet, a new requirement.
  - Buttons under its replies open a console page (project, tab, run, task, file, change request) or a file in VS Code (`vscode://file/<path>`). A run button only opens the run panel filled in; the run starts when the user presses Start.
- **The run panel** (New run, Resume, Run this change): a drawer that says what the run will do, the model that writes the code, tries per task, plan first, and under advanced the helper model (`JACH_TEACHER`) and `JACH_TUNED`. It will not start while the spec has problems, and asks before a second run on a llama-server that is already serving one.
- **Launches**: the runs the console started, whether each is still going, and the end of its output.
- **Models**: the llama-servers runs talk to, and the GPU's memory. Pick a `.gguf` file (or type a path), a port, the context and the GPU layers, and Start server runs `llama-server --jinja` on 127.0.0.1; the row turns from loading to ready when it answers. Use for new runs makes it the run panel's model; Stop ends it. A llama-server started elsewhere on a usual port (8791-8799, 8080) is listed too, but only the console's own can be stopped here. A file that does not fit in the free GPU memory (weights plus about 15% for a 64k context) starts only after Start anyway.
- **Settings**: the assistant's model, the default model for new runs, and the Claude and OpenAI API keys (plus an OpenAI-style server address). Keys are kept in `runs/.console/settings.json` (mode 600), shown only as their last four characters, and passed to the runs the console starts. Test this model sends one short message.

Pages refresh every few seconds, so a live run moves on its own. A project page can be opened at a place: `/p/<id>?tab=spec|changes|overview|arch|map|plan|tasks|sessions|files|tests`, `&run=<run>`, `&task=<task>`, `&file=<path>`, `&change=<change id>`, `&panel=new|resume|change` (the run panel, filled in), `&assistant=1`.

## Starting runs

New run, Resume and Stop run sit at the top right of a project; a change request runs from the Changes tab. They run `jac run jach/core/cli.jac` in the repository with the settings from the run panel (`JACH_MODEL_SERVER`, `JACH_TEACHER`, `JACH_ATTEMPTS`, `JACH_PLAN`, `JACH_TUNED`; `JACH_RESUME` or `JACH_BASE` as needed) and the saved API keys, detached from the console, so a run keeps going if the console stops. Launches and their output are kept in `runs/.console/`; the keys are not written into the logged command. Stop sends SIGINT (the harness stops the app it started), then SIGTERM, then SIGKILL.

## Git projects

A project made with New project is a git repository in `~/jach-projects/<id>/` (`JACH_PROJECTS_DIR` changes the folder), with the app at its root and `.jach/` beside it:

| Path | Contents | In git |
|---|---|---|
| `JACH.md` | the project's overview every session's card starts with: requirements, Notes (yours to edit), Status and Map (rewritten by the harness; decision 0017) | yes |
| `.jach/spec.json` | the requirement and browser checks; every edit in the console is a commit | yes |
| `.jach/changes/<name>.json` | change requests | yes |
| `.jach/plan.json`, `.jach/main.json`, `.jach/history.md` | the task list of the build on main, the run that built it, one line per merged run | yes |
| `.jach/runs/<run>/` | each run's logs (`events.jsonl`, prompts, `tasks.json`) and a `project` link to its worktree | no |
| `.jach/worktrees/<run>/` | where each run works | no |

A run (`JACH_PROJECT=<folder>`, see `jach/core/gitproj.jac`) works on its own branch `jach/run-<id>` in its own worktree, so it never touches the files open in the project folder. The scaffold, the tests and each task that passes are one commit each (`Jach-Run` and `Jach-Model` in the message). A run that passes is merged into the project's checked-out branch and recorded in `.jach/`; one that does not stays on its branch. A change request branches from the branch of the run it changes. A new run or change request first finishes the newest run that stopped before reaching main, if there is one (`JACH_LEFTOVER=skip` leaves it). A project built on main changes only through change requests. A run that passed but could not be merged (your own uncommitted changes were in the way) shows Merge into main in the History tab. Merges use your git identity, or `jach` when git has none. The browser checks need a Chrome the project folder can find: a system Chrome, Playwright's in `~/.cache/ms-playwright`, or `JACBROWSER_CHROME` set for the console. The project page shows the folder (Open folder in VS Code) and a History tab with the commits and the run branches not merged. Projects made before this keep `jach/tasks/user/` and `runs/`.

## Models

A model is named by a spec, the same in the console and in `JACH_MODEL_SERVER` / `JACH_TEACHER` (see `jach/core/llm.jac`, which the console links as `projects/llm.jac`):

| Spec | Model |
|---|---|
| `http://127.0.0.1:8791` | a llama.cpp `llama-server` (the harness uses its `/apply-template` and `/completion`) |
| `anthropic:claude-opus-5-5` | the Claude API (`ANTHROPIC_API_KEY`) |
| `openai:gpt-5.1` | the OpenAI API (`OPENAI_API_KEY`; `OPENAI_BASE_URL` for any OpenAI-style server, such as vLLM) |
| `claude-cli:sonnet` | `claude -p` with the Claude Code account this computer is signed in to |
| `codex-cli` or `codex-cli:<model>` | `codex exec` with the signed-in Codex account |

For a model that is not a llama-server, the harness renders the same Qwen-style transcript itself (tools in the system message, calls as `<tool_call><function=…>`) and the model continues it as its assistant, as the teacher server does. The assistant defaults to `claude-cli:sonnet` when `claude` is installed.

## Model servers

The Models page starts llama.cpp's `llama-server`. The console finds the binary through `JACH_LLAMA_SERVER`, then `PATH`, then `~/.unsloth/llama.cpp/build/bin` and `~/llama.cpp/build/bin`. It looks for `.gguf` files in `JACH_MODEL_DIRS` (folders separated by `:`), `~/.cache/huggingface/hub`, `~/.cache/llama.cpp`, `~/models`, `~/.unsloth/studio/exports` and `~/.lmstudio/models`, leaving out vision projectors, draft heads and adapters. Servers it started are kept in `runs/.console/models.json`, their output in `runs/.console/models/`; they keep running if the console stops.

## Layout

| Path | Contents |
|---|---|
| `main.jac` | Entry: names every endpoint, mounts the router |
| `pages/` | Routes: `/` (projects), `/p/<id>` (one project), `/launches`, `/models`, `/settings` |
| `projects/model.jac` | The records shared by server and page |
| `projects/store.jac` | Server: reads runs, specs, files, sessions and tests |
| `projects/launch.jac` | Server: starts, resumes and stops runs |
| `projects/models.jac`, `projects/ModelsView.jac` | Server and page: model files, llama-servers, starting and stopping them |
| `projects/settings.jac`, `projects/keys.jac`, `projects/SettingsView.jac`, `projects/ModelPicker.jac` | Model settings and API keys, and the model picker |
| `projects/specs.jac` | Server: the user's projects and change requests (create, read, edit, check; commits in git projects) |
| `projects/history.jac`, `projects/gitproj.jac` | Server: a git project's history; the git helpers shared with the harness (`jach/core/gitproj.jac`) |
| `projects/assistant.jac`, `projects/spec_format.jac`, `projects/llm.jac` | Server: the assistant (sessions, scopes, tools), the spec formats it writes, and the model client shared with the harness |
| `projects/task_detail.jac` | Server: one task's attempts, failures, proof and changed files, for the drawer |
| `projects/ProjectsTable.jac`, `projects/LaunchesView.jac` | The Projects and Launches pages |
| `project/` | The project page (`ProjectShell.jac`), one file per tab, the spec editor (`SpecEditor.jac`), the file tree (`FileTree.jac`), the drawers (`TaskDrawer.jac`, `RunPanel.jac`) and the assistant (`AssistantPanel.jac`, mounted by `pages/layout.jac`), the timeline and shared pieces |
