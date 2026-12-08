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
| `## Map` | harness | each Jac file the app wrote with each declaration's signature and description and where other code uses it, the tests by file, the installed UI components |

Each session's card starts with it, so the overview is preloaded and nothing has to be read first.
In a git project it is committed with the run's commits and reaches main with the merge, so the next model to enter finds
the last build's Map there.

The Map is built from the code, not written by a model, so it cannot drift from the files. The Jac compiler builds it
(`jach/core/app040/codemap.jac`, run by the app Jac on the compiler's CodeIntelligence, what `jac code` runs on): each top-level
declaration with its signature and description, and the files and declarations that use it, so the dependencies are there
in both directions. Without a Jac 0.40 it falls back to a text outline (0016). It is capped at about 12000 characters;
files beyond that are listed by name.

`jac code` itself finds nothing in a project whose path has a hidden folder above it (`.jach/worktrees/...`): its file search
skips every path with a part that starts with a dot, the project's ancestors too. codemap.jac searches only below the project.

### Cache and refresh

The Map's first line is its stamp: the code version it was built from, `commit <hash>` (the last commit that changed
anything but JACH.md and `.jach/`), with `+<hash>` for edits not committed yet, or `files <hash>` outside git.
A rewrite keeps the Map while the code is at that version and rebuilds it only when it is not.

When the harness rewrites JACH.md before a session is `JACH_BRIEF_REFRESH`:

| Value | Rewritten |
|---|---|
| `commit` (default) | when the code has a commit the Map was not built from; edits not committed yet wait for their commit. In a git project a run commits each task that passes, so that is once per task |
| `milestone` | only when a run ends (and when the project has no JACH.md yet) |
| `session` | before every session (Plan, Tests, each task attempt) |

At the end of a run it is always rewritten and committed. Outside git, a "commit" is any change to the Jac files.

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
