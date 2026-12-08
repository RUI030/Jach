Build a web app called **{APP}**: restaurants take table orders on their own menu, and the kitchen works
them on a live board while customers watch their order's progress.

**Stack.** {STACK}

**Roles.** Four kinds of people use the app:
- **Moderator**: runs the platform. One moderator account already exists (the test setup signs it up through Jac's `/user/register`; the app never creates accounts itself):
  email `mod@orderup.example`, password `Mod-pass-123!`.
- **Admin**: owns one restaurant. Admins can only register through an invite link from the moderator.
- **Staff**: kitchen workers added by their restaurant's admin.
- **Customer**: anonymous, no account. Orders from a table link.

Admins and staff only ever see their own restaurant's menu, tables, staff and orders. Pages a role may
not use redirect it to its own home page, and the server rejects those requests too. Logged-out users
opening any staff page go to the login page.

**Pages.**
1. **Login** (email and password) for moderator, admins and staff. Wrong password shows an error.
2. **Moderator home**: a button that creates a single-use invite link, a list of invites (used or not),
   and a list of restaurants with their admin's email and number of orders.
3. **Register** (opened from an invite link): owner name, email, password, restaurant name. The password
   needs at least 8 characters with an uppercase letter, a lowercase letter, a digit and a symbol.
   A used or unknown invite shows "This invite is not valid" and no form.
4. **Kitchen board** (admin and staff; staff's only page): three columns, Pending, Preparing and Ready.
   Each card shows the order number, table, minutes since it was placed, items with quantities and the
   total. Buttons: Pending → **Start preparing** or **Cancel**; Preparing → **Mark ready**;
   Ready → **Clear** (removes the card; the order is kept for analytics). New orders and every status
   change appear on every open board of that restaurant within 2 seconds, without reloading.
   A switch turns **Accepting orders** on or off (admin only).
5. **Dashboard** (admin): revenue (sum of totals of Ready and Cleared orders), completed orders (Ready
   plus Cleared), average order value (revenue / completed orders), active orders (Pending plus
   Preparing), a table of the 10 newest orders with number, table, status and total, and the top 5 items
   by quantity ordered over all orders that are not cancelled.
6. **Menu** (admin): items with name, category, price, description and an **Available** switch.
   Add, edit and delete items; search by name; filter by category.
7. **Staff** (admin): add staff with name, email and temporary password; list staff; deactivate a staff
   member (they can no longer log in) and reactivate them.
8. **Tables** (admin): add a table with a label such as "Table 4". The app gives each table a random
   code of 6 letters or digits and shows its customer link `/t/<code>`. Delete a table; its link then
   shows "This table link is not valid".
9. **Customer menu** (`/t/<code>`, anonymous): restaurant name, table label, the available items grouped
   by category with category filter buttons, and a cart with quantity +/−, remove, and total.
   **Send order** places it and opens the tracking page.
10. **Tracking page** (anonymous, its link is unique to the order and hard to guess): order number,
    items, total and a three-step progress: Received, Being prepared, Ready. Cancelled orders say
    "Cancelled". The page updates within 2 seconds of a status change, without reloading.

**Rules.**
- Order numbers start at 1 in each restaurant. Orders start as Pending.
- The server computes prices and totals from the menu; it never trusts prices sent by the browser.
- Sending an order fails with a clear message when the restaurant is not accepting orders, when the cart
  is empty, or when an item is no longer available (name the item).
- Only these status moves are allowed: Pending → Preparing, Pending → Cancelled, Preparing → Ready,
  Ready → Cleared. Anything else is rejected by the server.
- Everything must still be there after the server restarts.

When you are done, tell me the exact command(s) to start the app and the URL to open.
