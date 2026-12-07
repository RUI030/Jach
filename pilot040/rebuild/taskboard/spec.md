Build a web app called **{APP}**: personal kanban boards with columns and cards you drag around.

**Stack.** {STACK}

**Accounts.** Sign up and log in with a username and password (at least 8 characters). Every page
except login and sign-up needs a logged-in user, and a logged-out visitor is sent to login and then
back to the page they asked for. Each user sees and changes only their own boards; another user's
board URL shows "Board not found". A Log out button is on every page. Everything must still be there
after the server restarts.

**Pages.**
1. **Boards** (home): the user's boards as cards with title, number of columns and number of cards,
   newest first. "New board" asks for a title (required) and creates the board with three columns:
   To Do, In Progress, Done. Each board can be renamed and deleted (with a confirmation that names it).
2. **Board** (`/boards/<board id>`; reloading keeps you on the board): the title (click to rename),
   a link back to Boards, and the columns side by side, scrolling sideways when they do not fit.
   - **Columns**: a header with the title (click to rename), a card count (`3` or `3 / 4` when the
     column has a limit) and a menu with Set limit, Clear limit and Delete. Delete asks for
     confirmation and removes the column's cards too. "+ Add column" at the right end. Drag a column
     by its header to reorder columns.
   - **Cards**: show the title, a coloured label strip if labelled, and a note icon if the card has a
     description. "+ Add a card" at the bottom of each column adds a card at the bottom (title
     required; Enter saves and keeps the box open for the next card; Escape closes it).
   - **Card dialog** (click a card): edit title and description, pick one label (red, orange, green,
     blue, purple or none), show which column it is in, and Delete (with a confirmation).
   - **Filter** box at the top: shows only cards whose title or description contains the text
     (ignoring case); column counts show "visible of total" while filtering.

**Drag and drop.**
- Drag a card to a new position in the same column or to any position in another column, including
  an empty column. A placeholder shows where it will land.
- The new order is saved at once: after a reload, or in a second tab after a reload, every card is in
  the column and position where it was dropped.
- A column limit is the most cards it may hold. A drop or an add that would exceed it is refused:
  the card goes back where it was and a message names the column. A limit below the current card
  count is rejected.
- If saving a move fails, the card goes back and a message says so.

**Rules.** Titles of boards, columns and cards are trimmed and must not be empty; card titles are at
most 200 characters. Column titles must be unique within a board (ignoring case).

When you are done, tell me the exact command(s) to start the app and the URL to open.
