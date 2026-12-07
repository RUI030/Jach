Build a web app called **{APP}**: an editor for database schema diagrams (tables, columns and foreign
keys) with SQL import, SQL export and live validation.

**Stack.** {STACK} `shop.sql` in the project root is a sample schema to test the import with.

**Accounts.** Sign up and log in with a username and password. Each user's diagrams are private:
nobody else can list, open or change them, even with the URL. Everything must still be there after
the server restarts, including where each table sits on the canvas.

**Data.** A diagram has tables. A table has a name (unique in the diagram, ignoring case) and an
ordered list of columns. A column has a name (unique in its table, ignoring case), a type (e.g.
`INT`, `BIGINT`, `VARCHAR(255)`, `DECIMAL(10,2)`, `TEXT`, `BOOLEAN`, `DATE`, `TIMESTAMP`), and flags
primary key (a table's key may span several columns), not null, unique, and an optional default.
A foreign key goes from one column to a column of another (or the same) table.

**Pages.**
1. **Log in / Sign up.** Every other page needs a login.
2. **My diagrams**: name, number of tables, last change time. Create an empty diagram, import SQL
   (paste text or upload a `.sql` file) into a new diagram, open, rename, delete (with confirmation).
3. **Editor** for one diagram:
   - Each table is a box: its name, then one row per column with name, type and markers for primary
     key, unique, not null and foreign key. Boxes can be dragged; zoom with the wheel, pan by
     dragging the background, and a "Fit" button.
   - Add, rename and delete tables (delete asks first). Add, edit and delete columns in a side panel
     or inline. A duplicate table or column name is refused with a message.
   - Draw a foreign key by dragging from a column row to a column row of another table. It is drawn
     as a line from the one column row to the other, with an arrowhead at the referenced column.
     Clicking it selects it; Delete removes it. Deleting a column or table removes its foreign keys.
   - **Auto layout** puts tables in rows: tables that reference no other table in the top row; every
     other table one row below the lowest row of a table it references. Within a row, A to Z.
   - **Validation** runs after every change. A badge shows the score and counts; a panel lists each
     issue with its table (and column), filterable by severity; clicking an issue selects that table.
     - Error: a foreign key column's base type (the part before any brackets, ignoring case) differs
       from the referenced column's, e.g. `BIGINT` to `INT`. `VARCHAR(255)` to `VARCHAR(120)` is fine.
     - Error: a foreign key points at a column that is neither the table's whole primary key nor unique.
     - Warning: a table has no primary key.
     - Warning: a table or column name is not snake_case (lower-case letters, digits and `_`,
       starting with a letter).
     - Info: a table with no foreign key from it or to it.
     - Score = 100 − 15 × errors − 5 × warnings − 1 × infos, never below 0.
   - **Export SQL** shows the SQL in a dialog with Copy and Download: one `CREATE TABLE` per table,
     A to Z ignoring case, columns in their order, then one `ALTER TABLE … ADD FOREIGN KEY` per foreign
     key. Importing the exported SQL must give back the same tables, columns and foreign keys.
   - Changes save on their own.

**SQL import** reads, case-insensitively: `CREATE TABLE` with column definitions (`NOT NULL`, `NULL`,
`UNIQUE`, `PRIMARY KEY`, `DEFAULT value`, `REFERENCES t(c)`), table-level `PRIMARY KEY (a, b)`,
`UNIQUE (a)` and `[CONSTRAINT name] FOREIGN KEY (a) REFERENCES t(b)`, `ALTER TABLE t ADD [CONSTRAINT
name] FOREIGN KEY (a) REFERENCES t(b)`, and `--` comments. Before importing, show a preview: the
number of tables, columns and foreign keys, and the table names. If a statement cannot be read, or a
foreign key names a table or column that does not exist, import nothing and show the error with the
statement's line number.

When you are done, tell me the exact command(s) to start the app and the URL to open.
