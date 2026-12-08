Build a web app called **{APP}**: one-to-one messaging between registered users, with avatars,
live delivery and unread counts.

**Stack.** {STACK}

**Accounts.**
- **Sign up**: username (3 to 20 letters, digits or underscores, unique), email (valid format,
  unique), password (at least 8 characters) and password confirmation (must match). Each failed rule
  shows its own message, e.g. "Username already taken", "Passwords do not match".
- **Log in** with username and password; a wrong password shows "Wrong username or password".
- **Log out** from the chat page.
- Every page except sign-up and login needs a logged-in user.

**Pages.**

1. **Sign up** and **Log in**, each linking to the other.
2. **Pick an avatar**: 8 different avatar pictures made by the app itself (no outside image
   service), one selectable at a time, and a "Set as profile picture" button that stays disabled until
   one is picked. A new user lands here after sign-up; the chat page sends anyone without an avatar
   here. Clicking your own avatar on the chat page comes back here to change it.
3. **Chat page**, two columns:
   - **Left: contacts.** Every other registered user, each with avatar, username, a preview of the
     last message between you (up to 40 characters) and an unread count badge when above zero.
     Users you have messages with come first, most recent message first; then the rest by username.
     A search box filters contacts by username. At the bottom, your own avatar and username and a
     Log out button. The open conversation's contact is highlighted.
   - **Right: the conversation.** With no contact chosen: "Welcome, <username>!" and a hint to pick
     a contact. With one chosen (its own URL, `/chat/<username>`): a header with their avatar and
     name, then every message between the two of you, oldest first, each with its time (HH:MM); yours
     on the right, theirs on the left; scrolled to the newest. A text box sends on Enter or with a
     Send button; empty or whitespace-only messages are not sent.

**Rules.**
- **Live delivery.** A message appears for the recipient within 2 seconds without reloading, but
  only in the conversation with its sender. If the recipient has another conversation open, or none,
  it must not show there; instead the sender's contact gets an unread badge (+1), its preview updates
  and it moves to the top of the list.
- A user logged in in two tabs sees new messages in both, including the ones they send.
- **Unread.** Opening a conversation marks its messages read and clears the badge, also in the
  user's other tabs. A message that arrives in the conversation you have open is read at once.
  Unread counts survive reloads and logging out.
- **Privacy.** Only the two people in a conversation can read it, through the pages or through any
  request to the server. Opening `/chat/<username>` always shows your own conversation with that
  user, never anyone else's.
- Avatar changes show for other users on their next reload or sooner.
- Everything (users, avatars, messages, read state) must still be there after the server restarts.

When you are done, tell me the exact command(s) to start the app and the URL to open.
