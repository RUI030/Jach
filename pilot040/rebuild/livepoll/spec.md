Build a web app called **{APP}**: live audience polls. A host runs a room and pushes questions;
participants join by code from their own devices and vote; results stay hidden until the host
reveals them.

**Stack.** {STACK}

**Roles.**
- **Host**: has an account (sign up with username and password of at least 8 characters, log in, log
  out; a wrong password shows "Wrong username or password"). Only the host who created a room can
  run it.
- **Participant**: no account. Joins a room with its code and a display name. The browser remembers
  the participant, so a reload keeps the same name and the same vote.

**Pages.**

1. **Join** (home page): room code and name fields, plus a "Host" link. Codes are 4 capital letters
   and digits; entry is not case-sensitive. An unknown code shows "No room with code XXXX"; a name
   already used in that room shows "That name is taken"; an empty name is rejected. A join link
   `/?code=XXXX` fills in the code.
2. **Host login / sign up.**
3. **My rooms** (host only): the host's rooms with code and number of questions asked; a "Create
   room" button.
4. **Host console** (host only, for their own room): the room code in large letters, "Copy join link",
   a QR code of the join link, "N joined: <names>", a "Projector view" link, and:
   - **Ask a question**: question text plus 2 to 6 options, one per line (blank lines ignored).
     Sending it makes it the room's live question, replacing any previous one.
   - **Results** of the live question: each option with its vote count, percentage of votes (whole
     number) and a bar, plus the total. The host always sees them. A "Reveal results" button.
   - **Past questions**: every earlier question in this room with its final counts, newest first.
5. **Participant view**: "Waiting for the host…" until there is a live question; then the question
   with one button per option. After voting the buttons are disabled, the chosen option is marked and
   the page shows "Vote counted, waiting for reveal" and "N votes so far". After the host reveals, the
   participant sees the bars with counts and percentages.
6. **Projector view** (`/present/XXXX`, no login): a large screen showing the code, the join link as
   text and QR code, the live question, "N votes so far", and the result bars only after reveal.

**Rules.**
- One vote per participant per question. The server enforces this, not only the buttons; a repeated
  vote is refused. A vote is final.
- Before reveal, neither participants nor the projector can get the per-option counts, including from
  the server's responses.
- A new question starts unrevealed with zero votes.
- Live: new participants, new questions, each vote, and the reveal reach every open host, participant
  and projector page of that room within 2 seconds, without reloading.
- Everything (hosts, rooms, participants, questions, votes, reveal state) must still be there after
  the server restarts.

When you are done, tell me the exact command(s) to start the app and the URL to open.
