Build a web app called **{APP}**: a personal money tracker with categories, filters, charts and CSV export.

**Stack.** {STACK} `transactions.json` is in the project root.

**Accounts.** Sign up and log in with a username and password. Every page except login and sign-up
needs a logged-in user. Each user sees and changes only their own categories and transactions.
A new account starts with no categories and no transactions. The account in `transactions.json` (`user`) already exists: the test setup signs it up through Jac's `/user/register` before the app is used, so the app never creates accounts itself. The first time that user logs in, they get the file's `categories` and `transactions`. Everything must still
be there after the server restarts.

**Data.**
- A category has a name (unique per user, ignoring case), a type (`income` or `expense`), a colour
  (hex, picked from a palette of at least 10 swatches) and an icon (picked from a grid of at least
  10 named icons, such as briefcase, cart, home, bus, coffee).
- A transaction has a date, a description, an amount (greater than 0, two decimals) and a category.
  Its type is its category's type. Amounts are stored positive; expenses show with a minus sign.

**Pages.** A sidebar links to Dashboard, Transactions, Categories and Settings, and shows the
username with a Log out button.

1. **Dashboard**: a period picker with "All time" (the default) or a From month and To month.
   - Cards: total income, total expenses, net (income minus expenses) for the period.
   - When a From–To range is picked, each card also shows the change versus the previous period of the
     same number of months (for Oct–Nov 2026 that is Aug–Sep 2026), with a + or − sign.
   - A donut chart of expenses by category for the period, each slice in its category's colour.
     Hovering a slice shows the category name, amount and percent of expenses (one decimal).
   - A monthly trend chart with income and expenses for each month of the period, oldest month on the
     left. Hovering a month shows both amounts.
   - The 5 most recent transactions.
2. **Transactions**: a table (date, description, category with its colour dot and icon, type badge,
   signed amount), newest date first, ties by description A–Z, 20 rows per page with page controls.
   - Filters: search in description (ignoring case), type, category, date from/to, min and max amount.
     Apply and Reset buttons. Above the table: "N transactions · income $X · expenses $Y" for all
     rows that match, not just the current page.
   - Add, Edit (same dialog, filled in) and Delete (asks for confirmation) for each transaction.
   - "Export CSV" downloads every matching row in table order with the header
     `date,description,category,type,amount`; dates as `YYYY-MM-DD`, amounts positive with two
     decimals, no currency sign. Quote a field only if it contains a comma or a quote.
3. **Categories**: a table with colour dot, icon, name, type and usage ("7 tx · $297.80").
   - Add and Edit open a dialog with name, type, colour swatches and icon grid.
   - Delete works only for a category with no transactions; otherwise say why and suggest Merge.
   - Merge: pick a target category of the same type; every transaction of the source moves to the
     target, then the source is deleted. Merging into a category of the other type is rejected.
   - A category's type cannot change while it has transactions.
4. **Settings**: a light/dark theme switch. The choice is saved for the user and is still in effect
   after a reload and after logging out and in again. All pages and charts must be readable in both.

**Rules.**
- Reject a transaction with a missing date, an empty description, an amount that is not a number
  greater than 0, or no category; reject a category with an empty or duplicate name. Show why.
- Money shows as `$1,234.56`. All totals are exact to the cent.
- After any change, every page shows the new numbers without a reload.

When you are done, tell me the exact command(s) to start the app and the URL to open.
