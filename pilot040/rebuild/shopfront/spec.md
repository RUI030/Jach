Build a web app called **{APP}**: an online shop with a catalogue, a cart, checkout with stock control,
order history and an admin area. There is no payment step.

**Stack.** {STACK} `shopfront.json` is in the project root.

**Data.** `shopfront.json` has an `admin` account (`name`, `email`, `password` in plain text: store it
hashed) and a list of `products`, each with `id`, `name`, `description`, `price`, `category`, `stock`
and `image_url` (may be empty: show a placeholder). The admin account in the file (`admin`, logging in by email) already exists: the test setup signs it up through Jac's `/user/register` before the app is used, so the app never creates accounts itself. The products are loaded once, the first time the app needs them.
Everything must still be there after the server restarts.

**Accounts.** Customers sign up with name, email and password (emails are unique) and log in. Guests
can browse; adding to the cart, the cart, checkout and orders need a logged-in customer (guests are
sent to the login page). The admin logs in like anyone else and also sees the Admin pages; everyone
else is refused there, by the server as well.

**Pages.** A top bar on every page: shop name, Products, Cart with a badge, Orders, Admin (admin only),
and Log in / Log out. The badge shows the total quantity in the cart. It updates as soon as items are
added, changed or removed, on every page, without reloading, and shows 0 after checkout.

1. **Products** (home page): a grid of product cards with name, price, category, and "Out of stock"
   when stock is 0. A search box (words in the name or description, any case), a category filter and a
   sort (name, price low to high, price high to low); they combine. Each card has **Add to cart**
   (disabled when out of stock) and links to the product page.
2. **Product page**: every field, the stock left ("3 left"), a quantity input and **Add to cart**.
3. **Cart**: one line per product with name, unit price, quantity −/+ buttons, line total and Remove;
   then subtotal, shipping and total. Shipping is 5.00 when the subtotal is under 50.00, else free.
   The cart is saved on the server, so it survives reloads and logging in from another browser.
   It always uses current product prices.
4. **Checkout**: shipping name, address, city and postal code (all required), the order summary and
   **Place order**.
5. **Orders**: the customer's own orders, newest first: order number, date, items with quantities and
   prices, total and status.
6. **Admin, Products**: a table of every product with name, category, price and stock; **Add product**,
   **Edit** and **Delete** (with confirmation). Name and category are required, price must be more
   than 0, stock must be a whole number 0 or more.
7. **Admin, Orders**: every order from every customer, newest first, with customer email, total and
   status, and buttons to move the status.

**Rules.**
- A cart line's quantity can never go above the product's current stock; trying shows "Only N left".
- Placing an order checks every line against current stock and reduces stock in one step. If any line
  asks for more than is left, the whole order is refused with a message naming the product, nothing is
  changed, and the cart keeps its items. Two customers can never buy the same last item.
- A placed order empties the cart and keeps each item's name and price as they were at checkout, so
  later product edits or deletions do not change past orders. Order numbers start at 1.
- Statuses: Placed → Shipped → Delivered, or Placed → Cancelled. Cancelling puts the items back in stock.
- Deleting a product removes it from the catalogue and from every cart.

When you are done, tell me the exact command(s) to start the app and the URL to open.
