# Privacy reviewer and privgrep pre-commit hook - Design
**Task**: 317 (feature)

## Task Reference
- **Tracker ID**: internal-317
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/317-privacy-reviewer-and-privgrep-pre-commit-hook
- **Template Version**: 2.2
- **Review Anchor**: 252724cee4d6bed649120b8d5877204dc6776aff
- **Reviewers launched**: best-practice,improvements,misalignment,robustness,security

## Goal
Design the parts that keep private knowledge out of the repository and its history, to
the requirements in `b-requirements-plan.md` (FR1–FR6, NFR1–NFR5; its "Terms used
below" are used here unchanged: private location, private term, term match, clear and
ambiguous finding, finding identity, acceptance record, "private" answer, scanner
states, preserved report, body bound, round record).

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions
### Owner decisions taken in this phase (restated, not cited)
- **D-O1 Reviewer shape**: a deterministic *privacy step* runs before every review
  round, and judgement is a new read-only **privacy lens**, the sixth lens, across the
  round machinery (plan and exec rounds).
- **D-O2 CwF's own scanner**: CwF ships its own version of privgrep, named
  `cwf-privgrep` (no collision with a user's `privgrep`), Perl with core modules only,
  hash-tracked like every helper. It gains a `redact` mode and core rules that no
  acceptance entry can silence. CwF code never reads the term list; only the scanner
  does.
- **D-O3 Rewrite tool**: the history rewrite is a **shipped CwF helper**, hash-tracked,
  usable on any CwF repository, and **optional**: it runs only when a setting enables
  it (off by default).
- **D-O4 Layered settings**: user `~/.cwf/settings.json`, project `.cwf/settings.json`
  (tracked), local `.cwf/settings.local.json` (untracked); a later layer wins unless a
  key's own rule says otherwise. Built on the layered, trust-aware reading CwF already
  has in `CWF::ToolCheck` (`trusted_layers`, `resolve_activation`) and its ownership and
  mode check, not beside it (design-round 1, misalignment-1).
- **D-O5 Scanner selection**: `privacy.scanner` is `none`, `cwf` or `external`.
  `external` takes `privacy.scanner_path` (an absolute argv). `external` and its path are
  honoured only from the user or local layer, never from the tracked project layer (a
  tracked file naming a third-party command would run it in every clone); a project
  layer that selects `external` is refused, naming the setting. A project may select
  `none` or `cwf` and may set `privacy.required: true`, so a project's policy is never
  left out: it selects `cwf`, which every install has. The user or local layer may move
  up from `none`, never below a project's `privacy.required`.
- **D-O6 Protecting the local layer** (owner, design rounds 1–2): the local file is
  `.cwf/settings.local.json` (the existing CwF spelling of a local layer; owner, round
  2). It is git-ignored, and model sessions cannot write it: the tracked
  `.claude/settings.json` gains `Edit(**/.cwf/settings.local.json)` and
  `Write(**/.cwf/settings.local.json)` deny rules (the `**/` prefix, as in Task 287's
  `Edit(**/phase-set-approvals.json)`, so they match inside worktrees), the same pair
  for `~/.cwf/**` (the file tools are not sandboxed, so the user layer and C3's ledger
  need them too), and a sandbox write-deny entry for Bash. The `Write` denies and the
  sandbox entry are new kinds of entry in that file. `~/.cwf/` is already outside the
  sandbox's write set.
  - **Shipping** (owner, round 2): `cwf-claude-settings-merge` writes the entries in
    every install. Its ownership-by-shape rule, which today claims only `Read(...)`
    denies, is extended to these `Edit`/`Write` denies; the sandbox write-deny is
    generated from the same `cwf-project.json` sandbox settings the merge already reads,
    since it rebuilds the `sandbox` key on every run. The ignore line ships through the
    `gitignore-entries` artefact of `cwf-apply-artefacts`.
  - **When local `external` is honoured**: only where the path is ignored, untracked
    (not at HEAD, not in the index), the `Edit`/`Write` denies are present and the
    sandbox is on with the write-deny entry; otherwise every check refuses, naming what
    is missing. With sandboxing off, or in a linked worktree (on Linux the sandbox's
    deny list is built once at launch and does not cover a worktree created later), the
    local layer may not select `external`: the user layer works everywhere and is the
    route there. The Linux gap is stated in the shipped docs.
  - **What a layer path may hold**: missing, or a zero-length character device (how the
    sandbox shows a denied path that does not exist), is an absent layer; a zero-length
    regular file is an absent layer, reported; any other non-regular file is an error;
    a real file must be owned by the user and not group- or other-writable, else an
    error naming the file. A test runs this inside the sandbox with no local file.
  - Every check prints the resolved scanner and the layer it came from.
- **D-O7 Commit-time integrity of the privacy code** (owner, rounds 2–3): the hook parts
  run CwF code on the owner's unsandboxed commits, and a sandboxed session can rewrite
  working-tree files.
  - The parts ship as CwF parts, `pre-commit.d/1N-cwf-privacy` and
    `commit-msg.d/1N-cwf-privacy`, from templates, so the dispatcher verifies each part
    against its template's recorded hash before running it (owner, round 3; this widens
    a-'s "hook parts for this repository only"). In an install with no scanner and no
    `privacy.required` they pass.
  - Before scanning, `cwf-privacy-check` verifies what actually runs: itself, the
    scanner when it is `cwf-privgrep` and its rule sets, and every `CWF::` module in
    `%INC` once loaded; a loaded `CWF::` module with no hash entry is refused. It reuses
    `CWF::GitHooks::load_template_hashes` (verified entries only, through
    `CWF::Validate::Security::verified_paths`), `template_refusal` and
    `compute_file_sha256`.
  - This is detection at commit time, no stronger than the manifest; the residual risk
    (a session can also edit the manifest, or commit with hooks bypassed) is stated in
    the shipped docs.
- **D-O8 FR3e keeps its stop; unusable reports are deleted and redone** (owner, rounds
  2–3): reports are preserved at each reviewer's hand-back (`CWF::ReviewCapture`),
  write-once, before the owner answers anything. C7 fixes clear findings at that point.
  When a later *private* answer names text a preserved report holds, that report
  cannot be used: the round stops, naming each such report and its round. CwF never
  re-writes, waives or exempts it. The way out is the owner's: they direct the agent to
  delete the round's reports and redo the round compliantly, through an owner route
  (`cwf-review-round-discard --run-key=<key>`, C3), which removes the round's report
  directory and its round record together so `control` sees no dangling round. For a
  round already committed, the deletion removes it from the tip; the text stays in
  history until the history rewrite, and the stop says so.

Earlier owner decisions still binding (a-, b-): one task with one exec commit per part;
object names remapped; bindings recomputed only under the guard; finding identity is
rule plus matched text in any file; the real rewrite, push, tags and releases are the
owner's, after the task. ("Hook parts for this repository only" is superseded by D-O7.)

### Existing code (from a-)
- `CWF::ReportPreserve` (`private_locations`, `normalise_paths`): **stays**, reused as
  the one location rule set by every part below (NFR3). `preserve_lens` **changes**: it
  redacts terms through the scanner after normalising (FR3f).
- `cwf-checkpoint-commit`: **changes**: it normalises the phase file before the
  closure gate (FR2) and runs the commit check after staging (FR1b). Costs one scanner
  run per checkpoint (under 1 s measured); serves Correct.
- Review-round producer `security-review-changeset`: **changes**: it runs the privacy
  step before it writes the end tree, so reviewers see fixed bytes (FR3e), and its
  hard-coded lens regex (line ~2350) gains `privacy`.
- Lens lists (`CWF::Common` `@CHANGESET_REVIEWERS`, `CWF::TaskState` `@REVIEW_LENSES`
  and `%PHASE_LENS_OVERRIDE`), the round-record parse, the closure gate, the capture and
  ledger hooks and their matchers in `.claude/settings.json`: **change**, by adding the
  one lens name; no logic changes. Costs Simple (≈15 files touched) for Correct (D-O1).
- `.githooks/` and `.cwf/templates/install/githooks/`: **change**: a CwF stub for
  `pre-commit` and `commit-msg`, plus one shipped CwF part each (D-O7).
- `cwf-claude-settings-merge`, `cwf-apply-artefacts`' `gitignore-entries`: **change**
  to ship D-O6's entries.
- `BACKLOG.md`, `CHANGELOG.md`, committed task files: **change** in the clean-up (FR4).
- `.cwf/security/script-hashes.json`: **changes** for every hashed file touched.
- Review docs and skills (`plan-review.md`, `security-review.md`, `fork-prompt-cache.md`,
  `cwf-agent-shared-rules.md`, both exec skills, `glossary.md`; d- enumerates the full
  set from a grep for an existing reviewer agent name): **change** to describe
  the step and the lens.
- Found in this phase, not named in a-:
  - `.gitignore`: **changes**: it gains `.cwf/settings.local.json`, so the local layer
    is never committed (NFR4). The backlog's earlier idea of a `config.local.json` file
    is superseded by D-O4.
  - Settings: CwF has two config worlds today, `cwf-project.json` (first match, through
    `CWF::Versioning`) and tool-check's tiered, trust-aware layers (`CWF::ToolCheck`).
    D-O4's `CWF::Settings` takes only what both need: locating a layer file, decoding
    it (invalid JSON is an error, never an empty layer) and the ownership and mode
    check, now in the tool-check hook script. The tool-check hook and `CWF::Privacy`
    both call it; rule merging and activation stay in `CWF::ToolCheck`, since only one
    tool has them. One layer reader, not two; `cwf-project.json` **stays**. The backlog entry "Two config readers and
    two config worlds" is updated to record what this covers and what remains.
  - `.claude/settings.json`: **changes** for D-O6 (deny entries), and its reviewer
    matchers gain the privacy lens.
  - `CWF::ReviewCapture` (the hand-back writer in the hook process): **changes** with
    `preserve_lens`, so both writers produce the same bytes (the Task 316 lesson).
  - The owner's user-level privgrep: **stays** untouched. `cwf-privgrep` is a copy that
    CwF owns from here on (D-O2); the user may still select their own through
    `external`.

### Architecture Choice
- **Decision**: one shared library, `CWF::Privacy`, owns the scanner contract and the
  clear-finding fixes; every entry point (privacy step, commit check, preservation,
  rewrite) is a thin caller of it. The scanner is an external command behind a CwF-
  defined contract, so CwF never reads terms and works with no scanner at all.
- **Rationale**: four entry points need the same three answers (what state is the
  scanner in, fix the clear findings, list the rest). One library keeps one rule set
  and one acceptance record (NFR3) and one place to refuse on a broken scanner (NFR4).
- **Trade-offs**: Correct over Simple, moderately: a contract and a library are more
  parts than calling privgrep directly, but they are what let shipped CwF run without
  privgrep (Constraints) and let the rewrite be shipped (D-O3).

### Technology Stack
- Perl, core modules only (NFR3), as every CwF helper, `cwf-privgrep` included;
  `JSON::PP` for settings and scanner output.
- The rewrite reads objects through one long-running `git cat-file --batch` and writes
  them with git's own writers, which validate what they write: `git hash-object -w -t
  <blob|commit|tag> --stdin` and `git mktree` (which sorts entries). About 44k spawns,
  a few minutes, run once (NFR1 sets no bound). No hand-written object format; a
  sha256-format repository works unchanged. `fast-import` is not used because it
  cannot create the bare tree refs FR5e needs.

## System Design
### Component Overview
- **C1 `CWF::Privacy` (new library)**
  - `scanner_state($root)` → `not-configured | configured | broken`, plus the scanner
    argv, from `CWF::Settings` (D-O4, D-O5): `none` → not configured, unless the
    project layer sets `privacy.required`, which makes it broken ("this project
    requires a privacy scanner; set privacy.scanner"); `cwf` → `cwf-privgrep` at its
    install path; `external` (user or local layer only) → `privacy.scanner_path`.
    `broken` also covers: the command is missing, `version` faults, its contract
    version is unknown, or a tracked layer selected `external`.
  - `scan($root, $mode, @args)` → findings `{path, line, rule, label, id, fix, kind}`
    or a refusal. List-form spawn, no shell, with a time limit per mode (seconds for
    `staged`, `message`, `files`, `redact` and `version`; the caller sets it for `tree`
    and `history`); a
    timeout kills the scanner's process group and is broken, not clean; file names
    NUL-separated on standard input for the `files` mode; output parsed as JSON data,
    never shown raw. `path`, `label` and `rule` pass through the existing free-text
    check (`CWF::IO::display`: control characters escaped, length capped) before
    anything prints them or puts them in an owner question (NFR4). `kind` comes from
    the scanner; a term finding without it (an external scanner) is ambiguous.
  - `fix_clear($octets, $locs, $state)` → fixed octets: `normalise_paths`, then the
    scanner's `redact` when configured. Idempotent.
  - `intact_preserved_report($root, $path, $source)` → true only when the report's
    blob in `$source` (the index for `--staged`, the working tree for C2) and its round
    record's blob are each identical to a blob already reachable from HEAD or the
    task's checkpoints branch, and the bound verifies. That survives a squash (`reset
    --soft` then commit) and a task-directory rename, while a new or changed report
    never qualifies. Each reachable commit passed this check when it was made; a commit
    made with hooks bypassed is the residual risk D-O7 states (FR1d).
  - Every result says whether the scanner ran, so callers can print "scanner not
    configured" (scanner states, b-).
- **C2 Privacy step (inside the round producer)**: `security-review-changeset` calls it
  first. Its set is the window's files plus the review run directories the window
  excludes (`_builtin_review_excludes`): the latter are scanned, and only their
  `# Author Response` region (outside the body bound, written after preservation) is
  ever fixed; the bound bytes are never touched.
  1. state check: broken → exit with a new code, nothing captured; the local settings
     path in the window → listed, stop, before any write;
  2. apply `fix_clear` in place, only to files that pass every test: `lstat` says a
     regular file inside the repository root (a symlink is never followed or written;
     its target text is scanned as a name); text, not binary; not hash-tracked in
     `script-hashes.json`. The write is temp-and-rename in the same directory, keeping
     the mode; the step is idempotent, so a re-run after a failure part-way finishes
     the job. Phase files are included, which is how FR2 holds before review;
  3. scan the changed files (the `files` mode); then:
     - a clear finding the step could not fix (a binary file, a file name, a
       hash-tracked file, a preserved report's bound bytes) is listed and stops the round,
       naming the file (FR3e); a hash-tracked file is never rewritten, because a fix
       would raise the same sha256 signal tampering raises;
     - ambiguous findings outside the acceptance record → exit with a new code,
       printing one line per finding (path, line, rule, label, id; never a term);
     - a line added to the acceptance record within the window (working tree or index)
       that C3's ledger does not hold is listed and stops the round, for the owner to
       confirm through C3; lines the ledger holds are not asked again (a session can
       write or stage the record, but not the ledger);
     - a term in a preserved report stops the round (D-O8);
  4. only when clean does the producer capture the end tree and print its usual output.
  The orchestrating session turns each listed finding into an owner question (FR3c),
  records the answer, and re-runs the producer.
- **C3 Owner answers**
  - *generic*: `cwf-privacy-accept --id=<id> --glob=<path glob> --reason=<text>`
    appends one line to the acceptance record and stages it; the phase's checkpoint
    commit carries it, so no second commit-writing helper exists. `cwf-privgrep` reads
    the record from the index (C1 tells it to), so a staged entry takes effect at once.
    Like `cwf-record-code-review-disposition`, it is an owner route: not on the Bash
    allowlist, so it always prompts the owner (NFR4). It also appends the line to the
    owner's ledger under `~/.cwf/privacy/` (outside the sandbox's write set and under
    the D-O6 file-tool denies), which is what C2 and C4 check additions against. For a
    history-only finding the glob must cover the old paths too (renamed task
    directories).
    Whether an id belongs to an unexemptable rule cannot be told from the id (a keyed
    hash), so that rule is enforced by the scanner, which ignores and reports such an
    entry (C9).
  - *private*: the session adds the text to the user's private term list (a user-level
    file outside the repository, so writing it prompts); CwF code never writes terms.
    The next `fix_clear` then redacts it.
  - For the FR4 clean-up, the owner approves one listed set: `cwf-privgrep baseline`
    appends the current findings as one reviewable diff, whose reasons the owner may
    edit before it is committed. It refuses whole-token terms and locations and accepts
    `core/private-term-in-token` (its id holds no term). The owner runs it, and it
    records the set in the ledger as C3 does.
  - *discard a round* (D-O8): `cwf-review-round-discard --run-key=<key>`, an owner route
    (not allowlisted, so it prompts), removes one round's report directory and its round
    record together and prints what it removed; the round is then redone.
- **C4 Commit check `cwf-privacy-check` (new shipped helper)**: `--staged` or
  `--message=<file>`. It scans, drops findings inside intact preserved reports
  (reported as "left for the history rewrite", FR1d), drops accepted ones (the scanner
  already does), and refuses on any other. Core refusals no acceptance can silence:
  - a staged acceptance-record line that C3's ledger does not hold;
  - a staged change that adds the local settings path (it could otherwise arrive by a
    forced or plumbing add and be written out by a later checkout);
  - a staged change to `.cwf/settings.json` that lowers `privacy.scanner` or removes
    `privacy.required`.
  Exit 0 clean, 1 findings, 2 broken. This repository sets `privacy.scanner: cwf` and
  `privacy.required: true` in its tracked `.cwf/settings.json`, which is what makes
  "not configured counts as broken" hold here (b-, scanner states) with no per-caller
  flag. C10 reads the project layer's `privacy.*` keys from HEAD, not the working
  tree, so an unstaged edit cannot switch the scanner off for the owner's next commit.
- **C5 Callers of C4**
  - `cwf-checkpoint-commit` (shipped, FR1b): before the closure gate it applies
    `fix_clear` to the phase file (locations only when not configured, FR2); after
    staging it runs `cwf-privacy-check --staged`; a CwF install with no scanner and no
    `privacy.required` commits after normalising (FR1b, AC1b).
  - Hook parts (CwF parts, shipped, D-O7; FR1a): `pre-commit.d/1N-cwf-privacy` runs
    `cwf-privacy-check --staged`; `commit-msg.d/1N-cwf-privacy` runs
    `cwf-privacy-check --message="$1"`. Both only refuse. Their templates sit beside
    `post-checkout.d` under `.cwf/templates/install/githooks/`, and the two hook stubs
    are copies of `hook-stub` there.
- **C6 Privacy lens**: agents `cwf-plan-reviewer-privacy` and
  `cwf-privacy-reviewer-changeset`, tools Read, Grep, Glob, LSP (no write, no Bash).
  Their brief: judge what the scanner's rules cannot (people, hosts, accounts, private
  services, output copied from a local tool), in the changeset only. They receive the
  privacy step's report (labels and ids only) so they do not re-raise what was handled,
  and never the term list or its location. Findings use the normal verdict block;
  every privacy finding is ambiguous by definition, so the orchestrator puts each to
  the owner (FR3c): *generic* → resolution `declined`, its Author Response line giving
  the owner's reason (a judgement finding has no scanner id to accept, and `raised`
  would send the phase back to the owner a second time); *private* → fixed in the file
  and added to the term list (C3).
  - **Read of the term list**: agent tool grants cannot stop a Read of a user-level
    file, but a permission `Read(...)` deny can, and it applies to subagents. It belongs
    in the user's own untracked Claude settings (so no tracked file names the term
    list's location), and the shipped docs recommend it. A *private* answer then adds
    the term through a prompted Bash append rather than an Edit. CwF cannot set this
    for the user; the lens is also never told where the term list is.
- **C7 Preservation (FR3f)**: `preserve_lens` and `CWF::ReviewCapture` call
  `fix_clear` on the body, in that order after the existing location step: broken →
  refuse `scanner-broken`; not configured → locations only. `review-report-preserve`'s
  `copy-not-normalised` check compares against `fix_clear`, so both writers agree. A
  scanner timeout at capture is `scanner-broken`: capture leaves the report to the
  REDUCE preservation and says so; it is never swallowed.
- **C8 History rewrite `cwf-history-scrub` (new shipped helper, D-O3)**: refuses to
  run unless `privacy.history_scrub.enabled` is true in any layer (off by default):
  - `rewrite <origin> <dest> [--extra-location=<literal>]...`: refuses an existing
    `<dest>`; makes the full clone (every ref) itself, so "works only on a clone it
    made" holds by construction and no marker check is needed; lists the old object set
    once, before any write, and resolves every name against that list only; takes the
    baseline (resolvable recorded object names, verifying bindings) and scans all
    history, applying the acceptance record from the origin's HEAD (where the owner's
    answers land); any finding outside it that
    no rule fixes → all listed, exit 1, nothing rewritten (FR5d, one pass). Otherwise
    the transform below; writes the baseline, the old→new map and a report into
    `<dest>/.git/cwf-history-scrub/` (no terms in any, NFR4); moves refs only after
    every object is written.
  - `verify <origin> <clone>`: FR5f's checks against a fresh clone of the rewritten
    refs only (so old objects cannot satisfy a lookup), plus `git fsck --full`; exit 0
    only when all pass.
  - The enabling setting may come from any layer, the tracked one included (owner,
    D-O3): enabling runs nothing by itself, and the tool works only on a clone it makes
    in the same run.
- **C9 `cwf-privgrep` (new shipped helper, D-O2)**: CwF's copy of privgrep, in
  `.cwf/scripts/command-helpers/`, its shipped rule sets under `.cwf/privgrep/rules/`,
  hash-tracked, tested under `t/`. Same rule-set model, keyed ids and exit codes as
  privgrep, so a user's existing terms, key and acceptance entries carry over.
  Changes from privgrep:
  - `redact`: standard input to standard output, each whole-token term match (the
    separator rule) replaced by its label; exit 0, 2 on a fault; never prints a term.
  - `files`: scans the working-tree files named NUL-separated on standard input (the
    privacy step's input); path scopes and acceptances apply as for `staged`.
  - `kind` in every JSON finding: `clear` for a location rule or a whole-token term
    match, `ambiguous` otherwise. A term found inside a longer token is reported under
    its own rule, `core/private-term-in-token`, whose id is keyed over the containing
    token, so it can be accepted (b-, finding identity) without the entry holding the
    term.
  - Core whole-token term rules and the home and scratch path rules are unexemptable: an
    acceptance entry whose id matches one is ignored and reported.
  - Acceptances apply in every mode, commit messages included (path glob `:message`),
    read from the index (privgrep reads them at HEAD; this change lets a staged owner
    answer take effect without a commit of its own), and in `history` from a revision
    the caller names (the origin's HEAD for the rewrite).
  - One acceptance record only: `.privgrep-ignore` is not read (it would be a second
    way to accept), and a repository rule may not set `show` (its output could carry a
    term); such a rule is a fault.
  - Its user configuration directory is privgrep's, so the owner has one term list and
    one key (NFR3); `--config DIR` overrides.
  - It is a copy that will drift from privgrep; CwF owns it from here on, and the
    contract test (e-) is what an `external` scanner must also pass.
- **C10 `CWF::Settings` (new library, D-O4)**: reads the three layers as JSON, merges
  them, and answers per key with the layer it came from, so `CWF::Privacy` can apply
  D-O5's rules (refuse a tracked `external`; never go below `privacy.required`). It
  takes only what the tool-check hook also needs: locating a layer file, decoding it,
  and the ownership and mode check now in that hook script; the tool-check hook calls
  it. Per-key "later layer wins, with provenance" is new here. ToolCheck's trust and
  activation logic (`trusted_layers`, `resolve_activation`) stay where they are. A
  layer file that is not valid JSON is an error naming the file, never an empty layer;
  D-O6 says what a layer path may hold.

### Data Flow
**Review round (plan or exec)**
1. Orchestrator runs the resolvers, then the producer.
2. Producer → C2: state; `fix_clear` each changed file; scan.
3. Ambiguous findings → producer exits "privacy-ask" → orchestrator asks the owner →
   C3 → orchestrator re-runs the producer. Broken scanner → producer exits; round not
   opened.
4. Clean → producer captures the end tree (now holding fixed bytes) → MAP with six
   lenses, the privacy lens given the step's report; each report is preserved at
   hand-back (C7 fixes clear findings) → classify → resolve findings (privacy findings
   go to the owner) → control.
5. A *private* answer naming text a preserved report holds → the next producer run
   stops, naming the reports (D-O8) → the owner directs `cwf-review-round-discard`
   → the round is redone.

**Checkpoint commit**
1. Child gate → locate phase file → `fix_clear` on the phase file and on the Author
   Response regions of the phase's reports → closure gate.
   Bytes changed here after the round are post-round content, as any other edit is
   (the closure gate compares masked bytes), so a location inserted after review is
   refused as unreviewed rather than silently fixed.
2. Status write → stage → `cwf-privacy-check --staged` → `git commit` (the hook parts
   run again here when enabled; a second scan costs under 1 s and keeps the hashed
   helper as the control).

**Plain `git commit` in this repository**: dispatcher verifies the CwF part → C4
verifies what it runs (D-O7) → scan → refuse or pass (this repository's `privacy.required` makes a
missing scanner refuse). No file is changed (FR1a, FR1c).

**History rewrite (owner, after the task; rehearsed in g-)**: `rewrite <origin>
<dest>` (clones, then stops with the list if anything is unfixable; the owner answers
through C3 in the origin, commits, and re-runs with a fresh `<dest>`) → `verify` →
owner inspects, then replaces the real repository, pushes and re-tags by hand.

## Interface Design
### Rewrite transform (C8)
Objects are rewritten depth-first and memoised by old name:
- **blob**: `fix_clear` (with the extra locations), then object-name remapping: every
  bounded hex run of 7–40 characters that resolves to exactly one object of the old
  repository is replaced by that object's new name, at the original length or longer,
  the shortest unique among the new objects; ambiguous or unknown runs are left and
  listed. Fields that hold digests, not object names, are
  never remapped (a body bound's hash, a round record's `digest`, any field the record
  formats name as a hash); d- enumerates them from the record parsers.
- **tree**: each entry rewritten, and entry names remapped as above (run-key
  directories). A tree holding a round record and its reports is finished as a unit:
  each report's old body bound must verify against its old body, then the new bound is
  written; the round record's old digest must verify, then its new digest is computed
  by the existing `CWF::TaskState` digest code. Any guard failure stops the run and
  names the file; a binding that already failed on the baseline and whose bytes do not
  change is listed (FR5c).
- **commit**: tree and parents rewritten first; message transformed like a blob;
  author and committer kept byte for byte; a signature header is dropped and listed.
- **tag**: target rewritten; message transformed; signature dropped and listed.
- **forward reference**: content naming an object whose rewrite is still in progress
  (a descendant) cannot be remapped; it is left and listed (in practice a coincidental
  hex match), and `verify` reports it as unresolved if it was a real reference.
- **refs**: every ref moved to its object's new name; a ref name holding an object
  name is renamed by the same rule; tree refs stay tree refs (FR5e).

### Settings (C10)
```
~/.cwf/settings.json or .cwf/settings.local.json (user or local only for external;
an absolute path to a scanner that implements the contract below):
  {"privacy": {"scanner": "external", "scanner_path": ["/abs/path/to/scanner"]}}
.cwf/settings.json (tracked; this repository):
  {"privacy": {"scanner": "cwf", "required": true}}
any layer:
  {"privacy": {"history_scrub": {"enabled": true}}}
```

### Scanner contract (C1 ↔ C9, or an external scanner)
Modes CwF calls: `version` (prints the contract version), `--json staged`, `--json
message FILE`, `--json files` (NUL-separated paths on standard input), `--json tree`,
`--json history`, `redact`, `baseline`. Exit 0 clean, 1 findings, 2 fault. Output
never holds a term. Every JSON finding carries `kind`. The acceptance record is the
scanner's exception file (`.privgrep-allow`), read from the index (at the scanned tip for
`history`), keyed by the scanner's keyed id of rule and matched text, with a path glob
(`:message` for commit messages). The user's own privgrep does not implement this
contract (no `files`, `redact` or `kind`); an `external` scanner must, and the contract
test in e- is the check it passes or fails.

### Data Models
- **Finding**: `{path, line, rule, label, id, fix, kind: clear|ambiguous}`; `kind` is
  set by the scanner (C9); CwF treats a finding without it as ambiguous.
- **Acceptance entry**: `<id> TAB <path glob> TAB <reason>` (the scanner's format).
- **Rewrite map**: one line per object, `<old> <new> <type>`; report lines per listed
  item (`unresolved`, `ambiguous`, `forward-reference`, `binding-failed-before`,
  `signature-dropped`).

## Constraints
- Every refusal names file, line, rule and fix; never a term (FR1, NFR4).
- No helper prints scanner output raw; findings are re-rendered from parsed fields.
- The clean-up (FR4) runs in exec part 2, before the hook parts are enabled: C1 fixes
  what rules fix, `cwf-privgrep tree` lists the rest, and the owner approves one
  `baseline` diff for the acceptance record (C3).
- Known gap, not widened here: the sandbox temp root (seen in this task's round-2
  robustness report) is not in Task 316's rule set; the scanner's scratch rule catches
  it at commit time, and the rewrite takes it as `--extra-location`. A backlog entry
  records whether to add it to the rule set.

## Decomposition Check
- [ ] **Time**: Will this take >1 week? No (re-estimate in d-).
- [ ] **People**: Does this need >2 people working on different parts? No.
- [x] **Complexity**: Does this involve 3+ distinct concerns? Yes.
- [x] **Risk**: Are there high-risk components that need isolation? Yes (C8).
- [x] **Independence**: Can parts be worked on separately? Yes.

Unchanged: one task, one exec commit per part (owner, a-). The four parts map to:
(1) C10, C9 and C1 with C2's fixes on phase files; (2) C4/C5 plus the clean-up;
(3) C6/C7 plus C3; (4) C8. Scope grew in this phase by owner decision (D-O2, D-O4,
D-O5): a vendored scanner and a settings reader; d- re-estimates.

## Validation
- [ ] Design review completed
- [ ] Integration points verified against the code (checkpoint sequence, producer
      timing, dispatcher, lens lists: confirmed in this phase)

## Review: design

Run key: `b7e22c4f631a-1796130193`

### Best-Practice Review

**State**: findings

Summary: last round's finding is applied; the local settings file that may name a third-party scanner relies on sandbox deny entries that on Linux do not cover a git worktree created after session start, so a session could choose the scanner the owner's commit runs

Report: `implementation-guide/317-feature-privacy-reviewer-and-privgrep-pre-commit-hook/plan-reviews/design/b7e22c4f631a-1796130193/best-practice.md`

### Improvements Review

**State**: findings

Summary: last round's three findings are applied, but the settings-library section still says tool-check's trust logic moves, contradicting the narrower move; the privacy step normalises the local settings file, breaking its scanner path, before the check that stops the round for that file

Report: `implementation-guide/317-feature-privacy-reviewer-and-privgrep-pre-commit-hook/plan-reviews/design/b7e22c4f631a-1796130193/improvements.md`

### Misalignment Review

**State**: findings

Summary: the settings generator CwF ships claims only Read denies and deletes the whole sandbox block each run, so the plan's shipped Edit/Write denies and sandbox write-deny have no shipping route; the commit-time hash check claims parity with the hook dispatcher but the privacy hook part itself sits in an unverified project slot and existing hash-check functions are not named

Report: `implementation-guide/317-feature-privacy-reviewer-and-privgrep-pre-commit-hook/plan-reviews/design/b7e22c4f631a-1796130193/misalignment.md`

### Robustness Review

**State**: findings

Summary: reports are written once at reviewer hand-back, before the owner answers privacy findings, so a private answer still leaves unredactable reports that block the commit; the preserved-report exemption keyed to HEAD refuses every task squash commit; the review-step file set conflicts with the excluded review directories and author responses are never fixed; the commit hooks' self-check skips modules they load; the redaction call has no time limit inside the capture hook

Report: `implementation-guide/317-feature-privacy-reviewer-and-privgrep-pre-commit-hook/plan-reviews/design/b7e22c4f631a-1796130193/robustness.md`

### Security Review

**State**: findings

Summary: a model session can stage acceptance entries that silence privacy findings, now reported only to the model rather than the owner; and an unstaged edit to the tracked project settings switches the commit-time scanner off for the owner's next commit

Report: `implementation-guide/317-feature-privacy-reviewer-and-privgrep-pre-commit-hook/plan-reviews/design/b7e22c4f631a-1796130193/security.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*

## Review: Owner Choice (Waived)

**State**: waived

owner-waived-at-round-limit

```text
round b7e22c4f631a-1796130193 digest-of-round 1c59855bba26
superseded re-review
superseded re-review
digest f2c8287c453e
```
