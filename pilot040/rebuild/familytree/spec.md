Build a web app called **{APP}**: shared family trees with a zoomable tree view, a relationship
finder and family events.

**Stack.** {STACK} `family.json` is in the project root.

**Accounts and families.** Sign up and log in with a username and password. A user can belong to
several families, each with a role: **owner** (everything, including members and roles), **editor**
(add, edit and delete people, links and events) or **viewer** (read only). Whoever creates a family
is its owner. Non-members cannot see a family at all, even with a URL, and the server must refuse
changes a role does not allow. The owner account in `family.json` (`owner`) already exists: the test setup signs it up through Jac's `/user/register` before the app is used, so the app never creates accounts itself. The first time the owner logs in, the app creates the family from `family.json` (people, parent links, spouse links, events), with that user as owner. Everything must
still be there after the server restarts; other members see changes after reloading.

**Data.** A person has first name, last name, gender (male or female), birth date (optional), death
date (optional), birthplace, notes and an optional photo (JPEG or PNG, up to 2 MB). A person has
at most two parents and any number of spouses and children. Reject, with a message: a third parent,
a parent born on or after the child's birth date, and a link that would make someone their own
ancestor.

**Pages.** A header on every page shows the current family (a switcher) and links to every page.
1. **Log in / Sign up.**
2. **Families**: each family with my role and its counts: people, living people (no death date),
   generations (tree rows) and events. Create a family; open one.
3. **Tree**: one card per person (photo or initials, name, birth–death years, colour by gender).
   Rows: a person with parents sits one row below their lowest parent; a person without parents
   sits on their spouse's row, else the top row. Spouses sit side by side joined by a dashed line;
   lines run from parents to their children. Drag to pan, wheel and buttons to zoom, a reset button.
   Clicking a card shows a bar with the name and "View profile". People with no links at all are
   listed under the tree as "Not connected".
4. **People**: search by name; filter by gender and living/deceased. Add a person.
5. **Person page**: every field and the photo; parents, spouses, children and siblings (anyone
   sharing a parent), each linking to their page; their events. Edit (including parents and
   spouses), upload or remove the photo, delete (asks first; removes their links and event entries).
6. **Relationships**: pick person A and person B; show "B is A's *label*" and the shortest chain of
   people from A to B, each step marked parent, child or spouse. "All relatives of A" lists every
   other person with their label.
7. **Events**: type (wedding, birth, death, graduation, move, reunion, other), date, title and the
   people involved. Listed oldest first, filterable by type and by person. Add, edit, delete.
8. **Family settings** (owner only): rename the family; add a member by username with a role;
   change roles; remove members. A family always keeps at least one owner.

**Kinship labels** (B relative to A). Male/female words follow B's gender.
- If A and B share an ancestor (counting each person as their own ancestor), take the shared
  ancestor with the smallest a + b, where a and b are the generations from A and from B up to it:
  - a = 0: Son/Daughter (b = 1), Grandson/Granddaughter (2), Great-grandson/-daughter (3), and one
    more "great-" per generation. b = 0: Father/Mother, Grandfather/Grandmother, Great-grandfather/
    -mother, and so on.
  - a = 1, b = 1: Brother/Sister. a = 1: Nephew/Niece (b = 2), Grandnephew/Grandniece (3),
    Great-grandnephew/-niece (4). b = 1: Uncle/Aunt (a = 2), Great-uncle/Great-aunt (3),
    Great-great-uncle/-aunt (4).
  - Both ≥ 2: "First/Second/Third Cousin" for min(a, b) − 1 = 1/2/3, plus "once/twice/N times
    removed" when a ≠ b, e.g. "First Cousin once removed".
- Otherwise, in this order: Husband/Wife; spouse's parent: Father-/Mother-in-law; child's spouse:
  Son-/Daughter-in-law; spouse's sibling or sibling's spouse: Brother-/Sister-in-law; spouse of A's
  uncle or aunt: "Uncle (by marriage)"/"Aunt (by marriage)"; else, if a chain exists: "Relative by
  marriage (N steps)" with N the fewest parent/child/spouse links; else "Not related". A to A: "Self".

When you are done, tell me the exact command(s) to start the app and the URL to open.
