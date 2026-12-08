<jac_reference>
# Jac reference (preloaded)

## Toolchain
jac 0.40.2  (Linux x86_64). The installed guides match this version; older Jac you may remember can be wrong.
Look things up with `jac guide <name>` / `--sections` / `--section <slug>` / `--search <kw>`, or load the installed jac-* skills.

## Breaking changes vs older Jac (details: `jac guide community/breaking-changes --sections`, then `--section <slug>`)
- Inline Python (::py::) is removed from the language (unreleased)
- The Ops Console's Role is bound to its own <app>-ops ServiceAccount (#10023, unreleased)
- A closure created in a loop body keeps its own iteration's values (unreleased)
- [dependencies] lists Jac packages; Python moves to [dependencies.pypi] (unreleased)
- Endpoint exposure follows the declaration: plain def / walker are private, :protect is the authenticated endpoint (unreleased)
- An edge declaration must name its endpoints (#9315, unreleased)
- jac purge is removed; jac cache owns the machine-wide cache (#9246)
- Apps use entry modules and compilation contexts (#9088)
- Memory profile: [memory], jac build --native, and jac explain replace jac nacompile, --gc, [gc], [build.native] and the compile-time JAC variables
- Workspaces: [apps] replaces [scale.microservices], client / clientkind, baserouteapp, --client and JACENV; Capacitor is deleted (#8823, unreleased)
- Regions have dynamic extent on every backend (#8913, unreleased)
- jac run absorbs jac start and jac dev; deploying is jac scale deploy (#8596, unreleased)
- Fixed-width numerics are real types with one contract on every lane (#8544, #8601, #8621, unreleased)
- Type checking runs on every compilation (#8399, unreleased)
- jac ninja and jac ai are removed (#8468, unreleased)
- A keyword is never an identifier, and stray backticks are errors (#8315, unreleased)
- Importing typing spellings jac already provides is a hard error (#8316, #8325, #8344, unreleased)
- jac test runs on a built-in runner; pytest is gone from the binary (#8287, unreleased)
- pub is placement evidence only in project kinds that have a server (#8211, unreleased)
- Postgres is the one persistence engine; SQLite, MongoDB, and Redis are retired (#7947 in jaclang 0.36.0, #8002 in 0.36.1)
- Serving is one Jac-native HTTP stack; the FastAPI closure is gone (#7969, jaclang 0.36.0)
- The ambient permission constants are now one ambient AccessLevel enum (unreleased)
- All placement spellings removed: sv/cl/na markers, the .sv.jac/.cl.jac suffixes, and the variant directive (#7772, jaclang 0.35)
- The .na.jac filename marker retired (#7770, jaclang 0.35)
- Legacy syntax removed in one clean break (#7514)
- region { } blocks replaced by first-class Region handles and in <handle> { } opens
- jac create --listjacpacks renamed to jac create --list
- Kubernetes image-build pipeline removed
- to cl: / to sv: / to na: section markers removed
- jac add merged into jac install
- Plugin system removed; [plugins.] config flattened
- Project kinds renamed to deliverable-oriented names
- jac-byllm folded into jaclang core
- jac-scale folded into jaclang core

<skill name="jac-essentials">
# Jac essentials

Use the project's installed `jac` and existing conventions. Run `jac --version` when checking compatibility. These guides ship with that toolchain; compiler diagnostics identify more specific guidance.

## Syntax needed to start

```jac
node Item { has name: str; }

def greet(name: str) -> str {
    return f"Hello, {name}";
}

with entry:__main__ {
    print(greet("Jac"));
}
```

- Use `{ }` for blocks and `;` for statements. `match` arms use `case pattern:` plus indentation. A final expression without `;` can return a value.
- Annotate parameters, value-returning function results, and `has` fields. Use lowercase `any` only at a deliberate dynamic boundary; narrow or cast before a typed use. Read `jac-types` for that boundary.
- Module variables use `glob`. Plain `with entry` runs when the module loads; put executable demos in `with entry:__main__`.
- `import os;` imports a module. `import from math { sqrt }` imports names without a trailing semicolon. Server/native project imports can use project-root paths.
- Use `obj` for ordinary objects, `node`/`edge` for topology, and `walker` with `can ... with Type entry` for encounter behavior. `root` is a value, not `root()`.
- Inside a walker: `self` is the walker, `here` the location. Inside a node ability: `self` is the node, `visitor` the walker.
- `visit` queues destinations; `report` collects results; `skip` ends an ability; `disengage` stops traversal.
- Client JSX uses Jac expressions and typed lambdas. Reactive component state uses `has`; imports and syntax inform placement. Await consumed cross-app bridge results.

## Load for the task

| Task | Guide |
|---|---|
| Choose or scaffold a project | `jac-project-kinds`, then `jac-scaffold` |
| Syntax or type error | Diagnostic's guide; `jac-core-cheatsheet` or `jac-types` |
| Graph traversal or graph shape | `jac-walker-patterns` or `jac-node-edge-patterns` |
| UI component | `jac-cl-components` |
| Server endpoint or stored data | `jac-sv-endpoints` or `jac-sv-persistence` |
| Multiple apps or bridge calls | `jac-apps` or `jac-sv-microservices` |
| Model delegation | `jac-by-llm` |
| Native code or lifetime rules | `jac-native` or `jac-native-memory` |

Read only the relevant guide. For a long guide or reference:

```bash
jac guide jac-types --sections
jac guide jac-types --section pitfalls
```

Section output includes its subsections. A code fragment may still depend on declarations elsewhere in that guide.

## Verify

Run `jac check <file-or-app>` after editing. Run the relevant `jac test` tests and exercise changed behavior. Parser success alone does not check types or runtime results. For a served app, exercise UI changes in the rendered page with `jac browse` (`open localhost:8000`, `snapshot`, `click @e5`, `fill`, `console`, `screenshot`); a server that starts is not a working flow. For a new project, inspect its generated files and `jac run --show` before choosing run options. Diagnose persisted-data failures before any reset; use `jac-debugging`.
</skill>

<skill name="jac-core-cheatsheet">
**Jac is strict-typed.** Every `def` parameter and return, every `has` field needs an explicit type; the escape hatch is lowercase `any` plus the `as` cast - full rules, narrowing patterns, and error codes in `jac-types`. Syntax-wise: Python-flavored, every statement ends with `;`, every block is `{ }`-braced - **except `match`/`case` bodies, which use Python indentation** (see below). One deliberate `;` exception: the final expression of a `def`/ability/lambda body may drop its `;` to become the **implicit return** value (Rust-style tail expression); anywhere else a missing `;` is an error (`E2084`/`E0002`). Top-level code runs inside `with entry { ... }`.

```jac
import os;
import from math { pi }


def double(x: int) -> int {
    return x * 2;
}

def triple(x: int) -> int {
    x * 3    # implicit return: final expression without ';' is the return value
}


with entry {
    name: str = "alice";
    age: int = 30;
    tags: list[str] = ["a", "b"];
    manager: str | None = None;

    doubled: list[int] = [n * 2 for n in [1, 2, 3]];
    label: str = "adult" if age >= 18 else "minor";   # ternary: A if cond else B

    inc = lambda (x: int) { x + 1; };                    # typed lambda, implicit return
    square = lambda (x: int) -> int { return x * x; };   # optional return type, explicit return
    print(inc(4), square(5));

    greeting = f"hello {name}, {len(tags)} tags";
    print(greeting, label, manager);

    for n in doubled {
        if n > 4 { print(f"big: {n}"); }
        elif n > 2 { print(f"mid: {n}"); }
        else { print(f"small: {n}"); }
    }

    try {
        _ = int("not-a-number");      # discard with `_` - unread names warn W2003
    } except ValueError as e {
        print(f"parse error: {str(e)}");
    }
}
```

## Match statements - the ONE indentation-sensitive construct

`case` arms take a **colon + indented body**, NOT braces. `case 0 { ... }` is a parse error (E0001 `Expected ':', got '{'`). Guards (`case x if cond:`) and destructuring work as in Python:

```jac
obj Point { has x: int = 0; has y: int = 0; }

def describe(value: any) -> str {
    match value {
        case 0:
            return "zero";
        case int() as n if n < 0:           # guard clause
            return f"negative: {n}";
        case [x, y]:                        # sequence destructure
            return f"pair: {x}, {y}";
        case {"kind": k}:                   # dict pattern
            return f"kind={k}";
        case Point(x=px, y=py):             # class pattern
            return f"point {px},{py}";
        case _:
            return "other";
    }
}
```

There is also a C-style `switch value { case 1: ... default: ... }` - it **falls through** like C; end each case with `break;`.

## Globals and entry points

```jac
glob counter: int = 0;          # module-level variable - `glob`, not bare assignment

def increment {
    counter += 1;               # assigns the glob directly - no `global` statement
}

with entry { print("runs on EVERY import of this module"); }
with entry:__main__ { increment(); }   # only when run directly (= Python __main__)
```

**Scoping - there is no `global` or `nonlocal` statement.** A bare assignment (including `+=`) inside a function assigns to the nearest *enclosing* binding - an enclosing function's local, or a `glob`-declared module variable; a new local is created only when no such binding exists. (Python's classic gotcha - `x += 1` on a global raising `UnboundLocalError` - doesn't exist.) To *shadow* an outer binding instead, write a typed declaration (`x: int = 5;`) before any use or assignment of that name in the scope; a typed declaration after the name has already been rebound there is an error (E0064). Loop targets, `except ... as`, and `with ... as` targets always bind fresh locals. Only `glob`-declared module variables are implicitly rebindable - assigning the name of an import, function, or class creates a local.

**Pitfall for importable libraries:** plain `with entry` executes every time the module is imported. Put demo/CLI code in `with entry:__main__` or importing your module will run it.

## Import forms

**Plain `.jac` file imports:**

```
import os;                              # module - takes `;`
import numpy as np;                     # aliased - full PyPI access (see jac-python-interop)
import from jaclang.byllm.lib { Model }         # selective - NO `;`
import type from billing { Invoice }    # annotation-only - breaks circular imports (see jac-types)
import ".styles/global.css";            # file - takes `;`
```

**Client imports (in code inferred client - it carries JSX or an npm import):**

```
import from .button { Button }                        # relative (dots)
import from "@jac/runtime" { Router, Routes, Route }  # npm (quoted)
```

**Codespaces are inferred, with explicit configuration pins.** JSX and string-path npm imports mark a declaration client, and the helpers/`glob`s/imports client code references join the client bundle (scope-aware propagation, across modules); Python imports and persistent graph operations constrain server placement; `def:pub` endpoints and walkers in server-anchored modules stay server (client calls become auto-RPC); extern C-decl imports (`import from lib { def f(x: f64) -> f64; }`) mark a declaration native and its users follow (consuming a native module is not a signal; a whole anchor-free module compiles native under the default codespace when it can lower, else server with a note; pure code in mixed modules stays server). Overrides live in `jac.toml`: `[placement.pins] "mod.name" = "server"` pins a declaration server-side (or `"client"`/`"native"`). See `jac-codespaces`.

**`main.jac` mixes both sides.** Server imports go at the top (server is the default placement). The client section - CSS import, top-level component, `def:pub app` (no-arg for manual routing; `app(children)` that renders `children` for file-based routing - see `jac-cl-routing`) - is inferred client from its JSX and string-path imports; no wrapper syntax exists or is needed.

**No-dot imports are project-root absolute.** In server/native code, `import from engine.math.vec3 { Vec3 }` resolves against the **project root** (the nearest `jac.toml` dir) from *anywhere* in the project - the importing file may sit at the root, under `tests/`, or any depth, and the import is identical. This is the idiomatic form; prefer it over dot-counting. A test in `tests/` imports the modules it exercises with the same no-dot path it would use at the root. One catch, in server and client code alike: the importing file's own folder is checked before the project root, so a same-named module next to the file wins - with both `shared/utils.jac` and `pages/shared/utils.jac`, `import from shared.utils { ... }` in `pages/index.jac` gets the `pages/` one. Don't reuse a root package name in a subfolder.

**Relative (dotted) imports** walk up from the importing file's own directory - each leading `.` is one folder. They mean the same in server, native and client code; the sibling form `.store` is their common use. No-dot imports work in client code too: `import from notes.NotesShell { NotesShell }` in `pages/index.jac` compiles to `../notes/NotesShell.js` in the bundle.

| Dots | Meaning | Use when |
|---|---|---|
| `shared.X`     | project root (own folder first) | **default** - resolves from any depth in the project (server, native and client) |
| `.store`       | same folder            | `store` is a sibling module in this same folder |
| `..shared.X`   | one folder up          | importing file is one level deep (`recipes/X.jac`) |
| `...shared.X`  | two folders up         | importing file is two levels deep (`recipes/parts/X.jac`) |

A no-dot import is depth-independent: moving a file between directories never changes its text (only a same-named module in the new folder changes what it resolves to). Dot-counted forms (`..`, `...`) DO break when a file moves to a different depth - wrong dot count = silent resolution failure = imported names become `<Unknown>` → cascading type errors.

**Server modules should prefer the no-dot form, and a `..` that climbs out of a package is a bug waiting to happen.** `import from ..shared.github { fetch }` resolves fine under `jac run` but fails `jac test <file>` with `attempted relative import beyond top-level package`, because the test runner roots the package at the target file's own directory. `import from shared.github { fetch }` works in both. Client modules can use the no-dot form as well; the compiler turns it into the relative path the bundler needs.

## Compile-time values (comptime)

```jac
comptime import from jaclang.comptime { members }

enum Kind { A, B }

comptime KINDS: int = len(members(Kind));   # evaluated by the compiler, folded to 2
comptime assert KINDS == 2, "two kinds";     # fails the build, not the run

def repeat(comptime n: int, msg: str) -> str {
    out = "";
    comptime for _ in range(n) { out += msg; }   # unrolled per call site value
    return out;
}
```

`comptime` is a reserved word. A comptime site needs a literal-derived value (E0033 otherwise); comptime code is pure (E0108 on I/O, raise, or runaway work). See `jac-comptime`.

## Also available (Python semantics, brace bodies)

Generators (`yield` / `yield from`), decorators (`@deco` above `def`), walrus `(n := len(items))`, context managers (`with open(f) as fh { ... }`), C-style loops `for i = 0 while i < 10 with i += 1 { }`, null-safe access `user?.profile?.name`, `cfg?["key"]` (returns `None` instead of raising - even for missing keys/out-of-range indices), and the default idiom `name = user?.name or "Anonymous";`.

## Pitfalls

- **Reserved keywords cannot be used as variable or parameter names** - declaration words (`node`, `edge`, `walker`, `obj`, `def`, `impl`), OSP / control words (`visit`, `disengage`, `report`, `spawn`, `flow`, `wait`, `skip`, `del`), module words (`include`), and `with`, `can`, `has`. (`entry` and `exit` are reserved too - `with entry`, `can ... with Type entry`/`exit` - so name a parameter `rec`/`item`, or escape it: `` `entry ``.) Escape with a single **leading** backtick: `` `visit `` (no closing backtick; `` `visit` `` is a lexer error).
- **Python reserved words can't name `has` fields or parameters - even backtick-escaped.** `` has `class: str; `` fails `jac check` with **E0067**: the generated Python uses the name as a real identifier, so escaping can't help. Pick a non-reserved name (`kind`, `cls`). Jac-only keywords that aren't Python keywords (`visit`, `node`, ...) escape fine everywhere.
- **`` `any `` vs `any`:** bare `any` is the gradual *type*; backticked `` `any(...) `` calls the builtin truthiness *function*.
- `import from X { Y };` fails with E0030. **Brace imports take NO trailing semicolon.** Plain module form `import X;` does.
- **There is no `pass` statement** (`E0010`). For an intentionally empty block write empty braces: `{}`.
- **Tuple unpacking in `for` needs parens.** `for (k, v) in d.items() { ... }` works; the Python spelling `for k, v in d.items()` is a parse error. Same in comprehensions.
- **Unused names warn (`W2003`).** Prefix intentionally-unused names with `_`, or for unread exception bindings drop the clause: `except ValueError { ... }`, not `except ValueError as e`. A value bound only to *validate* still counts as unused - discard with `_ = int(s);`. This is the #1 reason otherwise-correct parsing/validation code fails `jac check`.
- **Booleans are `True`/`False`, null is `None` - capitalized.** Lowercase `false` parses as an undefined name, so `return false;` fails with the *misleading* `E1002: Cannot return <Unknown>, expected bool`.
- **Docstrings go immediately before a declaration, never inside its body** (`W0060`, often + `E0002`). A string statement anywhere in a body does nothing and also gets `W0060`; write a note as a `#` comment.
- **Lambdas have ONE form: `lambda (params) { body }`.** Params always parenthesized and annotated - zero-arg `lambda { onSign(); }`, single param `lambda (v: str) { gbName = v; }` (in client code also `lambda (e: ChangeEvent) { ... }`), multi-param `lambda (exports: any, fps: int) { ... }` - with an optional return type: `lambda (x: int) -> int { return x * x; }`. A body that is exactly one expression statement IS the implicit return (`lambda (x: int) { x + 1; }` returns `x + 1`); multi-statement bodies need an explicit `return ...;` or a semicolon-less tail expression (`lambda (x: int) { y = x + 1; y * 10 }` returns `y * 10`), otherwise the lambda returns `None` (fine for event handlers). Multi-statement lambdas work in every expression position - decorator args, default params, `has` defaults, callbacks (`sorted(xs, key=lambda { ... })`), compound-statement conditions (`if (lambda { ... })(x) { ... }`, `while`), and method/function bodies - not only assignment RHS. A param annotation may be omitted only where the type is inferable from context; otherwise it's E1119. The Python colon forms (`lambda x: x`, `lambda x: int : x + 1`) and any paren-less form that carries a parameter (`lambda x { ... }`, `lambda v: str { ... }`) are parse errors - only a zero-parameter lambda may drop the parens (`lambda { ... }`).
- Ternary is **Python-style**: `A if cond else B`. NOT `cond ? A : B` - parse error.
- Boolean operators are **`and`/`or`/`not`** - C-style `&&`/`||` do not exist (parse error).
- **Python stdlib needs explicit import - Jac auto-imports nothing.** `datetime.now()` without `import from datetime { datetime }` = runtime `NameError`.
- **Client calls to server functions are `async` - always `await` them.** `items = fetch_items()` assigns a `Promise`, not the data.
- **`import:py` does not exist** - LLMs hallucinate it; use `import json;` / `import from datetime { datetime }`.
- **Enums use Jac form, NOT Python `class X(Enum)`.** Write `enum Color { RED, GREEN }`. When members must BE `int`/`str` instances (JSON, wire formats), use typed-base `enum HttpStatus: int { OK = 200 }` (desugars to `IntEnum`) or `enum Tag: str { OPEN = "open" }` (`StrEnum`) - then **do NOT add `.value`**, members already are the base type.
- Concatenating a string with an Exception fails - wrap with `str(e)`.

## See also

`jac-types` (type system, `as` casts, `any` boundaries) · `jac-has-fields` (fields) · `jac-impl-files` (file layout) · `jac-codespaces` (inferred client/server/native placement) · `jac-python-interop` (PyPI, local `.py` modules, calling Jac from Python) · `jac-concurrency` (`flow`/`wait`, async)

Deep dives bundled with the CLI: `jac guide reference/language/syntax-cheatsheet` (complete syntax reference), `jac guide reference` (lists the full language/CLI/config reference set).
</skill>

<skill name="jac-has-fields">
`has` declares typed fields on every Jac archetype (`obj`, `node`, `edge`, `walker` - only the keyword changes). Every field needs a type; defaults are optional. **All non-default fields must be declared before any defaulted field.** No `__init__` - the constructor is auto-generated from the `has` declarations; build instances with kwargs.

```jac
obj User {
    has name: str;                      # required - REQUIRED fields come first
    has age: int = 0;                   # defaulted fields come AFTER all required ones
    has tags: list[str] = [];           # typed list
    has manager: User | None = None;    # optional reference
    has a: int = 1, b: str = "x";       # multi-field form: one `has`, comma-separated
    static has population: int = 0;     # class-level, shared across instances
}

with entry {
    alice = User(name="alice");
    bob   = User(name="bob", age=30);
    alice.tags.append("admin");
    User.population += 2;               # static: access via the class
    print(alice.name, bob.age, User.population);
}
```

## Computed fields: `postinit`

The sanctioned pattern for a field whose value derives from other fields. The `postinit` modifier excludes it from the constructor; `def postinit` runs after the auto-generated init and must assign it:

```jac
obj Rectangle {
    has width: float,
        height: float;
    has area: float postinit;

    def postinit {
        self.area = self.width * self.height;
    }
}

with entry {
    print(Rectangle(width=3.0, height=2.0).area);   # 6.0 - computed, not passed
}
```

(The `postinit` line currently draws a spurious W1051 warning; `jac check` still passes.)

## Properties: `has x: T { getter; setter; }`

A `has` with an accessor block is a **property** - it never allocates storage. Declare backing storage as a separate `_`-prefixed field:

```jac
obj Account {
    has _balance: float = 0.0,
        balance: float {
            getter -> float { return self._balance; }
            setter(value: float) {
                if value < 0.0 { raise ValueError("negative"); }
                self._balance = value;
            }
        }
}
```

- Omit the `setter` → read-only; assignment fails at check time with **E1005**.
- `has x: T = value { ... }` (default + accessor block) is rejected: **E0080**. A `has` is a field OR a property, never both.
- An empty accessor block is **E0081**.
- Accessor bodies can be impl-separated: `impl Account.balance.getter -> float { ... }` - see `jac-impl-files`.

## Pitfalls

- **Non-default fields MUST come before default fields.** `has a: int = 0; has b: str;` fails with E2004 - the #1 has-ordering bug.
- **Parent defaults force child defaults.** If any inherited field has a default, every field in the subclass needs one too (dataclass constraint). `obj Animal { has name: str = "x"; }` + `obj Dog(Animal) { has breed: str; }` **passes `jac check` but crashes at runtime**: `TypeError: non-default argument 'breed' follows default argument`. Give `breed` a default.
- **All attributes must be `has`-declared.** `p.height = 175` on an object with no `has height` is the dynamic-attribute anti-pattern - it may run today but breaks portability (server/client/native) and will be rejected by future compilers. Declare every field upfront.
- **Python reserved words can't name fields, even backtick-escaped** - `` has `class: str; `` fails `jac check` with E0067 (the generated Python needs the name as a real identifier). Pick a non-reserved name (`kind`, `cls`). Jac-only keywords that aren't Python keywords (`` `visit ``, `` `node ``) escape fine. See `jac-core-cheatsheet`.
- Access tags on members are *encapsulation*: `has:pub` anywhere, `has:protect` the declaring class **and its subclasses**, `has:priv` the declaring class only (`has:priv secret: str = "";`). This differs from top-level `def`/`glob`, where the same tags mean module/project visibility.
- `has name;` without a type is a parse error. Field access is attribute-style: `user.name`, NOT `user["name"]`.
- For optional references use `T | None` and guard `is None` - full type rules in `jac-types`.
- On **walkers**, `has` fields are also the spawn parameters (`root spawn W(field=...)`) - a required field with no default makes every spawn pass it (E1050 trap) - see `jac-walker-patterns`.

## See also

`jac-types` (annotations, unions, optionals) · `jac-impl-files` (property accessor impls) · `jac-node-edge-patterns` (fields on nodes/edges)
</skill>

<skill name="jac-types">
Jac is statically typed at **annotation boundaries** and inferred inside function bodies. Every `def` parameter and every `has` field needs an explicit type; a `def` that returns a value needs an explicit return type (a `def` with no `return` infers `None` - don't write `-> None`, it warns W3037). Local variables get their type from the right-hand side. Types are unified across client and server code.

```jac
obj User {
    has name: str;                       # required - must be passed at construction
    has age: int = 0;                    # typed primitive with default
    has rows: list[dict[str, int]] = []; # nested generic container
    has manager: User | None = None;     # self-referencing optional
}


def greet(u: User) -> str {
    if u.manager is None {               # None-narrowing: guard before deref
        return "Hi " + u.name + ", no manager";
    }
    return "Hi " + u.name + ", manager is " + u.manager.name;
}


def describe(x: int | str) -> str {     # union + isinstance narrowing
    if isinstance(x, int) {
        return "number: " + str(x);
    }
    return "text: " + x;                 # narrowed to str
}


with entry {
    alice = User(name="alice", age=30);
    print(greet(User(name="bob", manager=alice)));
    print(describe(42), describe("hi"));
}
```

## The `as` cast - THE escape hatch

`value as Type` re-types a value for the checker. It is **unchecked and type-erased** - a runtime no-op, like `typing.cast`. Use it when you know more than the checker, most often to land an `any` value (walker reports, JSON, untyped Python returns) into a concrete type:

```
result = root spawn load_feed();
tweets: list[TweetView] = result.reports[0] as list[TweetView];

nums = raw as list[int];           # cast then iterate as ints
c = (a + b) as float;              # binds tighter than nothing: `a + b as T` = `(a + b) as T`, but parenthesize for clarity
```

Casts chain left-associatively (`x as A as B`). Inside `with ... as f` / `except ... as e` headers, a cast must be parenthesized - `as` means aliasing there. A wrong cast surfaces only later (type error or runtime failure) - don't use it to silence diagnostics blindly.

## `any` at boundaries - the strict rule and its three fixes

An `any` value cannot silently flow into a declared non-`any` destination (annotated assignment, `has` initializer, typed param, typed return) - that's E1001/E1002. The check recurses into containers (`list[any]` → `list[Task]` rejected). **Permissive destinations** (no error): inferred locals (`raw = py_call();` - `raw` becomes `any`), explicit `any` annotations (`raw: any = ...;` - draws a W1037 nudge but passes), `object` params, and TypeVar params - so `print(x)` just works.

The 3-step playbook for an untyped boundary (PyPI call, `json.loads`, walker report):

1. **Type the source** - add a return annotation, a `.pyi` stub next to the Python file, install a third-party lib's stub package (`jac install --pypi types-requests` - only stdlib stubs ship in the binary, so third-party `types-*` are PEP 561-resolved from `.jac/venv`), or a typed `has reports: list[T] = [];` on the walker. Best: downstream code stays clean.
2. **Accept-and-narrow** - take it into an inferred/`any` local, then `isinstance`-narrow before flowing into typed destinations.
3. **Cast at the use site** - `value as Type` when you know the runtime shape (see above).

## Ambient typing names - no import needed

`Callable`, `Protocol`, `TypeVar`, `Generic`, `Literal`, `ClassVar`, `Annotated`, `Iterable`, `Iterator`, `Mapping`, `Sequence`, `Awaitable`, `Coroutine` (and Async/Mutable variants) resolve in annotations with **no import**. Runtime values (`cast`, `overload`, `TYPE_CHECKING`, `get_type_hints`) are NOT ambient - import those explicitly. Don't-write table:

| Don't write | Use instead |
|---|---|
| `Any` | the `any` keyword |
| `Optional[X]` | `X \| None` |
| `Union[X, Y]` | `X \| Y` |
| `List[X]`, `Dict[K, V]`, `Tuple[...]`, `Set[X]` | lowercase built-ins `list[X]`, `dict[K, V]`, ... |

## `import type` - the circular-import breaker

`import type from billing { Invoice }` registers `Invoice` for annotations only - it compiles to a `typing.TYPE_CHECKING`-guarded Python import and to nothing at all in the client bundle, so it never runs at module load. That breaks circular imports between modules whose types reference each other.

Every import binding carries a kind and the checker enforces it, asking whether the backend that lowers *this* module leaves a runtime binding for the imported name. A TypeScript `interface` or `type` alias in a `.d.ts` (npm or sibling declaration file) has no runtime export in any codespace, so a plain `import from` of one is always `E1131`; give it its own `import type` statement beside the value imports (`import from mermaid { default as mermaid }` + `import type from mermaid { Mermaid }`). A jac `type` alias is `E1131` **only in client code**: on the server it lowers to a real runtime binding (`type UserId := int;` becomes `UserId = int`, which is what makes `UserId(raw)` a brand constructor), so a plain import of an alias from a server module is correct - do not "fix" it. A `declare class`, a `declare enum`, and every jac archetype have a runtime binding on both backends, so a plain import of those stays correct.

Going the other way, an `import type` binding is legal only in type position - annotations, `has` field types, return types, generic arguments, `as` casts, `type` alias right-hand sides. Constructing it (`Invoice(...)`), `isinstance`-checking it, reading an attribute off it, decorating with it or inheriting from it is `E1132`, on the server as much as in the client (the `TYPE_CHECKING` guard means the name is not there at run time); those need a regular `import`. **Caveat that is not diagnosed:** an archetype `has` field type still has to exist at runtime on the Python lane, because archetypes are dataclass-derived and resolve annotations through `typing.get_type_hints`. Keep those names on a regular `import`.

## Type aliases, named constructors, `Self`

```jac
type UserId = int;                              # type alias
type Handler = Callable[[int], int];            # alias over ambient names

obj Counter {
    has label: str = "";

    static def named(label: str) -> Counter {   # named constructor: static def + concrete class name
        return Counter(label=label);
    }

    def bump(n: int) -> Counter {               # fluent builder: return the CONCRETE name
        print(self.label, n);
        return self;
    }
}
```

**`Self` caveat (verified):** `-> Self` parses and runs, but the current checker resolves it to Unknown - chaining `Counter.named("c").bump(1).bump(2)` then accessing fields fails E1032. For a clean `jac check`, return the concrete archetype name. (Recursive *aliases* like `type Json = ... | list[Json]` similarly draw W1051 - keep aliases non-recursive.)

## Generics - declared type params work, with two traps

`obj Result[T, E = Exception] { has value: T | None = None, error: E | None = None; }` and `def first[T](items: list[T]) -> T` compile, check, and run. Traps (verified):

- **Type-param defaults don't apply at subscripted construction**: `Result(value=42)` and `Result[int, ValueError](value=42)` work, but `Result[int](value=42)` - leaving `E` to its default - passes `jac check` and raises `TypeError` at runtime. When in doubt, construct without the subscript.
- **The checker treats `T` opaquely**: `first([1,2]) + 1` fails E1010 (no operator on `T`) - recover the concrete type with a cast: `n = first(nums) as int;`.

## Fixed-width numbers - `i8`..`u64`, `f32`, `f64`

Real types with one contract on every lane (server, native, client). `int` and `float` are members of the same lattice, not exceptions: `int` is the signed 64-bit machine integer and behaves exactly as `i64`, `float` is binary64 and behaves exactly as `f64` -- so `u64 -> int` needs a cast for the same reason `u64 -> i64` does. Widening is implicit only when value-preserving (`i8 -> i16 -> i32 -> i64 -> int`, `u8 -> u16 -> u32 -> u64 -> int`, `u8 -> i16`, `i8..u16 -> f32`, `i8..u32 -> f64`, `f32 -> f64 -> float`, `bool -> int-kind`, `int-kind -> float`); everything else is the checked cast `T(x)` (raises `OverflowError` out of range) or the modular `T.wrap(x)`. An in-range literal adopts the sized operand (`w: i32 = 1; w = w + 1` is fine); arithmetic traps on overflow; `wrapping_add/sub/mul/neg/shl` never trap; `T.MIN`/`T.MAX` are the bounds.

| Code | Meaning | Fix |
|---|---|---|
| **E1126** | int literal outside the target's range (`x: u8 = 300`, `u8(-1)`) | pick a wider type, or spell the modular result: `u8.wrap(300)` |
| **E1127** | implicit conversion that is not value-preserving (`int -> i32`, `i64 -> i8`, `u8 -> i8`, `f64 -> f32`, `i64 -> f32`) | cast at the boundary: `i32(n)`, or widen the destination; FFI call sites need the cast too |
| **E1128** | operands with no common fixed-width type (`u8 + i8`, `u64 < i64`, `i32 == u32`, `i64 + f32`) | cast one operand explicitly so the width and sign of the operation is chosen: `i64(x) + y` |
| **E1129** | unary minus on an unsigned operand | negate in a signed type (`-i64(x)`) or use `wrapping_neg(x)` |
| **E1130** | float literal past the target's range (`f32 = 1e60`, `f64 = 1e400`) | it would arrive as `inf`; widen the type or write a value it can hold |

`T op int` yields `int` (so `w: i32 = w + n` with `n: int` is E1127); `/` yields `float`; shifts keep the left operand's type with the count range-checked at run time.

The width is a compile-time fact, not a runtime wrapper: a sized value is a plain `int`/`float` on the server lane, a JS number (or `BigInt` at 64 bits) on the client, and its own machine width natively. `type(x)` reports `int` or `float` and `isinstance(x, i8)` is not available -- read the width off the annotation. The only cost is the range check on the operations that can overflow (`+ - * // ** << >>`, unary minus, `abs`, `T(x)`); bitwise ops, comparisons, `f64` arithmetic and implicit widening are plain machine operations. On the wire, both lanes encode a 64-bit sized value as a JSON number when it fits in 2^53 and as a JSON string otherwise, and both decoders accept either form.

## Pitfalls

- **Do NOT fall back to `any` to silence a type error.** It defers the error to the next typed boundary: `len(any)` → E1053, `any + any` → E1055, assigning/returning into a concrete type → E1001/E1002. Fix the actual type (typed field, `T | None` + `is None` guard, or `as` cast at the boundary).
- **Every `def` parameter needs a type** (E0052); a value-returning `def` needs a return type (E1003); `has name;` without a type is a parse error.
- **Don't annotate `-> None`** on a no-return `def` - W3037. Write `def save(x: int) { ... }`.
- `list`, `dict`, `set` (and ambient `Iterable` etc.) without type args are an error (E1036) - add element types. For genuinely heterogeneous values say so explicitly, e.g. `dict[str, any]`.
- Use **`T | None`**, not `Optional[T]`. Always check `is None` before dereferencing or using in an operator (`x + 1` on `int | None` is **E1160**, `x.attr` is **E1099**); `==` / `is None` against `None` are fine unguarded.
- **Lowercase `any` is the gradual type** - Jac-native, no import. `import from typing { Any }` triggers W1104; bare `Any` warns W2001. Note: even legitimate explicit `any` annotations draw W1037 ("disables type checking here") - a nudge, not a failure.
- **Event-handler params take the event type, not `any`** (`e: ChangeEvent`, `e: MouseEvent`) - see `jac-cl-components`.
- **E1030** (`Type T has no attribute X`) - e.g. `.map()` on a list; use comprehensions.
- **E1032** (`Type is Unknown, cannot access attribute`) - inference failed; add an explicit annotation, or check for an unresolved import / `Self` return.
- **E1001** (`Cannot assign X to T`) - RHS type mismatch; widen the declared type, narrow the value, or `as`-cast.
- **Non-default fields MUST come before defaulted ones** (E2004) - and parent defaults force child defaults; see `jac-has-fields`.

## See also

`jac-has-fields` (field rules) · `jac-core-cheatsheet` (`import type` syntax, reserved words) · `jac-python-interop` (typing the Python boundary) · `jac-walker-patterns` (typed reports) · `jac-comptime` (`comptime` parameters, archetype value params, compile-time reflection)
</skill>

<skill name="jac-node-edge-patterns">
Nodes represent graph entities, either transient or persistent; edges are connections (plain or typed `edge` archetypes with `has` fields). Connect with arrow operators; read with list-comprehension references.

```jac
node Person {
    has name: str;
    has age: int = 0;
    has verified: bool = False;
}

edge Follows: Person --> Person {                  # typed endpoints: source --> target
    has since: int = 2024;
}

with entry {
    alice = Person(name="alice", age=34);
    bob   = Person(name="bob", age=19);
    carol = Person(name="carol", age=42);

    root ++> alice;                                    # untyped connection
    alice +>:Follows(since=2020):+> bob;               # typed connection with has fields
    alice +>:Follows(since=2023):+> carol;

    all_out     = [alice -->];                         # every outgoing node
    via_follows = [alice ->:Follows:->];               # typed edge -> inferred list[Person]
    old_links   = [alice ->:Follows:since < 2022:->];  # edge-attribute predicate
    adults      = [alice -->[?:Person, age > 30]];     # node type + field predicate (nested)
    named_bob   = [alice -->[?name == "bob"]];         # node-field predicate

    print([n.name for n in via_follows]);              # ['bob', 'carol']

    [alice -->[?:Person]](=verified=True);             # assign comprehension: bulk update
}
```

## Reading and updating the graph

- Direction variants: `[n -->]` outgoing, `[n <--]` incoming, `[n <-->]` either direction. Typed: `[n ->:E:->]` and `[n <-:E:<-]`. **There is no typed bidirectional form** - `[n <->:E:<->]` is a parse error; combine the two directed reads instead.
- **Filters nest inside the reference** - the idiomatic form puts `[?...]` right after the arrow it filters: `[root-->[?:Profile]]`, with a field predicate `[root-->[?:Day, date == today]]`, after a typed edge `[me<-:Follow:<-[?:Profile]]`. Chaining outside the brackets - `[root-->][?:Profile]` - is equivalent (same nodes, same type narrowing), but nesting also composes per hop in multi-hop reads.
- Multi-hop chains in one reference: `[a ->:Friend:-> ->:Friend:->]` = friends-of-friends; filter each hop by nesting: `[r-->[?:Profile]-->[?:Tweet]]` = the tweets under r's profiles. **Every hop takes its own edge predicate AND node filter**, directions may reverse mid-chain, and predicates AND together: `[me ->:Follows:since > 2020:-> [?:Person, age >= 18] ->:Follows:->]` (adult post-2020 follows' follows), `[me <-:Follows:<- ->:Posted:->]` (my followers' posts), `[->:Follows:since >= 2019, since <= 2022:->]` (range on one hop). The anchor may also be a *list* of nodes: `[friends ->:Follows:->]`.
- **Reference semantics: deduplicated, ordered, eager.** One reference returns each destination once (parallel edges and diamond paths collapse); results come back in edge-creation order unless an ordering term asks otherwise (see below); and the reference is evaluated where it appears - nodes attached after the line are not in its result. A traversal read *on the spot* (`len([a-->])`, `if [a-->]`) answers from the query without materialising the neighbourhood, which changes the cost, not the result.
- **Order and bound inside the reference, not after it.** An ordering term is a bare field name (ascending) or its negation (descending), written in the same comma list as the predicates, in the position that says which side it reads: the hop slot names the edge, the filter bracket names the node. Ordering terms come after every predicate on that hop, and only the final hop of a chain may carry one.

```
[chan ->:Posted:-sent:-> [?:Msg]]           # by the carrying edge's field, descending
[chan ->:Posted:-> [?:Msg, -at]]            # by the node's field, descending
[chan ->:Posted:-> [?:Msg, at > 3, -at]]    # filter, then order
[chan ->:Posted:-> [?:Msg, -at]][:50]       # ordering + bound resolve in one query
```

  Ordering by an *edge* field has no other spelling: the reference returns nodes, so no key over the result can name the edge that carried them. `sorted(<reference>, key=lambda (m: Msg) { -m.at; })` is equivalent for a node field and is folded into the same query, so existing sorts keep working and get faster; a key that computes something (`-(m.at + m.boost)`) cannot fold and sorts in object space.

- **Keyset pagination needs a composite key.** Ordering on a timestamp alone drops or repeats rows when two share it, so page on a tuple: `[chan ->:Posted:-> [?:Msg, (at, seq) < (cur.at, cur.seq)]]`. Left of the operator is field names, right is ordinary scope; both sides must be tuples of the same arity.
- **Edge types are values, but the hop's type slot takes a bare name only.** `t = Coin; visit [->:t:->];` works (dynamic dispatch via a dict of edge types); inline expressions like `[->:table[ev]:->]` are a parse error - assign to a variable first.
- `[edge n -->]` returns the *edge objects* instead of destination nodes - the way to read edge `has` fields, not just a deletion idiom: `[e.since for e in [edge alice ->:Follows:->]]`. Edge references are **not** deduplicated by endpoint: two parallel edges to the same node are two edges, so `len([edge n -->])` and `len([n -->])` legitimately differ.
- Assign comprehensions bulk-update fields without a loop: `people(=verified=True)`; chainable after filters `[root -->[?:Person]](=done=True)`; multiple assignments `items(=status="done", count=0)`.
- Visualize: `print(printgraph(root));` - `printgraph` *returns* a Graphviz DOT string (it does not print by itself).

## Pitfalls

- Use `node` / `edge` for graph-persistent archetypes. Use `obj` for plain in-memory data that doesn't live on the graph.
- **`++>` mirrors its right-hand side.** `new = here ++> Todo(text=t);` makes `new` the Todo node (a single-node connect returns the node, not a list); `new.text` works directly. Connecting to a **list** (`here ++> [a, b]`) returns a list. The old `new[0]` unwrap is gone - drop it.
- `<++>` creates edges in BOTH directions - easy to double-count traversals. `<++` is just `++>` written from the other end (same single edge).
- Typed edge creation uses `+>:E(args):+>` - `+` on BOTH sides of the colons. The colon-assign form `+>:E:field=val:+>` also works: fields `E` requires (no default) are passed to its constructor, and every other named field is set on the built edge afterwards (so after `postinit`, unlike `E(field=val)`).
- **Edge-field predicates need the edge type named.** The untyped-predicate form `[a ->::attr > 0:->]` parses but is duck-typed: it evaluates `attr` on EVERY out-edge, so a generic `++>` edge (or any edge type lacking the field) raises `'GenericEdge' object has no attribute ...` at run time. Write `[a ->:E:attr > 0:->]` - the type narrows before the predicate runs.
- Edge-type filter uses **single** arrows: `[src ->:E:->]`. The double-arrow form `[src -->:E:-->]` is a parse error.
- **Edge abilities fire only when the itinerary includes the edge itself.** A `can x with SomeWalker entry` inside an `edge` is a silent no-op under plain node visits (`visit [-->]` crosses edges without waking them) - but it DOES fire on `visit [edge -->]` or when spawning directly on an edge object, and the walker then continues to the edge's target node automatically (verified: toll edge decrements `visitor.budget` via `visit [edge -->]`, stays silent via `visit [-->]`). To put behavior on a relationship, visit the edges; to merely read edge data, `[edge ...]` in a node ability is enough.
- **Every edge declares its endpoints; a bare `edge E {}` is `E2086`.** The endpoint clause is what tells the type checker which node types the edge links, so `[src ->:E:->]` can infer one. Widening is still available but has to be written down -- `edge E: any --> any {}` keeps the old gradual behaviour exactly -- and over such an edge the traversal returns `Unknown`-typed nodes: direct attribute access only *warns* (W1051) and `jac check` still passes, but passing such a node to a typed function parameter fails `E1053`, and the untyped access is a latent bug. Two fixes, prefer the first:
  - **Declare endpoint types on the edge** - `edge E: Src --> Tgt {}` - so *every* `[src ->:E:->]` infers `Tgt` (and `[src <-:E:<-]` infers `Src`) with no per-read filter. A subtype edge inherits its base's endpoints, so it needs no clause of its own; the clause is edge-only (`E2027` otherwise). Connecting or traversing against the declaration is `E1136`/`E1137`, and a merely-more-general operand warns (`W2081`/`W2082`). This is the durable fix and it also makes the field read compile on the native backend.
  - **Nest `[?:NodeType]`** at the read site to narrow further (or for an intentionally-untyped edge). Chaining `[...][?:NodeType]` narrows identically.

```
# WIDENED edge - conn is Unknown; conn.username warns W1051, and `show(conn)` fails E1053
edge Connected: any --> any {}
for conn in [p ->:Connected:->] { print(conn.username); }

# FIX 1 (durable) - declare endpoints; every traversal over Connected now infers UserProfile
edge Connected: UserProfile --> UserProfile {}
for conn in [p ->:Connected:->] { print(conn.username); }

# FIX 2 - nest [?:NodeType] at the read site to narrow further
for conn in [p ->:Connected:->[?:UserProfile]] { print(conn.username); }
```

- **Deleting edges:** the `del -->` disconnect operator is **untyped-only**, and `a del-->:E: b;` is a parse error. For a typed edge, `del` the `[edge ...]` query directly: `del` on any expression that is not a name, an attribute, or a subscript destroys exactly the graph objects the expression yields.

```
# Untyped disconnect
a del --> b;

# Typed deletion - del the edge query itself
del [edge a ->:E:-> b];

# Delete a node - cascades to ALL its edges (in and out).
# Capture jid(n) BEFORE the del if you need to report what was removed.
gone = jid(node_var);
del node_var;

# del on a container entry destroys the node it holds, then removes the entry.
del index["alice"];
# Rebind to drop a reference without destroying the node.
index["alice"] = None;
```

- `[root -->]` reads nodes connected from the current root; it cannot find an unconnected node merely because the node exists. Attach nodes where your query or traversal starts. A transient node can also be used directly as a query source or walker spawn location; root attachment is not required for in-memory graph work.
- **Invalid anchors after a change:** check the reference, selected app/store, and schema migration state. Follow `jac-debugging` and `jac-sv-persistence`; do not infer that an anchor error requires deleting project data.
- Per-user vs shared data on a server: the commons graph hangs off `root.shared` - see `jac-sv-multi-user`.

Related guides: `jac-walker-patterns` (traversal), `jac-testing` (per-test root isolation), `jac-debugging` (NodeAnchor/stale-cache triage).
</skill>

<skill name="jac-walker-patterns">
A walker is a mobile procedure that enters nodes and runs type-matched entry points. Walker state lives on the walker via `has`; traversal is driven by `visit`; results come back via `report`. Entry points can live on **both** sides - the walker reacts to nodes it enters, and nodes can react to arriving walkers.

```jac
node Item {
    has name: str;

    can greet with Finder entry {
        # node side: self = this node, visitor = the arriving walker
        print(f"{self.name} greeted by {visitor.target}");
    }
}

walker Finder {
    has target: str;
    has matches: list[str] = [];
    has reports: list[list[str]] = [];   # typed report channel - the `= []` is required

    can on_root with Root entry {
        visit [-->];
    }

    can on_item with Item entry {
        # walker side: self = walker, here = current node
        if here.name == self.target {
            self.matches.append(here.name);   # accumulate - do NOT report per match
        }
        visit [-->];
    }

    can finish with Root exit {
        report self.matches;                  # ONE report, after traversal completes
    }
}

with entry {
    root ++> Item(name="foo");
    root ++> Item(name="bar");

    result = root spawn Finder(target="foo");
    print(result.reports[0] if result.reports else []);   # ['foo']
}
```

## Reports and spawn results

- **Type the report channel: `has reports: list[T] = [];`** - then `report X` (write side) and `result.reports[i]` (read side) both check against `T`. **Omitting the `= []` default makes `reports` a required spawn parameter** - every `root spawn W()` fails with E1050. A single `report some_list;` arrives as `list[list[T]]` (one outer slot per `report` call).
- **Accumulate, then report once from an exit ability** (as in the example). Per-match reporting scatters N tiny reports - a documented anti-pattern. Exit abilities are deferred and run LIFO (post-order: deepest node's exit fires first), so `with Root exit` runs after the whole traversal - and bottom-up aggregation falls out for free.
- **Report typed nodes/objs, not hand-built dicts.** `report here;` serializes with field metadata; API and client callers receive hydrated typed instances (`task.title`, not `task["title"]`).
- **`report` also prints each value to stdout** - the answer to "why is my output doubled?".
- **Nested spawns: the inner walker's own `.reports` stays empty** - its reported values flow into the *outer* response stream instead. Pass results back via `has` attributes on the inner walker and read them after `root spawn inner;`.
- Safe access when reports may be empty: `result.reports[0] if result.reports else None`.

## Traversal control

- `skip;` ends the *current ability only* (like an early return) - the walker continues with its queue. `disengage;` halts the whole walker immediately - queued visits are discarded. Use `disengage` for search-style early exits.
- `visit ... else { ... }` - the else body runs only when the visit enqueued **nothing**. Its main use is **get-or-create**: try to walk into a node, create it on miss, and visit the fresh one - found or created, the same downstream ability runs. `visit fresh` works directly on the connect result (`++>` returns the connected node):

```jac
node Day {
    has date: str;
}

walker log_visit {
    can run with Root entry {
        today = "2026-06-12";
        visit [here-->[?:Day, date == today]] else {
            fresh = here ++> Day(date=today);
            visit fresh;            # visit accepts the connect-result list
        }
    }

    can record with Day entry {
        print("on " + here.date);   # found OR just created - same code path
    }
}
```

Re-running is idempotent: the second run's `visit` finds the existing `Day`, so the `else` never fires (verified: two runs, one `Day` total).

- Default queueing appends, so traversal is breadth-first. `visit :0: [-->];` inserts at the queue front - depth-first.
- **`visit` snapshots its reference eagerly.** The edge reference is evaluated at the `visit` line; nodes you attach later in the same ability are NOT in that queue. This is a feature: `visit [-->];` then create replacement children, and a `del here` cleanup ability retires only the OLD ones - the fresh nodes, attached after the snapshot, survive (the day_planner regenerate-list pattern). It is also a trap: attach-then-visit needs the `visit` AFTER the connect.
- **One reference dedups; separate visits don't.** A single multi-hop reference returns each destination once (diamond `[--> -->]` = one arrival), but two nodes each running `visit [-->]` toward a shared child enqueue it twice (verified: diamond with per-node visits arrives twice at the bottom). On graphs with multiple in-paths, guard: `if here.seen { skip; } here.seen = True;` or a `set` of `jid`s on the walker.
- **To run edge abilities, visit the edges.** `visit [edge -->];` fires each edge's `can ... with W entry` and then continues to the target node automatically; plain `visit [-->]` crosses edges without waking them (see `jac-node-edge-patterns` for the edge side).
- Typed context blocks dispatch on the runtime node type inside one ability: `->Dog{ print(here.name); }`. Union entries match several node types: `can checkup with Dog | Cat entry { ... }`.
- Walkers inherit: `walker Sub(Base)` reuses the base's `has` fields and abilities (`override can log with Root entry { ... }` replaces a base ability for the same node type). The high-leverage form is the **lookup-base pattern**: a base walker resolves the target node once (jid string -> `jobj` -> type guard -> `visit`), and each action walker subclasses it with a single entry ability - littleX shares 3 lookup bases across 10 action walkers this way:

```jac
node Tweet {
    has content: str;
    has likes: list[str] = [];
}

walker find_tweet {
    has target_id: str = "";

    can locate with Root entry {
        target = jobj(self.target_id);
        if isinstance(target, Tweet) {
            visit [target];
        }
    }
}

walker like_tweet(find_tweet) {       # inherits target_id + locate
    can like with Tweet entry {
        here.likes.append("alice");
        report here.likes;
        disengage;
    }
}
```

`delete_tweet`, `add_comment`, ... are each one more subclass with one ability - the jid resolution and `isinstance` guard live in one place.

## Pitfalls

- **A plain `walker` is private.** It can be spawned in-process (`root spawn W()`) and scheduled, but it is not an endpoint; `walker:protect` (authenticated) or `walker:pub` (anonymous) is what a client or another app can reach.
- **A walker that never `visit`s should be a function** (`def:protect` / `def:pub` for an endpoint, plain `def` for a helper). If the whole walker is one `can run with Root entry { ... report X; }`, that's RPC in walker costume: convert it - parameters replace the `has` fields, a typed `return` replaces `report`, callers drop the `result.reports[0]` unwrap, and `root` binds the same in both shapes. Walkers earn their keep by walking. Shape rule and trade-offs: `jac-sv-endpoints`.
- `Root` in type annotations, bare `root` as a value. The call form `root()` was removed - it is a hard error (E0049). Always write `root`, `root ++> node`, `[root -->]`.
- **`visit` is a statement, not a method.** `visit [-->]` queues the *nodes* reachable over outgoing edges (`[edge -->]` is the form that yields edge objects); `visit (node_expr)` queues one specific node. Variants: `[<--]` incoming, `[->:EdgeType:->]` typed - single arrows; `[-->:EdgeType:]` is a parse error. Do NOT write `self.visit(...)` - a walker has no `visit` attribute (fails E1030).
- Use `report X;` to append to the spawn result's `.reports`. A bare `return;` ends the current ability; returning a value from an ability produces `W2014` and does not replace reporting. A walker's ordinary helper `def` can return a value. Use `disengage;` to stop the whole traversal.
- Every entry needs a `with ... entry` clause - bare `can foo { ... }` (no `with`) is invalid (E0034).
- **A walker's generic `with entry` is NOT a per-node catch-all.** It fires only at the spawn location, never on later visits (verified: spawn at root, visit children - only root runs it). For catch-all behavior, give your nodes a shared base archetype and write `with BaseNode entry`, or use a union entry. The *node* side is the opposite: `can x with entry` declared in a **node** fires for **every** walker that visits it.
- Entry points are **`can`**, NOT `def`. Plain helper methods can still be `def`, but bodies that fire on node arrival must be `can`.
- **Keyword pairs depend on which side you're writing.** Inside a *walker* entry (`can ... with NodeType entry` in a walker): `self` = the walker, `here` = the current node. Inside a *node* entry (`can ... with WalkerType entry` in a node): `self` = the node, `visitor` = the arriving walker. Mixing them is the #1 walker bug.
- **The literal keyword `node` is not a type.** `can foo with node entry { ... }` fails `jac check` with E2018 - name a declared node archetype (or `Root`, or a shared base archetype). A node with no matching entry is simply passed through.
- **The node you spawn on - and every node you then visit - runs its matching entry, *including the origin*.** `some_node spawn W()` fires `W`'s `with <Type> entry` on `some_node` itself before any `visit`. This causes a classic **off-by-one** when counting or collecting. Fix: spawn on `root` and `visit [-->]` to reach the children you actually mean, or guard the origin inside the entry.

Related guides: `jac-node-edge-patterns` (graph shape, filtering, deletion), `jac-testing` (per-test root isolation), `jac-debugging` (stale-cache and NodeAnchor triage), `jac-concurrency` (async walkers), `jac-sv-endpoints` (walkers as API endpoints).

Deep dive bundled with the CLI: `jac guide reference/language/osp` (full Object-Spatial semantics).
</skill>

<skill name="jac-codespaces">
**Placement is inferred - there is no syntax for it.** Jac compiles one language to three codespaces: server (Python - the default), client (JavaScript/JSX), and native (LLVM). A whole-program placement solver reads the evidence in your code and places every top-level element. The old `sv`/`cl`/`na` markers (blocks, statement prefixes, and the `.sv.jac` / `.cl.jac` / `.na.jac` suffixes) were removed - marker code is a syntax error and suffixed files fail loudly; run `jac fix placement` to migrate old code (see Migration below). Overrides live in `jac.toml` under `[placement.pins]`, not in the source. Project kind constrains the solver before it runs: a kind whose codespace roster has no server (`js-package`) compiles every module client by construction, so a `pub` element can never silently land on a server that cannot exist.

## The evidence rules

1. **Client is structural.** JSX, browser globals, and string-path or `@jac` npm imports (`import from "react" { ... }`) are client evidence; a declaration carrying any of them is seeded client.
2. **Server is anchored by server-only facts.** Python imports (`import os;`, `import from datetime { datetime }`), `root` access (the persistent graph), and typed context blocks anchor their module server. `node`/`edge`/`walker` archetypes alone do not: a module that builds and walks its own graph without `root` can still go native. Unreferenced pure code defaults to server too. A client-placed use of a symbol from a bare Python import is **E5084** ("no client-side presence"): the import cannot join the client bundle, so npm packages must use the quoted string form (`import from "react" { useRef }`).
3. **Native is seeded by extern C declarations** - an import whose braces declare C-ABI functions is an FFI surface only the native backend can satisfy; it and its users go native. Importing a native module is also native evidence for the importer's crossing, not a relocation (see below).
4. **Placement propagates through references, across modules.** Helpers, `glob`s, and imports that client code uses join the client bundle when their whole closure can move - including helpers imported from other modules (cross-module pulls happen before codegen, so `jac check` sees what `jac build` sees). Requirement-free code reached from both sides is **dual-emitted** into each. A reference whose closure cannot move **bridges** instead: exposed (`:pub` / `:protect`) calls over RPC, archetypes as wire types, native calls over the interop edge.
5. **Whole anchor-free modules prefer native.** Under `[placement] default = "native"` (the default), the placement solver compiles a module whole-module native when its import closure has no native blockers (Python imports, `pub` endpoints, JSX, `root`/persistence access, async or event abilities, ...); a module that prefers native but cannot lower demotes back to the server with a note. `pub` anchors a *standalone* module server (endpoint semantics), but a module pulled in as a native dependency may still use `pub` freely as its C-ABI export marker.

A complete markerless full-stack module - every placement is inferred:

```jac
import from datetime { datetime }               # python import -> server anchor
import from "canvas-confetti" { confetti }      # string-path npm import -> client-only

obj Note {                                      # referenced by BOTH sides -> auto-shared
    has text: str = "";
    has stamp: str = "";
}

def:pub save_note(text: str) -> Note {          # def:pub in a server-anchored module -> endpoint
    return Note(text=text, stamp=str(datetime.now()));
}

glob MAX_LEN: int = 280;                        # referenced by client code -> joins client bundle

def remaining(text: str) -> int {               # referenced only by client code -> client
    return MAX_LEN - len(text);
}

def:pub app() -> JsxElement {                   # JSX -> client
    has text: str = "";
    has notes: list[Note] = [];

    async def handle_save -> None {
        n = await save_note(text);              # client -> def:pub call = auto-RPC bridge
        notes = [n] + notes;
        confetti();
    }

    <main>
        <input value={text} onChange={lambda (e: ChangeEvent) { text = e.target.value; }} />
        <span>{remaining(text)} left</span>
        <button onClick={handle_save}>Save</button>
        {for n in notes { <p key={n.stamp}>{n.text}</p> }}
    </main>
}
```

## What inference never relocates

Reference propagation pulls helpers - it does NOT turn server API surface into client code:

- **Exposed functions and walkers (`:pub` or `:protect`) in a server-anchored module stay server endpoints.** A client reference never inlines them into the bundle; the call compiles to the auto-RPC bridge (`await save_note(...)`, `result = root spawn add_task(title=t);` - see `jac-fullstack-patterns`). The access tag on the declaration is the cross-space contract: `:pub` bridges anonymously, `:protect` bridges with the caller's token, plain and `:priv` never bridge (E5082 from client code, E5106 from another app). (A `def:pub` whose own body carries JSX is client by the structural rule - that is how markerless `def:pub app` and components work. And in a module with NO server anchor at all, a pure `def:pub` can be pulled client wholesale - there is no server side to bridge to.)
- **`node`/`edge`/`walker` archetypes never relocate** - they are the persistence/OSP surface and a server anchor for their module. Referenced from client code they are auto-shared: the bundle gets a wire-codec class (`__from_wire`/`__to_wire`, `_jac_id`) while the archetype itself stays server. ⚠ **Receiving and reading such a value works; constructing one client-side does not.** `has progress: JobProgress = JobProgress();` in a client component compiles clean and throws `JobProgress is not defined` at mount. Hold shared types as `T | None = None` on the client and let the server construct them.
- **Plain `obj` archetypes referenced from both sides are auto-shared** the same way - typed instances cross the wire hydrated, no duplicate declaration needed. An `obj` referenced *only* by client code relocates wholesale into the bundle instead (real class, methods and all).

## `[placement.pins]` - the override that always wins

When inference is wrong for reasons dataflow cannot see - the helper wraps a secret, the computation must not run in the browser - pin the element in `jac.toml`. Keys are fnmatch patterns over `module` or `module.element` dotted paths; values are `"server"`, `"client"`, or `"native"`:

```toml
[placement.pins]
"app.API_KEY"   = "server"    # one glob stays out of the JS bundle
"app.summarize" = "server"    # client calls bridge over RPC instead
"kernels.*"     = "server"    # every element of the kernels module
helpers         = "client"    # module-level pin: the whole module is client
```

The corresponding source is plain Jac - nothing in it says where it runs:

```jac
import os;

glob API_KEY: str = os.getenv("API_KEY") or "";   # pinned server in jac.toml

def summarize(text: str) -> str {   # pinned server; client callers bridge over RPC
    return text[:80];
}
```

Pins feed the solver exactly like the old markers did: a pinned element is immovable, and everything else re-solves around it. Pins decide only *where* code runs; *who may call it* is decided by the declaration's access tag alone, so a module-level `"server"` pin does not change which imports bridge. Pins are part of the program: changing them invalidates the compilation cache and shows up in `--placements` evidence as `pinned 'server' ([placement.pins])`.

## App boundaries are a config fact, not an import form

Declaring that a module runs as its own service happens ONLY in `jac.toml`, as an **app**:

```toml
[apps.math]                          # service entry
kind = "service"
entry-point = "core.math"

[apps.orders]                        # service entry
kind = "service"
entry-point = "orders.main"
route = "/api/orders"                # default would be /api/orders anyway
```

`AppContextPass` stamps app facts during compilation. Helpers inherit the
selected app context; another declared entry establishes a boundary. Public
functions and walkers reached through a service entry lower to awaited bridge
calls. `E2039` diagnoses access outside that public surface. `jac create --app
<name> --kind service` writes an explicit entry declaration. See
`jac-sv-microservices`.

## Native inference - extern C declarations are the seed

An import whose braces contain C-ABI function **declarations** is an FFI surface only the native backend can satisfy, so it seeds native placement - and the declarations that use those extern names (plus the helpers/`glob`s/`obj`s they reference) follow through the same reference propagation:

```jac
import from raylib { def InitWindow(w: i32, h: i32, title: str) -> None; }   # extern decls -> native seed

def open_window() -> None {        # uses InitWindow -> native
    InitWindow(800, 600, "hi");
}
```

- **Consuming a native module is NOT a signal.** `import from mymod { fast_fn }` where `mymod` is native code stays a server-side import - that is the server-to-native ctypes interop crossing, not a reason to relocate the importer. From client code the same import takes the wasm edge only when the target is decidedly native - pinned `"native"`, already native-compiled, or carrying a real native anchor (ownership annotations, clib extern decls, native imports); a plain `pub` module with no anchor reads as a server endpoint and bridges over RPC instead. On the wasm edge the target compiles to `/static/<stem>.wasm` and binds lazy async wasm stubs (see `jac-native-wasm`).
- **`test` blocks are never pulled native.** `jac test` runs them on the server, where they reach the native code through the generated interop stubs - native-placed modules included.
- **Referenced by both sides -> stays server.** Client and native inference run independently in one file; a declaration referenced by BOTH sides is placed server, where each side can bridge to it (auto-RPC for the client, py-interop for native).
- **Pure code in a server-anchored module stays server without a pin.** Compatibility is not intent: with no FFI seed, going native inside a mixed module is an explicit choice - a `[placement.pins]` entry mapping to `"native"`, or `jac build --native` / `jac build --as native` at the project level. Whole anchor-free modules are different: they compile native by the rule-5 verdict. See `jac-native`.

## Rules

- **Markerless always.** Write plain `.jac` and let JSX/npm imports, python imports/archetypes, and extern C declarations decide. There is no placement syntax to reach for.
- **Client code must carry the structural signal.** A component infers client because it contains JSX or an npm import (directly or through what it references); a pure helper with neither stays server until client code references it, then it is pulled (or dual-emitted) into the bundle - across module boundaries too.
- **`def:pub` + JSX body = client component; `def:pub` / `def:protect` in a server-anchored module = server endpoint**, RPC-bridged when the client calls it. A plain `def` there is a private helper.
- **Pin in `jac.toml`** when client code references something that must stay server-side (secrets, server-only deps, trust boundaries): `[placement.pins] "mod.name" = "server"`.
- **`.jac` is an implementation-variant suffix, not a placement tool** (native has no per-file spelling at all; it is inferred, pinned, or forced). Use variants for per-space implementations of one interface; use inference and pins to place ordinary code.
- **Review with evidence.** `--placements` shows every decision and the chain behind it.

## See also

- `jac-fullstack-patterns` - entry wiring, RPC call styles, endpoint registration
- `jac-cl-organization` - file layout for multi-component client apps
- `jac-sv-microservices` - service apps: the app boundary between server modules, the bridge, the outbox
- `jac-native` - the native codespace
- `jac-project-kinds` - which codespaces each project kind combines
</skill>

<skill name="jac-fullstack-patterns">
A fullstack Jac app has three layers: `main.jac` (entry), server modules (plain `.jac` files - server is the default placement), and client components (plain `.jac` with JSX infers client). Both halves of a feature live in the same folder - see `jac-cl-organization`. Codespace placement is **inferred** (see `jac-codespaces`): JSX and string-path npm imports mark a declaration client, references pull helpers/`glob`s/imports into the bundle, and `def:pub` endpoints in server-anchored modules stay server. `main.jac` mixes both sides naturally - server imports and endpoints first, client section below, no wrapper syntax exists or is needed:

```jac
import from recipes.store {
    ApiResponse, RecipePayload,
    save_profile, list_recipes,
}

import ".styles.global.css";                    # string-path import -> client
import from .recipes.RecipesShell { RecipesShell }   # pulled client: app() renders it

def:pub app() -> JsxElement {                   # JSX -> inferred client
    <RecipesShell />
}
```

That no-argument `app()` is the single-page / manual-routing shape. With file-based routing (a `pages/` directory) `app` must instead take `children` and render it - `def:pub app(children: any) -> JsxElement { return children as JsxElement; }` - or every route is silently dropped. See `jac-cl-routing`.

## Two call styles: function RPC vs walker spawn

The client reaches the server two ways:

| | `def:pub` function RPC | walker spawn |
|---|---|---|
| call form | `await save_profile(name, email)` or `await doc_tree(version=v)` | `result = root spawn add_task(title=t);` |
| argument rule | positional AND kwargs both work - resolved against the server signature | **KWARGS only** - they map to the walker's `has` fields |
| return value | the function's return value (typed, hydrated) | a result object: read `result.reports` |

**Function RPC:** the compiled stub resolves arguments against the *server's* declared parameter names - positional args map by position, kwargs by name, and the JSON body is keyed by the server's names regardless of the caller's local variable names (verified in the emitted JS: `get_moves(game_id, r, c)` wires `r`/`c` onto `row`/`col` by position). Passing the same parameter both ways is a compile error (E5080).

**Pick the shape by whether the endpoint walks: no `visit`, no walker.** A single-`Root entry` walker that just `report`s is better written as a `def:pub` function - typed return instead of `reports[0]`, real parameters instead of `has` fields, identical `root` binding. The full rule lives in `jac-sv-endpoints`.

**Walker spawn** (the docs' primary backend pattern): kwargs fill the walker's `has` fields; everything the walker `report`s lands in `result.reports` (a list - first report is `result.reports[0]`). Both styles are async on the client - inside an async context the spawn awaits implicitly:

```
async def handle_add() {
    result = root spawn add_task(title=title);      # kwargs -> `has title: str;`
    if result.reports and len(result.reports) > 0 {  # len(), NOT .reports.length (E1030)
        tasks = tasks + [result.reports[0]];
    }
}
```

## Typed objects cross the boundary

Return `node`/`obj` instances (or `report` them from walkers) directly - no manual dicts. The compiler generates wire stubs so the client receives **hydrated typed instances**: `def:pub get_tasks -> list[Task] { return [root-->][?:Task]; }` gives the client real `Task` objects with typed attribute access. Works for `obj`, `node`, `enum`, `list[T]`, nested objects, and in both directions (typed args serialize back). Use `jid(task)` for stable list keys and identity checks - graph identity survives the wire.

## Rules

- **Endpoints register from their declarations, not from the entry import.** Every `def:pub` / `def:protect` (and `walker:pub` / `walker:protect`) in a module the app compiles is served at `/function/<name>` (walkers at `/walker/<name>`), whether or not `main.jac` imports it. The entry import is still how server code *uses* an endpoint in-process; it is no longer how the endpoint comes to exist. **404/405 on RPC = the declaration is plain (private) or belongs to another app.**
- **One import form everywhere: plain `import from <feature>.X { ... }`.** In `main.jac` (server side) it is an in-process import that registers the endpoint at `/function/<name>` (walkers at `/walker/<name>`). In a client module the same import of a server-placed endpoint compiles to the async JS RPC stub instead - the compiler knows the target's placement (`jac-codespaces`). Within a feature use the sibling form - `import from .store { list_recipes }` - which is the whole point of keeping both halves together.
- **Always `await` client-side calls to server functions.** RPC stubs are `async` - `items = fetch_items()` assigns a `Promise` → silent runtime crash. `items = await fetch_items()`.
- **A separate provider is an app, not an import form.** Giving a module its own `[apps.<name>] kind = "service"` table makes every other app's imports of its walkers / `def:pub` functions typed-async bridge stubs (`await` them - `E1042` otherwise) and lets it run as its own process (`--fleet`, deploy) or colocated (`jac run`, the default); session cookies don't cross, so an anonymous chain reaching a `def:protect` gets `401 Unauthorized`. The cross-app surface is every exposed declaration, `:pub` or `:protect` (see `jac-sv-microservices`).
- **Import obj/node TYPES alongside functions** in both places - missing types mean a server `NameError` at runtime or lost typed attribute access on the client (`has posts: list[Post] = [];` needs `Post` imported).
- **Reader responses are cached for 60s.** The client runtime auto-classifies endpoints: **readers** (no side effects) get an LRU response cache (60s TTL, deduped concurrent calls); calling any **writer** invalidates all cached reads; login/logout clears the cache. This is why a read can look "stale" after out-of-band changes (another tab, server-side mutation) - it's the cache, not your code.
- **Write-then-refetch is the canonical mutation handler:** call the writer, then re-spawn/re-call every reader whose data it changed and assign the fresh reports into state (post a tweet, then reload feed + profile + trending). The writer call already invalidated the read cache, so the refetches hit the server.
- **Contract drift is a `jac check` away.** After editing a server endpoint's signature or types, run `jac check` across the project: a W1101 `Cannot import name` / W1051 at the stale client import or spawn line is the cross-boundary drift signal, at the exact stale line (a conventional tsc+mypy stack sees nothing across that seam). Debugging workflow: `jac-debugging`.
- **The served app's client is at `/`.** `jac run <app>` serves that app's `app` page (or `index`/`main`/`home`/`root`) at `/`; a project with no client page keeps `/` as the JSON API index. Sibling client apps in the workspace with a built bundle (`jac build --all` -> `dist/<app>/`) are mounted at `/cl/<app>/`. The server's SPA catch-all serves the app HTML for clean URLs (BrowserRouter), excluding the server's own prefixes (`cl/`, `walker/`, `function/`, `user/`, `static/`, `healthz`). With jac-scale, `/admin` and every `/admin/*` path (the admin portal and ops APIs) and `/jobs`, `/jobs/{id}` also answer before any client page with the same path, so don't put client pages there. `[scale.admin] enabled = false` turns off the bootstrap admin user and every `/admin/*` endpoint (portal, ops, workloads, logs, traces, telemetry, metrics), so under `jac run` those paths reach your client pages; the multi-service gateway still serves the admin UI at `/admin/`, and `/jobs` stays either way.
- **Public and static files.** The server answers `/<file>` at the site root for common asset types (images, fonts, audio, video, `.ico`, `.css`, `.js`, `.json`) plus `.pdf`, `.txt` and `.xml`, looking in the client build, the assets folder (`assets/` next to the client app, or `[client.assets] dir`), `dist/`, `public/` and `src/`. So `public/logo.png` is served at `/logo.png` and `public/robots.txt` at `/robots.txt`. `/static/<file>` looks in the client build, `dist/` and the assets folder, but not `public/`. `jac build` does not copy `public/` into `dist/`. This is the Python server's behaviour: under `jac run --dev` the browser port is Vite's, which neither serves `public/` nor proxies root files, so there `/logo.png` returns the app page and `/favicon.ico` a 404. They work on the API port and under plain `jac run`.
- **Client entry is `def:pub app`** - lowercase `app`. Not `App()`, `ClientApp()`. Runtime mounts the literal name. Don't wrap it in `with entry { }`. The export is always required; its signature depends on the routing system - `app()` for manual/single-page, `app(children)` rendering `children` for file-based (`jac-cl-routing`).
- **There is no wrapper syntax for the client section.** Inference places JSX-bearing declarations, string-path imports, and the helpers they pull client (see `jac-codespaces`); when inference must be overridden (a helper that has to stay server-side), pin it in `jac.toml` via `[placement.pins]`, not in the source.
- **Global vs scoped CSS:** import app-wide CSS once in `main.jac`'s client section (`import ".styles.global.css";` for the Tailwind import and custom CSS variables). For component-specific classes, add a same-basename `Comp.style.css` beside the component `.jac` - it auto-scopes and needs no import. No `*` reset in Tailwind projects (breaks Preflight spacing). See `jac-cl-styling`.
- **Start with `jac run --dev main.jac`** (`jac serve` is not a command - it hard-errors). HMR covers server code too: saving a `.jac` file reloads the server modules in place (`[HMR] Reloaded: <file>` in the log). The reload re-imports the app's modules, so module-level code and `glob` initialisers run again, and the next request re-registers the endpoints, so new or renamed `def:pub` functions and walkers appear without a restart. Restart after editing `jac.toml`, which is not watched. Kill stale `jac run` processes before starting another: without `-p`, a new server moves to the next free port when the default one is held (with `-p N` it exits instead), and a tab still open on the old port keeps talking to the old server. `pkill -f "jac run"` then restart.
- **QA the running app with `jac browse`** (bundled headless-browser driver, no extra deps): `jac browse open localhost:8000` → `jac browse snapshot` (accessibility tree with `@e1`-style refs) → `jac browse click @e5` / `fill '#email' val` → `jac browse screenshot` → `jac browse close`. Use it to verify rendered UI and flows end-to-end, not just that the server starts. A session's profile (cookies, `localStorage`, the `jac_token`) survives `close`, so run signed-out or first-visit checks under a fresh `-s <name>`.
- **Build failures print `E7xxx` diagnostics at a Jac location** (E7001 no such export, E7002 unresolved import, E7004 Vite rejected a module, E7005 the build produced no loadable module), rendered like `jac check` output; set `JAC_DEBUG=1` (or `[client] debug = true`) for raw Vite output. Compiled JS for inspection: `.jac/client/compiled/`.

## See also

- `jac-codespaces` - the inference rules, `[placement.pins]` overrides, placement tooling
- `jac-scaffold` - project layout, `jac.toml`, scaffolders
- `jac-sv-endpoints` - writing `def:pub` / `def:protect` endpoints and walker endpoints
- `jac-sv-streaming` - SSE streaming endpoints: raw-fetch consumption and their registration rule
- `jac-cl-components` - writing client components + the RPC caller form
- `jac-cl-js-interop` - browser APIs, WebSockets, debugging compiled output
</skill>

<skill name="jac-sv-endpoints">
A Jac server exposes two endpoint shapes. **Functions** (`def:pub` / `def:protect`) are the natural fit for full-stack RPC - the jac client calls them like local functions and the return type is the wire format. **Walkers** (`walker:pub`) are the docs' primary pattern for pure API services consumed over raw REST: `has` fields are the request body, `report` values are the response. Both live in `main.jac` or any plain `.jac` server module (server is the default placement). Streaming endpoints (`-> Generator`, SSE): `jac-sv-streaming`.

**Choose the shape by whether the endpoint walks: no `visit`, no walker.** A `walker:pub` whose only ability is one `can run with Root entry { ... report X; }` is a function in walker costume, and every caller pays the costume tax: `result.reports[0]` unwrapping instead of a typed return value, request params disguised as `has` fields, `report` bypassing return-type checking. Write it as a `def:pub` with a typed return instead - `root` binds identically (both shapes run in the caller's request context, so `root` / `root.shared` graph code moves over unchanged; verified against the serve runtime). Status probes, single-node CRUD, list queries, kick-off-a-job calls are all functions. Reserve `walker:pub` for endpoints that actually traverse: spawn, `visit` along edges, accumulate, report once.

Auth/visibility is per-declaration (canonical semantics in `jac-sv-auth`):

- **`def:pub` / `walker:pub`** - no auth required. Anonymous callers run on the shared guest graph (`root.shared`); a caller who *does* send a valid token runs on their own root.
- **`def:protect` / `walker:protect`** - JWT required; runs on the caller's own isolated root.
- **Plain `def` / `def:priv` (and plain `walker` / `walker:priv`)** - private: not an endpoint at all. Helpers stay helpers with no naming convention, and a plain walker is only ever spawned in-process. `jac fix access` rewrites code that relied on plain meaning authenticated.

## Function endpoints (RPC style)

Return types auto-serialize: node archetypes, primitives, `list[T]`, `dict`, `T | None`.

```jac
node Item {
    has title: str;
    has done: bool = False;
}

def:pub list_items() -> list[Item] {
    return [root -->][?:Item];
}

def:pub add_item(title: str) -> Item {
    return root ++> Item(title=title);
}

def:pub toggle_item(id: str) -> Item | None {
    for i in [root -->][?:Item] {
        if jid(i) == id {
            i.done = not i.done;
            return i;
        }
    }
    return None;
}
```

The find-by-`jid` loop (and why Python `id()` silently breaks) lives in `jac-sv-persistence` - same pattern for update/delete.

## Walker endpoints (REST style)

```jac
node Item {
    has title: str;
}

walker:pub add_task {
    has title: str;                       # request body field

    can create with Root entry {
        task = (root ++> Item(title=self.title)) as Item;   # ++> returns the connected node
        report {"id": jid(task), "title": task.title};   # response payload
    }
}
```

```bash
jac run --no-client api.jac         # API only, no frontend bundling (NOT --no_client)
curl -X POST http://localhost:8000/walker/add_task \
  -H "Content-Type: application/json" -d '{"title": "Write docs"}'
```

(The example is kept minimal to show the wire shape - by the shape rule above, an endpoint this simple belongs in a `def:pub`; a walker pays off once the body traverses.)

For typed report accumulation (`has reports: list[T] = [];`, exit-collector pattern), load `jac-walker-patterns` - it owns that pattern.

## REST surface

- `POST /walker/<name>` - spawn a walker; body maps onto `has` fields.
- `POST /function/<name>` - call a function; body maps onto parameters.
- `GET /docs` (Swagger), `/redoc`, `/openapi.json` - auto-generated; disable in prod with `[serve] docs_enabled = false`.
- `GET /graph` - live graph visualizer. `GET /healthz` (+ `/healthz/ready`, `/healthz/live`) - health probes.

Every response is wrapped in a standard envelope:

```json
{"ok": true, "type": "response",
 "data": {"result": <return value or executed walker>, "reports": [<report values>]},
 "error": null, "meta": {"extra": {"http_status": 200}}}
```

Errors flip `ok` to `false` and fill `error: {code, message}` (e.g. `UNAUTHORIZED` + `http_status: 401`). Returned archetypes carry `_jac_type` / `_jac_id` / `_jac_archetype` keys - wire bookkeeping that lets the jac client rehydrate real typed instances; raw REST consumers should read fields and ignore them. A walker in `result` carries its `has` fields only; the values it reported live in `data.reports` and are not repeated inside it.

## @restspec - custom methods and paths

Default is `POST` at the auto path. `restspec` and `APIProtocol` are ambient builtins; `HTTPMethod` needs an import:

```jac
import from http { HTTPMethod }

@restspec(method=HTTPMethod.GET, path="/users/{user_id}/orders")
walker:pub get_user_orders {
    has user_id: str;          # path parameter (matches {user_id})
    has status: str = "all";   # query parameter (GET)

    can fetch with Root entry { report {"user": self.user_id, "status": self.status}; }
}
```

Parameters are classified: **path** (name matches `{...}` in path) → **file** (`UploadFile` type) → **query** (GET) → **body** (other methods). `@restspec` works on `def :pub` functions too. `protocol=APIProtocol.WEBHOOK` / `WEBSOCKET` variants: see `jac-sv-deploy`.

## Choosing the status and reading the request

A walker or function can read the request it is serving and choose its HTTP status. Both come from one import:

```jac
import from http { HTTPMethod }
import from jaclang.server.exchange { current_request, respond }

@restspec(method=HTTPMethod.GET, path="/api/orders/{order_id}")
walker:protect get_order {
    has order_id: str;

    can fetch with Root entry {
        request = current_request();
        if request is None or request.header("x-workspace") != "main" {
            respond(status=403);
            report {"error": "Forbidden"};
        } else {
            report {"id": self.order_id, "path": request.path};
        }
    }
}
```

- `current_request()` returns a read-only view with `method`, `path`, `query`, `query_string`, `headers`, `header(name)`, `origin`, `link(path)` and `body`. It is `None` outside a request (a scheduled walker, `jac run`), so check it.
- `body` is the raw bytes the client sent, exactly as received, so a provider's signature can be checked over them (below). A `multipart/form-data` upload is not kept as bytes: its `body` is empty and its parts arrive as `UploadFile` parameters.
- `Authorization`, `Cookie` and `Proxy-Authorization` are not in the view; identity reaches the program through the framework, not through headers.
- `respond(status=..., headers=...)` records the answer's status (200 to 599) and extra headers; the report envelope stays the body and its `ok` follows the status. The server owns `Content-Type`, `Content-Length`, `Transfer-Encoding` and `Connection`. Outside a request it returns `False`.
- A refusal chosen with `respond` and then raised keeps that status and rolls the writes back; a crash after choosing a 2xx is still a 500.
- `respond` does not apply in webhook walkers or streaming responses yet.

Without `respond`, every finished walker answers 200, so a refusal reported as `{"error": ...}` reaches the client as a success.

A webhook from a provider that signs its own way (Shopify's base64 `X-Shopify-Hmac-Sha256`, a per-store secret) is verified in the endpoint over `body`:

```jac
import base64;
import hashlib;
import hmac;
import from http { HTTPMethod }
import from jaclang.server.exchange { current_request, respond }

glob SHOP_SECRETS: dict[str, str] = {};

@restspec(method=HTTPMethod.POST, path="/hooks/shopify/orders", envelope=False)
def:pub shopify_orders_hook -> str {
    request = current_request();
    if request is None {
        return "no request";
    }
    secret = SHOP_SECRETS.get(request.header("x-shopify-shop-domain") or "", "");
    expected = base64.b64encode(
        hmac.new(secret.encode(), request.body, hashlib.sha256).digest()
    ).decode();
    provided = request.header("x-shopify-hmac-sha256") or "";
    if not secret or not hmac.compare_digest(provided.encode(), expected.encode()) {
        respond(status=401);
        return "unverified";
    }
    return "ok";
}
```

## File uploads

```jac
import from jaclang.server.serving.datatypes { UploadFile }

glob storage: any = store();   # ambient builtin; local disk by default

walker:pub upload_doc {
    has file: UploadFile;      # classified as a multipart file param

    can save with Root entry {
        storage.upload(self.file.file, f"docs/{self.file.filename}");
        report {"ok": True};
    }
}
```

`UploadFile` buffers the whole body in memory; the server rejects request bodies over 100 MB (413). Keep uploads well under that, or stream large payloads through object storage directly.

S3 backends and `get_url` presigning: `jac-sv-deploy`.

## Pitfalls

- Mark an endpoint `async def:pub` when its body uses `await` (external API calls, LLM endpoints), so the result is awaited rather than handed back as an unresolved coroutine.
- Give every endpoint an explicit return type - **the return type IS the wire format**. Use typed objs/nodes for domain data (the client gets dot access: `items[0].title`); an ad-hoc `dict` is fine for a one-off payload (`{"liked": True, "likes": ...}`).
- **JSON-shaped `dict` returns: name the value type.** A bare `-> dict` is an error (E1036). Where a heterogeneous dict is genuinely the contract, write `-> dict[str, any]`; that draws W1037 (explicit any disables checking), which is the intended trade and is informational.
- **`_jac_id` is volatile** - the runtime assigns a fresh one to the walker instance and to every freshly-constructed report obj on every response (persistent node jids are stable). Strip it before hashing, caching, or diffing responses.
- Mixed visibility in one module is normal design: an anonymous `walker:pub` (public directory, trending) sits next to authenticated `walker:protect` walkers and private helpers.
- Walker spawns take **keyword** arguments mapped to `has` fields (`{"title": ...}` in the body); function calls take the declared parameters. Don't pass nodes by reference across the wire - pass `jid(node)` strings.
- **404/405 on an endpoint = it is not exposed.** Registration comes from the declaration: every `:pub` / `:protect` function or walker in a module the app compiles is served, whether or not the entry imports it by name. A 404 means the declaration is plain (private), or the module is owned by another app (bridge to it instead).
- `jac run` needs a `jac.toml` in the cwd (`Error: No jac.toml found`); boolean flags are hyphenated: `--no-client`, not `--no_client`.
- **Invalid anchors after a change:** check the reference, selected app/store, and schema migration state. Follow `jac-debugging` and `jac-sv-persistence`; do not infer that an anchor error requires deleting project data.

Deep dives bundled with the CLI: `jac guide reference/persistence` (full persistence + HTTP surface), `jac guide reference/diagnostics` (every E/W code).
</skill>

<skill name="jac-sv-persistence">
Use nodes and edges as the application data model. In a persistence-enabled context, attachment to persistent graph state promotes transient nodes into storage. Endpoint transactions manage successful writes; scripts and background work must follow the persistence lifecycle described by the runtime. Disconnecting an edge does not delete a previously persisted node: use explicit deletion when intended.

```jac
node User { has name: str; }

node Post {
    has title: str;
    has published: bool = False;
}

edge Wrote: User --> Post { has at: str = ""; }

# CREATE - typed edge from user to the new post
def:pub write_post(user_id: str, title: str) -> Post | None {
    for u in [root -->][?:User] {
        if jid(u) == user_id {
            post = Post(title=title);
            u +>:Wrote(at="2026-04-21"):+> post;
            return post;
        }
    }
    return None;
}

# READ - posts written by a specific user (multi-hop through Wrote edges)
def:pub posts_by(user_id: str) -> list[Post] {
    for u in [root -->][?:User] {
        if jid(u) == user_id {
            return [u ->:Wrote:->][?:Post];   # [?:Post] recovers the node type
        }
    }
    return [];
}

# UPDATE - resolve a known jid with jobj() and mutate in place.
# Identity lookup does not replace access checks; a grant need not add a root edge.
def:pub publish(post_id: str) -> Post | None {
    target = jobj(post_id);
    if isinstance(target, Post) {
        target.published = True;
        return target;
    }
    return None;
}
```

## Query patterns

```
[root -->][?:Post]                         # all posts
[root -->][?:Post][?published]             # bool field - no `== True` (W2075)
[root -->][?:Post][?author == "alice"]     # filter by any has-field (brackets, not parens - W0061)
len([root -->][?:Post])                    # aggregate - no count() form
todo = root ++> Todo(title=t);             # untyped edge; returns the connected node
user +>:Wrote(at="..."):+> existing_post;  # attach an existing node
```

**Ask the store, not the process.** A predicate, an ordering term and a bound inside the reference all compile into one SQL statement, so the query answers the question instead of the neighbourhood being loaded and filtered in Python:

```
[u ->:Wrote:-> [?:Post, published, -at]][:20]   # WHERE + ORDER BY + LIMIT, one query
len([u ->:Wrote:-> [?:Post]])                   # a COUNT; deserializes nothing
if [u ->:Wrote:-> [?:Post, published]] { ... }  # stops at the first row
```

The cost only lands in the query when the traversal is read on the spot. Bind it to a name first and it materialises there, because a reference holds the graph as of the line it was written on.

**Promote the fields you filter and order by.** Field predicates and orderings read a jsonb path, which is a scan unless the field has an index. Declare them and the compiler names the promoted column instead:

```toml
[database]
indexes = { Post = ["at", "published"], Msg = ["at", "seq"] }
```

It is the top-level `[database]` table, not `[scale.database]` (which holds the deploy's connection settings): under `[scale.database]` the key is reported as unknown and ignored.

Without this a `[?:Post, -at]` still returns the right rows -- correctness never depends on the declaration -- it just sorts the whole set to do it.

**Owning content as a group.** A minted `Root()` is created unowned - grant
yourself `WRITE` on it in the same function that mints it, or nothing can ever
reach it. Then create content under it with `save(obj, owner=...)`, and one
grant on that root covers all of it:

```jac
node Item { has label: str; }

import from jaclang { JacRuntime as Jac }
import from uuid { UUID }

def make_org_item(member_root_id: UUID) -> Item {
    org = Root();
    Jac.save(org);
    Jac.allow_root(org, UUID(jid(root)), AccessLevel.WRITE);   # jac:ignore[E1053]

    item = Item(label="x");
    Jac.save(item, owner=UUID(jid(org)));   # owned by the org, not by the caller
    Jac.allow_root(org, member_root_id, AccessLevel.READ);   # jac:ignore[E1053]
    return item;
}
```

`save(obj, owner=r)` requires `WRITE` on `r` (`PermissionError` otherwise) and
raises `ValueError` when `r` is not an existing root or the object is already
saved under another owner; it never silently falls back to the caller.
`Jac.owner_of(obj)` reads which root owns an anchor.

Why own it by the org rather than by its creator: the owning root always has
`WRITE`, checked before any grant or `__jac_access__` hook. A record a member
created under their own root stays writable by them after they leave the org.
A record owned by the org root follows the grants on that root, so
`Jac.disallow_root(org, member_id)` ends the member's access to all of it at
once.

**Sharing: name a group, not every grantee.** `allow_root(obj, root_id)` writes one entry per grantee into the object's own permission map, so sharing with an audience of N costs N entries on that object -- re-serialised on every write to it. `allow_group(obj, group_id, level)` is one entry, and membership is an edge:

```
node Team { has name: str; }
edge MemberOf: Node --> Team {}

user +>:MemberOf():+> team;                  # joining costs one edge
allow_group(doc, jid(team), AccessLevel.READ);   # sharing costs one entry
```

Both forms compose -- an existing per-root grant still applies, and a group grant only raises the level. The permission test compiles into the query for the standard model (owner, granted-to-all, granted-to-you, granted-to-your-group, granted on the owning root), so a gated read costs the rows you may see rather than every candidate. An archetype that overrides `__jac_access__` decides access with arbitrary Jac, which has no SQL form: those keep the object-space filter, correctly but at full cost.

Edge-type filter / creation / deletion syntax, and the ordering-term rules: see `jac-node-edge-patterns`.

## View models: report views, not raw nodes

Give each node a `to_view()` returning an `obj` view model with `id=jid(self)` plus viewer-relative computed fields. Inside a node method running under a served request, `root` is the **calling user's** root - so `is_mine` computes per caller. Endpoints report the views (sorted with a typed lambda), never raw nodes:

```jac
node User { has name: str; }

obj PostView {
    has id: str, title: str, created_at: str, is_mine: bool;
}

node Post {
    has title: str = "", author: str = "", created_at: str = "";

    def to_view -> PostView {
        mine = [root-->[?:User]];    # `root` here = whoever is calling
        return PostView(
            id=jid(self), title=self.title, created_at=self.created_at,
            is_mine=(len(mine) > 0 and self.author == mine[0].name)
        );
    }
}

def:pub feed() -> list[PostView] {
    posts = [p.to_view() for p in [root-->[?:Post]]];
    posts.sort(key=lambda (p: PostView) { p.created_at; }, reverse=True);
    return posts;
}
```

## Schema changes survive

Persisted data lives in the project's Postgres database - an embedded server provisioned automatically, or an external one via `JAC_DB_URL` (env) / `[scale.database] url`. Same model either way. Edits to archetypes **never delete data**:

- **Added field with a default** → old rows load, field takes the default. **Type change** → coerced (str↔int/float/bool, ISO str→datetime, value→Enum, ...); failed coercion keeps the raw value and logs.
- **Removed field** → the stored value moves to the **attic** (`__jac_attic__` sub-document riding with the row), recoverable, never dropped.
- **Unloadable rows** (renamed class with no alias, corrupt data) → moved to a quarantine sidecar, never deleted. Inspect/rescue with `jac db`.

**Renames need declaring** - otherwise a field rename looks like remove+add (old values land in the attic, new field gets the default) and a class rename quarantines every row:

```jac
@archetype_alias("__main__.LegacyPerson")    # class rename (ambient builtin decorator)
node Person {
    has name: str = "";

    static def __jac_schema__ -> None;       # field-level history hook
}

def fix_tags(doc: dict[str, any]) -> None {  # migration callback for the rule below
    doc["tags"] = str(doc.get("tags", "")).split(",");
}

impl Person.__jac_schema__ -> None {
    schema_alias("name", stored="username"); # field rename: old value flows into new field
    schema_drop("legacy_bio");               # deleted field: preserve remains in the attic
    schema_upgrade(fix_tags, when=(lambda (doc: dict[str, any]) { isinstance(doc.get("tags"), str); }));
}
```

`schema_was`, `schema_alias`, `schema_drop`, `schema_upgrade` are ambient builtins, only callable inside `__jac_schema__`. Rules are shape-matched (no version numbers), idempotent, validated at startup, and run identically against the embedded Postgres locally and a managed Postgres at scale. `JAC_SCHEMA_REPAIR=repair|detect|off` is the kill switch (default `repair`).

Operator workflow when rows do quarantine:

```bash
jac db inspect --app app.jac            # state of the world
jac db quarantine list --app app.jac    # what's quarantined and why
jac db alias add "__main__.OldName" "__main__.NewName" --app app.jac   # rescue without redeploy
jac db recover-all --app app.jac        # re-attempt every quarantined row
```

## Pitfalls

- **Invalid anchors after a change:** check the reference, selected app/store, and schema migration state. Follow `jac-debugging` and `jac-sv-persistence`; do not infer that an anchor error requires deleting project data.
- A node is not persisted until it's reachable from `root`. `Post(title="x")` alone is a dangling node; `root ++> Post(...)` (or a typed edge from a reachable node) is what commits it.
- **Find-by-id keys on `jid()`, two patterns**: the in-root loop (`for p in [root-->][?:Post] { if jid(p) == id ... }`) and `jobj(id)` + `isinstance` - O(1), and REQUIRED when the target lives under another user's root (granted foreign nodes are unreachable from `[root-->]`). NEVER Python `id()`: an in-memory address that changes every restart and differs across workers, so lookups silently return empty.
- **`jobj` resolves regardless of grants** - it never authorizes. Police the subsequent read/mutation with grant levels (`jac-sv-multi-user`); don't treat a jid as a secret capability.
- `def:priv` endpoints run against a per-user `root` - the same query code gives each user only their own data (see `jac-sv-auth`).
- Renaming a field without `schema_alias` doesn't error - old values silently land in the attic and the field reads as its default. If users "lost" data after a rename, it's in the attic; declare the alias and the value flows back on next load.
</skill>

<skill name="jac-sv-auth">
Jac's server auth is built on **per-user data isolation**: every registered user gets their own root, and authenticated endpoints run against the caller's root. There is no user-id parameter to check - identity is implicit in which `root` the endpoint sees.

## Endpoint auth semantics (canonical - verified against the live server)

- **`def:pub` / `walker:pub`** - no auth required. An **anonymous** caller runs on the shared guest graph (`root` is `root.shared`); a caller who *does* send a valid token runs on **their own root**. So `root` inside a `:pub` endpoint is not one fixed graph - it depends on the caller's token.
- **`def:protect` / `walker:protect`** - JWT required (`401 UNAUTHORIZED` without one); runs on the caller's own isolated root. This is the authenticated endpoint, and it bridges to clients and to other apps exactly like `:pub` does.
- **Plain `def` / `def:priv`** (and plain `walker` / `walker:priv`) - **private**: never registered as an endpoint, never importable by client code, never on another app's bridge surface. A plain def is a server-side helper; a plain walker is spawned in-process or on a schedule. Nothing is served unless its declaration says so.
- The declaration is the only source of truth: there is no `_`-prefix rule, no "name it in the entry import" rule, and no `[placement.pins]` trust-boundary form. `jac fix access` migrates code written for the old plain-means-authenticated rule.

```jac
node Todo {
    has title: str;
}


# PUBLIC - anonymous callers all share the guest graph.
def:pub public_feed_size() -> int {
    return len([root -->][?:Todo]);
}


# AUTHENTICATED (def:protect) - per-user root, each caller
# sees only their own data. Same query code, different subgraph per user.
def:protect my_todos() -> list[Todo] {
    return [root -->][?:Todo];
}

def:protect add_todo(title: str) -> Todo {
    return root ++> Todo(title=title);
}

# PRIVATE (plain def) - a helper the endpoints above may call; never served.
def open_count() -> int {
    return len([root -->][?:Todo]);
}
```

CRUD shapes, return types, walkers: `jac-sv-endpoints`.

## REST auth flow (any non-jac-client caller)

The jac client wraps this (`jacLogin` etc. - see `jac-cl-auth`); raw REST consumers drive it directly. **Register takes an identity array, NOT a flat `{username, password}` body** (that returns 422):

```bash
curl -X POST http://localhost:8000/user/register -H "Content-Type: application/json" -d '{
  "identities": [{"type": "username", "value": "alice"},
                 {"type": "email", "value": "a@example.com"}],
  "credential": {"type": "password", "password": "correct horse battery"},
  "profile": {"firstname": "Alice"}}'              # profile optional; response includes a token

curl -X POST http://localhost:8000/user/login -H "Content-Type: application/json" -d '{
  "identity": {"type": "username", "value": "alice"},
  "credential": {"type": "password", "password": "correct horse battery"}}'
# -> {"ok": true, "data": {"user_id": "...", "token": "eyJ...", "root_id": "...", "role": "user"}}

curl -X POST http://localhost:8000/function/my_todos \
  -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" -d '{}'

curl http://localhost:8000/user/me -H "Authorization: Bearer $TOKEN"   # profile, identities, role
```

Identity types: `username`, `email` (max one of each; login works with either unless `login_with` narrows it). Which ones an account needs, and how strong the password must be, is the project's **auth policy** (below); a value that breaks it gets `400 POLICY_VIOLATION` with every broken rule in `error.details.violations`. Also available: `POST /user/refresh-token`, `PUT /user/password`, `POST /user/logout-all`, password-reset/verify endpoints via a configured emailer. A password change, a password reset, `logout-all` and disabling the account end every session of the account (each token carries the account's session epoch); a password change answers a replacement `token` the client must switch to.

A check that depends on a request header (a workspace or tenant named by the client, a token a provider sends in a header) reads it in the endpoint with `current_request().header(...)` from `jaclang.server.exchange`, and refuses with `respond(status=403)`; see `jac-sv-endpoints`. Credential headers are never in that view.

## Media and downloads: the session cookie

A browser cannot attach `Authorization` to `<img src>`, `<video src>`, `<audio src>` or an `<a href download>` navigation. Opt in with `[serve.auth] session_cookie = true` in `jac.toml` (env `JAC_SERVE_AUTH_SESSION_COOKIE` overrides it either way) and `/user/register`, `/user/login`, `/user/refresh-token`, `PUT /user/username`, and the second-factor `POST /user/mfa/verify` and `/user/mfa/login` also set `jac_session` (`HttpOnly`, `SameSite=Strict`, `Path=/`, `Secure` on HTTPS), which carries the same JWT:

- It is read for `GET` and `HEAD` only, and only when the request has no `Authorization` header. A write never authenticates by cookie, so keep `GET` endpoints read-only.
- A bad, expired or duplicated cookie is anonymous (401 on a protected endpoint), exactly like a bad header. The token is never read from the query string.
- `POST /user/logout` clears it (so does a password reset; a password change replaces it with the replacement token's cookie), and `jacLogout()` calls it. The cookie is invisible to script, so a hand-rolled client that only drops its stored token stays signed in for media until the token expires.
- A session that began elsewhere (SSO, a token minted before the switch) gets its cookie from `POST /user/refresh-token`.
- Cookie-authorized responses get `Vary: Cookie` and, unless the endpoint set its own, `Cache-Control: private`.
- The cookie is host-only: pages and API must share an origin. `Secure` follows the request scheme, so behind a TLS-terminating proxy list it in `[serve.proxy] trusted`. In a fleet, the gateway and every service must agree, which `jac.toml` gives you for free; if you use the variable instead, set it everywhere. Admin, `/metrics`, WebSockets and service-to-service calls stay header-only.

## Roles

Scale HAS a built-in role system: `admin` / `system` / `user`, stored on the user and carried in JWT claims (login and `/user/me` return it). New registrations are `user`; the bootstrap admin is created on first start. Set roles via the admin API or the admin portal at `/admin`:

```bash
curl -X PUT http://localhost:8000/admin/users/alice \
  -H "Authorization: Bearer $ADMIN_TOKEN" -H "Content-Type: application/json" \
  -d '{"role": "admin"}'
```

The built-in roles gate *platform* surfaces (admin portal, `/metrics`). For **app-domain** roles (moderator, team owner, ...), the in-Jac pattern is still a role field on a node hanging off the user's root, checked inside an authenticated endpoint - see `jac-sv-multi-user`.

## Second factor (TOTP)

Opt-in per user; an account with no verified factor signs in exactly as above. All bodies are JSON, all but the last need `Authorization: Bearer $TOKEN`.

| Call | Body | Answers |
|---|---|---|
| `POST /user/mfa/enroll` | `password` (+ `code` or `recovery_code` if a verified factor already exists) | `factor_id`, `secret`, `otpauth_uri` - shown once, factor is `unverified` |
| `POST /user/mfa/verify` | `factor_id`, `code` | activates the factor; a new `token` at `aal2`; `recovery_codes` (10, single-use) the first time |
| `GET /user/mfa/factors` | - | `factors` (id, status, created_at; never the secret), `current_level`, `next_level` |
| `POST /user/mfa/unenroll` | `factor_id`, `code` or `recovery_code` | removes the factor (the password alone cannot) |
| `POST /user/mfa/login` | `challenge_token`, `code` or `recovery_code` | the session `token`, at `aal2` |

Once a factor is verified, `POST /user/login` stops answering a `token`: it answers `{"mfa_required": true, "challenge_token": "...", "expires_in": 300}`. The challenge is not a session (every other endpoint answers 401 for it); exchange it at `/user/mfa/login`. Codes are RFC 6238 (SHA-1, 6 digits, 30 s, one step of clock skew), single-use, and five failures lock the account's second step for 15 minutes (`JAC_SERVE_AUTH_SECOND_FACTOR_ATTEMPTS`, `..._LOCKOUT_SECONDS`, `..._CHALLENGE_TTL_SECONDS`, `..._ISSUER`).

A session that proved a second factor carries `"aal": "aal2"` (plus `amr`, `auth_time`); `amr` lists how each step was proven, `["pwd", "otp"]` after a password login and `["sso", "otp"]` after an SSO login. A password-only or SSO session on an account with no verified factor has no `aal` claim and reads as `aal1`; an account with a verified factor is always challenged, whichever way it signs in. Use `/user/mfa/verify` on a verified factor to step an `aal1` session up. Require the level inside an endpoint:

```jac
import from jaclang.server.identity.assurance { caller_assurance_level }

def:protect rotate_keys -> dict[str, any] {
    if caller_assurance_level() != "aal2" {
        return {"ok": False, "error": "second factor required"};
    }
    return {"ok": True};
}
```

`caller_assurance_level()` is `"aal2"`, `"aal1"`, or `""` when there is no signed-in HTTP caller (anonymous, scheduled, or a WebSocket call - gate those closed).

## Auth policy (`[serve.auth]`)

The policy is declared in `jac.toml` and enforced at every write (register, password change/reset, add-identity, rename, admin create). Existing accounts are never locked out by a change; rules apply to new values.

```toml
[serve.auth.identifiers]
username = "optional"       # "required" | "optional" | "off"; an account needs at least one identifier
email = "optional"          # username "off" + email "required" = the email is the login
login_with = []             # kinds that may log in; [] = both. "off" stops NEW identifiers only

[serve.auth.email]
verification = "none"       # "optional": mail a link, do not block. "required": no session until it is used (needs [scale.emailer])
allowed_domains = []

[serve.auth.password]
min_length = 8              # default
require = []                # any of "lower", "upper", "digit", "symbol"
reject_common = true        # default: bundled common-password list
history = 0                 # last N passwords may not be reused
max_age_days = 0

[serve.auth.registration]
enabled = true              # false: 403 REGISTRATION_CLOSED, accounts come from an admin
challenge = false           # true: /user/register needs a solved proof-of-work challenge; jacSignup solves it

[serve.auth.lockout]
max_attempts = 10           # failed logins per source address + identity per window_seconds (900); 429 RATE_LIMITED. Behind an ingress, list it in [serve.proxy] trusted or the limit is per identity (anyone can lock an account out)
```

- A new username may not contain `@`. Register an email as `{"type": "email", ...}`, not as a username.
- `GET /user/auth-policy` (public) returns the rules a form needs; `jacSignup` reads it to type a bare string as a username or an email (`jacLogin` types by shape: `@` means email).
- With `verification = "required"`, `/user/register` returns `verification_required: true` and no token, and `/user/login` answers `403 EMAIL_NOT_VERIFIED` (re-sending the link) until `POST /user/verify-identity` succeeds. The emailed link is `verify_url_template` with `{token}` filled in; the server does not serve that page, so the app needs a route that posts the token to `/user/verify-identity`. Signing in again is the resend (`/user/send-verification` needs a session the account cannot get yet; sends cap at 5 per user per hour). Only an email given at registration blocks sign-in; one added later with `/user/add-identity` is mailed a link but does not.
- The mail transport is `[scale.emailer] provider = "smtp"` plus `from_address`, with the server in a `[scale.emailer.smtp]` sub-table (`host`, `port`, `username`, `use_tls`; password via `EMAILER_SMTP_PASSWORD`). The message is fixed plain text; only the link is configurable.
- Every key takes an env override named `JAC_SERVE_AUTH_<TABLE>_<KEY>` (`JAC_SERVE_AUTH_PASSWORD_MIN_LENGTH`). An unknown key under `[serve.auth]` stops the server at startup.
- The bootstrap admin has no default password: a dev server mints one and logs it once; a cluster needs `[scale.admin] default_password` or `JAC_SCALE_ADMIN_PASSWORD` (`jac scale deploy` mints one into the app Secret).

## JWT production footgun

With no secret configured, a dev server mints one per project into `.jac/data/jwt_secret` (gitignored, mode 0600) and reuses it across restarts, so browser sessions survive a restart and no two projects share a signing key. A deployment must set its own secret, because a per-project file would be per-replica in a cluster - a cluster with none configured falls back to the shipped placeholder and warns at boot, and anyone who knows that placeholder can forge tokens for any user:

```toml
[serve.auth]
secret = "long-random-string"     # or env JAC_SERVE_AUTH_SECRET; algorithm HS256, token_ttl_days 7
session_cookie = false            # true: also set the media cookie above; env JAC_SERVE_AUTH_SESSION_COOKIE
```

A token stays valid until it expires unless the account's sessions end: a password change, a password reset, `POST /user/logout-all` or disabling the account refuses every token issued before it (a fleet service accepts a gateway's token until expiry and does not renew it). SSO (Google/Apple/GitHub): configure `[scale.sso.<platform>]` and send users to `/sso/<platform>/login`. To call a provider's APIs for a user, list `scopes = [...]` there, let the signed-in user connect with `jacSsoConnect` (see `jac-cl-auth`), and read a fresh access token in an `async def:protect` endpoint with `await sso_access_token("<platform>")` from `jaclang.scale.sso.grants` (`""` when not connected; refreshing is handled).

## Sharing data with specific users

`grant(node, level)` opens a node to **every** logged-in user - it is NOT a per-user grant. Per-user sharing uses `allow_root` / `disallow_root`, and truly-public data belongs on `root.shared`. **Load `jac-sv-multi-user`** for all of it.

## Pitfalls

- **Wrong visibility = silent data leak.** Writing user-specific data from a `def:pub` endpoint puts anonymous users' data on the shared guest graph, and the same code does different things for token-holders. No compile or runtime error - it only surfaces when user B sees user A's data. User-specific data ⇒ authenticated endpoint (`def:protect`). Verify by logging in as two users and checking reads don't cross.
- Don't "fix" a 401 by making the endpoint `:pub` - that changes whose graph it runs on, not just who may call it.
- `:pub` and authenticated endpoints can live in the same file - visibility is per-declaration.
- Client calls to an authenticated endpoint without a session raise an error containing `"UNAUTHORIZED"` - catch and redirect to login (`jac-cl-auth`).
- `register` returns `token` and `root_id` too (no token when `verification = "required"`: it answers `verification_required: true`), but `login`'s response is the canonical source of `token` + `root_id` - keep `root_id` if you plan to use per-user grants (`jac-sv-multi-user`).

Deep dive bundled with the CLI: `jac guide reference/persistence` (auth + per-user roots in the full persistence reference).
</skill>

<skill name="jac-cl-auth">
Client auth uses four helpers from `@jac/runtime`. **Return types differ - get them wrong and the file fails `jac check` with E1001:**

| Helper | Async? | Returns | Pre-declare as |
|---|---|---|---|
| `jacSignup(email, password)` | yes | `SignupResult` - `success`, `user_id`, `error` fields | `result: SignupResult \| None = None` |
| `jacLogin(email, password)` | yes | `bool` | `ok: bool = False` |
| `jacLogout()` | no | `None` | - (call it, no assign) |
| `jacIsLoggedIn()` | no | `bool` | - (use inline) |

The first argument is a bare string or an explicit identity. `jacSignup` types a bare string from the server's auth policy (`GET /user/auth-policy`, fetched once): it is sent as an `email` identity when it contains `@` or when the project turns usernames off, and as a `username` identity otherwise. `jacLogin` types by shape alone (`@` means email); the server finds the account by value either way. Pass `{"type": "email" | "username", "value": ...}` to choose yourself, or a list of them to `jacSignup` to register both. A password the policy rejects comes back as `signup_result.error` (for example "the password is too short"); the default policy needs 8 characters and refuses common passwords. With `[serve.auth.registration] challenge = true`, `jacSignup` also fetches and solves the registration proof-of-work challenge and sends the proof itself (browser and React Native alike); do not hand-roll `/user/register/challenge`. A challenge that fails or expires comes back as `signup_result.error`.

These patterns apply in any client code - plain `.jac` components inferred client (the `@jac/runtime` import itself is a string-path npm import, which is client-only syntax - see `jac-codespaces`).

The two return types behave differently for failure checks. `jacLogin` returns a plain `bool` - `if not ok { ... }` detects a failed login directly. `jacSignup` returns a **`SignupResult`** record. Check `signup_result.success` and read `signup_result.error` for a failure message; the record itself is truthy even when signup fails.

## ⚠ Read first - signup + first `def:protect` call must be 3 awaited steps

When the same form that signs a user up also calls a `def:protect` endpoint (saving the new user's profile, preferences, default workspace), the call order is **fixed and each step MUST be awaited**:

1. `await jacSignup(email, password)` - creates the account; **no session yet**
2. `await jacLogin(email, password)` - establishes the session cookie
3. `await save_profile(...)` - only NOW does the `def:protect` call have an authenticated session

```
# `save_profile` here is YOUR server function (def:protect) - imported from a server module.
async def handle_register(name: str, email: str, password: str) -> str {
    # Pre-declare every var that holds an `await` result. `let` scoping in the
    # generated JS can otherwise leave them undefined at the if-check.
    # Note the per-helper types: jacSignup -> SignupResult, jacLogin -> bool.
    signup_result: SignupResult | None = None;
    login_ok: bool = False;
    profile_result: any = None;

    signup_result = await jacSignup(email, password);
    if not signup_result.success { return "registration failed"; }

    login_ok = await jacLogin(email, password);
    if not login_ok { return "login after signup failed"; }

    profile_result = await save_profile(name, email);
    if profile_result is None { return "save failed"; }
    if not profile_result.success { return profile_result.message; }

    return "success";
}
```

**Why every `await` matters:** all three are async (return Promises). Skipping any `await` fires that call as a background Promise and lets the next line execute immediately. If `save_profile` fires before `jacLogin` completes, the session cookie isn't set yet → server gets the request without auth → `401 Unauthorized`. **Silent at compile time - only surfaces at runtime on first registration.**

**Why pre-declare:** in client Jac, `var = await fn()` can compile to a JS `let var = ...` that is scoped tighter than the surrounding function (especially around `try`/`except` and certain async patterns), so `if not var { ... }` on the next line throws `ReferenceError: var is not defined`. Declaring `var: T = default;` at the top forces a function-scope `let` that the if-check can see.

---

```jac
import from "@jac/runtime" { SignupResult, jacLogin, jacSignup, jacLogout, jacIsLoggedIn, Navigate }

# Login attempt - call from a submit handler or effect. Returns a status string.
# Pre-declare `ok` at the top - see "Why pre-declare" above.
async def try_login(email: str, password: str) -> str {
    ok: bool = False;
    try {
        ok = await jacLogin(email, password);
        if ok {
            return "success";
        }
        return "invalid credentials";
    } except Exception as e {
        return "error";
    }
}

# Signup is usually followed by a login to establish the session.
async def try_signup(email: str, password: str) -> str {
    signup_result: SignupResult | None = None;       # jacSignup returns SignupResult
    login_ok: bool = False;                  # jacLogin returns bool
    try {
        signup_result = await jacSignup(email, password);
        if not signup_result.success {
            return "signup failed (email may be in use)";
        }
        login_ok = await jacLogin(email, password);
        if login_ok {
            return "success";
        }
        return "login after signup failed";
    } except Exception as e {
        return "error";
    }
}

# Logout is synchronous - no await.
def perform_logout() {
    jacLogout();
}

# Typical protected page - inline guard at the top.
def:pub Dashboard() -> JsxElement {
    if not jacIsLoggedIn() {
        return <Navigate to="/login" replace={True} />;
    }
    <div className="p-4">Welcome to the dashboard</div>
}
```

## Protecting routes with `AuthGuard` (preferred over inline guards)

`AuthGuard` from `@jac/runtime` redirects unauthenticated users and renders the protected subtree for everyone else - no per-page guard code, no rules-of-hooks ordering trap. Its signature is `AuthGuard(redirect: str = "/login", children: any = None)`: given children it renders them, and with none it renders `<Outlet />`, i.e. whichever **child route** matched. Both shapes are supported; which one to reach for depends on how much you are protecting.

**Guarding a group of pages - put the guard ABOVE the routes.** This is the better shape whenever more than one page is protected, and it is what the `(auth)/` codegen generates. With file-based routing, one layout protects a whole route group:

```jac
# pages/(auth)/layout.jac - every page in (auth)/ now requires login
import from "@jac/runtime" { AuthGuard, Outlet }

def:pub AuthShell() -> JsxLayout {
    <AuthGuard redirect="/login"><Outlet /></AuthGuard>
}
```

In manual routing, the same idea is a pathless parent route - the guard runs once and every child route below it is protected:

```jac
# frontend.jac - manual routing shell
import from "@jac/runtime" { Router, Routes, Route, AuthGuard }

def:pub AppShell() -> JsxElement {
    <Router>
        <Routes>
            <Route path="/login" element={<LoginPage />} />
            <Route element={<AuthGuard redirect="/login" />}>
                <Route path="/dashboard" element={<Dashboard />} />
                <Route path="/settings" element={<Settings />} />
            </Route>
        </Routes>
    </Router>
}
```

**Guarding one page - wrap it.** `<Route path="/dashboard" element={<AuthGuard redirect="/login"><Dashboard /></AuthGuard>} />`. Reserve the inline `jacIsLoggedIn()` guard for one-off cases.

> **Version note.** The wrapper form renders its children only on runtimes carrying the `AuthGuard` children fix. On older jaclang the guard ignored children and rendered `<Outlet />` unconditionally, which resolves to nothing in a flat route - a **blank page with no error anywhere**. On Solid the reverse held: the wrapper form worked and the parent-route form rendered nothing, because `Route` wrapped an `element=` route in a props-ignoring lambda and the matched child never reached the guard. Both are fixed; if you need to support older runtimes, the layout form (`<AuthGuard><Outlet /></AuthGuard>`) is the one that has always worked everywhere.

The redirect target for the `(auth)/` codegen comes from `jac.toml`; `AuthGuard`'s own `redirect` defaults to `/login`:

```toml
[client.routing]
auth_redirect = "/signin"
```

## SSO login

Server side: configure a provider in `jac.toml` (handled by the built-in scale subsystem - see `jac-sv-auth`):

```toml
[scale.sso.google]
client_id = "..."
client_secret = "..."
```

The server then exposes `/sso/{platform}/login`, `/sso/{platform}/register`, and the OAuth callback. Client side, `await jacSsoLogin("google")` (async, returns `bool`) hands off to the provider and resolves once the token lands; `jacSetToken(token)` stores a token directly (used by SSO callback pages).

### Connecting a provider for API access

To call a provider's APIs for the user (a calendar, a mailbox), add `scopes = [...]` to `[scale.sso.<platform>]` and set `[scale.sso] client_auth_callback_url` to a page of the app. A **signed-in** user then runs `await jacSsoConnect("google")` (optionally with a list of the configured scopes), which leaves the page for the provider; the callback page runs `await jacSsoFinish()` and gets `{"ok", "connected", "platform", "error"}`. `await jacSsoConnections()` lists connected accounts (never tokens) and `await jacSsoDisconnect("google")` disconnects. Server code reads the token with `await sso_access_token("google")` from `jaclang.scale.sso.grants` (see `jac-sv-auth`); the client never holds provider tokens.

## Email verification (`verification = "required"`)

When the project sets `[serve.auth.email] verification = "required"` (see `jac-sv-auth`), a new account cannot sign in until the emailed link is used, and the helpers do not report that state:

- `jacSignup` returns `success=True` and mails the link; `SignupResult` has no field saying verification is pending.
- `jacLogin` then returns `False`, the same as for a wrong password (the server's `403 EMAIL_NOT_VERIFIED` is not surfaced), and the server mails a fresh link.

So in a project with verification required, do not run the 3-step signup flow above. After a successful `jacSignup`, show "check your email" and stop. On a failed `jacLogin`, say the password may be wrong or the email unverified, and that a new link was sent.

The link points at `verify_url_template` (for example `https://app.example.com/verify?token={token}`). There is no runtime helper for the page it opens: add that route yourself, read `token` from `useLocation().search` (see `jac-cl-routing` for query params), `await fetch("/user/verify-identity", ...)` with a JSON body `{"token": token}`, then send the user to the login page. An expired or reused token answers `400 INVALID_TOKEN`; signing in again mails a new link.

## Auth-relevant `@jac/runtime` exports

`jacLogin`, `jacSignup`, `jacLogout`, `jacIsLoggedIn`, `jacSsoLogin`, `jacSsoConnect`, `jacSsoFinish`, `jacSsoConnections`, `jacSsoDisconnect`, `jacSetToken`, `AuthGuard`, plus `Navigate` / `useNavigate` for post-auth redirects. For the full client export list, see `jac-cl-components`.

## Pitfalls

- Import auth helpers from `@jac/runtime` - see `jac-core-cheatsheet` for import form rules.
- Post-logout pattern: `jacLogout(); nav("/login");` - synchronous call, then navigate.
- Post-login navigation uses `useNavigate()` from `jac-cl-routing` - `nav = useNavigate(); ... nav("/dashboard");` after a successful login.
- **`jacSignup` does NOT establish a session.** ALWAYS follow with a `jacLogin` call using the same credentials - signup alone leaves the user unauthenticated.
- **`jacLogin`, `jacSignup`, `jacSsoLogin` are `async` - always `await`. `jacLogout` and `jacIsLoggedIn` are sync - NEVER `await` them.** `await jacLogout()` type-errors; missing `await` on `jacLogin` silently returns a coroutine instead of the result.
- **`jacIsLoggedIn()` checks the stored token locally, not with the server.** It drops an expired token and returns `False`, but a token the server no longer accepts (another app's token on the same origin, a rotated secret) still reads as logged in until a call comes back 401. The runtime then drops the token and resets the page, whichever app answered: the web runtime reloads and the native runtime goes to `/login`, so no component keeps a stale signed-in view. A call to a service app also raises `BridgeRejected` with `status == 401`; handle it like any other bridge error, there is no signed-in state left to reset by hand.
- **Pre-declare any var that holds an `await` result before the assignment.** In client Jac, `var = await fn()` can compile to a JS `let var = ...` whose scope is tighter than the surrounding function, so a later `if not var { ... }` throws `ReferenceError: var is not defined` at runtime. Compile passes; the page just blanks. Fix: declare the var with a default at the top, then assign.

```
# FRAGILE - runtime ReferenceError on the if-check
async def handle_login(email: str, password: str) -> str {
    ok = await jacLogin(email, password);
    if not ok { return "failed"; }      # ReferenceError: ok is not defined
    return "success";
}

# CORRECT - function-scope let, visible to the if-check
async def handle_login(email: str, password: str) -> str {
    ok: bool = False;
    ok = await jacLogin(email, password);
    if not ok { return "failed"; }
    return "success";
}
```

- For sharing the current user across components (an auth context with `user`/`setUser`), use the `createContext`/`useContext` pattern in `jac-cl-organization` - a `useAuth()` hook alone does NOT share state between consumers.

For jac-shadcn projects, apply auth handlers inside your `LoginPage.jac` component. The auth card layout pattern (viewport-centered, `max-w-sm`, `min-h-svh`) is in `jac-shadcn-blocks`.
</skill>

<skill name="jac-cl-components">
# Client components

Use typed Jac functions returning `JsxElement`, reactive `has` state, and `can with entry` effects. JSX makes the component client-placed. Read `jac-cl-routing` only when adding routes, and `jac-cl-auth` when adding authentication.

```jac
def:pub Counter -> JsxElement {
    has count: int = 0;
    def increment { count = count + 1; }
    <button onClick={increment}>{count}</button>
}
```

## Rules that affect generated code

- Component `has` state is accessed by its bare name, without `self`. Rebind collections to fresh values when updating them; in-place mutation retains the same reference and may not render. Plain locals and `glob` are not reactive state.
- Annotate props and callback contracts. Jac lambdas use `lambda (x: T) { ... }`, not JavaScript arrow syntax.
- Type event parameters for the event being handled, such as `e: ChangeEvent`. Capture domain values in a closure rather than mistaking the event argument for an item ID. Check the event table for specialized event types.
- Await server calls in async handlers or effects. A synchronous render body must not start unawaited bridge work and treat the result as a value.
- `JsxElement` and supported browser/event types are ambient in client code. Import runtime functions according to their actual exports.
- Effects with dependencies can rerun. Their exit cleanup uses the entry execution's closure; capture the resource being cleaned up rather than relying on a later mutable ref.
- JSX comments use `{#* comment *#}`. Keep significant spaces as explicit string children such as `{" "}`.
- Use a component's declared props. Inspect an imported component before inventing callback names or assuming it forwards every HTML attribute.

## Retrieve the needed pattern

The complete examples and exception tables are bundled separately:

```bash
jac guide reference/agent-patterns/jac-cl-components --sections
jac guide reference/agent-patterns/jac-cl-components --section props
```

Read **Effects** for subscriptions or cleanup, **Statement slots** for control flow inside JSX, **Imports** for runtime exports, and **Pitfalls** for handler binding, scope, and rendering errors. Use the exact slugs printed by `--sections`.

Run `jac check` on the component or app, then test the affected interaction in the running app. Type-checking alone does not verify event binding or effect cleanup.
</skill>

<skill name="reference/agent-patterns/jac-cl-components">
# Client Component Patterns

Detailed patterns for `jac-cl-components`. Start with `jac guide jac-cl-components` for the essential rules; use `--sections` and `--section` to retrieve a particular pattern. Examples below may be contextual fragments.

A plain `.jac` declaration carrying JSX or npm imports is client-side Jac: client placement is inferred (see `jac-codespaces`). Everything in this guide applies to client code however it was placed. A component is a `def:pub` function returning `JsxElement`. The idiomatic body ends with the JSX element as a bare **implicit return** - the final expression without a trailing `;` is the return value (early guard returns stay explicit `return <X />;`). State = `has` fields - assign directly (`x = x + 1` re-renders; no `setX(...)` call), and **assignment is immediately visible**: a `has` write can be read back in the same ability, in helper methods, in lambdas, and after `await`s (state lowers to a synchronous store cell; only *rendering* is deferred and batched). The one restriction: assigning a `has` field in the component body itself (render phase) is a compile error (E0082) - writes belong in abilities, handlers, and methods. Mount effects = `async can with entry` (compiles to `useEffect`). Event handlers = `def` methods typed with ambient DOM events (`MouseEvent`, `ChangeEvent`, `FormEvent`, `KeyboardEvent`). No wrapper or marker needed - the JSX or npm import already places the declaration client.

## This is Jac, not React or JavaScript

A client component *compiles to* React, but you **write Jac** - Python-with-braces, not JSX/JS. This is the single most common mistake: do not reach for React/JS syntax. Translate every React habit to its Jac form:

| React / JavaScript (WRONG in a `.jac` file) | Jac (correct) |
|---|---|
| `function App() { ... }` / `const App = () => ...` | `def:pub app() -> JsxElement { ... }` |
| `class X extends Component { render() {...} }` | `def:pub X() -> JsxElement { ... }` (no classes, no `render`, no `constructor`) |
| `const [n, setN] = useState(0)` ; `setN(n+1)` | `has n: int = 0;` then `n = n + 1;` (direct assign re-renders) |
| `useEffect(() => {...}, [])` | `async can with entry { ... }` |
| `onClick={() => doThing()}` | `onClick={handle}` with `def handle(e: MouseEvent) { doThing(); }` |
| `this.props.x` / `props.x` | `x` - props are plain function parameters |
| `import React from 'react'` | nothing - `JsxElement` and DOM events are built-in (never import them) |
| `const`, `let`, `var x = 1` | `x: int = 1;` (typed assignment) |
| `=== / !==` ; `null` / `undefined` ; `cond ? a : b` | `== / !=` ; `None` ; `a if cond else b` |
| `items.map(x => <li>{x}</li>)` | `{for x in items { <li>{x}</li> }}` (statement slot) |
| writing a NEW `.js` / `.jsx` / `.tsx` file | a `.jac` client component. (Pre-existing `.tsx` components CAN be imported - `import from "./components/Button" { Button }` - but never author new ones.) |

If you find yourself writing `function`, `=>`, `this.`, `export`, `import React`, or a `.js` file, stop - that is JavaScript. Write the Jac form from the table above.

```jac
def:pub Counter() -> JsxElement {
    has count: int = 0;
    has label: str = "";

    async can with entry {
        count = 0;                               # mount effect - runs once
    }

    def handle_click(e: MouseEvent) { count = count + 1; }
    def handle_input(e: ChangeEvent) { label = e.target.value; }   # typed via ChangeEvent

    <section className="p-4">
        <input value={label} onChange={handle_input} />
        <h1>{"Clicks: " + str(count) if count > 0 else "Start clicking!"}</h1>
        <button onClick={handle_click}>+</button>
    </section>
}
```

## Props

Components declare props as typed function params; callers pass as JSX attributes. Type callback props with `Callable[[ArgTypes], ReturnType]` - `Callable[[str], None]` for a one-string callback, `Callable[[], None]` for a no-arg one. `Callable` is ambient (no import), and the typing catches a mistyped call (wrong arity, wrong arg type, bogus `.member`) at compile time. (The parenthesized spelling `Callable[([str], None)]` also parses; prefer the Python form.) The escape-hatch `any` disables that checking and earns a `W1037` warning; keep it for genuine interop boundaries only. Wrap incoming callbacks in a local handler so parent-side data (like a row's id) is closed over when the event fires.

```jac
def:pub BookCard(bookId: str, title: str, onDelete: Callable[[str], None]) -> JsxElement {
    def handle_delete(e: MouseEvent) {
        onDelete(bookId);
    }
    <div>{title} <button onClick={handle_delete}>X</button></div>
}
```

Call site: `<BookCard bookId={b["id"]} title={b["title"]} onDelete={remove} />`. For an optional callback, type it `Callable[[str], None] | None` and guard the call: `if onDelete { onDelete(bookId); }`.

**`children` is a declared prop, not an ambient one.** A component receives nested JSX only if it declares a parameter literally named `children`; the codegen destructures the declared names out of `props` with no rest element, so anything else is dropped. Passing children to a component that does not declare them is `W1053` at the call site - without it the failure is a blank render with a clean `jac check`.

**`children` needs a default.** A component that accepts nested JSX declares `children: any = None`. (`any` is the honest type: children can be an element, string, number, or list.) The default matters because `children` is otherwise a required prop, and call sites that pass no nested content fail `E1102: Component 'Card' requires prop 'children'`.

```jac
def:pub Card(title: str, children: any = None) -> JsxElement {
    <div className="card"><h2>{title}</h2>{children}</div>
}
```

**Props bundle (`props: dict`):** a single parameter literally named `props` receives the whole call-site object un-destructured - for HOCs/wrappers that just `<Inner {**props} />`. It must be the **only** parameter: `props` alongside anything else is `E1109`, because no lowering satisfies both. The cost: per-attribute call-site validation is impossible, so the compiler emits **W5015** on the definition; suppress with `# jac:ignore[W5015]` only when forwarding is intentional. Default to named params.

**`children` parameter:** always declare it `children: any = None` with `= None` default. Omitting the default makes `children` a required prop - every call site that passes no nested content fails with `error[E1102]`. Use `{children}` in the JSX body to render it. Omitting the parameter entirely earns `W1053` at every call site that nests content in the component.

**`props: any` bundle:** `def:pub Comp(props: any)` is allowed but emits `W5015` and disables per-prop type checking. Prefer named typed parameters. Use lowercase `any` - capital `Any` is not a real Jac type; it resolves to Unknown and any attribute access on it (`props.title`) fails with a hard `error[E1032]`.

**`{name}` shorthand:** when an attribute's value is a bare variable of the same name, `<BookCard {title} {onDelete} />` expands to `title={title} onDelete={onDelete}`. Pure sugar - the type-checker validates it per-attribute exactly like the explicit form. Distinct from the spread, which forwards a whole object: use `{**props}` (the canonical Jac form) - the JS-idiomatic `{...props}` also works but earns a `W0063` warning ("prefer `{**expr}`").

## Event types (ambient, no import)

| Handler | Type | Access |
|---|---|---|
| `onClick`, `onMouseDown`, `onDoubleClick` | `MouseEvent` | `e.clientX`, `e.button` |
| `onChange` | `ChangeEvent` | `e.target.value` |
| `onInput` | `InputEvent` | `e.target.value` |
| `onKeyDown`, `onKeyUp`, `onKeyPress` | `KeyboardEvent` | `e.key`, `e.code` |
| `onSubmit`, `onReset` | `FormEvent` | `e.preventDefault()` |
| `onFocus`, `onBlur` | `FocusEvent` | `e.target` |

Use the matching type even when you don't read `e`; for an event not in the table, fall back to the base `Event` type.

## Built-in in client context - NEVER import these

`JsxElement` (the component return type) and all DOM event types (`MouseEvent`, `ChangeEvent`, `FormEvent`, `KeyboardEvent`, `InputEvent`, `FocusEvent`, base `Event`) are Jac built-ins in client context; `Callable` is ambient as well. None need an import - `import from "@jac/runtime" { JsxElement }` or `import from typing { Callable }` is wrong and can fail the Vite build.

## Imports from `@jac/runtime` (complete list)

- **Routing components:** `Router`, `Routes`, `Route`, `Link`, `Navigate`, `Outlet`, `AuthGuard`
- **Routing hooks/fns:** `useNavigate`, `useLocation`, `useParams`, `useRouter`, `navigate` (NO `useSearchParams` - parse `useLocation().search`)
- **Auth:** `jacLogin`, `jacSignup`, `jacLogout`, `jacIsLoggedIn`, `jacSsoLogin`, `jacSetToken`
- **Forms / validation:** `useJacForm`, `JacForm`, `JacSchema`
- **Error / suspense:** `JacClientErrorBoundary`, `JacAwaiting`, `ErrorFallback`
- **Walker calls:** `jacSpawn` (prefer the `root spawn walker(...)` syntax - see `jac-fullstack-patterns`)
- **DO NOT use:** `useState`, `useEffect` (aliases exist but `has` + `can with entry` are idiomatic)

## Effects: dependency arrays, cleanup, and the entry/exit closure split

| Jac | React |
|---|---|
| `can with entry { ... }` | `useEffect(fn, [])` - once on mount |
| `async can with entry { ... }` | same, body wrapped in an async IIFE |
| `can with [dep] entry { ... }` | `useEffect(fn, [dep])` - re-runs when `dep` changes |
| `can with (a, b) entry { ... }` | `useEffect(fn, [a, b])` |
| `async can with [dep] entry { ... }` | async IIFE + `[dep]` - async and deps COMPOSE |
| `can with exit { ... }` | `useEffect(() => () => { ... }, [])` - cleanup on unmount |

Multiple `can with entry` blocks in one component are fine and good for separating concerns - each compiles to its own `useEffect`, and dep-array effects (`can with [darkMode] entry`) sit alongside the mount effects.

`async` and dependency arrays compose freely - the "await something whenever a prop changes" effect (re-fetch on a new query, re-render a diagram from new source, reload on a route param) is a single entry ability, NOT a manual `useEffect` with `.then()` chains:

```jac
async def search_items(query: str) -> list[str];

def:pub SearchResults(query: str) -> JsxElement {
    has results: list[str] = [];
    has failed: bool = False;

    async can with [query] entry {          # re-runs whenever `query` changes
        try {
            results = await search_items(query);
        } except Exception {
            failed = True;
        }
    }

    <ul>{for r in results { <li>{r}</li> }}</ul>
}
```

⚠ **`entry` and `exit` compile to SEPARATE `useEffect` closures.** A handle created in `can with entry` (interval id, WebSocket, listener) is **invisible** in `can with exit` - the cleanup silently no-ops. That acquire-then-release pair - a handle created in the effect that its cleanup must release - is the ONLY reason to import `useEffect` and write it manually, with the body returning the cleanup (the outer lambda must NOT be annotated `-> None` - it returns a function). Async work, dep arrays, and promise-returning libraries are NOT reasons - the entry-ability forms above cover all of them. Litmus test: if your manual `useEffect` would end in an empty `return lambda { };`, you have no release to do - delete it and write `can with entry`:

```jac
import from "react" { useEffect }

def fetch_data();

def:pub Poller() -> JsxElement {
    useEffect(lambda {
        interval = setInterval(lambda { fetch_data(); }, 5000);
        return lambda { clearInterval(interval); };
    }, []);
    <p>polling</p>
}
```

## Statement slots: control flow inside JSX

Every `{...}` in JSX child position is a **slot**. The compiler picks the shape from the body's first token:

- **Expression slot** - `{name}`, `{user.email}`, `{<Badge />}`, `{"hi" if cond else "bye"}` - renders one value.
- **Statement slot** - body starts with `for` / `if` / `while` / `match` / `switch` / `with` / `try` - each JSX statement inside pushes a child into the enclosing element. This is the primary tool for dynamic children: iteration, conditional rendering, empty-state guards, and any combination of them.

```jac
def:pub ItemList(items: list[Item]) -> JsxElement {
    <ul class="items">
        {if len(items) == 0 {
            <p class="empty">Nothing yet.</p>
            skip;                          # skip; ends the slot early
        }}
        <h2>Items</h2>
        {for (i, it) in enumerate(items) {
            <li key={str(i)} class={"done" if it.done else "todo"}>{it.label}</li>
        }}
    </ul>
}
```

**Statement slot when:** control flow, multi-element rows, empty-state guards, `enumerate` destructuring. **Expression slot / comprehension when:** a single value or one-line `[<li>...</li> for i in items]`.

Caveats specific to slot bodies:

- `skip;` inside a slot is the slot early-exit - it ends the current slot's accumulator (rest of *this* slot stops), **not** the enclosing function. Useful for "show empty state, stop here." Bare `return;` inside a slot is rejected (E2020) because it reads like a function-exit but only exits the slot; the value form `return expr;` is also rejected (E2019).
- Inside a slot body, don't wrap inner control flow with another `{...}` - the body is already in slot mode. Write `if cond { <X/> }` directly, not `{if cond { <X/> }}` (E2023). The `{...}` wrapping is only needed when descending from a JSX element's children into slot mode.
- Slot iteration that yields keyless JSX siblings earns a warning - `W2019` for a `while` loop, `W2021` for a `for` loop - add `key={...}` on the inner element so siblings keep their identity across re-renders.
- A handler built in a loop slot sees its own row: it may read the loop target and any local the slot body assigns (`row_id = str(it.id); <li onClick={lambda { pick(row_id); }}>`), and each handler keeps the values of the iteration that created it.
- A `has`-field inside a slot body is rejected (E2024). The slot body is a statement template that re-runs every render, so a `has` there would compile to a conditional `useState` and break React's rules of hooks. Declare reactive state at the component scope (the enclosing `def -> JsxElement` body), never inside a `{...}` slot.
- `try { ... } awaiting { ... }` in a slot lowers to a `<JacAwaiting>` Suspense wrapper (client only; the `awaiting` body is the fallback). In server/native-placed code the `awaiting` body is dropped with `W2020`; `finally` with `awaiting` is rejected (`E2022`). An added `except Exception { ... }` arm synthesizes a `<JacClientErrorBoundary fallback={...}>` around it - the JS boundary catches ALL error types, so per-type dispatch and `as <name>` bindings aren't modeled.
- **Dynamic tags:** `<@as_ className="box">{children}</@as_>` picks the element tag from an expression (`as_: str` prop, dotted access, or `<@{expr}>`). Use the param name `as_` - `as` is reserved.

## Pitfalls

The first four bullets below are **silent runtime bugs** (⚠) - no compile error, no obvious failure mode at runtime. Read them every time.

- ⚠ **In-place mutation does NOT re-render - rebind instead.** State writes bail out when the assigned value is identical (`Object.is`) to the current one; mutating an existing list/dict keeps the same reference, so nothing re-renders. `todos.append(x)`, `todos[0] = y`, `d["k"] = v`, `.sort()` all mutate the existing object - the UI silently never updates. This is the #1 Python-habit bug. Rebind a fresh value: `todos = todos + [x];`, `todos = [t for t in todos if jid(t) != tid];`, `d = {**d, "k": v};`.
- ⚠ **Hooks + `has` BEFORE any conditional return.** React hooks must fire in the same order every render. `if not jacIsLoggedIn() { return <Navigate />; } has x: int = 0;` → white screen, no compile error.
- ⚠ **Mount effects (`async can with entry`) fire even when the component returns `<Navigate>`.** Guard the EFFECT body with `if jacIsLoggedIn() { ... }`, not just the render - otherwise `def:priv` calls fire and return 401 silently.
- **Reads always see the latest write - including after `await`.** `story = story + frame;` inside a streaming/polling loop appends correctly every iteration, a branch right after `x = jacIsLoggedIn();` takes the path you wrote, and `n += 1; n += 1;` in one handler nets +2. (Older jaclang lowered state to raw `useState`, where all of these silently read the previous render's value - if you see advice about "stale snapshots" or local-accumulator workarounds, it predates the store-cell lowering; the workarounds still work but are no longer needed.)

- **`has` fields are reactive state - assign directly.** `count = count + 1` re-renders. No `setCount`. Non-default fields come before defaulted ones (E2004 - see `jac-has-fields`).
- **Derived values are locals, not `has` fields.** Anything computable from props/params/hook results gets recomputed every render - so it's a local. Putting it in `has` forces a top-level write to keep it in sync, which can cascade to React error #301. Rule: `has` is only for event-driven or async values (user input, fetch results, server data).

```
has has_filter: bool = False;                        # FRAGILE - derived flag as state
if useParams()["category"] { has_filter = True; }    #   written from render body
has_filter: bool = bool(useParams()["category"]);    # CORRECT - plain local
```

- **Server RPC imports are plain imports.** When the server module is a sibling in the same feature folder it is one dot - `import from .store { Post, list_posts }` - which is how a feature-organized app should read (see `jac-cl-organization`). The compiler knows `list_posts` is server-placed, so the client-side import compiles to an async JS RPC stub (`jac-codespaces`). Reaching another package needs the dot count from THIS file (see `jac-core-cheatsheet` for dot semantics). Include obj/node types too - they're needed to type your `has` state (next rule). See `jac-fullstack-patterns`.
- **Always `await` imported server-function calls.** Stubs are `async` functions -- `todos = list_todos()` assigns a `Promise`, not the data → `TypeError: todos is not iterable` at runtime. Two valid async contexts:

```
# 1. fetch on mount
async can with entry {
    todos = await list_todos();
}

# 2. handler that calls a server endpoint -- use `async def` (no event param; uses `has` field closures)
async def handle_add -> None {
    todo = await create_todo(input_text);   # input_text is a `has` field
    todos = [todo] + todos;
}
# bind as: onClick={handle_add}
# if you need to pass a param: onClick={lambda { handle_toggle(item.id); }}
```

Plain `def handle(e: MouseEvent)` is sync -- `await` inside it emits invalid JS.

- **Type `has` state with the imported server types - `list[any]` loses the element type.** Store data from server RPC calls in fields typed with the actual node/obj. Without it, attribute access in loops fails `E1032: Type is Unknown`.

```
import from .store { Post };   # 1 dot: the server half of this feature, same folder

# FRAGILE
has posts: list[any] = [];           # E1032 on p.title in any loop

# CORRECT
has posts: list[Post] = [];          # `p` in `for p in posts` is typed Post
```

- **Match the declared server signature.** Supported typed bridges use parameter metadata to construct the request. Use the signature visible to the client, and inspect the generated call or server validation error when arguments are missing. Do not assume an external JavaScript SDK uses the same calling convention. See `jac-fullstack-patterns`.
- **JSX ternary is Python-style:** `{X if cond else Y}`. NOT `{cond ? X : Y}` (parse error even inside JSX). Short-circuit also works: `{cond and <X />}`.
- **Iterate with statement slots, NOT `.map()`.** `items.map(...)` on a Jac list fails E1030 - use `{for x in xs { <li>...</li> }}` (see "Statement slots" above; `enumerate` destructuring needs parens: `for (i, x) in enumerate(items)`). Inline `[<li>...</li> for i in items]` still works for one-liners.
- **Sorting for display:** client `sorted()` REJECTS an inline `key=lambda` (E1054 "no matching overload"). Use a **named key function** and **rebind** a fresh list (never `.sort()` - it mutates in place and won't re-render). Dict/`any` fields need a cast in the key fn: `def by_total(d: dict) -> float { return d["total"] as float; }` then `ranked = sorted(rows, key=by_total, reverse=True);`. (Inline `key=lambda` works in server-placed code, but NOT in client code.) Cheapest of all: sort on the server and return ordered data.
- **Number formatting:** `f"{x:.2f}"` (N decimals) and `round(x, 2)` both work in client. A value pulled from a dict/hook subscript is `any`, so cast first: `f"${(amount as float):.2f}"`.
- **Dict / hook access (`useParams()[k]`, `useLocation()[k]`, generic `[key]`) returns `any` and yields JS `undefined` for missing keys.** Since `undefined !== null` in JS, both `x is None` and `x is not None` MISS undefined - `params["id"] is not None` returns True even when `:id` isn't in the route, and `str(undefined)` produces the literal string `"undefined"`. **Use a truthy check (`if x` / `if not x`) for hook/dict values - it catches both `None` and `undefined`.** The narrowing-friendly `is not None` form is still correct for typed Optionals (`T | None` from imported server functions, function params, etc.) where `undefined` can't appear. (Also: `params.get("id")` runtime-fails in the browser since `useParams` returns a plain JS object - always use `[key]`.)
- **`unsafe_html(x)` opts out of escaping for raw HTML.** Ambient builtin (no import). `{unsafe_html(c.html_blob)}` renders the string as raw HTML via `dangerouslySetInnerHTML` (React) or `innerHTML` (bare-serve). Use ONLY with trusted content - the `unsafe_` prefix is the security-review marker at the call site; never wrap user input or anything that crossed an unsanitized boundary.
- **Guard None/null/undefined when iterating or dotting into server data.** Runtime-only failure (`Cannot read properties of null/undefined`), nothing at compile. Single-level access is the most common crash (`total = result.total_posts;` when `result` is None), then nested access, then `songs[0]["title"]` on an empty list. Narrow (`if result is not None { ... }`), filter (`[<Card .../> for s in songs if s is not None]`), or length-check (`if len(songs) > 0`) first; short-circuit in JSX also works - `{result and <X total={result.total_posts} />}`. For dicts/lists from server RPC calls, prefer truthy checks (`if result {`) over `!= None` - `!=` is deep equality (calls `Object.keys()`) and itself crashes on `null`/`undefined`; `!= None` is safe only for primitives.
- **Event params are typed - `MouseEvent`/`ChangeEvent`/etc.** Annotate every handler that reads `e` with the real event type, so `e.target` / `e.key` resolve. When you genuinely don't read `e`, use the base `Event` type - not `any`, which earns a `W1037` warning (and capital `Any` is not the keyword, warning `W2001` "Name 'Any' may be undefined").
- **Inline anonymous functions in JSX use `lambda`, NOT `def`.** `onClick={lambda (e: MouseEvent) { count = count + 1; }}` works; anonymous `def (...)` is a parse error regardless of return type - `def` requires a name. Prefer named `def` methods; inline `lambda` only for trivial one-liners.

- **`style` prop takes a `dict[str, object]`, not a CSS string.** `<div style="color: red">` fails E1103. Use inline dict `<div style={{"color": "red"}}>`, or move styling to `className` + a same-basename `.style.css` annex (auto-scoped -- see `jac-cl-styling`).
- **JSX uses `className`, curly-brace interpolation `{expr}`, camelCase events** (`onClick`, `onChange`).
- **Client placement is inferred - there is no wrapper or prefix.** A declaration carrying JSX or an npm import compiles client on its own (see `jac-codespaces`). In mixed files (**`main.jac`**, **`pages/*.jac`**) a JSX-bearing `def:pub` is placed client automatically; overrides live in `jac.toml` (`[placement.pins]`), not in the source.
- **Top-level component name is `def:pub app`** - lowercase. Runtime mounts the literal name. Its signature is set by the routing system: `app()` for manual/single-page, `app(children: any)` that renders `children` for file-based routing. Getting this wrong drops every route; in a `pages/` project the client build refuses it - see `jac-cl-routing`.
- **JSX comments use `{#* ... *#}`.** This is only valid **inside JSX element children** (between any opening and closing tag) - anywhere outside JSX is a parse error (E0001). The JS-style `{/* ... */}` is also a parse error in Jac JSX. `{}` (empty slot) is also a parse error - use `{#* note *#}` for a no-op placeholder. A `#` outside an expression slot is treated as **literal HTML text**, not a comment.
- **Module `glob`s can hold rich data - including JSX.** `glob _BUILDS: list[dict] = [{"name": "CLI", "icon": <Terminal size={15}/>}];` is a fine home for render-constant tables; iterate them in slots or comprehensions. `glob` is NOT reactive - anything that changes belongs in `has`.
- **`jac fmt` can drop significant JSX whitespace** when reflowing mixed text + inline elements. Keep spacing that matters as explicit string children - `{" "}` between an element and text, `{" · "}` separators - those survive reformatting.

## See also

- `jac-cl-routing` - `Router`/`Route`/`Navigate`/`useNavigate` patterns
- `jac-cl-auth` - `jacLogin`/`jacSignup`/`jacLogout`, signup→login→def:priv chain
- `jac-cl-organization` - file layout, component reuse, hook pattern
- `jac-cl-styling` - Tailwind/`cn()`, semantic tokens, scoped `.style.css` annexes
- `jac-cl-js-interop` - `new()` for browser objects, WebSocket, localStorage, polling
- `jac-npm-packages` - `Ref[T]` fields, ref forwarding, npm imports
- `jac-core-cheatsheet` - imports, lambda, ternary, error handling
</skill>

<skill name="jac-cl-routing">
Two routing systems, both client-side (URL changes, no full reload). **File-based routing is the recommended default**: files in a `pages/` directory become routes by convention - no Router wiring at all. Manual `<Router>`/`<Routes>` is the explicit alternative for apps that want one file of route declarations.

> **Pick ONE system and stay with it - do NOT mix them or switch mid-build.** Default to file-based routing. If you choose manual `<Router>`, keep route components OUT of `pages/`: a `pages/` directory and a manual `<Router>` fight over the URL, and manually importing `pages/foo.jac` breaks (the compiled JS resolves `./pages/foo.js`, which file-based routing never emits).

**The choice decides `main.jac`'s `app` export** (see below). The `web-app` template ships the single-page shape - `main.jac` exports `def:pub app` returning `<ClientApp/>` from `frontend.jac` - which is NOT routing. Converting it:

| | `main.jac` exports | route components live in | delete |
|---|---|---|---|
| **File-based** (default) | `def:pub app(children)` that renders `children` | `pages/` (shell = `pages/layout.jac`) | `frontend.jac`, `frontend.impl.jac` |
| **Manual** | `def:pub app()` returning your `<Router>` shell | anywhere OUTSIDE `pages/` | - (repurpose `frontend.jac` as the shell) |

Keeping the template's `app()` while adding `pages/` is the classic mix: it compiles, it serves, and every route is silently discarded.

Client placement is inferred: a `pages/*.jac` file whose export returns `JsxPage` (or carries an npm import) compiles client automatically - no wrapper or prefix needed (see `jac-codespaces`). The page, layout, and `main.jac` examples below are plain markerless `.jac`.

## File-based routing (recommended)

```
myapp/
├── main.jac
└── pages/
    ├── layout.jac           # root layout - wraps ALL pages via <Outlet/>
    ├── index.jac            # /
    ├── about.jac            # /about
    ├── users/
    │   ├── index.jac        # /users
    │   └── [id].jac         # /users/:id   (dynamic param)
    ├── posts/[slug].jac     # /posts/:slug
    ├── (public)/            # route group - adds NO URL segment; any name except 'auth' is non-protected
    │   └── login.jac        # /login
    ├── (auth)/              # protected group - AUTOMATIC auth guard, adds NO URL segment
    │   └── dashboard.jac    # /dashboard  (protected automatically)
    └── [...notFound].jac    # * catch-all (404)
```

**Which files become routes: the return type decides.** A `pages/` file is a route when a public export returns **`JsxPage`**, and a layout when one returns **`JsxLayout`**. `JsxPage` and `JsxLayout` are ambient builtin types (no import, like `JsxElement`), and `JsxElement` is assignable to both, so a component body returning JSX satisfies them.

The **export name is free** - the router imports whatever the `JsxPage`-returning export is called. A co-located component returns `JsxElement`, so it is never a route and needs no marker. `.impl.` and `.test.` sidecars are skipped structurally (module roles, not route modules).

| File | export returns | Becomes a route? | Purpose |
|---|---|---|---|
| `pages/about.jac` | `JsxPage` | yes | page (any export name) |
| `pages/layout.jac` | `JsxLayout` | layout | wraps the directory via `<Outlet/>` |
| `pages/about_ui.jac` | `JsxElement` | **no** | co-located component |
| `pages/about.impl.jac` | - | **no** | jac impl-separation sidecar |
| `pages/about.test.jac` | - | **no** | test sidecar |

Naming a def `page` or `layout` marks nothing on its own - only the return type does.

**Co-location pattern** - a thin route returning `JsxPage` plus a plain component returning `JsxElement`, both in `pages/`. Import the sibling by stem: `budget_ui.jac` → `import from .budget_ui { BudgetUI }`.

```
pages/
├── budget.jac               # /budget  - returns Page
└── budget_ui.jac            # not a route - returns JsxElement, imported by budget.jac
```

A page returns **`JsxPage`**; a layout returns **`JsxLayout`** and contains `<Outlet />` where child routes render. Both can be named anything:

```jac
# pages/users/[id].jac
import from "@jac/runtime" { Link, useParams }

def:pub UserDetail() -> JsxPage {
    params = useParams();
    userId = params["id"];                  # subscript, NOT params.id (E1030)
    if not userId { return <p>Not found</p>; }   # truthy check catches undefined
    <div><Link to="/users">← Back</Link><h1>User {userId}</h1></div>
}
```

```jac
# pages/layout.jac - shared shell; nest one per directory to scope it
import from "@jac/runtime" { Outlet, Link }

def:pub Shell() -> JsxLayout {
    <div className="app">
        <nav><Link to="/">Home</Link><Link to="/dashboard">Dashboard</Link></nav>
        <main><Outlet /></main>
    </div>
}
```

The filename still decides the **URL** (`index.jac` → the directory root, `[id].jac` → `:id`, `[...rest].jac` → catch-all); the return type only decides **what is a route**. A layout is scoped to the directory its file sits in, so `layout.jac` remains the conventional filename even though any filename with a `JsxLayout`-returning export works.

A `layout.jac` inside a subdirectory scopes to that directory's URL prefix only:

```
pages/
├── layout.jac          # wraps ALL routes (layout key "/")
└── users/
    ├── layout.jac      # wraps /users and /users/:id only (layout key "/users")
    ├── index.jac       # /users
    └── [id].jac        # /users/:id
```

**Protected route group** - naming a group `(auth)/` is all that is needed; the build system automatically wraps every page inside with an `AuthGuard` in the generated entry script. No layout file or manual `AuthGuard` call required.

The default redirect for unauthenticated users is `/login`. To change it, set `auth_redirect` in `jac.toml`:

```toml
[client.routing]
auth_redirect = "/signin"
```

**`main.jac` MUST export `def:pub app(children)`.** The generated client entry does `import { app as AppWrapper } from "./main.js"` and renders `<AppWrapper>{<App/>}</AppWrapper>`, where `<App/>` is the router built from `pages/`. So `app` receives the router tree as `children` and **must render it**. With no global providers, that is the whole file:

```
# main.jac - server imports at top (if any), then:
def:pub app(children: any) -> JsxElement {
    return <>{children}</>;    # JSX places app client; the fragment renders the router children
}
```

Wrap `children` to add global providers (theme, query client, auth context, etc.):

```
# main.jac
import from .providers.ThemeProvider { ThemeProvider }

def:pub app(children: any) -> JsxElement {
    <ThemeProvider>{children}</ThemeProvider>
}
```

⚠ Two failure modes, both easy to hit:

- **Omitting the export** fails the build: `"app" is not exported by "compiled/main.js"` (in dev, the browser shows `SyntaxError: ... does not provide an export named 'app'`). A JSX-less `app` is just as bad: `def:pub app(children) { return children as JsxElement; }` carries no client signal, so inference places it **server** and it is never exported to the client entry - the same failure. Wrap `children` in JSX (`<>{children}</>` or a provider) so `app` is placed client. A `pages/` directory still needs `main.jac` to export a client `app`; the entry imports it by name.
- **An `app` that ignores `children`** - e.g. the single-page shape `def:pub app -> JsxElement { <Home/> }` - **drops every route**, so `pages/` never renders and the app stays stuck on one page. In a project with a `pages/` directory the client build now refuses it with an explanation rather than a silent blank screen. A single `props` parameter satisfies it too, since the route tree arrives as `props.children`.

Also note `return children;` alone fails `jac check` with `E1002: Cannot return Any, expected JsxElement` - cast it (`children as JsxElement`) or wrap it in JSX.

> **Do not place a `layout.jac` inside `(auth)/`.** Route groups do not add a URL segment, so `pages/(auth)/layout.jac` maps to the same layout key (`"/"`) as `pages/layout.jac`. Having both causes a **layout collision error** at build time. If only `pages/(auth)/layout.jac` exists, it becomes the root layout and wraps all routes - including public ones like `/login` - behind `AuthGuard`, causing an infinite redirect loop.

## Navigation

- **Links:** `<Link to="/about">About</Link>`. NOT `<a href>` for in-app paths (full reload, loses state); plain `<a>` only for external URLs.
- **Programmatic:** `nav = useNavigate();` then from a handler: `nav("/dashboard")`, `nav("/login", {"replace": True})` (no history entry), `nav(-1)` (back), `nav(1)` (forward). Call the hook at component top, the function in handlers - never inside JSX attribute values.
- **Redirect as render:** `return <Navigate to="/login" replace={True} />;`.
- **Query params:** no `useSearchParams` hook - parse `useLocation().search` with the browser's `URLSearchParams`. `URLSearchParams` is a constructor, not a plain function - build it with the `new()` builtin (see `jac-cl-js-interop`); a bare `URLSearchParams(...)` call throws `TypeError: ... cannot be invoked without 'new'` at runtime:

```
location = useLocation();
searchParams = new(URLSearchParams, location.search);
query = searchParams.get("q") or "";
page = int(searchParams.get("page") or "1");
# update: nav(f"/search?q={query}&page={page + 1}");
```

- **Active link styling:** compare `useLocation().pathname == path` and switch `className`.

## Manual routing (secondary)

Explicit route table in one `.jac` component (e.g. `AppShell.jac`) which `main.jac` mounts with the no-argument `def:pub app() -> JsxElement { <AppShell/> }`. With no `pages/` directory the generated entry renders `app` directly (`React.createElement(App, null)`) instead of wrapping a router in it, so the no-argument form is correct and `children` need not be declared. Components live OUTSIDE `pages/`. Nested routes render into the parent's `<Outlet />`:

```jac
import from "@jac/runtime" { Router, Routes, Route, Navigate, Outlet }
import from .routes.LoginPage { LoginPage }
import from .routes.DashboardLayout { DashboardLayout }
import from .routes.DashboardHome { DashboardHome }
import from .routes.Settings { Settings }
import from .routes.UserProfile { UserProfile }
import from .routes.NotFound { NotFound }

def:pub AppShell() -> JsxElement {
    <Router>
        <Routes>
            <Route path="/" element={<Navigate to="/dashboard" replace={True} />} />
            <Route path="/login" element={<LoginPage />} />
            <Route path="/dashboard" element={<DashboardLayout />}>   {#* has <Outlet/> *#}
                <Route index element={<DashboardHome />} />
                <Route path="settings" element={<Settings />} />     {#* /dashboard/settings *#}
            </Route>
            <Route path="/user/:id" element={<UserProfile />} />
            <Route path="*" element={<NotFound />} />
        </Routes>
    </Router>
}
```

## Pitfalls

- `useParams()` returns a `dict` - **subscript access only** (`params["id"]`); `params.id` fails E1030 and `params.get("id")` crashes at runtime (it's a plain JS object). Missing params come back as JS `undefined`, which `is not None` MISSES - use truthy checks (`if not userId`). See `jac-cl-components`.
- Routing uses clean BrowserRouter URLs (`/users/123`, not `#/users/123`). `jac run` handles the SPA fallback automatically (serves the app HTML for extensionless non-API paths - see `jac-fullstack-patterns`). **Any other production host must do the same SPA fallback** or deep links / refreshes 404.
- Guards with `has`/hooks: a component's hooks must run before any conditional `return <Navigate/>` - see the rules-of-hooks pitfall in `jac-cl-components`. Prefer the `(auth)/` group convention for file-based routing, which avoids per-page guard code entirely.
- Routing exports from `@jac/runtime`: `Router`, `Routes`, `Route`, `Link`, `Navigate`, `Outlet`, `AuthGuard`, `useNavigate`, `useLocation`, `useParams`, `useRouter`.
</skill>

<skill name="jac-shadcn-components">
# jac-shadcn components

Use installed project primitives when they meet the task. Inspect their declarations before composing them: prop names, callback types, and forwarded attributes can differ from React examples.

## Locate and install

A jac-shadcn project normally stores primitives under `components/ui/`. Respect an existing location; `[jac-shadcn] components_dir` and `utils_path` can pin it. `jac install --shadcn` discovers an existing UI directory and resolves utility imports.

Use the installer for a missing supported primitive instead of copying a React implementation into Jac. A custom component is appropriate when the requested behavior is not supplied by an existing primitive.

```bash
jac install --shadcn button card input
```

Import using the project's existing relative client paths. Compose the installed components and use the project's theme tokens. Read `jac-shadcn-blocks` for layout recipes only when that helps the requested page.

## Retrieve a component's contract

The catalog and examples are available on demand:

```bash
jac guide reference/agent-patterns/jac-shadcn-components --sections
```

Select the relevant section for controls, dialogs, navigation, tables, icons, or theming. The catalog explains supported composition and known prop limitations; local source remains necessary when the project has customized a primitive.

Run `jac check` and test the actual interaction, including keyboard/focus behavior for dialogs and menus. Do not infer that a generic HTML prop works on every imported component.
</skill>

<skill name="jac-scaffold">
Use the Jac CLI's `jac create` to scaffold new projects. It is the single source of truth for project layout and stays current with Jac releases.

## `jac create` - the only scaffolder

`jac create` is **kind-aware**: `--kind <kind>` scaffolds a project for a
specific project *kind*. It stamps `[project] kind` into `jac.toml`, lays down
the entry-point in the right codespace, and produces a project whose bare
`jac run` does the natural action for that kind (execute / serve / build).

```
jac create myapp                        # cli kind (default): a runnable script
jac create myapp --kind service     # headless server walkers (serve)
jac create myapp --kind native-binary   # natively-compiled binary (build dist/)
jac create myapp --kind web-app       # server + client UI    (built into jaclang)
jac create myapp --kind desktop         # OS-webview app         (built into jaclang)
jac create myapp --use ./my-template/   # from a local template DIRECTORY
jac create myapp --use acme/starter    # a published template (org/name[@range])
jac create myapp --use ./starter.jab    # a template package file
jac create --use jac-shadcn             # shadcn variant of web-app (built into jaclang)
jac create --list                       # list available kinds and named variants
jac create myapp --force                # overwrite an existing dir / reinit
```

Without a project name, `jac create` initializes the **current directory** and names the project after it (like `cargo init` / `uv init`). Pass a name to create a subdirectory instead (`jac create myapp`).

`--kind` and `--use` are mutually exclusive: `--kind` picks a built-in kind template; `--use` loads a custom template (published `org/name`, directory, `.jab`) or a named variant.

## Project kinds and what each scaffolds

`--kind` accepts any of the 12 project kinds -- **all built into `jaclang` core**, so none require a separate plugin install. (The full-stack client/desktop kinds were folded in from the former `jac-client` / `jac-desktop` plugins.)

| `--kind` | Provider | `jac run` does | Entry-point |
|---|---|---|---|
| `cli` *(default)* | core | execute the script | `main.jac` |
| `cli-native` | core | native-compile + run (JIT) | `main.jac` |
| `native-binary` | core | build a binary into `dist/` | `main.jac` |
| `native-lib` | core | build a `.so`/`.dylib`/`.dll` | `main.jac` |
| `service` | core | serve headless API (no client) | `main.jac` |
| `service-mesh` | core | serve microservice | `main.jac` |
| `py-package` | core | build a wheel into `dist/` | `lib.jac` |
| `js-package` | core | build an npm tarball into `dist/` | `lib.jac` |
| `web-app` | core | serve app (dev mode) | `main.jac` + `endpoints.jac` |
| `web-static` | core | serve client-only page | `main.jac` |
| `mobile` | core | build the mobile app | `main.jac` |
| `desktop` | core | run the OS-webview app | `main.jac` |

Named variants (selected with `--use`, not `--kind`) layer on a kind:

| `--use <variant>` | Kind | Provider | What it adds |
|---|---|---|---|
| `jac-shadcn` | web-app | jaclang (built-in) | shadcn `components/ui/`, `lib/utils.jac` (`cn()`), themed `global.css`, `[jac-shadcn]` block |

The `cli` template's `main.jac` is a minimal `with entry { ... }` stub - it does **not** pre-wire endpoints; use `--kind service` for a server, or add `node`/`walker:pub` declarations yourself (see `jac-sv-endpoints`).

## Choosing a UI method

| Method | When to use | How to scaffold |
|---|---|---|
| Standard (plain Jac JSX + Tailwind) | Full control, no pre-built primitives, research spikes | `--kind web-app` (or `--kind web-static` for client-only) |
| jac-shadcn | Production UI with 53 accessible primitives, fast iteration | `--use jac-shadcn` |

Detect from an existing project: check `jac.toml` for a `[jac-shadcn]` section, or look for a `components/ui/` directory. **Do NOT mix methods** - raw HTML form elements in a shadcn project ignore available primitives; importing `components/ui/` primitives in a non-shadcn project fails with unresolved module errors.

## Always do this before scaffolding

The behavior depends on which form you use:

- **No-name form in cwd** (`jac create`): refuses if you are already inside a Jac project - `Already in a Jac project: .../jac.toml. Use --force to reinitialize.`
- **Named form** (`jac create myapp`): refuses if `myapp/` already exists - `Directory 'myapp' already exists. Use --force to overwrite.`
- **Named form run INSIDE an existing project** (`cd myproj && jac create other`): **nests silently** - it happily creates `myproj/other/` with its own `jac.toml`. This is the one case with no guardrail.

So before running the named form:

1. List the workspace contents - see what's already there
2. If `jac.toml` is present at the workspace root, **do NOT scaffold a new project** - extend the existing one in place instead
3. If the workspace is empty, then `jac create` is safe

## Post-scaffold checklist

After `jac create`:

1. `cd <project>`
2. Dependencies: `jac create` already runs a full `jac install` (Python + npm)
   unless you passed `--skip` / set `JAC_CLIENT_SKIP_NPM_INSTALL`. If you
   skipped, or you edited `jac.toml` deps afterward, run `jac install`.
3. **Verify the scaffold compiles**: `jac check .` (then `jac run main.jac` for backend projects)
4. **Run the project**: a bare `jac run` (no filename) dispatches on the project's `kind` in `jac.toml` - execute / serve / build as appropriate (`jac run --show` prints the plan first). For web-app, `jac run --dev` runs the server with hot reload. `jac serve` is not a command - it hard-errors.
5. QA in a headless browser with `jac browse`: `jac browse open localhost:8000`, `jac browse snapshot`, `jac browse click @e5`, `jac browse close`. See `jac-fullstack-patterns` for the full loop.

## Make your own template

Any Jac project becomes a template by adding a `[jacpack]` section to its `jac.toml`; `{{name}}` placeholders in files are substituted at create time. To publish it, give it a scoped name and a version:

```toml
[jacpack]
name = "acme/starter"
version = "1.0.0"
description = "My custom project template"
```

```
jac create --list                      # registered kinds and named variants
jac create app --use ./my-template/    # use a template directory directly
jac build --as jab                     # in the template dir: build acme-starter-1.0.0.jab
jac publish                            # publish it to the package index
jac create app --use acme/starter      # anyone: create from the published template
```

Templates from the index cannot run a post-create hook.

All non-`[jacpack]` sections of the template's `jac.toml` become the created project's config.

## Pitfalls

- **Generate `jac.toml` via `jac create`, then edit specific sections as needed** - load `jac-config` for the full section map (`[serve]`, `[scripts]`, `[check.lint]`, ...) before hand-editing.
- **Match the template to the user's actual need.** Picking `web-app` for a UI-only spike adds unused server scaffolding; picking `web-static` for an app that needs persistence forces a later migration.
- **Don't scaffold into a non-empty workspace.** The named form inside an existing project nests silently (see above); inspect the workspace first and extend an existing project instead.
- **Setting `JAC_CLIENT_SKIP_NPM_INSTALL=1` (or `jac create --skip`)** skips the
  create-time Python + npm install - convenient for offline scaffolding, but
  you'll need `jac install` before running.
- **Project-name argument is optional.** Omit it to scaffold in cwd; pass a name to create `cwd/<name>/`.
</skill>

<skill name="jac-testing">
Tests are first-class language blocks written alongside the code they test - `jac run` ignores them; `jac test` runs them. All checks are plain `assert` statements, with an optional message: `assert user.is_valid(), f"bad user: {user.name}";`.

```jac
obj User {
    has name: str, email: str;

    def is_valid() -> bool { return "@" in self.email; }
}

test "user is valid" {
    user = User(name="Alice", email="alice@example.com");
    assert user.is_valid();
}
```

## Running tests

```
jac test main.jac                 # all tests in a file
jac test                          # all tests in current directory
jac test -d tests/                # all tests in a directory
jac test main.jac -t "my test"    # one test by name (quote multi-word names)
jac test -d tests/ -f "user*"     # filter test FILES by Unix pattern
jac test main.jac -x              # stop on first failure
jac test main.jac -m 3            # stop after 3 failures
jac test main.jac -v              # verbose (one line per test)
```

A `test "some name"` block becomes unittest case `test_some_name` (spaces -> underscores). Defaults live in the `[test]` section of jac.toml (`directory`, `filter`, `verbose`, `fail_fast`, `max_failures`).

## File naming - two traps

- **Never name files `test_*.jac`** (e.g. `test_utils.jac`) - the `test_` prefix collides with Python's test-module import machinery. Use `utils_tests.jac`, or the annex form below.
- **Calling a `def:priv` endpoint from a `.test.jac` annex draws `W2037`** ("private to module") - the annex counts as a separate module for access modifiers even though it sees the declarations. Warning-only; tests still run. For a clean `jac check`, put those tests in the main file or use in-file `test` blocks.
- **`<mod>.test.jac` is an ANNEX, not a standalone file.** Like `.impl.jac`, it attaches to a same-basename module: `people.test.jac` pairs with `people.jac`, and you run `jac test people.jac`. A `.test.jac` with no base module fails with `No module named '<mod>'`. The annex sees the module's declarations without imports - ideal for keeping tests out of the main file.

## Graph state: parallel workers + a persisted root

Verified behavior: `jac test` runs test blocks **in parallel across isolated workers**, so tests in one file do NOT share in-memory graph state and do NOT run in declaration order (no CLI flag forces serial; set `JAC_TEST_JOBS=0` in the environment or `test_jobs = "0"` under `[dev]` in `jac.toml` when you need it). Anything hung off `root` still **persists to `.jac/data` between runs**. Two consequences:

- Never rely on one test seeing nodes another test created in the same run - each test builds and asserts on its own data.
- A green suite can go red on re-run because last run's persisted nodes are still there - or crash with `NodeAnchor <id> is not a valid reference` when stale persisted anchors meet recompiled code.

Use isolated graph fixtures and remove only the nodes each test creates. Filter assertions by a unique test identifier instead of counting all nodes on `root`. For storage or schema failures, follow `jac-debugging`; clearing project directories is not a substitute for test isolation.

## Testing walkers: spawn + `.reports`

```jac
node Person { has name: str; has age: int; }

walker FindAdults {
    can check with Root entry {
        for p in [-->][?:Person] {
            if p.age >= 18 { report p; }
        }
    }
}

test "finds adults only" {
    root ++> Person(name="Alice", age=30);
    root ++> Person(name="Bob", age=15);
    result = root spawn FindAdults();
    assert len(result.reports) == 1;
    assert result.reports[0].name == "Alice";
}
```

The spawn expression returns the walker instance; every `report` it made is in `result.reports` (a list, in report order). Assert graph shape directly too: `assert len([root-->]) == 2;`, `assert alice in [root ->:Friend:->];`.

## Expecting an exception

`testraises` is ambient - no import:

```jac
test "divide by zero raises" {
    with testraises(ZeroDivisionError) {
        divide(10, 0);
    }
}
```

Bind it to inspect the exception, or pass `` `match `` to require a message
pattern (`match` is a Jac keyword, hence the backtick):

```jac
test "reports the offending name" {
    with testraises(ValueError) as ei {
        parse("bad input");
    }
    assert "bad input" in str(ei.value);
}

test "rejects an unknown target" {
    with testraises(RuntimeError, `match="no native parser") {
        compile_native(src);
    }
}
```

An exception of an unlisted type propagates rather than being swallowed, and a
block that raises nothing fails with `DID NOT RAISE`.

## Skipping and failing outright

`testskip` and `testfail` are ambient too. `skip` alone is a Jac keyword (the
walker skip statement), hence the `testskip` spelling:

```jac
test "needs a C toolchain" {
    import shutil;
    if not shutil.which("gcc") {
        testskip("gcc not installed");
    }
    build_shared_lib();
}

test "unreachable branch" {
    if unexpected_state() {
        testfail("parser produced a node with no location");
    }
}
```

## Parameterized tests

`parametrize()` registers one test per input, in a `with entry` block:

```jac
import from jaclang.testing.test { parametrize }

def _test_square(pair: tuple[int, int]) {
    assert pair[0] ** 2 == pair[1];
}

with entry {
    parametrize("square", [(2, 4), (3, 9), (0, 0)], _test_square);
}
```

Each case runs and reports independently (`square_0`, `square_1`, ...); pass `id_fn=` to name cases from their parameter.

## In-process endpoint tests: JacTestClient

For testing served endpoints (`walker:pub` / `def:pub`) without starting a real server, use `JacTestClient`:

```jac
import tempfile;
import from jaclang.testing.testing { JacTestClient }

test "task crud" {
    client = JacTestClient.from_file(
        "app.jac", base_path=tempfile.mkdtemp()
    );
    try {
        client.register_user("testuser", "password123");
        resp = client.post("/walker/CreateTask", json={"title": "My Task"});
        assert resp.ok and resp.status_code == 200;
        assert len(client.post("/walker/GetTasks").json()["reports"]) == 1;
    } finally {
        client.close();
    }
}
```

Give each test its own `base_path` to keep persisted graphs isolated. Also available: `get/put/request`, `login`, `set_auth_token`, `resp.data` (unwrapped envelope), `client.reload()` (HMR).

## Pitfalls

- **`-f` filters test FILES (Unix glob on filenames), `-t` selects one test by name.** They are not interchangeable. `-t` without a filepath/directory is an error.
- **LLM-powered functions**: don't hit a real model in tests - use `MockLLM` with canned outputs (see `jac-by-llm`).

## See also

- `jac-debugging` - the check/fix loop, stale-cache triage (`jac clean` scopes vs the global `~/.cache/jac`)
- `jac-config` - `[test]` defaults, `[scripts]` (`test = "jac test -v"`)
- `jac-walker-patterns` - report/reports semantics being asserted here

Deep dive bundled with the CLI: `jac guide reference/testing` (full test-runner reference).
</skill>
</jac_reference>
