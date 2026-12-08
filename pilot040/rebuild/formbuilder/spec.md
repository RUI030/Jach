Build a web app called **{APP}**: a form builder with logic jumps, a public step-by-step answer page
and owner-only results.

**Stack.** {STACK} `forms.json` is in the project root.

**Accounts.** Sign up and log in with a username and password. Building forms and seeing results
needs a login; answering a form never does. The account in `forms.json` (`user`) already exists: the test setup signs it up through Jac's `/user/register` before the app is used, so the app never creates accounts itself. The first time that user logs in, they get the file's form and its responses. Everything must still be there after the server restarts.

**Questions.** A form has a title, an active flag and an ordered list of questions. Each question
has a title, a required flag and one of 4 types:
- **Choice**: pick one of 2–8 options (non-empty, no duplicates).
- **Text**: free text.
- **Rating**: 1 to 5 stars.
- **Emoji**: pick one of 2–5 emojis, chosen from 😡 🙁 😐 🙂 😃 😍 👍 👎.

**Logic jumps.** Each question has an ordered list of rules "if the answer *condition* then go to
*question X* / *end of form*". Conditions: "is answered" (all types), "is *option*" (Choice, Emoji),
"is / greater than / less than *n*" (Rating). After a question is answered, the first matching rule
decides the next question; with no match, go to the next question in order. A jump may only go to a
later question.

**Pages.**
1. **My forms**: the user's forms with title, created date, active state and response count; buttons
   to create, edit, open results, copy the public link and delete (with a confirmation, which also
   deletes the responses).
2. **Builder** (create and edit): the form title; a collapsible card per question with type icon,
   title, required toggle, options (add and remove) and a logic section to add, edit and remove rules;
   an "Add question" button that asks for the type; drag a card by its handle to reorder. A live
   preview panel beside it shows the form exactly as a respondent will, updates on every keystroke,
   follows the logic jumps, and has a Restart button. Save rejects, with a message naming the question,
   an empty title, a bad option list, or a rule that jumps to an earlier question or itself (this can
   happen after a reorder). Once a form has a response, questions cannot be added, removed or change
   type, and options cannot change; titles, required flags, order and rules still can.
3. **Public answer page** (`/f/<form id>`, no login): one question per step with a progress bar,
   Back and Next; Next reads Submit when the current answer leads to the end of the form. Next is
   blocked on an empty required question, with a message. Back returns to the question shown before
   this one (not just the one above it). If an earlier answer changes so the path changes, answers to
   questions no longer on the path are not saved. After Submit, a "Thank you" page. An inactive form
   shows "This form is not accepting responses"; an unknown id shows "Form not found".
4. **Results** (owner only; any other user gets "not found"): total responses, an Active toggle, and
   two tabs. It updates within 5 seconds of a new response, without a reload.
   - **Summary**: per question, a bar chart for Choice, Rating and Emoji with one bar per option
     (including options with 0) and a hover tooltip with the count; Rating also shows the average with
     one decimal; Text lists the non-empty answers with their dates.
   - **Individual**: "Response 1 of N" (oldest first) with previous/next; every question with its
     answer, or "—" if it has none.

When you are done, tell me the exact command(s) to start the app and the URL to open.
