# Shell Hygiene

## Index Entry
- **Summary**: Portable, prompt-free, low-output shell idioms (no heredocs or inline scripts, chmod-and-execute, NUL-separated git paths, ask for the output you need) plus the read-only allowlist CWF seeds at init.
- **Applies-when**: a change writes, documents or generates a shell command line, alters how much output one emits into the conversation, or alters the seeded read-only allowlist.

No `Applies-to` glob: a command line can be authored in a script, a skill, a doc or a
workflow file, so any honest glob would match essentially the whole repo and buy nothing.

Conventions for running shell commands under the Claude Code harness: prefer
idioms that neither trip blocking permission prompts, sacrifice POSIX
portability, nor spend context on output nobody asked for, and understand the
read-only command allowlist CWF seeds at init.

This doc owns only the rules not documented elsewhere; it links the surfaces
that already cover the rest rather than restating them.

## Prompt-free, portable command idioms

- **No heredocs or inline scripts.** Do not feed a heredoc, `perl -e '…'`, or
  `python -c '…'` to the Bash tool. Write the script to this task's scratch
  directory (`.cwf/docs/conventions/tmp-paths.md`) with the Write tool, then run
  it from there. Inline programs trip permission prompts and are unreviewable.

  **This does not apply to an agent whose Bash is bounded** (`agent-scope`). That
  route requires writing a file and then executing it, and a bounded agent holds
  no write tool and no permit for an arbitrary executable — so instructing it to
  "write a script to scratch and run it" is instructing it to do something it
  cannot do. A bounded agent uses `Read`/`Grep` and the permits it has; see
  `.cwf/docs/conventions/subagent-tool-selection.md` § "Tiers 3" — what a bounded
  Bash can and cannot reach.
- **`chmod +x && ./script`, not `perl script` / `bash script`.** Once a script
  is on disk, make it executable and run it directly — the shebang selects the
  interpreter. Invoking the interpreter by name is a compile-then-run Windows
  idiom POSIX does not need.
- **No `perl -c` / `bash -n` pre-check.** This is a POSIX-only project; there is
  no compile-before-run step. Make the script executable and run it.
- **Avoid command substitution that trips a prompt.** A `$(…)` or backtick
  inside a Bash-tool command can trigger a blocking permission check even when
  the outer command is harmless — e.g. `cd "$(git rev-parse --show-toplevel)"`
  when the cwd is already the repo root. Drop the substitution, or split the
  step so the substitution runs where it is actually needed.
- **Ask for the output you need, not all of it.** Prefer a command's own quiet or
  summary mode over emitting a full log and reading past it. Output volume is a
  context cost, not just noise — see
  `.cwf/docs/workflow/stop-hooks-framework.md` for why it is paid on every later
  turn rather than once. Record the quiet form **as the invocation**, so the next
  reader does not spend a turn discovering it:
  - The test suite — run the command your project documents, in its quiet form (for
    `prove`, `-Q` prints only failure diagnostics and the summary). Do **not** add
    `-v` unless diagnosing a named failure, then scope it to that file
    (`prove -v t/taskpath.t`).
  - `cwf-manage validate` — has **no** quiet option, and its output is entirely
    diagnostic, so it is run as-is. Named here because "add a quiet flag" is the
    wrong instinct for it, not because one exists.
  - **Never quiet a diagnostic.** Integrity, hash, permission and version-mismatch
    warnings must stay reachable. Suppressing a signal to reduce output volume is
    the "surface security issues, never smooth them" failure in another costume.
    If a command has no way to trim routine output without also hiding warnings,
    keep it verbose — and never reach for a pipe or redirect to do what the flag
    would not.
- **Free text goes in a file.** A value a model composes from prose (a task
  description, a commit message, a backlog title or body) never goes on the
  command line. The Bash tool runs one shell string, so there is no argument
  array to pass it as: inside double quotes the shell runs `$(…)`, backticks and
  `$VAR`, and any quoting is the model's to get right on text it did not choose.
  Instead:
  1. `mkdir -m 0700 -p <scratch>/task-<N>`, with `<scratch>` from the `CWF PATHS`
     block;
  2. Write the text to a fixed name in that directory with the Write tool;
  3. run the helper's file form: `--description-file=`, `--message-file=`,
     `--<key>-file=`, or `git commit -F <path> && rm -f <path>`.

  The helpers read such a file only from the CwF scratch directory, and remove it
  once they succeed, so a stale file is never read as the next value.
- **NUL-separate git path output.** When a `git` subcommand emits paths for
  downstream parsing, pass `-z` and split on `\0` — filenames may contain
  spaces or newlines. (The full maintainer rationale lives outside the shipped
  tree; this one-line rule is the shipped form.)

Idioms that already trip prompts — `cat | grep`, `sed -n 'X,Yp'` line ranges,
`find … -exec`, `tee`, trailing `; echo EXIT: $?` — are catalogued in the
subagent anti-pattern table; use the built-in tool named there instead of
duplicating the guidance:

- Anti-pattern table: `.cwf/docs/skills/cwf-agent-shared-rules.md#blocking-bash-anti-patterns`
- Full tool-tier rubric: `.cwf/docs/conventions/subagent-tool-selection.md`

## Launch subagents from the project root

A launched subagent **inherits the launcher's current working directory**. When a flow
fans out to subagents (e.g. a review MAP) while its cwd is *not* the root of the working
tree, each subagent then prefixes every Bash tool call with `cd <root> && …` to reach the
files — and because the harness matches each subcommand of a compound line independently,
that `cd` segment matches no allow rule and trips a blocking permission prompt on **every**
call. Reaching the tree root once, up front, means subagents inherit the right cwd and
their Bash calls raise no such prompt.

**Preflight before any fan-out.** Before the first launcher-side Bash call of a
subagent-launching flow, confirm your cwd is the working-tree root. Every CWF phase already
runs `.cwf/scripts/command-helpers/context-manager location`, which prints `Git worktree
root` and `Current directory`. If they differ, correct it with a **single standalone** call
— its own Bash invocation, nothing compounded onto it and not folded into the Agent launch:

    cd "<git-worktree-root>"

If that output has scrolled out of view, re-run
`.cwf/scripts/command-helpers/context-manager location` as its own standalone call to get
the path first, then `cd` — never fall back to a `$(git rev-parse …)` substitution.

Use the **worktree** root, not the injected `CWF PATHS` `project_root`: that is the *main*
repo root, so inside a linked worktree the two differ and `cd`-ing to the main root would
move you out of the tree under review (the changeset reviewers would then diff the wrong
tree). Quote the path so a space or metacharacter cannot split it. One standalone `cd` is
one approval that then holds for the rest of the turn — do not repeat it per launch.

This preflight is about the tree you are **already checked out in** (including a linked
worktree that is itself under review). It is **not** licence to `cd` into a *disposable*
`EnterWorktree` scratch tree — `.cwf/docs/conventions/worktree-process.md` (step 4) forbids
that, because a persistent shell cwd inside a tree that is later removed is the Task-172
data-loss mechanism that convention exists to prevent.

## The read-only command allowlist seed

`cwf-init` seeds a small set of read-only commands into the project's committed
`.claude/settings.json` (`permissions.allow`), alongside the `.cwf/` helper
entries. They run without a per-invocation confirmation prompt. The current
corpus is `ls`, `pwd`, `git status`, `git rev-parse` (as `Bash(<cmd>:*)`
prefixes) and `git branch --show-current` (an exact entry).

**Admission criterion.** A command qualifies only if it is read-only across the
*entire* argument space the `:*` glob admits — not merely as typically typed. A
`Bash(<prefix>:*)` rule auto-approves every argument string the prefix admits,
so an entry qualifies only when no flag or subcommand anywhere in its option
space can mutate state, execute an arbitrary child process, or do network I/O;
and only when the command is one this convention itself encourages.

**Excluded, with reason** — the near-neighbours that look safe but are not:

| Tempting entry | Why excluded |
|---|---|
| `git diff` / `git log` / `git show` (`:*`) | admit `--output=<file>` (file clobber) and `--ext-diff` (arbitrary exec) |
| `rg` (`:*`) | admits `--pre <cmd>` / `--pre-glob` (arbitrary child execution) |
| `grep` (`:*`) | read-only, but prefer the Grep tool — excluded for coherence, not safety |
| bare `git` (`:*`) | admits `git commit` / `push` / `branch -D` (mutation) |
| `find` / `sed` (`:*`) | admit `-exec` / `-delete` and `-i` (exec / in-place write) |
| `git branch` (`:*`) | admits `git branch -D` — hence the **exact** `--show-current` entry, not a prefix |

**Opting out of a seeded allow.** The durable opt-out is a rule in your **user**
(`~/.claude/settings.json`) or **project-local** (`.claude/settings.local.json`)
layer — `ask` to restore the confirmation prompt, `deny` to forbid the command
outright. Permission scopes merge (union) and `deny` outranks `ask` outranks
`allow`, so your stricter rule wins over the seeded `allow` regardless of
specificity. Deleting the entry from the committed `.claude/settings.json` is
**not** durable: the additive merge re-adds it on the next `cwf-init`.

**Harness matching caveat.** The read-only guarantee rests on how Claude Code
matches a `Bash(<prefix>:*)` rule against a command line. Shell operators are
handled safely — the harness splits on `&&`, `||`, `;`, `|`, `|&`, `&`, and
newlines and requires each subcommand to match a rule independently, so
`Bash(ls:*)` does not approve `ls; rm -rf x`. Redirection (`>`, `>>`) and
command substitution (`$(…)`, backticks) are not documented; if either were
auto-approved under a prefix rule it would be a harness-wide property of every
`allow` entry, not unique to this corpus. Because this corpus adds
high-frequency verbs (`ls`, `git status`), keep prompt-injection risk in mind
when reviewing untrusted input that reaches a shell.

**This corpus and the `agent-scope` permitted set are two different sets, with
different subjects.** This one is a *convenience* boundary over an **unbounded**
party — the main agent, which can run anything; the entries only decide what
runs without a prompt. The `agent-scope` permitted set
(`CWF::ToolCheck::Plugin::AgentScope::DEFAULT_RULES`) is a *capability* boundary
over a **bounded** party — a subagent, for which anything absent from the set is
denied outright. So an entry qualifying here is no argument for permitting it
there, and the reverse: `git status` is seeded here and is deliberately **not**
in the permitted set, because no bounded reviewer is instructed to run it.
The plugin keeps its own exclusion list beside its rules, for the same reason
this section keeps one; see the "SEPARATE SURFACE" note at
`.cwf/lib/CWF/ToolCheck/Plugin/AgentScope.pm:242-245`, which records the same
non-coupling for the generated `Bash(<helper>:*)` grants. Do not assume any two
of the three track each other.

## See also

- `.cwf/docs/conventions/tmp-paths.md` — per-task scratch directories for on-disk scripts.
- Task-220 tool-check enforcement — the deny-side blocklist seed complementing this allow-side seed.
