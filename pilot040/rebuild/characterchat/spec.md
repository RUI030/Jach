Build a web app called **{APP}**: a chat app where each conversation is with a character, and users
create their own characters and publish them to a shared marketplace.

**Stack.** {STACK} `characters.json` is in the project root.

**Accounts.** Sign up and log in with a username and password; usernames are unique. Every page except
login and sign-up needs a logged-in user. A user only ever sees their own chat sessions and their own
draft characters, and the server enforces this.

**Library characters.** On first start the app loads `characters.json`: each character has `id`, `name`,
`description`, `avatar` (an emoji), `greeting` and `persona`. These belong to no user, are always in the
marketplace, and cannot be edited or deleted.

**Main page.** A sidebar and a chat pane.
- Sidebar: the user's name with a menu holding **Log out**; buttons **New chat** and **Manage
  characters**; the user's sessions, most recently active first, each showing its title, its message
  count and its character's avatar and name. Each session has a "⋯" menu with **Rename** and **Delete**
  (Delete asks for confirmation). A session has its own URL, so reloading reopens it.
- **New chat** opens a character picker with two sections: **Marketplace** (library characters plus every
  user's published characters, each showing its creator) and **My characters** (the user's drafts and
  published characters). Picking one starts a session: the chat pane shows a header with the
  character's avatar, name and description, and the greeting as the first assistant bubble. The
  greeting is not counted as a message.
- Chat pane: user messages on one side, assistant replies on the other, each with a time. Assistant
  replies are rendered as Markdown (bold, italics, lists, code), user messages as plain text, and neither
  ever runs HTML or scripts. Each reply has a **Copy** button that copies its text. A composer at the
  bottom: Enter sends, Shift+Enter adds a new line, empty messages are not sent, and it is disabled
  while a reply is streaming.
- A new session's title is its first message, cut to 30 characters with "…" added when longer.
  Rename rejects an empty title.

**Replies stream.** The reply appears piece by piece in the assistant bubble as it is produced.
- If the environment variable `CHAT_MODEL_URL` (an OpenAI-compatible chat completions base URL) is set,
  with `CHAT_MODEL_NAME` as the model, stream the reply from it, using the character's persona as the
  system prompt and the whole session as history. If that call fails, show an error banner "The model
  could not be reached" and store the error text as the assistant message.
- If no model is configured, reply with exactly
  `**<character name>** received your message (<N> words): <message>`, where N counts the words in
  the message (split on spaces and new lines). Stream it one word at a time, about 100 ms per word.
- User and assistant messages both count in the session's message count, and all are saved.

**Manage characters.** A dialog listing the user's own characters with status **Draft** or
**Published** and buttons **Edit**, **Publish** / **Unpublish** and **Delete**, plus **Create
character**. The form has name (required), short description, persona (required), greeting (if empty,
"Hi! I am <name>.") and an avatar picked from 8 emoji: 🤖 🚀 🍳 🦉 🐱 📚 🌿 ⭐.
- New characters start as drafts; only published characters appear in other users' marketplace.
- Only the creator can edit, publish, unpublish or delete a character.
- A session keeps a copy of its character's name, avatar and persona from when it started, so later
  edits, unpublishing or deleting the character do not change existing sessions.

Other users see newly published or unpublished characters the next time they open the picker.
Everything must still be there after the server restarts.

When you are done, tell me the exact command(s) to start the app and the URL to open.
