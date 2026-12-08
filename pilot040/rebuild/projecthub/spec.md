Build a web app called **{APP}**: a team project tracker with projects, members, tasks and dashboards.

**Stack.** {STACK} `projecthub.json` is in the project root.

**Data.** `projecthub.json` has three lists:
- `users`: `username`, `name`, `email`, `password` (plain text in the file only; store it hashed),
  `is_admin`.
- `projects`: `id`, `name`, `description`, `lead` (a username) and `members` (usernames, not
  including the lead).
- `tasks`: `id`, `project`, `title`, `description`, `status` (`todo`, `in_progress` or `done`),
  `priority` (`low`, `medium` or `high`), `assignee` (a username or null) and `due_date`
  (`YYYY-MM-DD` or null).

The accounts in the file (`users`) already exist: the test setup signs them up through Jac's `/user/register` before the app is used, so the app never creates accounts itself. The projects and tasks are loaded once, the first time the app needs them. Everything must still be there after the server restarts.

**Accounts and roles.** Sign up (username, name, email, password) and log in. Usernames and emails are
unique. Each project has one **lead**; everyone else in it is a **member**. **Admins** can open every
project and the admin panel. A user who is not admin, lead or member of a project cannot see it: it is
not listed, and opening its URL shows "You do not have access to this project". Changes one user makes
are visible to other users on their next page load. The server enforces every rule below, not only the
pages.

**Pages.** Every page except login and sign-up has a navigation bar with Dashboard, Projects, Admin
(shown to admins only) and Log out. Logged-out users are sent to the login page.

1. **Dashboard**: counts over the tasks of the projects the user can see: total tasks, To do,
   In progress, Done, Assigned to me, Overdue (due date before today and not done), and the number of
   projects. Below, a table "My tasks" with every task assigned to the user: title, project, status,
   priority, due date, sorted by due date (no due date last). Overdue dates are shown in red.
2. **Projects**: a card per visible project with name, lead, number of people (lead plus members), task count and percent done
   (done tasks / tasks, rounded down). A **New project** button (any user; the creator becomes lead).
3. **Project page**: name, description, lead, member list with roles, and the task list. Status tabs
   All, To do, In progress, Done, each with its count. Extra filters: priority, assignee (including
   "Unassigned") and a title search; filters combine. Each task shows title, status, priority,
   assignee and due date, with overdue tasks marked.
4. **Task form**: title (required), description, status, priority, assignee (only the project's lead
   and members can be picked) and due date (optional).
5. **Admin panel** (admins only; others see an "Access denied" page): totals of users, projects, tasks,
   tasks per status and overdue tasks; a users table with each user's number of projects, number of
   assigned tasks and number of assigned tasks not done, and a button to make a user admin or remove
   admin (not for yourself).

**Who can do what in a project.**
- Lead and admins: edit or delete the project; add a user as member; remove a member; create, edit
  and delete any task. Deleting asks for confirmation.
- Members: create tasks; change the status of tasks assigned to them. Nothing else.
- Removing a member makes their tasks in that project unassigned.

When you are done, tell me the exact command(s) to start the app and the URL to open.
