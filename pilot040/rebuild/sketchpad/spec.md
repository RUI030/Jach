Build a web app called **{APP}**: a sketching canvas with an optional hand-drawn look, where each user keeps a
list of saved drawings.

**Stack.** {STACK}

**Accounts.** Sign up with a username and a password (at least 8 characters), log in, log out.
Every page except sign-up and login needs a logged-in user. A user sees and edits only their own
drawings. Everything must still be there after the server restarts.

**Pages.**

1. **Sign up** and **Log in**: a wrong password shows "Wrong username or password".
2. **My drawings** (home page after login): a list of the user's drawings, newest change first, each
   with its name, number of elements and the time of its last change. Buttons to create a new drawing
   (asks for a name; the name must not be empty), and to open, rename or delete each drawing (delete
   asks for confirmation).
3. **Editor** (one drawing, at its own URL): a full-window canvas with the drawing's name at the top
   and a link back to My drawings.
   - A tool bar with eight tools, each also on a number key: 1 Hand (pan), 2 Select, 3 Rectangle,
     4 Ellipse, 5 Line, 6 Arrow, 7 Pencil, 8 Text. The active tool is highlighted.
   - Rectangle, Ellipse, Line and Arrow: press, drag and release to draw, black on white. An arrow has
     a head at the end where the drag stopped.
   - A "Sketchy" switch in the tool bar (off by default) draws every element of the drawing in a
     hand-drawn style (slightly wobbly strokes) instead of clean lines; turning it off goes back. The
     setting is saved with the drawing. This is an extra: build it after everything else works.
   - Pencil: a freehand stroke following the mouse.
   - Text: click to place a text box, type, then press Escape or click elsewhere to finish. Empty
     text is not kept.
   - Select: clicking an element selects it and shows a box with corner handles. Drag the element to
     move it; drag a corner handle to resize it (for lines and arrows, the handles are the two end
     points). The cursor changes over a handle. Delete or Backspace removes the selected element.
     Double-clicking a text element edits its text.
   - Undo and redo buttons, plus Ctrl+Z (undo) and Ctrl+Y or Ctrl+Shift+Z (redo). Every draw, move,
     resize, edit and delete is one undo step. Undo history may reset when the page is reloaded.
   - Pan with the Hand tool, by holding Space while dragging, or with the mouse wheel. Zoom with
     Ctrl+wheel or with − and + buttons (10% steps, from 10% to 500%). The zoom percentage is shown;
     clicking it resets to 100%. Drawing, selecting and resizing must stay accurate at any zoom and
     pan: the element appears exactly under the mouse.
   - A "?" button opens a help dialog listing the tools, keys and mouse actions.

**Saving.** Changes save automatically within 2 seconds, and a small indicator shows "Saving…" then
"Saved". Reopening a drawing, after a reload or a server restart, shows every element exactly where
it was left, with the same size and text.

When you are done, tell me the exact command(s) to start the app and the URL to open.
