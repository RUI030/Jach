Build a web app called **{APP}**: a notebook of linked Markdown notes with backlinks and a graph view.

**Stack.** {STACK} `notes.json` is in the project root.

**Data.** `notes.json` has a list `notes`; each has `title`, `tags` (list of strings) and `content`
(Markdown text). A note links to another by writing its title in double brackets, e.g. `[[Galaxy]]`.
Titles are unique, ignoring letter case, and a link matches a title ignoring letter case. A link to a
title that no note has is a **missing link**. On first start the app loads this file. There are no
accounts: everyone shares one notebook. Every change must still be there after the server restarts.

**Layout.** One page in three panels: note list (left), editor (middle), graph and backlinks (right).
Every note also has its own URL that opens the page with that note selected.

1. **Note list**: every note by title, A to Z, with the first 40 characters of its text. A search box
   filters by words in the title or the content; a tag filter shows only notes with that tag.
   A "+" button creates a note named "Untitled", "Untitled 2", and so on, and opens it.
2. **Editor**: the title (editable), the tags (add and remove), and the content.
   - The content has two modes, Edit (plain text) and Preview. Preview renders headings, bold,
     italic and bullet lists, and shows each link as a chip. A link chip opens its note. A missing
     link chip looks different (e.g. dashed, grey); clicking it creates a note with that title and
     opens it.
   - While editing, typing `[[` opens a picker of note titles that filters as you keep typing;
     arrow keys and Enter (or a click) insert the chosen `[[Title]]`; Esc closes it.
   - Changes save on their own within 2 seconds after typing stops. A small marker shows
     "Saving…" or "Saved".
   - A delete button asks for confirmation, then deletes the note. Links to it become missing links.
3. **Graph**: every note is a circle with its title; a line joins two notes when either links to the
   other (one line per pair). The layout is force-directed: notes push apart, lines pull together.
   - Mouse wheel zooms, dragging the background pans, dragging a note moves it (the others react).
   - Clicking a note opens it. The open note is drawn bigger and in another colour.
   - Buttons: zoom in, zoom out, and "Centre on current note". A button hides or shows the whole
     right panel; the editor then uses the full width.
4. **Backlinks**: under the graph, "Linked from N" lists every other note that links to the open note
   (each once), with a short preview; clicking one opens it.

**Rules.**
- Renaming a note rewrites every link to it in every other note, e.g. renaming "Moon" to "Luna"
  turns `[[moon]]` into `[[Luna]]`. Links, backlinks and the graph stay the same.
- Reject an empty title, or a title that another note already has (ignoring case), with a message;
  the old title stays.
- The note list, backlinks and graph update as soon as a change is saved. Another browser sees the
  change after reloading.

When you are done, tell me the exact command(s) to start the app and the URL to open.
