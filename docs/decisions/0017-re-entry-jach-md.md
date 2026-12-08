# 0017: Re-entry: JACH.md and leftover runs

- **Status:** Accepted, 2026-12-07
- **Layer:** context assembly, run lifecycle
- **Builds on:** [0005](0005-task-format.md) (task cards), [0016](0016-code-conventions.md) (descriptions feed the outline)

## Problem

A run was a one-shot: it planned, tested and built from the requirement, and every session learned the project by reading files.
A model that enters a project a second time (a resumed run, a change request on a finished app) needs to know, before it acts,
what the app is for, what is built, what is left, and where things are. Reading every file costs turns and is skipped by weak models.

## 1. JACH.md

Every project has `JACH.md` at its home, like CLAUDE.md or AGENTS.md, but kept by the harness (`jach/core/brief.jac`):

| Section | Written by | Holds |
|---|---|---|
| `# <project title>` | harness | the first requirement, then each change request, oldest first |
| `## Notes` | people and models | decisions and conventions a later session must keep; never rewritten |
| `## Status` | harness | the task list with each task's state, the next one marked; the runs that reached main |
| `## Map` | harness | each Jac file the app wrote with what it declares and each description (the outline of 0016), the tests by file, the installed UI components |

The harness rewrites it before every session (Plan, Tests, each task attempt) and once when the run ends, keeping Notes.
Each session's card starts with it, so the overview is preloaded and nothing has to be read first.
In a git project it is committed with the run's commits and reaches main with the merge.

The Map is built from the code, not written by a model, so it cannot drift from the files. It is capped at about 9000 characters;
files beyond that are listed by name.

## 2. Leftover runs come first

In a git project, a new build or change request first looks for a leftover (`gitproj.leftover`):
the newest run that started after the run that built main, did not reach main, is not running now (`pid` file), and still has its worktree.
A run before main's run was superseded by it and is not a leftover.

When there is one, the CLI resumes it in its own process (the usual resume: every task's checks run again, pending tasks are built).
If it reaches main, the request goes on, and a change request starts from the leftover's app. If it does not, the request is not started.
`JACH_LEFTOVER=skip` leaves the leftover alone.

## 3. A change request follows the same phases

A change request plans (when `JACH_PLAN=1`), writes its tests first, then builds task by task, with JACH.md at the head of every card.
The Plan card points to JACH.md for the map and asks the model to read only the files the change touches.

## Not done

- Notes are optional; no gate asks a model to write them.
- Runs outside git projects (`runs/<id>`) have JACH.md too, but no leftover check: their resume is chosen by the user.
