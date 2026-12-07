Build a web app called **{APP}**: an online spreadsheet with sheet tabs, cell formatting and simple
formulas.

**Stack.** {STACK}

**Accounts.** Sign up and log in with a username and password. Every page except login and sign-up
needs a logged-in user. Each user sees, opens and changes only their own spreadsheets; opening
another user's spreadsheet URL shows "not found". Everything must still be there after the server
restarts.

**Pages.**
1. **My spreadsheets**: the user's spreadsheets with title, created date and "last opened" date,
   most recently opened first. A search box filters by title (ignoring case). A "New" button creates
   "Untitled spreadsheet" and opens it. Each row has Rename and Delete (with a confirmation).
2. **Spreadsheet** (its own URL, which survives a reload):
   - An editable title at the top, a toolbar, and a formula bar showing the selected cell's name
     (e.g. `B3`) and its raw content (the formula itself for a formula cell).
   - A grid of 26 columns (A–Z) and 100 rows with column letters and row numbers; the selected
     cell's column letter and row number are highlighted. The grid scrolls; headers stay in view.
   - Sheet tabs at the bottom: add ("Sheet2", "Sheet3", …), click to switch, rename (double-click),
     delete (with a confirmation; the last sheet cannot be deleted). Each sheet has its own cells,
     formatting and column widths.

**Editing.**
- Click selects a cell; arrow keys move the selection. Typing or double-click or Enter starts editing;
  Enter saves and moves down, Tab saves and moves right, Escape cancels. Delete clears the cell.
- Numbers are right-aligned and text left-aligned. Text longer than the cell is clipped.

**Formatting** (whole cell, from the toolbar, for the selected cell): bold, italic, text colour and
fill colour (each from a palette of at least 8 colours), and Clear formatting.

**Column resize.** Drag the right edge of a column header to change its width (minimum 30 px). The
width is saved.

**Find.** A "Find in sheet" box searches the displayed values of the current sheet (ignoring case),
shows "N of M", highlights the current match, and has previous/next buttons that wrap around and
scroll to the match.

**Formulas.** A cell whose content starts with `=` is a formula:
- Numbers, cell references (`A1` to `Z100`, any case) on the same sheet, `+ - * /`, parentheses,
  unary minus, and the functions `SUM(...)` and `AVERAGE(...)`, whose arguments are numbers,
  references or ranges such as `B2:B5` or `A1:C3`.
- An empty cell counts as 0 in arithmetic; `SUM` and `AVERAGE` skip empty and text cells.
- Errors show in the cell: `#VALUE!` (text used in arithmetic), `#DIV/0!` (division by zero or
  `AVERAGE` of no numbers), `#NAME?` (unknown function), `#REF!` (reference outside A1:Z100),
  `#CYCLE!` (a cell depends on itself, directly or not), `#ERROR!` (anything that does not parse).
  A formula that uses a cell showing an error shows that error too.
- When a cell changes, every formula that depends on it, directly or not, updates at once.
- Show results without trailing zeros, rounded to at most 6 decimal places (`=10/4` shows `2.5`).

When you are done, tell me the exact command(s) to start the app and the URL to open.
