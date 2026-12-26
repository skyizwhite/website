# Working on website

A server-rendered personal site in Common Lisp. Start with
[README.md](README.md).

## How a change is made

A change to Lisp code goes through cl-mcp, the Lisp process an agent has.

1. **Start cl-mcp**: `fs-set-project-root` on the working tree, then
   `load-system` with `website-tests`.
2. **Write the test first** when the change is to logic `tests/` can cover, and
   see it fail: `run-tests` on that test file's system.
3. **Change the code** until the same `run-tests` passes. Lisp is edited by form,
   with `lisp-patch-form` for a part of one and `lisp-edit-form` for a whole one:
   neither writes a form whose parentheses do not balance, as an edit of the text
   can. Code is tried with `repl-eval` before it is written.
4. **Look at the page** when the change shows there, with the server in cl-mcp
   and agent-browser.
5. **Run `just test`** before a commit.

## The REPL is cl-mcp

`.mcp.json` starts [cl-mcp](https://github.com/cl-ai-project/cl-mcp) with the
libraries `qlfile.lock` pins, and gives an agent a Lisp process that stays
loaded. `just install` compiles it beforehand.

The tests are run in two ways, each for its own purpose:

- **Through cl-mcp, while working.** Only what was edited is loaded again, and a
  failure comes with its values. The process keeps what it was given: a function
  deleted from the source still answers, and a test that should fail can pass.
- **With `just test`, before a commit.** It starts a new process, which holds
  only what the source defines. It decides whether a change passes, and a pass
  through cl-mcp does not stand in for it.

Using cl-mcp:

- `run-tests` takes one test file's system, as `website-tests/lib/contact`, or
  `website-tests` for all of them.
- A new test file is added to `:depends-on` in `website-tests.asd`; one that is
  not there is not run by `just test`.
- After a package or an exported symbol is moved, renamed or deleted, the process
  still has the old one. `pool-kill-worker` gives a new process, to be loaded
  again as at the start; a server running in the old one ends with it.
- `.env` is read as `website` loads, and names a real koya space and Redis.
  `website/koya:deploy` and `website/koya:deploy-schema` change that space's
  schema, and sending the contact form sends an inquiry: do these only when the
  user asks.

A change to a page is looked at with the server in cl-mcp:

1. Run `just build` if a class is new or there is no `dist.css` yet. Then
   `load-system` with `website`, which `website-tests` does not load whole, and
   evaluate `(website:start)`. It listens on `localhost:3000`, the port `just dev` uses
   too. Likes need Redis, started with `mise run redis`.
2. After an edit, evaluate `(website:reload)`. Pages and API files added and
   removed are included; an action that was deleted stays until the process ends.
3. Reload the page in agent-browser.
4. Evaluate `(website:stop)` when done.

## Conventions

- **Each file is a package**: `website` and `website-tests` are package-inferred
  systems, so a file under `src/` or `tests/` is a package and its
  `:import-from`s are its dependencies.
- **`src/` and `tests/` have no comments and no docstrings.** What a check means
  goes in its `testing` or `ok` description.
