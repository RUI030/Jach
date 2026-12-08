Build a web app called **{APP}**: rooms where two people solve a coding problem together in one shared
code editor, with a problem bank and a room chat.

**Stack.** {STACK} `problems.json` is in the project root.

**Data.** `problems.json` has a list `problems`; each has `id`, `title`, `difficulty` (Easy, Medium or
Hard), `tags` (list), `statement` (text; words in backticks are code), and `examples` (list of
`{"input", "output"}`). On first start the app loads this file. Rooms, their code, chosen problem,
language and chat must still be there after the server restarts.

**Accounts.** Sign up with a username and a password (at least 8 characters), log in, log out. A wrong
password shows "Wrong username or password". Every page except sign-up and login needs a logged-in
user; opening a room link while logged out goes to login and then back to the room.

**Pages.**

1. **Home**: "Create a room" makes a room with a random 6-letter lowercase code and opens it. "Join a
   room" takes a code; an unknown code shows "No room with code xxxxxx". "My rooms" lists every room
   the user has been in, with its code, current problem title (or "No problem yet") and last
   activity time, newest first; each opens the room.
2. **Room page** (URL contains the code), three panels:
   - **Left: Problem / Problem list tabs.** The list shows every problem with its title, a coloured
     difficulty label and its tags, in file order. Filter by difficulty and by tags (several tags
     match a problem having any of them; difficulty and tags combine), and search by words in the
     title. Clicking a problem makes it the room's problem and switches to the Problem tab, which shows
     the title, difficulty, statement and examples (inputs and outputs in code blocks).
   - **Centre: the shared editor**, with line numbers, syntax highlighting for the chosen language,
     and a language selector (Python, JavaScript, Java, C++). A personal font-size setting (12–24)
     that only changes your own view.
   - **Right: people and chat.** The people in the room now, each with a coloured badge. Below, the
     room chat: author, time (HH:MM) and text; own messages on the right; Enter sends; empty messages
     are not sent; the history is shown to anyone who opens the room.
   - A room holds at most two people at once. A third person sees "Room is full". The same user in a
     second tab, or reloading, is not a new person.

**Live rules.** Everything below reaches the other person within 2 seconds, without reloading:
- **Typing.** Both people can type at the same time anywhere in the code, even on the same line.
  Neither person's edits are lost or overwritten, and when typing stops both editors show exactly the
  same text. Sending the whole text on each change ("last write wins") is not enough.
- **Cursors.** Each person sees the other's cursor in the editor as a coloured bar with their name,
  moving as they type or click.
- The chosen problem, the chosen language, chat messages, and people joining or leaving (shown in the
  people list and as "<name> joined" / "<name> left" lines in the chat).

When you are done, tell me the exact command(s) to start the app and the URL to open.
