Build a web app called **{APP}**: shared drawing rooms where people draw on one live whiteboard and
chat while they do it.

**Stack.** {STACK}

**People.** There are no accounts. A person picks a display name when they create or join a room;
the browser remembers it for that room, so reloading the room page keeps them in it under the same
name.

**Pages.**

1. **Start page**, two forms side by side:
   - **Create a room**: a name field. Creating makes a new room with a random 6-character code
     (letters and digits) and opens it.
   - **Join a room**: name and room code fields. An unknown code shows "No room with code XXXXXX".
     A name already used by someone currently in that room shows "That name is taken in this room".
   - Both forms reject an empty name with a message.
2. **Room page** (its own URL containing the code; opening the URL without a remembered name shows the
   join form with the code filled in):
   - A header with the room code, a "Copy code" button, and "Online: N".
   - A **member list**: the names of everyone currently in the room, with "(you)" next to your own.
   - The **board**: a large white canvas for freehand drawing with mouse or touch.
   - A **tool bar**: colour picker (default black), brush size 1–20 (default 3), eraser (draws white
     strokes at the chosen size), "Undo my last stroke", and "Clear board" (asks for confirmation).
   - A **chat panel**: messages with author name and time (HH:MM), your own on the right, others on
     the left, newest at the bottom with auto-scroll. Enter or a Send button sends. Empty messages are
     not sent. When someone joins or leaves, a system message says "<name> joined" or "<name> left".

**Live rules.** Every change reaches everyone else in the room within 2 seconds, without reloading:
- A finished stroke appears on every other board (showing it while it is still being drawn is a
  plus, not required).
- Sync strokes, not pictures of the board: each stroke is sent and stored on its own, with its
  points, colour and size. When two people draw at the same moment, both strokes stay on every board.
  Strokes are drawn in the order the server received them, so all boards look the same.
- "Undo my last stroke" removes the most recent stroke you drew, on every board, and never someone
  else's stroke. "Clear board" removes all strokes for everyone.
- Chat messages, join and leave messages, the member list and the online count all update live.
  Closing the tab or leaving counts as leaving (within 10 seconds).
- A person who joins later sees the whole board and the whole chat history so far.

**Storage.** A room's strokes and chat must still be there after the server restarts; the member list
starts empty again and fills as people reconnect.

When you are done, tell me the exact command(s) to start the app and the URL to open.
