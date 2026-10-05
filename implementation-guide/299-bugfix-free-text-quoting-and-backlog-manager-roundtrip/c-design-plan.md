# free text quoting and backlog manager roundtrip - Design
**Task**: 299 (bugfix)

## Task Reference
- **Tracker ID**: internal-299
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/299-free-text-quoting-and-backlog-manager-roundtrip
- **Template Version**: 2.1
- **Review Anchor**: 6e39dd6ea39b82569a7fa347ed32b807043538d9
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Define architecture and design decisions for free text quoting and backlog manager roundtrip.
Requirements: `b-requirements-plan.md` FR1–FR9 and NFR1–NFR5. The canonical predicate is
restated here because every decision below depends on it: **a file is canonical when its
bytes equal the UTF-8 encoding of `serialize_tree(parse(file))`.**

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's `b-requirements-plan.md`:
`R1`–`R4` rank the outcome, these rank how to reach it. See
`.cwf/docs/workflow/workflow-steps/design.md` for how the two lists relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions

### D1 — Free text travels in a file, never on the command line
- **Decision**: every free-text value a shipped template carries is written by the model,
  with the Write tool, to a fixed-name file in this task's scratch directory. That is the
  `scratch` parent from the per-turn `CWF PATHS` block plus `/task-<N>`, created
  `mkdir -m 0700 -p` per `tmp-paths.md`. The command line names only the path. Argv carries
  only fixed tokens, task numbers, slugs, enum values and paths.
- **Rationale**: this is the only route that needs no escaping (FR2). Single-quoting fails on
  two apostrophes (the backlog entry's tested probe). Double quotes, heredocs and code-side
  escaping each fail on one of `"`, `\`, `EOF` or a leading `-` (FR1 probe). A file's bytes
  are never parsed by a shell.
- **Trade-offs**: one Write per command, plus the convention's idempotent `mkdir`, which
  `/cwf-new-task` already runs once per task (NFR2: no new prompt, because the Write tool
  writes to scratch without prompting). Alternative rejected: a PreToolUse hook that screens
  composed commands. It detects rather than prevents, and it is a separate backlog item.

### D2 — One reader for free-text files: `CWF::Common::read_free_text_file`
`read_free_text_file($path, %opt)` returns the decoded value or dies with
`[CWF] ERROR: <caller>: <flag>: <cause>`. Options: `single_line => 0|1`, `flag => '--…'`
(for messages). It **composes existing primitives** rather than re-implementing them. In
order:

1. **Base check.** It gets the scratch parent from `_scratch_levels(create => 0)`, which
   refuses a symlinked level. It then requires `owned_and_private` on both levels
   (`$SCRATCH_BASE` and the `cwf<dashed>` parent): a directory, not a symlink, owned by this
   euid, no group or other bits. A foreign or loosened base is refused by naming the level:
   surface it, never smooth it.
2. **Containment.** `path_contained($path, $parent)`. **The only base is the scratch
   parent.** The repository is *not* a base: no shipped template writes anywhere else, and
   the git root holds untracked secrets (`.git/config` remote URLs, `.env`, local config
   files) that must not be copyable into a commit or entry. Existence is tested first, so a
   missing file reports `no such file (did the Write land?)`, never a containment refusal.
3. **Open and read.** `read_regular($path, max => 65536)` does this with `O_NOFOLLOW |
   O_NONBLOCK`, checks "regular file" on the open handle, applies the size cap, and detects
   short reads. Then the `@st` it returns must show owner uid == `$>` (on the handle, not
   the path). That closes the check-to-open swap.
4. **Decode**: strict UTF-8 (`FB_CROAK`), as `_read_bounded_text` already does.
5. **Characters.** There is one class, `$LINE_BREAKING = qr/[\p{Cc}\p{Zl}\p{Zp}]/`, moved
   from `template-copier-v2.1:88` into `CWF::Common` (exported). The copier imports it, so
   the inline and file forms of `--description` share one predicate.
   - Multi-line values refuse `$LINE_BREAKING` except `\t` and `\n`.
   - `single_line` values refuse `$LINE_BREAKING` outright.
6. **Trailing newline**: exactly one trailing `\n` is removed before step 5's single-line
   test.
7. **Empty**: an empty or whitespace-only value is refused for every key, which matches the
   inline `--description=(.+)`. An entry with no body is not a valid `add`.

**Bound scope, recorded as a deviation from NFR4's wording.** NFR4 says "per-task scratch".
The bound here is the per-project scratch parent, i.e. every task's leaf. `backlog-manager`
has no task argument to scope by. Every leaf is the same user's own 0700 tree, and reading a
sibling task's file is not an exfiltration path. This is recorded for the owner rather than
narrowed per helper.

### D3 — Which flags gain a file form
| Helper | Free-text value | New option | Shape |
|---|---|---|---|
| `template-copier-v2.1` (via `task-workflow create`, which `exec`s it with argv unchanged) | `--description` | `--description-file=PATH` | single line |
| `cwf-checkpoint-commit` | positional why-message | `--message-file=PATH` in its `GetOptions` spec; exactly one of positional or option | multi-line |
| `backlog-manager` | `title`, `body`, `status`, `identified-in`, `note`, `exact-title` | `--<key>-file=PATH` | `body`: multi-line; others: single line |
| `git commit` (retrospective, squash, manual checkpoint templates) | message | `git commit -F PATH` | multi-line |

- **`backlog-manager`** generalises its existing `--body-file`.
  - `%FREE_TEXT_KEYS` maps each key to its shape and the subcommands that take it.
  - `parse_args` only *records* `--<key>-file` paths. It refuses a `--*-file` option whose
    key is not in the table, naming the flag, so a misspelt `--titel-file` is never silently
    ignored. It also refuses giving both `--<key>` and `--<key>-file`.
  - Resolution through `read_free_text_file` happens after dispatch and after the `--help`
    check, and only for keys the chosen subcommand takes.
  - `cmd_add`'s own `--body-file` branch is deleted, so there is one route.
- **Removed, not left dead**: `CWF::ArtefactHelpers::validate_read_path_allowlist`, its
  export, its import in `backlog-manager:26`, and its tests (`t/artefacthelpers.t:294-310`).
  Its only production caller is the deleted branch.
- **OD2 reverses Task 140's decision**, deliberately. Task 140 reasoned that a location bound
  on `--body-file` "defends against nothing the filesystem doesn't already enforce". That
  holds when the caller is the file's owner choosing a path. It does not hold for a
  prompt-injected model choosing a path: the filesystem lets the user read their own
  credentials, and `add` would copy them into a committed `BACKLOG.md`. The threat is
  exfiltration into committed artefacts, which is not something file permissions govern. The
  Task 140 tests (`t/backlog-manager.t:509-561`, including the `Task140-pos` `/tmp` case)
  change deliberately: an out-of-scratch path is now refused, and the positive case reads
  from the scratch parent.
- **The inline forms stay.** `--description=`, the positional why-message and `--title=` remain
  valid for tests, scripts and humans at a terminal. The defect is in what the *templates*
  tell a model to do, and the templates switch to the file form.
- **`cwf-checkpoint-commit`**: `--message-file` joins `co-developed-by` in `GetOptions` (the
  existing `no_auto_abbrev` config applies). It needs `@ARGV == 2` with the option and
  `== 3` without, and giving both is a usage error. The 72-column wrap still applies. That
  is FR1's one named transformation for this surface.
- **`git commit -F` is outside NFR4's bound, by decision.** Git reads any file it is given.
  The bound exists to stop *CwF helpers* becoming a copy-into-artefact primitive. The
  templates name a fixed scratch path, and a model that wants to read another file can
  already do so with its own tools. The named transformation is git's default `whitespace`
  cleanup with `-F` and no `-e`: leading/trailing blank lines and trailing whitespace are
  stripped, and blank runs are collapsed. The FR1 probe contains none of these, so it lands
  byte-equal.
- **Help text is part of the change**: the usage strings of `template-copier-v2.1`,
  `cwf-checkpoint-commit` and `backlog-manager` (`usage_main` and each subcommand's usage)
  list the file forms wherever the inline forms appear.

### D4 — One-shot files and shipped wording
- **Inputs are consumed.** Fixed names (`why.txt`, `commit-msg.txt`, `description.txt`,
  `title.txt`, `body.txt`) are reused across phases. A skipped or refused Write would
  otherwise feed the previous phase's text into a commit, and the Write tool refuses to
  overwrite a file it has not read. So:
  - each helper unlinks the file it read, after its write or commit succeeds (never on
    failure, so a retry still has its input);
  - the `git commit -F` templates end `&& rm -f <path>`;
  - a re-run with no fresh Write fails `no such file`.

  The helper unlinks only a path that passed D2's containment, so the unlink is bounded too.
- **Each rewritten template reads**:
  - take `scratch` from the `CWF PATHS` block;
  - `mkdir -m 0700 -p <scratch>/task-<N>` (idempotent);
  - Write the value to `<scratch>/task-<N>/<fixed-name>`;
  - run the command with `--…-file=<that path>`.

  No path is ever composed from text.
- **`shell-hygiene.md` § "Single-quote free text"** (a bold bullet lead, not a heading) is
  rewritten in place as "**Free text goes in a file.**", with the rule above:
  - single quotes are for fixed values only;
  - the `'\''` instruction is removed (FR2).

  Its citers link to the parent heading's anchor (`#prompt-free-portable-command-idioms`),
  which stays valid. The quoted bullet name is updated at each citer:
  `.cwf/docs/skills/checkpoint-commit.md:16`, `.claude/skills/cwf-new-task/SKILL.md:113`,
  plus whatever the FR3 search finds.
- **`.claude/skills/cwf-backlog-manager/SKILL.md:20` and `:88`**: "list-form arguments" is
  replaced by the property:
  - free text is passed by `--<key>-file`, never interpolated;
  - lookups prefer `--id=SLUG` (slug characters only) over `--exact-title`.

  This is FR4.
- **Template sites** (switched to the file form): `checkpoint-commit.md:13`, `:35` and `:175`;
  `retrospective-extras.md:89` and `:166`; `.claude/skills/cwf-new-task/SKILL.md:111` and
  `.claude/skills/cwf-new-subtask/SKILL.md:91`. In `cwf-new-task`, the scratch `mkdir`
  moves before `task-workflow create` (it is in Step 5 today), because the description file
  is written first.
- **`retrospective-extras.md` Step 8.2/8.3** currently instruct hand-editing BACKLOG.md with
  legacy `**Task-Type**:` paragraphs, the most direct way an adopter produces a non-canonical
  file. They are rewritten to `backlog-manager add`/`retire` with the file forms. This was
  found while enumerating for FR3.

### D5 — One canonical predicate: `CWF::Backlog::canonical_diff`
- **Decision**: `canonical_diff($tree)` returns `undef` when canonical. Otherwise it returns
  `{ line => N, got => '…', want => '…' }` for the first differing line, numbered against the
  file. It compares `join('', @{$tree->{_source_lines}})` with `serialize_tree($tree)`. Both
  are already in hand after a parse, so there is no re-read and no second parse (NFR1).
- **Gating: only on a clean parse.** GLOBAL-001 (BOM, CRLF), GLOBAL-002 and structure errors
  each block `normalise` (`_normalise_one` dies on any parse error), and `_source_lines`
  keeps `\r`. So both GLOBAL-003 and the mutator refusal are emitted **only when the parse
  produced no errors at all**, which is exactly normalise's precondition. Otherwise the
  blocking rule is what gets reported, and "run normalise" is never advised for a file it
  would refuse.
- **Used by**:
  - `validate`: new rule **GLOBAL-003**, severity `error` (OD1). Its message:
    `not in canonical form at line N (expected: «want»; found: «got») — run
    \`backlog-manager normalise\` to fix blank-line placement; no text changes` (FR6, FR7,
    NFR2).
  - **Mutators** (FR9): `assert_structure` runs before every write in `add`, `modify`,
    `delete` and `retire` (both files in `retire`). It gains the same check, so a
    non-canonical file is refused before mutation with the same message.
  - `normalise` (D6).
- **Echoed text is made printable.** `got`, `want` and entry titles reach model-read
  stderr/stdout. They pass through the existing `CWF::Common::printable` (exported) before
  printing, so a control or escape byte in a hand-edited file cannot forge a report line.
- **The live test stays independent.** `t/backlog-roundtrip-live.t` keeps its own
  parse→serialise→compare. A test that restates a property is a verifier, not a second
  definition. Producer/verifier diversity is the point, and changing the test is how it would
  get relaxed. This narrows NFR3's "the live test calls it", as a recorded design-time
  deviation.

### D6 — `normalise`: whitespace repair everywhere, legacy conversion only on legacy entries
- **Legacy entry** = an entry with **no** `###` metadata, which is what the parser returns
  for a pre-heading-tree entry. `_canonicalise_entry_inplace` runs only on such entries.
  - An entry already carrying heading-tree metadata is never scanned for `**Key**:` or `---`,
    so the live file's 140 bold-lead prose lines and its one `---` cannot be touched (FR8).
  - `_canonicalise_intro` runs only when at least one legacy entry exists.
- **Whitespace repair** needs no new code, because writing the parsed tree emits canonical
  blank-line placement. `changed` = (any legacy entry converted) or (`canonical_diff`
  defined).
- **Early return first**: nothing legacy and `canonical_diff` undefined → "already
  canonical", nothing written.
- **Report** (FR8):
  - The entry count is the number of entries whose serialised form differs from their source
    lines.
  - Sizes are `length(encode('UTF-8', …))` on both sides, so "after" equals the written
    file's size.
  - `--dry-run` prints one line per changed entry (printable title, first differing line).
    That is FR7's "show what it changes".
  - The AC5a–d gates are unchanged.

### D7 — `add` builds its entry by parsing, so ordinary Markdown lands canonical
- **Decision (FR5 branch: accept)**: `cmd_add` composes the entry's text (heading, metadata
  lines, blank, body) and runs it through `parse_tree_string(…, 'backlog')`. It requires:
  - exactly one entry and no errors;
  - the parsed **title** equal to the supplied title;
  - **every metadata (key, value) pair** equal to the supplied pairs, in order.

  Only then does it call `add_entry` with the parsed entry.
  - A `### Sub` in the body becomes a real subsection, and its following blank line is trimmed
    by the same rule as everywhere else. The result is canonical, and its text is the body
    less that blank line.
  - Anything the parser would read differently is refused, naming the field or the body line
    and what to change:
    - a level-1/2 heading in the body;
    - a body opening with `### Key: value` (hoisted into metadata);
    - a value with trailing whitespace;
    - a title the parser trims.
- **Rationale**: the parser is the single authority on the tree, so `add` cannot construct
  something it would read back differently. The `write_tree` round-trip refusal remains as a
  backstop.
- **Why accept rather than refuse**: a blank line after a heading is ordinary Markdown. The
  canonical form differs only in spacing, the text is preserved, and the SKILL says so.

## System Design

### Component Overview
- **`CWF::Common`**:
  - `read_free_text_file` (new), which composes `_scratch_levels`, `owned_and_private`,
    `path_contained`, `read_regular` and a strict decode;
  - `$LINE_BREAKING` (moved from the copier).
- **`CWF::Backlog::canonical_diff`** (new): the canonical predicate and first-difference
  locator.
- **`CWF::ArtefactHelpers`**: `validate_read_path_allowlist` removed.
- **`backlog-manager`**:
  - `parse_args` records `--<key>-file`, with unknown keys refused;
  - per-subcommand resolution;
  - `assert_structure` checks canonical form;
  - GLOBAL-003 via the validators;
  - `cmd_add` parses its entry;
  - `normalise` is scoped to legacy entries with byte-accurate reporting;
  - help text updated;
  - consumed input files are unlinked.
- **`template-copier-v2.1`**: `--description-file`; imports `$LINE_BREAKING`; help text;
  unlink.
- **`cwf-checkpoint-commit`**: `--message-file`; help text; unlink.
- **Shipped docs/skills**: `shell-hygiene.md`, `checkpoint-commit.md`,
  `retrospective-extras.md`, and the `cwf-new-task`, `cwf-new-subtask` and
  `cwf-backlog-manager` SKILLs, plus whatever the FR3 search adds.

### Data Flow
1. **Free text**:
   1. The model ensures `<scratch>/task-<N>` exists (0700).
   2. It Writes the fixed-name file.
   3. It runs the helper with `--…-file=PATH` (or `git commit -F PATH && rm -f PATH`).
   4. `read_free_text_file` checks the base, containment, the open handle, decoding,
      characters and emptiness.
   5. The value lands in the artefact, and the helper unlinks the file.
2. **Backlog mutation**:
   1. Parse.
   2. `assert_structure`: structure first; then, on a clean parse, `canonical_diff`. On a
      failure it refuses with the line and the repair.
   3. Mutate.
   4. `write_tree` (round-trip backstop), then the atomic write.
3. **Validate**: parse → existing rules → GLOBAL-003 on a clean parse → printable report.
4. **Normalise**: parse → convert legacy entries → decide `changed` → report per entry →
   write (unless dry-run).

## Interface Design

### CLI
- `template-copier-v2.1 … (--description=DESC | --description-file=PATH)`: exactly one.
- `cwf-checkpoint-commit <task-id> <phase-letter> (<why-message> | --message-file=PATH)
  --co-developed-by=…`
- `backlog-manager <sub> … --<key>-file=PATH`, for `<key>` in that subcommand's set. An
  unknown `--*-file` key is refused, and so is `--<key>` given with `--<key>-file`.
- Every refusal begins `[CWF] ERROR: <helper>:` and names the flag, or the file and line.

### Data Models
- The `canonical_diff` result is `undef` or `{ line => Int (1-based, file numbering),
  got => Str, want => Str }`. `got` and `want` are single lines without a trailing newline,
  or `«end of file»`. They pass through `printable` when output.
- A GLOBAL-003 error has the existing shape `{ file, line, rule => 'GLOBAL-003',
  severity => 'error', message }`.

## Constraints
- Core Perl only, `use utf8;`, `#!/usr/bin/env perl`. Hash-tracked:
  - `backlog-manager`, `template-copier-v2.1` and `cwf-checkpoint-commit` (scripts with
    recorded modes);
  - `.cwf/lib/CWF/Common.pm`, `.cwf/lib/CWF/Backlog.pm` and `.cwf/lib/CWF/ArtefactHelpers.pm`;
  - the registered SKILLs and docs.

  Each change gets a same-commit `script-hashes.json` refresh, and scripts are restored to
  their recorded mode.
- No change to `t/backlog-roundtrip-live.t`'s assertion.
- No live `BACKLOG.md`/`CHANGELOG.md` rewrite is expected. Both are canonical today, and D6
  stops normalise touching them. If exec finds otherwise, the diff is shown before any write.

## Owner Decisions Taken by Default (for review)
- **OD1**: GLOBAL-003 is an `error`. CI already fails on the same condition, and the
  message carries the repair, which is only advised when `normalise` can perform it.
- **OD2**: the existing `--body-file` is bounded to scratch, which reverses Task 140 for the
  reason given in D3.
- **Deviation**: the bound is the per-project scratch parent, not the per-task leaf (D2).

## Decomposition Check
- [ ] **Time**: >1 week? No.
- [ ] **People**: >2 people? No.
- [x] **Complexity**: 3+ concerns? Two areas, seven decisions, one shared reader.
- [ ] **Risk**: isolation needed? No.
- [x] **Independence**: separable? Yes (D1–D4 vs D5–D7).

The owner asked for one task, so it stays one.

## Validation
- [x] Design review completed
- [ ] Architecture approved by team
- [ ] Integration points verified

## Plan Review — design

Plan revision reviewed: `a7a6c72621382b77138525edc6cb30ee8ac9e510`
Run key: `a7a6c7262138-1791200872`

### Security Review

**State**: findings

Summary: the free-text file bound accepts a symlinked or foreign-owned scratch base and any gitignored file under the repo (.git/config, .env), its control-char filter is weaker than the copier's, git commit -F is an unbounded read route nobody decided on, and new diagnostics echo raw backlog bytes

Report: `implementation-guide/299-bugfix-free-text-quoting-and-backlog-manager-roundtrip/plan-reviews/design/a7a6c7262138-1791200872/security.md`

### Best-Practice Review

**State**: findings

Summary: backlog-manager's hand-rolled arg parser would silently ignore a misspelt --<key>-file option, and the design never updates the three helpers' --help usage text for the new file options

Report: `implementation-guide/299-bugfix-free-text-quoting-and-backlog-manager-roundtrip/plan-reviews/design/a7a6c7262138-1791200872/best-practice.md`

### Improvements Review

**State**: findings

Summary: the new free-text file reader re-implements Common's existing safe-open reader and omits its size cap; the old body-file path check becomes dead code with no stated removal; the repository as a second allowed read location has no named caller

Report: `implementation-guide/299-bugfix-free-text-quoting-and-backlog-manager-roundtrip/plan-reviews/design/a7a6c7262138-1791200872/improvements.md`

### Robustness Review

**State**: findings

Summary: fixed reused scratch filenames let a skipped Write silently commit a stale message; normalise repair advice dead-ends on CRLF/BOM or other errors; missing file misreported as containment failure and empty values accepted; add verifies only metadata keys, not values or title

Report: `implementation-guide/299-bugfix-free-text-quoting-and-backlog-manager-roundtrip/plan-reviews/design/a7a6c7262138-1791200872/robustness.md`

### Misalignment Review

**State**: findings

Summary: new free-text reader leaves the existing --body-file read allowlist dead and silently reverses Task 140, rebuilds read_regular instead of reusing it, adds a fourth control-char class while claiming to match the copier's, and skips the tmp-paths 0700 mkdir step for scratch writes

Report: `implementation-guide/299-bugfix-free-text-quoting-and-backlog-manager-roundtrip/plan-reviews/design/a7a6c7262138-1791200872/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
- Built as designed, with two deviations recorded in f-: `entry_diff` exported
  rather than the script calling a private sub, and "normalisable" judged on the
  legacy-converted tree.

## Lessons Learned
- The design bound reads to the scratch parent; the leaf bound came from the f-
  security review. Where a reader deletes what it reads, bound it to the narrowest
  directory the producer writes, not the nearest one already validated.
