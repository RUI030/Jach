# jach console

A web console for the harness, written in Jac 0.36.1 (decision 0011). It reads `runs/` and `jach/tasks/` and shows every project, and it can start, resume, change and stop runs.

## Run it

```bash
cd jach/console
jac start main.jac --port 8780 --host 127.0.0.1
```

Open http://localhost:8780/. Keep `--host 127.0.0.1`: the endpoints that start runs have no login, so the console must not be reachable from other machines.

`JACH_REPO=<path>` points the console at another checkout (default: the repository this folder is in).

## What it shows

- **Projects**: one row per project, the most recently active first. A project is the app one task spec describes; its runs include the change requests made on them (`JACH_BASE`). Each row has the latest run's timeline (Scaffold, Plan, Tests, Implement, E2E, Done: green when done, red where it is stuck, grey not reached) and a task progress bar.
- **A project**, for any of its runs (picker at the top right):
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
  - Files: a file's current text, or any version recorded by `write`, `edit` or an admin, with the lines that step changed. Versions are rebuilt from `events.jsonl`, starting from `jach/template`.
  - Tests & E2E: the unit tests and browser actions with their last results.
- **Launches**: the runs the console started, whether each is still going, and the end of its output.

Pages refresh every few seconds, so a live run moves on its own.

## Starting runs

New run, Resume, Change request and Stop run sit at the top right of a project. They run `jac run jach/core/cli.jac` in the repository with the settings from the form (`JACH_MODEL_SERVER`, `JACH_TEACHER`, `JACH_ATTEMPTS`, `JACH_PLAN`, `JACH_TUNED`; `JACH_RESUME` or `JACH_BASE` as needed), detached from the console, so a run keeps going if the console stops. Launches and their output are kept in `runs/.console/`. Stop sends SIGINT (the harness stops the app it started), then SIGTERM, then SIGKILL.

## Layout

| Path | Contents |
|---|---|
| `main.jac` | Entry: names every endpoint, mounts the router |
| `pages/` | Routes: `/` (projects), `/p/<id>` (one project), `/launches` |
| `projects/model.jac` | The records shared by server and page |
| `projects/store.jac` | Server: reads runs, specs, files, sessions and tests |
| `projects/launch.jac` | Server: starts, resumes and stops runs |
| `projects/task_detail.jac` | Server: one task's attempts, failures, proof and changed files, for the drawer |
| `projects/ProjectsTable.jac`, `projects/LaunchesView.jac` | The Projects and Launches pages |
| `project/` | The project page (`ProjectShell.jac`), one file per tab, the task drawer (`TaskDrawer.jac`), the timeline and shared pieces |
