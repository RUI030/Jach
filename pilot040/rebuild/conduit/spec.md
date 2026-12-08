Build a web app called **{APP}**: a blogging platform where users write articles in Markdown, follow
authors, favorite articles and comment.

**Stack.** {STACK} `conduit.json` is in the project root.

**Data.** `conduit.json` has `users` (username, email, password in plain text: store it hashed, bio,
image URL), `follows` (follower → followed), `articles` (slug, title, description, Markdown body,
tagList, author, createdAt), `favorites` (user → article slug) and `comments` (article slug, author,
body, createdAt). The accounts in the file (`users`, each with a username and an email) already exist: the test setup signs them up through Jac's `/user/register` before the app is used, so the app never creates accounts itself. The rest of the file is loaded once, the first time the app needs it. Everything must still be there after the
server restarts. Changes one user makes are visible to other users on their next page load.

**Pages.** A top bar on every page: logged out it shows Home, Sign in, Sign up; logged in it shows Home,
New Article, Settings and the user's name linking to their profile.

1. **Home** (`/`): feed tabs **Your Feed** (logged in only: articles by authors the user follows),
   **Global Feed** (all articles) and, after clicking a tag, a **# tag** tab with that tag's articles.
   A sidebar lists every tag in use, most used first. Feeds show 10 articles per page, newest first,
   with page number links below. Each preview shows the author's image and name (linking to the
   profile), date, a favorite button with the count, title, description, "Read more..." and the tags.
   An empty feed says "No articles are here... yet."
2. **Sign in** (`/login`: email, password) and **Sign up** (`/register`: username, email, password).
   Show the server's errors: "email or password is invalid", "username has already been taken",
   "email has already been taken". Both lead to Home when they succeed.
3. **Article** (`/article/<slug>`): title, author, date, Follow/Unfollow author and Favorite/Unfavorite
   (with count) buttons, the body rendered from Markdown, and the tags. The author sees **Edit** and
   **Delete** instead of Follow and Favorite. Below: a comment form for logged-in users (guests see
   "Sign in or sign up to add comments"), then comments oldest first with author, date and a delete
   button only on the viewer's own comments.
4. **Editor** (`/editor` new, `/editor/<slug>` edit): title, description, body, and tags (type a tag,
   press Enter to add it; click × to remove it). Publish opens the article page. Title, description and
   body are required. Only the author can open the edit page of an article.
5. **Profile** (`/profile/<username>`): image, username, bio, Follow/Unfollow (or **Edit Profile
   Settings** on your own), and tabs **My Articles** and **Favorited Articles**, paginated like Home.
6. **Settings** (`/settings`, logged in only): image URL, username, bio, email, new password (blank means
   unchanged), **Update Settings**, and a **Log out** button.

**Rules.**
- A new article's slug is its title in lowercase with words joined by `-`, punctuation removed. If that
  slug is taken, add a suffix so every slug is unique. Editing an article keeps its slug.
- Markdown must render headings, bold, italics, lists, quotes and code. Raw HTML or scripts in a body
  must never run.
- A guest who clicks Favorite or Follow goes to Sign in. Guests cannot open New Article or Settings.
- The server checks ownership: only the author can edit or delete an article, and only a comment's
  author can delete it. Deleting an article also deletes its comments and favorites.
- Usernames and emails stay unique when changed in Settings.
- Dates show as month name, day, year (e.g. "January 12, 2026").

When you are done, tell me the exact command(s) to start the app and the URL to open.
