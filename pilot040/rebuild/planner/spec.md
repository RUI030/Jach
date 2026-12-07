Build a web app called **{APP}**: a calendar planner with a task inbox, drag-and-drop, quick-add and
auto-scheduling.

**Stack.** {STACK} `planner.json` is in the project root.

**Accounts.** Sign up and log in with a username and password. Every page except login and sign-up
needs a logged-in user; each user sees and changes only their own tasks and settings. The account in `planner.json` (`user`) already exists: the test setup signs it up through Jac's `/user/register` before the app is used, so the app never creates accounts itself. The first time that user logs in, they get the file's `settings` and `tasks`. Everything must still be
there after the server restarts. All times are wall-clock times: a task saved at 10:00 shows at 10:00.

**Tasks.** A task has a title, a duration in minutes (5 to 1440), a priority p1 (highest) to p4
(default p4), an optional due date, an optional one-word tag, an optional start (date and time) and a
done flag. A task with a start is on the calendar; without one it is in the inbox.

**Layout.**
1. **Inbox** (left panel): unscheduled, not-done tasks sorted by priority, then due date (none last),
   then title. Each row: checkbox (marks done), title, tag chip, due date, duration. A "show done"
   toggle lists done tasks struck through. A quick-add box sits on top.
2. **Calendar** (main area): Day, Week and Month tabs; previous / Today / next buttons; a date picker
   to jump to any date. Weeks start on Monday. The header names the range, e.g. "Mar 1 – 7, 2027".
   - Day and Week: a time grid for the whole day, scrolled to the working-hours start; each task is a
     block from its start to its end, coloured by priority, showing title and times. Two overlapping
     tasks sit side by side and both are marked as a conflict (red outline).
   - Month: each day shows its first 3 tasks by start time and "+N more"; clicking that opens the Day.
3. **Settings**: working-hours start and end (on :00 or :30) and working days (default Mon–Fri,
   09:00–17:00).

**Operations.**
- Click a task (calendar or inbox) to open an edit dialog with every field, plus Delete (with a
  confirmation). Done tasks are grey on the calendar and cannot be dragged.
- Drag a calendar block to another time or day (snaps to 15 minutes); drag an inbox task onto a grid
  slot to schedule it there; drag a calendar block onto the inbox to unschedule it. Every move is saved.
- **Quick-add** grammar. Split the text on spaces; each word is checked in this order:
  `@word` → tag; `p1`–`p4` → priority; `today`, `tomorrow`, a weekday name (`mon`…`sun` or
  `monday`…`sunday`, meaning the next such day after today) or `YYYY-MM-DD` → day; a time (`9am`,
  `12pm`, `9:30am`, `14:00`) → time; a duration (`45m`, `2h`, `1h30m`) → duration. Every other word
  stays in the title, in order. With a time, the task is scheduled at day + time (day defaults to
  today). Without a time, the day becomes the due date and the task goes to the inbox. Default duration
  is 30 minutes. An empty title is rejected with a message. Example: "Lunch tomorrow 12pm 1h".
- **Auto-schedule** button: asks for a "start from" date (default today; earlier dates are rejected)
  and places every inbox task that is not done, using this rule:
  1. Order: priority (p1 first), then due date (none last), then creation order.
  2. For each task, try working days from the start date onward, up to 28 days. On each day try start
     times on :00 and :30 from the working-hours start (or, on today, the next :00 or :30 after now).
     Take the first start where the whole task ends by the working-hours end and does not overlap any
     scheduled task, including ones placed earlier in this run. Touching (one ends 12:30, the next
     starts 12:30) is not an overlap.
  3. Tasks already on the calendar are never moved. A task that fits nowhere stays in the inbox, and
     the result message names it.
  The result message says how many tasks were placed.

When you are done, tell me the exact command(s) to start the app and the URL to open.
