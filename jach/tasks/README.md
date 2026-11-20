# Task specs

Each task has two specs with the same browser actions:

- `<id>.json`: the Jac version. The run starts from `jach/template`; the goal names the nodes and fields to use, and only `server.jac`, `frontend.jac` and `main.jac` may change.
- `any/<id>.json`: the any-stack baseline (`gate.jac ... any`). The run starts from an empty folder and the app is started with `sh start.sh`; the goal names no Jac types and says the data must survive a server restart.

Every action starts with `open /`. Actions run in order on one data store, and the server is restarted before the last action.

Levels follow decision 0004 section 4 (revised 2026-11-19). The number in a task id is the old level; the `level` field in the spec is the current one.

| Level | Adds | Tasks |
|---|---|---|
| 1 | One feature | hello, like |
| 2 | Create, list, delete on one node type | todo, guestbook, poll, shopping, checkin, expenses, shortener |
| 3 | One page, several parts sharing state, client logic | booking, notes-modal, stopwatch, pantry, order, g2048 |
| 4 | Node types joined by edges; multi-hop reads and updates are walkers | kanban, forum, recipes, splitter, survey |
| 5 | Routing over several pages | notes-pages, shop-pages |
| 6 | Login, data per user | private-todo, private-bookmarks |

Steps: `open /path`, `click <label>`, `fill <label> <text>`, `press <key>`, `wait <s>`, `expect <text>`, `expect_not <text>`, `expect_url <path start>` (the page moved to that address), `reload` (load the current address again). The level 5 and 6 specs (added 2026-11-19) have no any-stack version yet.

Tasks added on 2026-11-19 (`inspired_by` in the spec names the open-source apps they reduce):

| Task | Reduces |
|---|---|
| level2-expenses | ExpenseOwl, ezBookkeeping |
| level2-shortener | Kutt, YOURLS, Shlink |
| level4-kanban | Plane, WeKan, Vikunja |
| level4-pantry | Grocy, KitchenOwl |
| level5-forum | Lobsters, Discourse, Apache Answer |
| level5-splitter | Spliit |
| level5-recipes | Mealie, Tandoor, KitchenOwl |
| level5-survey | Formbricks |

## How a spec is validated (decided 2026-11-19)

A spec needs only its requirement and its browser actions; no reference solution is written in advance.

1. Read the actions against the requirement before the first run: no action needs a feature of a later action, no action expects text the requirement does not promise, and the actions check what matters (data kept after the restart, order, removed things gone).
2. Run it. A pass by any model through the harness shows the spec can be built.
3. Only when a run stalls, let the admin take over (`JACH_ADMIN`). If the admin cannot pass it either, the spec or Jac is at fault; if it can, the stall is the harness or the small model. The admin's fix is kept as recovery training data.

The ten solutions under `reference/` were written before this rule and stay as examples.

## Change requests (`change/`)

A change request runs on a finished run's app: `JACH_BASE=runs/<run> jac run jach/core/cli.jac jach/tasks/change/<id>.json`. The spec has the new goal, the new actions, and `retire`, the old actions (or tests, by name) that no longer apply; `base` names the spec the base run must have built. The old actions that are not retired still run, in their order, before the new ones. Before the run starts, the harness runs the new actions on the old app; one that passes already checks nothing and is reported as a fault in the spec.

| Spec | Base | Kind |
|---|---|---|
| shopping-quantity | level2-shopping | new feature |
| shopping-no-remove | level2-shopping | removal |
| order-empty-cart | level4-order | bug fix |
