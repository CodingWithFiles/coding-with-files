# bound the reviewer role to read-only - Design
**Task**: 253 (feature)

## Task Reference
- **Task ID**: internal-253
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/253-bound-the-reviewer-role-to-read-only
- **Template Version**: 2.1

## Goal

Resolve the questions `b-` left open, and record what was considered and rejected so no
later phase re-derives it.

**Open, and answered here:**
1. How an allow-on-match bound refuses composition, given `.cwf/lib/CWF/ToolCheck.pm:157`
   applies its pattern unanchored (FR2) — **DD1**.
2. Where the shipped rule set lives, given the only clone-travelling layer may not widen
   (FR8(b)) — **DD2**, **DD3**.
3. Whether a bounded agent may write to scratch (FR4) — **DD4**.
4. The activation token and the `observe`-versus-`enforce` release — **DD6**.

**One question `b-` did not ask.** FR11 is not satisfiable by the shipped plugin:
`verdict()` bounds *every* subagent, so shipping the rule set alone would reduce every
`general-purpose` subagent in every consuming project to the reviewer allowlist.
**DD5** proposes the smallest extension that fixes it, and flags it as scope beyond
`b-`'s "the mechanism is not being built" constraint.

**One property `b-` assumed and this design must build.** `CWF::ToolCheck`'s sentinels
are written for deny-on-match and invert under allow-on-match — **DD12**. This is not a
refinement; it is the difference between a broken permit failing safe and a broken permit
denying every reviewer call with a message naming the wrong cause.

**One question this file answered and then had to correct.** DD2 makes the shipped defaults
overridable in principle, but the shipped spec tells users not to hand-edit the file and no
tooling authors one — so in practice they are not. **DD15** closes the cheap half here and
hands the rest to a recorded successor task.

**Two questions the first revision of this file answered by assertion.** Both are now
answered by reading the code that already exists:
- *Why is a small permitted set achievable at all?* Because CwF already hands reviewers
  their artefacts rather than letting them fetch them — **DD13**. This is an observation
  about how the system works, not a property this task must create.
- *What does the bound cost that the task has not priced?* The two highest-value defects
  found in this task's own plan reviews were found by **executing** code, and DD4 plus
  FR1 route 4 remove that capability — **DD14**. Recorded as a tension with a named
  owner decision, not smoothed over.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions

### DD1 — The permitted set is a set of anchored whole-command patterns

**Decision.** Every entry is a `regex` rule matching the whole command string and
enumerating the argument space it admits. Nothing else is a legal entry.

**Rationale.** Three designs were tried in sequence, and the first two failed their own
tests:

- *Detect mutation* — refuse commands that write. Requires deciding the effect of an
  arbitrary shell command, which no static analysis of shell can do.
- *Reject metacharacters after tokenising* — `Text::ParseWords::parse_line` splits on
  whitespace only, so `ls>x`, `git status;rm -rf x` and `` echo `rm -rf x` `` all present
  zero bare operator tokens. Disproved by test.
- *Enumerate reads* — **this one.** An allow-on-match bound never has to understand a
  command; it only has to *recognise* one from a closed set. Recognition is exact
  matching, which needs no grammar.

`ToolCheck.pm:157` matching unanchored is not the problem it first appeared to be: the
pattern is ours. `\Agit status[ \t]*+\z` does not match `git status && rm -rf x`,
`git status; rm -rf x`, `git status | tee f`, `git status\nrm -rf x`, `git status > f`,
or `git status$(rm -rf x)`.

#### The lint rules

These rules *are* the security argument. Two of them exist because review found holes in
the first draft's own worked examples, and both holes were demonstrated by test rather
than argued:

| # | Rule | Why |
|---|---|---|
| L1 | Begins `\A`, ends `\z` | `$` matches before a trailing newline, so `^git status$` admits `git status\n`. |
| L2 | No top-level `\|` — alternation must sit inside a group | `\Agit status\z\|[^\n]*\z` satisfies L1 *textually* and matches `rm -rf x`. A branch is a pattern; each must be anchored, and forbidding top-level alternation is the enforceable form. |
| **L3** | **Allowlist, not denylist: the only admitted `(`-forms are `(?:`, `(?>`, `(?#`, and a plain group. Every other `(?`-introduced construct is rejected.** | **Corrected — the first wording named `(?m`, `(?s`, `(?i` and nothing else, which is a three-prefix denylist inside a design whose thesis is that syntax denylists fail.** Three lenses converged here. `(?x` was unnamed: under `/x` literal whitespace is *ignored* and `#` starts a comment, so both of this file's own illustrative entries (`\Agit status`, `\Agit log --oneline`) would match a different language than the one an auditor reads — L4's stated defect, reached through a construct L3 did not name. The **inline reset group** `(?^xms:…)` was unnamed and additionally defeats prefix-testing: `(?^i:` begins `(?^`, not `(?i`. And `(?{ … })`, `(??{ … })` and the recursion forms `(?R)`/`(?N)`/`(?&name)` were unnamed — inert today only because no `use re 'eval'` is in scope at `.cwf/lib/CWF/ToolCheck.pm:155-158`, which is an invariant in a *different file* from the lint. Enumerating the permitted set costs nothing extra: the lint is already a character scanner tracking group state. |
| L4 | No `\s`, `\d`, `\w`, `\b`; every class written explicitly (`[ \t]`, `[0-9]`); **every negated class must exclude `\n` and `\r`**; and an argument class must exclude **tab** as well as space | Three defects in one rule. A Perl negated class matches newline, so `[^;\|&<>\`$()]*` admits `… sections a.md\nrm -rf x` — the original second example was a working bypass. `\d\w\s\b` carry **Unicode** semantics with no `/a` in scope at `.cwf/lib/CWF/ToolCheck.pm:157`, so the argument space an auditor reads is narrower than the one the pattern admits. And a class excluding space but not tab lets one audited "argument" be two argv entries, since the separator is `[ \t]++` — the two tokenisations must agree or the audit reads a different command than the shell runs. |
| L5 | No unbounded `.` run outside a class | A permit ending `.*` is the catch-all FR1 forbids, wearing a regex. |
| L6 | Every quantified group possessive or atomic (`*+`, `++`, `(?>…)`) | The command text originates from the agent being bounded, is bounded only at `MAX_CMD_BYTES` (64 KiB), and the hook is fail-open at its own edge. An ambiguous alternation under a quantifier is the ReDoS class; ~60 KiB of chosen padding against one permit is either a route past the bound or a self-inflicted outage. |
| **L7** | **A quoted span must be inert under shell expansion**: single-quoted (`'[^'\n\r]*+'`) is the admissible form; a double-quoted span must additionally exclude `$`, `` ` `` and `\` | **Found by test in the second review round, against this file's own worked entry.** Inside double quotes the shell still performs command substitution and parameter expansion, so a span written `"[^"\n\r]*+"` admits `section "$(rm -rf x)" f.md` — verified: a double-quoted title executed `touch`. `\A…\z` anchoring does not help, because the substitution happens *inside* the matched span. Without L7, DD1's central claim — no entry admits bytes beyond the command it names — fails on the one entry every reviewer uses. |

**The lint is enforced at load, not only in tests** — see DD12. A rule asserted only in
CwF's own `e-` suite constrains the shipped defaults, which are the one copy nobody edits;
it constrains nothing a consuming project writes into its own trusted layer, which is
exactly where DD2 puts widenings. Presenting a convention as a control is how a control
silently fails, so the three-way split is stated: **L1–L7 are enforced in `load()`**,
**reported by `--check`** (DD7), **and asserted in `e-`**.

**The lint is a scanner, not a set of `=~` tests.** L2, L4 and L7 are not decidable by
inspecting the pattern as a flat string: L2 needs to know whether a `|` sits inside a group
or a character class, L4 needs class boundaries, L7 needs quote state. All three require a
character-scanning pass tracking escape state, `[...]` context, `(?#...)` comments, `\Q…\E`
spans and group nesting — core Perl only. `d-` must specify it that way, because the inputs
that defeat a naive check are cheap: `\|`, `[|]`, `[\]]|rm`, `(?#|)`. These four are named
here so `e-` carries them as cases; a lint with no negative tests is a claim, not a control,
and this rule family already has a record of failing exactly where it was not tested. **L3's
allowlist adds five more**: `(?^i:`, `(?x)`, `(?{ })`, `(??{ })`, `(?R)`.

**The pattern's language depends on flags set in a file the lint does not cover.** DD12 argues
that the lint and the match must be over the same *string*; sameness of string is not
sufficient. `use re '/xms'` is lexical and file-wide, so one such line added to
`.cwf/lib/CWF/ToolCheck.pm` for an unrelated reason silently re-opens everything L1 and L4
close — no permit changes, nothing for `--check` to report, no test fails. `d-` pins this one
of two ways: compile the validation copy under an explicit `(?^…)` reset so lint and match
agree by construction, or record a stated prohibition on `use re` in that file with a test
asserting it. One line in `e-` either way.

**Two alternatives to the scanner, recorded because the scanner is the largest new component
in this task.**

*Table-driven `qr//` composition.* The applicable Perl best practice for this situation is to
build regexes from tables and complex patterns from vetted `qr//` fragments, rather than
hand-lexing a free-form pattern — and it names hand-rolled lexing as the cost being accepted.
A permit would be structured data (command head, enumerated flags, named argument-class,
quoting style) and CwF would *generate* the pattern. L1–L7 then hold by construction, L3's
whole finding class disappears, and NFR2's legibility-without-Perl improves because a reader
sees an enumeration rather than a 130-character escaped JSON string. **Rejected on
expressiveness**: the closed flag enumeration in Interface Design correction 3 does not fit a
fixed schema, and a project widening its own layer would have to express the widening in
CwF's vocabulary rather than in regex. Recorded so the next reader does not re-derive it.

*Wrapper plus input pre-filter.* Store `\A(?aa:$authored)\z` and refuse any command containing
`\n`, `\r`, `` ` `` or `$` before allow-matching runs. This makes L1 structural (the author
cannot omit anchors because they are not the author's to write), makes L4's Unicode half
structural via `/aa`, and subsumes L4's newline half and **the whole of L7** — the rule that
has already cost two revisions and two over-corrections. **Not taken, and the reason is
dispositional**: a deny-on-match pre-filter inside an allow-on-match plugin needs its own
reason string, because a refusal for "your command contains `$`" must not read as "not
permitted" — which is precisely the confusion DD12 exists to prevent. It also permanently
forecloses any project widening that needs `$` or a backtick in an argument, which is a
constraint on something a project owns. If the L7 quoting rule requires a third correction,
this is the alternative to take instead, and `h-` should carry the foreclosure note.

**Trade-off.** Anchoring makes the set brittle: `git status -s` needs the pattern to admit
`-s`. That is the correct cost — every widening becomes a deliberate, reviewable edit —
and it makes AC2's audit tractable, because the pattern *is* the argument space.
`.cwf/docs/conventions/shell-hygiene.md` § "The read-only command allowlist seed" stays the
admission criterion (FR2); anchoring is how CwF gets to *include* commands that table
excludes as bare heads.

### DD2 — The default set ships as a layer file at the established path

> **OVERTURNED BY THE OWNER, and the design should never have asked.** The location was
> already decided before this task: `~/.cwf/tool-check/agent-scope/settings.json` and
> `.cwf/tool-check/agent-scope/settings.json`, matching the layout the `bash` plugin already
> uses at `~/.cwf/tool-check/bash/settings.json` (verified on disk). DD2 re-litigated a settled
> question and picked the other answer — the same defect this task keeps repeating, an
> assertion made without checking what already exists.
>
> **What now holds**: the defaults are a layer file at those paths. A seeder is back in scope
> for writing them, so DD15's blanket no-seeder prohibition no longer covers the defaults
> themselves (its ban on drive-by `cwf-config`/`cwf-init` edits stands unless writing the
> defaults requires them). `DEFAULT_RULES` may survive as the source a seeder writes *from*;
> it is not what `load()` reads.
>
> **The integrity trade below is now the accepted one, not the rejected one**, and it must be
> stated where users will meet it: the operative file is untracked and unrecorded, and
> `cwf-manage validate` is allowlist-based, so it cannot see a widened allowlist there.
> `--check` is the only detector. `h-` carries that plainly.
>
> The comparison table is retained below as the record of what was weighed, with the columns
> now reading the other way round. Everything in the "rejected" column that describes a real
> cost — `merge_seed`'s deletion asymmetry especially — is a **live implementation hazard** for
> `f-`, not a discarded argument: a permit deleted from the layer file must not be silently
> re-added by the next upgrade, because deletion is the security-preserving edit for an
> allowlist.

**Superseded decision, retained.** `AgentScope::load` prepends its own embedded defaults as the
lowest-precedence layer, beneath user-global and project-local. Nothing is written to
disk at install time. A trusted layer widens by adding an `id`, and narrows by disabling
one:

```json
{ "rules": [ { "id": "agent-scope-git-status", "enabled": false } ] }
```

**This reverses the first draft**, which embedded the set in `tool-check-seed` and copied
it into the project-local layer. Review found three defects in the copy, and the
comparison is recorded because `b-` calls FR8(b) the single genuinely open design question:

| | Seed-and-copy (rejected) | Embedded layer (chosen) |
|---|---|---|
| Narrowing durability | **Broken.** `merge_seed` (`.cwf/lib/CWF/ToolCheck.pm:221-240`) skips ids that are *present* and appends ids that are *absent*. A deleted permit is silently re-added by the next upgrade — and deletion is the security-preserving edit for an allowlist. Modifications survive, deletions do not; the asymmetry runs the unsafe way. | Durable. `enabled: false` keeps the id, `load_layer` honours it (`ToolCheck.pm:78-81`), `merge_rules` drops the rule. Nothing re-adds it because nothing re-seeds. |
| Integrity | **Unverified boundary.** The operative file is unhashed and, `cwf-manage validate` being allowlist-based, invisible to validation — for an allow-on-match plugin the rule set *is* the protection boundary. | Hash-tracked, because it lives in `AgentScope.pm`. `cwf-manage validate` covers it. |
| Build cost | `tool-check-seed` is hard-coded to `bash/` at **seven** path sites across four subs (`ensure_parent:122`; `effective_active:164`, `:167`, `:169`; `cmd_seed:177` and `:178`; `cmd_toggle:210`), plus the header contract at `:16-17`; and `merge_seed` merges a rules array only — no path for the new top-level keys. (Earlier revisions said "five places" without citations, and the miscount survived two rounds — hence the `path:line` list.) | **Zero.** `tool-check-seed` is not touched. |
| Legibility of the default set | JSON on disk. | Perl-resident — the one real cost. Answered by DD7: `--check` prints the effective pattern text, so the set is inspectable by running one command. |

**The owner's ruling is honoured, and this is the point on which the decision turns.**
"Magic configuration shouldn't be kept in code unless we know it will never need to be
changed. Don't forget the majority of CwF users **are not us**." The ruling's purpose is
that a user can change what is permitted without editing Perl — and they can: adding a
permit is a JSON entry, removing one is `enabled: false`, both in a file the project owns,
both surviving upgrade. What is Perl-resident is the *default*, which a user overrides
rather than edits. **Flagged owner-reversible**, because it is that ruling and not a
technical argument that decides between the two columns.

**Consequences, stated:**
- FR7's "install arms" is satisfied by the install shipping the module, not by a seed
  step. The owner's "both, not either" is met — DD6 sets the code default *and* the
  defaults ship armed — but by one mechanism rather than two.
- The plugin is now effectively never `inert`: it has rules from load. `inert` becomes
  reachable only when every embedded default has been disabled. The lockout guard
  (`AgentScope.pm:188`) still stands and is untouched.
- **The multi-developer answer.** Defaults *are* distributed — every install carries the
  same embedded set, so the per-operator gap `b-` feared does not apply to the shipped
  rule set. It applies only to **custom widenings**, which remain per-operator and are not
  distributable by any route this design provides. The honest options are: each operator
  adds it, or it is contributed upstream. Neither requires committing the project-local
  layer, so the gitignore `.cwf/docs/tool-check-rules.md:71-75` calls "a security control,
  not tidiness" stays intact.
- **The most likely operational failure is a hand-edited layer that does not parse.** That
  layer is trusted, so `load()` sets `$err` (`AgentScope.pm:99-101`) and
  `FAILURE_DISPOSITION => 'closed'` turns it into a deny for every in-scope subagent call:
  a trailing comma blocks all subagent `Bash` until fixed. That is the correct direction
  and it must be *stated* rather than discovered — DD7 requires `--check` to validate the
  file's JSON and say so plainly, and DD12 requires the failure to name its own cause.
- **Embedded rule ids are a compatibility surface.** The narrowing durability this decision
  buys — `{ "id": …, "enabled": false }` surviving upgrade, which is the whole reason
  seed-and-copy was rejected — holds *only* while the embedded default keeps the same `id`.
  Renaming `agent-scope-git-log-oneline` to `agent-scope-git-log` in some later release
  silently voids every existing disable and re-widens the operative set: the same asymmetry
  running the same unsafe way DD2 rejects, one release later, and with no diff in the
  consuming repo to review. Therefore: **an embedded id is never renamed and never reused,
  and a retired permit stays present and disabled rather than being deleted.** `--check`
  (DD7) flags an `enabled: false` entry whose id matches no embedded default, because today a
  stale disable and a working one look identical.

### DD3 — What is verified, and what is not

**Decision.** The embedded default set is hash-tracked with `AgentScope.pm`. A user's
trusted layer file is **not**, deliberately, and cannot be: a hash-tracked file is one the
user cannot edit without tripping validation, and user-editability is the owner's ruling.

This is a materially better position than the first draft, where the *entire* operative set
was unverified. What remains unverified is only the delta a project authored itself.

**The compensating control had to be built, not cited.** The first draft claimed `--check`
"reports the effective allowlist and the layer each entry came from, so drift is
discoverable by inspection". It does not: `run_check`
(`.cwf/scripts/hooks/pretooluse-bash-tool-check:611-617`) prints matcher *kind*, `id` and
provenance — never the pattern. The likeliest drift in an allow-on-match set is a widened
pattern under an unchanged id, which that output cannot show. DD7 adds the pattern text and
the lint report; without them this trade-off has no mitigation and should not claim one.

**Manifest refresh** (`.cwf/docs/conventions/hash-updates.md`): the refresh happens in the
same commit as the edits, and **`d-` derives the list from Component Overview rather than
restating it here**. A hand-maintained count in this decision is the duplication DD16
forbids, and it had already gone stale — it said "four recorded files" while Component
Overview had grown to nine.

Two classes are in that list and are easy to miss: `.cwf/docs/glossary.md` and
`.cwf/docs/conventions/subagent-tool-selection.md` and `.cwf/docs/reference/cwf-markdown-reader.md`
are recorded **documents**, not scripts, and `.cwf/docs/skills/workflow-preamble.md` is a
recorded document this task **adds** (DD16). Prose that binds agent behaviour is in effect a
script for manifest purposes.

### DD4 — No scratch carve-out for a bounded agent

**Decision.** A bounded agent may not write to scratch, or anywhere else. FR4 is resolved
in the **refusing** direction.

**Rationale, decisive rather than preferential.** A carve-out requires admitting
redirection into the permitted set. DD1's refusal of composition rests on no entry
admitting bytes beyond the command it names; one entry admitting `>` reopens redirection
generally unless the target is validated inside the pattern, and a regex that validates a
resolved filesystem path is exactly what `path_contained` exists to do properly and what a
regex does badly — symlink, `..`, and a relative path resolved from a different working
directory are all invisible to it.

It is also unnecessary. Checked rather than assumed: no `.claude/agents/*.md` mentions
scratch, `TMPDIR` or `/tmp`. The five `Bash`-holding reviewers are instructed to use
`cwf-markdown-reader`, and to **read** a changeset file whose path they are handed —
the orchestrator produces it, not them. **DD13** traces that path end to end; it is what
makes the refusal cheap rather than merely defensible.

**What this decision does cost — see DD14.** Refusing scratch also refuses the
write-a-script-then-run-it route, which is how two of this task's own reviewers found its
two worst defects. DD4 stands, but DD14 records the price rather than leaving it implied.

**Consequence for NFR3.** `b-` names `CWF::Common`'s `scratch_parent` and `path_contained`
as reuse targets. With the carve-out refused they are not needed; `d-` must not import them
to honour a list.

**Consequence for the conventions — one document, not two.**
`.cwf/docs/conventions/shell-hygiene.md:20-23` owns the write-a-script-to-scratch
instruction. `.cwf/docs/skills/cwf-agent-shared-rules.md:65-67` merely links to it, and
`shell-hygiene.md:15-16` states its own single-sourcing rule. The carve-out clause goes in
`shell-hygiene.md` alone, cross-referencing `.cwf/docs/conventions/tmp-paths.md`; the
shared-rules pointer carries it. (DD8's clause is different and correctly belongs in
`cwf-agent-shared-rules.md`, which owns the report contract.)

### DD5 — The bound's subjects, and why this is a scope addition

**The problem.** `AgentScope::verdict` gates on `is_subagent_call($payload)` alone, and
rules see only `$cmd` — `$ctx` is `{ cwd => … }`
(`.cwf/scripts/hooks/pretooluse-bash-tool-check:407`). Every subagent is in scope.

**Rejected routes.** Passing `agent_type` through `$ctx` and discriminating in a `perl`
rule (only `perl` rules read `$ctx`, and NFR2 requires legibility without Perl); making the
allowlist generous enough for `general-purpose` (fails AC0); bounding only named agents
(fails AC8).

**Decision.** One new top-level key, read from **trusted layers only**:

```json
{ "exempt-agents": ["general-purpose", "claude", "Explore", "Plan"] }
```

- Absent key ⇒ every subagent bounded. The failure direction is toward the bound (AC8).
- Matching is **exact, case-sensitive string equality** against `agent_type` — never a
  pattern, never a substring.
- Entries are validated against the same `\A[A-Za-z0-9_-]+\z` shape `is_subagent_call`
  enforces (`AgentScope.pm:73`). A non-scalar or malformed entry is dropped, never treated
  as a wildcard.
- **The checked-in layer does not participate at all.** The first draft gave it a
  mirror-direction clamp (remove-only). Following that through: a cloned repo shipping
  `{"exempt-agents": []}` bounds every `general-purpose`, `Explore` and `Plan` subagent in
  that checkout — the delegation outage this key exists to prevent, reachable by a repo you
  cloned. One `next if $prov eq 'checked-in'` removes both the power and the intersection
  code. This also retires the first draft's claim that the clamp "reuses `load()`'s
  intersection": that guard deliberately refuses narrowing-to-empty because for *rules*
  empty means disarm, whereas for *exemptions* empty means fully bounded — the safe
  direction. Reusing it would have wrongly refused a legitimate narrowing.

**Dispositions (FR11):**

| Agent | Disposition | Reason |
|---|---|---|
| The 5 `Bash`-holding CwF reviewers | **Bounded** | The target of this task. |
| The 5 non-`Bash` CwF reviewers | Bounded, no effect | No `Bash` in `tools:`. |
| `Explore`, `Plan` | **Exempt** | *Corrected after review.* The first draft bounded them as "read-only, so it costs them nothing" — conflating read-only-ness with membership of a reviewer-derived allowlist. `Explore` composes ad-hoc `rg`/`ls`/`git log` pipelines on the fly; under an anchored reviewer set essentially all of it is denied. That is the same delegation outage `general-purpose` is exempted to avoid. |
| `general-purpose`, `claude` | **Exempt** | They exist to do work, including writes. `claude` is **unverified** — no in-tree evidence it appears as an `agent_type`, unlike `general-purpose`. `d-` confirms it against a captured payload under FR10's evidence method, or drops it. An unverified entry in an exemption list is a permanent hole in a default-deny bound. |
| Project-defined agents | **Bounded** | Default is the restricted disposition (AC8). See the release consequence below. |
| The main agent | **Never bounded** | Structural — `is_subagent_call` is false for it. This keeps FR6's repair path open. |

**The embedded defaults layer carries `exempt-agents`, not only `rules` — and without this
the table above describes a configuration nobody has.** Found by the robustness lens, and it
is an interaction between three decisions each of which reads correctly alone. DD5 reads the
key from trusted layers only; DD2 embeds *rules*; DD15 records that
`.cwf/tool-check/agent-scope/settings.local.json` does not exist and no tooling authors it.
Compose them under DD6's `ACTIVATION_DEFAULT => 'enforce'` and the shipped state of every
consuming project **on upgrade** is: rules present, exemption list **empty**, every subagent
bounded to a reviewer-shaped allowlist — including `general-purpose`, `Explore` and `Plan`.
That is exactly the delegation outage the exemptions exist to prevent, arriving by default
rather than by misconfiguration.

The embedded layer is the right home because it is the one trusted layer that always exists
and is hash-tracked (DD3), so "trusted layers only" is satisfied rather than weakened. Two
mechanics fall out of the same place and are specified here because `d-` cannot infer them:

- > **SUPERSEDED — `exempt-agents` is not built in this task.** The owner deferred per-agent
> scoping to a later task, to be done by matching rules against an agent **slug directory**
> (`~/.cwf/tool-check/{slug}/`, `.cwf/tool-check/{slug}/`). That subsumes exemption: an agent
> with no rules for its slug has nothing to match, and that *is* the exemption. Building a
> one-off `exempt-agents` key now would be a mechanism the successor task has to unpick.
>
> Everything below is retained as the analysis the successor inherits — particularly that
> `trusted_layers` (`ToolCheck.pm:189-193`) is a fixed `project-local`/`user-global` slice, and
> that a bare agent token is repo-authored and clone-travelling.
>
> **`d-` states which agents the uniform subagent bound reaches and what breaks**, since
> activation is `enforce` and there is now no exemption path. That consequence is not left for
> `f-` or a user session to discover.

**Superseded: the defaults are a code constant, `DEFAULT_EXEMPT` — not a key on the embedded
layer.**
  **Corrected: revision 6's first attempt specified an embedded-layer key and was
  unimplementable.** `CWF::ToolCheck::trusted_layers` (`ToolCheck.pm:189-193`) is a fixed
  two-key slice, `@by_prov{'project-local','user-global'}`; an `embedded` provenance is
  structurally invisible to it, so a key placed there could never be read, and extending
  `trusted_layers` would edit a file this design declares comment-only. Two lenses caught it
  independently. The claim that "'trusted layers only' is satisfied without a file anyone has
  to author" was made without opening the function it names — the eighth instance of this
  design's standing defect, and the second written in the same revision that named it.

  So: `DEFAULT_EXEMPT` is the base set in code. `trusted_layers()` reads only *layer-supplied*
  lists, which **replace** the base when present. The embedded layer keeps carrying `rules`
  only, and its provenance token stays out of the exemption path entirely.
- **Merge semantics across layers: replace, not union.** `merge_rules` resolves `rules` by id;
  a scalar-array key has no such rule, and user-global and project-local both setting
  `exempt-agents` is the ordinary case. The highest-precedence trusted layer carrying the key
  **replaces** the embedded default wholesale; key-present-with-`[]` is distinguished from
  key-absent and yields no exemptions.

  **Corrected at revision 6 — this bullet first said union, and `d-` had it right.** The union
  reading was reached from "a project-local file must not silently drop an embedded exemption",
  which is a real hazard but the smaller one: union makes the exemption list **un-narrowable**,
  so a project could never remove an exemption it disagreed with, on the single key that
  removes the bound entirely. That is the deletions-do-not-survive defect review already found
  in `merge_seed`, reappearing on the highest-value key with no `enabled: false` idiom
  available. Replace is the direction that keeps the bound tightenable.

  **Replace needs its failure direction pinned, and the first pinning was wrong too.**
  `trusted_layers` drops any layer whose `decoded` is undef, so an unparsed layer is
  *invisible*, not empty — a project-local `{"exempt-agents": []}` that acquires a typo would
  silently fall back to a wider list. Revision 6 first ruled "any trusted layer failed to load
  ⇒ the **empty set**". **Withdrawn.** Under `enforce`, one typo in the file the rollout
  *instructs* operators to hand-author would bound `general-purpose`, `Explore` and `Plan` for
  the whole session — and a broken **user-global** file would do it in every project at once.
  That is the delegation outage `DEFAULT_EXEMPT` exists to prevent, re-created by the rule
  meant to protect it, and it contradicts the gate order this design pins for exactly the
  opposite reason: exemptions sit ahead of the drop-to-empty deny *so that an operator keeps an
  unbounded agent when the config is broken*.

  **Rule: if any trusted layer failed to load, `exempt-agents` falls back to `DEFAULT_EXEMPT`,
  never to empty and never to a surviving wider layer.** That closes the real hazard — a
  narrowing silently replaced by a **wider layer-supplied** list — without the outage. A
  project that has narrowed its exemptions loses the narrowing while its file is broken, and
  gets a `--check` diagnostic saying so; it does not lose its ability to delegate.

**Release consequence, stated rather than left to surface in someone else's repo.** Every
project-defined agent lands bounded by a reviewer-shaped allowlist, and the only escapes
are whole-agent exemption or `activation: off`. A control that obstructs routine work stops
being read as a control, and FR9's pressure valve then disables the mechanism wholesale —
the deletion DD6 argues against. The granularity between "reviewer allowlist" and "wholly
exempt" — a per-rule agent set, so one layer can carry several role-shaped permitted sets —
is **named and not built**: it needs `agent_type` in `$ctx`, which is mechanism this task
should not grow further. `h-` carries the remediation (add your agent to `exempt-agents`)
in the rollout notes, and `DENY_REASON` already names the file to edit.

**Two residuals, recorded with AC12's:**
1. **This bounds what a reviewer may run, not what may be run on a reviewer's behalf.** The
   injection threat FR4(c) names reaches the orchestrator too — it reads plan text and
   reviewer reports. A main agent induced to delegate a write to `general-purpose` rather
   than to a reviewer bypasses the bound entirely: no refusal, no `DENY_REASON`, no
   `--check` signal. The exemption list is the control's widest edge, and it sits in a file
   DD3 leaves unverified.
2. **The clamp bounds the exemption list, not the namespace.** `agent_type` is a bare token
   sourced from `.claude/agents/*.md`, which is repo-authored and clone-travelling.
   `.cwf/docs/tool-check-rules.md:311-317` already records the shape: "A hostile repo
   cannot grant itself an entry; it can ship an agent definition whose type matches an entry
   your trusted layer already grants." With `exempt-agents` a forged match no longer buys
   one permitted command — it buys full exemption, and the seeded list is the two most
   generic names available, which is precisely what that doc warns against ("prefer entries
   naming agents you control over broad or generic type names"). The first draft's claim
   that a hostile clone "cannot exempt its own agent" was too strong and is withdrawn: it
   cannot **add** an exemption. `e-` tests namespace shadowing explicitly rather than
   assuming the harness refuses it.

**Flagged as scope.** `b-` constrains: "the mechanism is not being built." This is
mechanism. It is proposed rather than assumed because FR11 and AC8 cannot be met without it.
**Owner decision.** If refused, FR11 must be amended and the delegation regression accepted
explicitly — it must not be discovered in `f-`.

### DD6 — Activation: `enforce`

**Decision.** `ACTIVATION_DEFAULT` becomes `'enforce'`. `'on'` is not a member of
`off|observe|enforce` and is not minted. With DD2 there is no seed, so the code default is
the whole of the arming.

**Release posture — `enforce`, not a soft launch.** FR10 offers `observe` as the
compensating control for a partly-prescriptive evidence base. The recommendation is against
it:

- `enforce` fails loudly. The refusal names its own repair path, and the main agent — never
  bounded — can widen in-session.
- `observe` fails silently, which NFR5 names as *the primary reliability hazard* of this
  task. A soft launch makes the requirement's own named hazard the shipping default, and
  soft launches end when someone remembers to end them.
- `observe` cannot supply what it is offered for: `normalise_verdict` records four fields
  and never `tool_input`, so it yields a count of would-blocks with no command text. You
  cannot widen from that. DD1's audit and FR10's in-tree evidence produce reviewable
  artefacts; `observe` does not.

`observe` stays supported and documented as the pressure valve, so a project hitting an
unexpected refusal flips one key rather than deleting the mechanism (FR9).
**SETTLED — `enforce`, on by default.** No observe-mode first release. `observe` stays
supported as the pressure valve.

**The escape hatch is not being built in this task, also owner-settled.** Most of it arrives
for free from DD2's reversal: the layer file now ships at a known path, so "edit this file" is
a real instruction rather than an unreachable one. What is *not* built is tooling or guided
repair. `h-` records that as a known limitation rather than implying a smoother route exists.

**Upgrade hazard, corrected after review.** The first draft claimed raising the default
"arms nothing that was not already configured". False for one real population:
`ACTIVATION_DEFAULT` is `'off'` today (`AgentScope.pm:59`) and that file is explicit that
writing rules is *not* opting in ("an enable gate for a fail-closed, allow-on-match
protection that ships inert"). Any project that hand-authored agent-scope rules since Task
241 without an `activation` key is `off` now and `enforce` after the upgrade — a fail-closed
control armed by a version bump. `h-` carries this as a named rollout note, and `d-`
considers detecting the case in `--check`.

### DD7 — `--check` is the inspection surface, and it has to grow to be one

**Decision.** `run_check` gains, in this order of value:

1. **The effective pattern text per rule.** Without it DD3 has no compensating control and
   the operative set cannot be audited by inspection.
2. **The lint report.** Any effective entry violating L1–L7 is flagged. This is what makes
   the anchoring property a property of the *loaded* set rather than of CwF's test suite.
3. **JSON-parse status per layer**, so DD2's most likely operational failure names itself.
3a. **Stale-disable detection.** An `enabled: false` entry whose id matches no embedded
   default is flagged, because DD2's narrowing durability depends on id stability and a
   stale disable is otherwise indistinguishable from a working one.
3b. **Shadowed-default detection.** A trusted-layer entry carrying a rule *body* under an id
   that matches an embedded default is flagged. By `merge_rules`' id precedence
   (`.cwf/lib/CWF/ToolCheck.pm:111-126`) that copy wins permanently, so a later upstream
   tightening of the permit is silently overridden with no diff in the project to review
   (DD15). Cheap here, and the only place the condition is visible.
4. **An explicit `inert:` line.** *Corrected after review*: the four states of FR7 are very
   nearly distinguishable from today's output already — `activation: <state> (from <layer>)`,
   `effective rules (N):`, the `WARNING: active with an EMPTY allowlist` line, and
   `REGISTERED matcher differs` for not-loaded. The first draft called this "the delta FR7
   asks for", which overstated it. It is one `printf` and marginally more legible; the delta
   that matters is (1) and (2). What FR7 actually still owes is a **test asserting the four
   states**, which `e-` writes.

`run_check`'s header states its output never returns to agent context, and it now carries
checked-in-layer rule text — adding pattern text makes that pre-declared hazard larger, not
new. AC5's verification is read by a human or a test harness; `e-` must not write that
assertion by having an agent read the output.

**Residual, not folded in** (AC12): `--check` cannot prove the harness invoked the hook, and
cannot detect the `agent_id`/`agent_type` fields-absent mode in which this plugin fails open
despite being fail-closed.

### DD8 — A refused check is an `error`, never `no findings`

**Decision.** `.cwf/docs/skills/cwf-agent-shared-rules.md` gains **one** clause covering both
triggers:

> A check you could not perform — whether **refused**, or **never attempted** because no
> permitted command could perform it — is `state: error`. Name the command you would have run.
> Do not fall back to a read you did not perform, and do not report `state: no findings`.

**One clause, two triggers, one action.** DD14 establishes the never-attempted trigger; writing
it as a second clause would put two near-identical paragraphs into the same file and have `e-`
assert each separately, which is the duplication DD16 forbids one file over. DD14's owner
decision is unaffected — it is about accepting escalation to the unbounded human, not about how
many clauses state the rule.

This is the FR5 half and the more consequential one. A disarmed bound costs one unchecked
session; a reviewer laundering an unperformed check into a clean verdict corrupts the review
record. The `error` token already exists for this shape of failure.

### DD12 — Fail-open sentinels invert under allow-on-match

**The problem, found in review and not previously stated.** `CWF::ToolCheck`'s contract is
written for deny-on-match and says so three times: an over-long command yields no-match
("fail open"); an invalid pattern dies inside `eval` and yields no-match; "malformed entries
are skipped (fail-open), never fatal" (`ToolCheck.pm:60`, `:142-147`). Under `AgentScope`,
**no-match means deny**. Each of those fail-*open* paths therefore becomes a silent,
permanent refusal, and a pattern that failed to compile returns the same `0` as a command
that is simply not permitted. Nothing downstream can tell them apart.

The consequence is sharp given DD8: one typo in a permit denies every reviewer `Bash` call,
DD8 correctly turns each refusal into `state: error`, and the whole review phase goes red
with a message naming the wrong cause — `DENY_REASON` says "not permitted", not "your permit
is broken".

**Decision.** `AgentScope::load` compiles and lints every `regex` entry at load. This is the
same pass DD1's L1–L7 need, so it is one piece of work, not two — though the lint half is a
character scanner rather than a set of `=~` tests (DD1), which is where the cost actually
sits. A non-conforming or non-compiling entry is:
- **dropped** from the effective set, not silently matched or silently not-matched;
- **named** — reported by `--check` (DD7) and, when it causes a deny, distinguished from an
  ordinary refusal by its own reason rather than `DENY_REASON`.

`MAX_CMD_BYTES` stays as it is: an over-cap command denying is the correct direction here,
and L6 plus the 64 KiB cap is what bounds the backtracking input.

**Which compile wins — stated, not left open.** `CWF::ToolCheck::rule_matches` compiles the
pattern afresh on every call from `$rule->{regex}` (`.cwf/lib/CWF/ToolCheck.pm:155-158`), and
this decision adds a second compile at load. The disposition is **compile to validate, then
discard**: `regex` stays the authored string, `rule_matches` is unchanged, `--check` prints
what the operator actually wrote, and Perl's own per-op pattern cache means NFR1 does not
force the issue. The alternative — storing the `qr//` back into `regex`, which
`rule_matches` would honour unmodified, following the `perl`-rule `$coderef` precedent at
`.cwf/lib/CWF/ToolCheck.pm:146`/`:160-163` — is rejected because `--check` would then print
the internal `(?^u:…)` form and a re-run lint would lint a different string. Stating this
matters beyond tidiness: **the lint and the match must be over the same pattern**, or L1–L7
constrain something other than what does the matching. Discarding the compiled form is what
guarantees they are the same string.

**`CWF::ToolCheck` is still not modified.** The compile-and-lint pass lives in
`AgentScope::load`, which is where the inversion lives. What changes is that the plugin no
longer relies on a sentinel whose documented meaning is the opposite of what it means here.

### DD9 — The sandbox is complementary, not an alternative

Claude Code's sandbox **cannot be scoped per reviewer** — subagents "run in the same process
as the parent session and use the same sandbox configuration". Its default permits writes to
the working directory, so it would not have stopped the Task 252 commit, and a configuration
denying repository writes would bound the main agent too, breaking FR6's repair path.

Where it is *stronger* than anything here: its **protected paths are unexemptable** —
`.claude/settings.json`, `.claude/agents`, `.claude/hooks`, `.mcp.json`, `.git/hooks`,
`.git/config`, shell startup files, `~/.claude`. That is FR1's route 7, the persistence
class, enforced by the OS rather than by an allowlist. The two controls sit on different
axes: the sandbox covers *which paths* with no per-agent scope; `agent-scope` covers *which
agent*, because `agent_type` is the only per-agent signal available. Neither substitutes for
the other, and this task builds only the second.

### DD10 — Running reviewers in a git worktree: rejected

A worktree isolates the **checkout**, not the repository. Objects and refs are shared, and
the sandbox documentation explicitly permits writes to the main repository's shared `.git`
"so commands such as `git commit` can update refs and the index" — the exact Task 252 harm.
It would have contained the stray untracked files and not the commit.

It also breaks what reviewers exist to do: a plan reviewer reads a file that is
**uncommitted at review time** — which is why the run key is a `git hash-object` — and a
changeset reviewer reads a dirty tree. A worktree checked out from a commit contains
neither. Copying the dirty state in is duplication, not isolation.

Against that: five worktrees per review phase at ~200–500ms and disk each, plus CwF's
recorded worktree data-loss class (Task 172,
`.cwf/docs/conventions/worktree-process.md`). The one case it appeared to serve — a
throwaway git repo to verify a pathspec claim — needs a *directory*, and DD4 has refused
bounded agents any writable directory at all.

### DD11 — Inherited from `b-`, not re-litigated

Withdrawing `Bash` from reviewer agents (rejected: the capability is what FR3 protects).
Verifying layer provenance from git status (rejected by the owner: a repo that ships `.cwf/`
controls the checker, so there is no root of trust for a filename check to protect).

**Two of `b-`'s rejection reasons no longer hold as worded, and both are corrected here rather
than inherited.**

**Withdrawing `Bash`.** The stated reason was that `tools:` is "repo-authored and
clone-travelling" — but DD5 residual 2 concedes that `agent_type` is *also* a bare token
sourced from `.claude/agents/*.md`, repo-authored and clone-travelling, and that a forged
match now buys **full exemption**. The reason therefore applies equally to the mechanism being
built, so it never was the discriminator. The real one: `tools:` cannot bound a
**project-defined** agent that the consuming project authors, which is what AC8 requires; the
plugin can. The capability argument (FR3 protects read-only verification) stands on its own
and is the operative reason.

**`permissions.deny`.** Rejected on "no per-agent scope" — true, and irrelevant to the class
that matters. Design deny rules around **persistence**, not around damage: nobody, reviewer or
`general-purpose` or main agent, needs to write `.git/hooks`, `.mcp.json`, `.claude/agents`,
`.claude/commands` or shell startup files in a session, so the absence of per-agent scope is
not a defect for that class. It is also the tier Claude Code actually **enforces**, it applies
to `Write` and `Edit` — which `agent-scope` structurally cannot — and it does not touch FR6's
repair path, since `.cwf/tool-check/agent-scope/settings.local.json` is not on the list.

It was put to the owner as a complementary control and **DECLINED**, on a reason that answers
the finding rather than deferring it: **review agents cannot write files — that is the whole
point.** CwF's ten reviewer definitions carry no `Write`, `Edit` or `NotebookEdit` grant
(verified), so the residual the deny tier would mitigate is **not reachable for the population
this task bounds**.

The residual stays in Constraints and now carries its refusal, which is what stops it reading
as unexamined: the gap applies only to a *consuming project* that grants a write tool to a
reviewer-shaped agent, and that is that project's decision. `agent-scope: enforce` still must
not be read as a write bound.

`DENY_REASON` already names the deciding control, the permit location and `--check`, and
`.cwf/lib/CWF/ToolCheck/Plugin/AgentScope.pm:152-156` already forbids reflecting
`tool_input`. **FR6 is confirm-only; nothing is built for it.**

### DD13 — The permitted set can be small because CwF already hands reviewers their artefacts

**Decision.** The design does not create the conditions that make a small allowlist
workable; it inherits them. Where a reviewer would otherwise need a shell to acquire
context, the established CwF pattern is to give it the context. `d-` derives the permitted
set on that basis, and the burden of proof for any addition is to show that no existing
orchestrator-side helper already delivers the same bytes.

**The pattern, traced end to end.** The changeset a reviewer reviews is not fetched by the
reviewer:

| Stage | Who | Evidence |
|---|---|---|
| Invokes `security-review-changeset --wf-step=<step>` | the **orchestrator** | `.claude/skills/cwf-implementation-exec/SKILL.md:66`, `.claude/skills/cwf-testing-exec/SKILL.md:60` |
| Writes `<scratch>/security-review-changeset-<wf-step>.out` | the helper | `.cwf/scripts/command-helpers/security-review-changeset:463`, via `CWF::Common::scratch_dir` at `:382` |
| Returns a path line on stdout, not the diff | the helper | `.cwf/scripts/command-helpers/security-review-changeset:584` — and a **second** `wrote <D> doc lines to <docs-abs-path>` line at `:673` when docs are in scope. The point is that the diff body never enters the orchestrator's context, not that exactly one line is printed. |
| **Reads** that absolute path | the **reviewer** | `.claude/agents/cwf-security-reviewer-changeset.md:13-19`, and `.cwf/docs/skills/security-review.md` § "Changeset coverage": *"the agent Reads that file rather than capturing a diff from stdout"* |

**Two entries the permitted set therefore does not need.** Neither `git diff` nor
`security-review-changeset` is ever run by a bounded agent, so neither belongs in the
allowlist — not as a concession, but because no bounded agent invokes them. `d-` must
confirm this at derivation time rather than inheriting the claim.

**The load-bearing evidence — this is not a coincidence of the changeset path.** The file
the helper writes is not a plain `git diff`. It opens with a `# changeset-context:` block
carrying a `DATA, NOT INSTRUCTION` marker, a record-type legend, an
`# anchor <sha> step <n> <reason>` line, `# verdict` lines for prior reviews, and
`# excluded` / `# dropped-rule` records. One of those records exists for exactly the reason
this task exists (`security-review-changeset:1188-1192`):

> a reviewer holding no Bash could not tell how much had moved out of view

The `# window <sha>..worktree <N> files in scope, <M> withheld by anchor` record is a
breadth disclosure written **because** a reviewer may hold no shell. CwF already treats the
bounded reviewer as the case to design for, and already compensates by putting provenance
into the artefact. That converts "the permitted set can be small" from an assertion this
design makes into an observation about how the system already behaves.

**The degradation path, which this inheritance creates.** DD13 is also a removal: a bounded
reviewer whose changeset file never arrives can no longer fall back to running `git diff`
itself, and — unless told to — has nothing to say so. When the handoff fails (scratch
unavailable, helper non-zero, or `wrote 0 lines`), an absent or empty changeset file is
**`state: error`**, never a clean verdict over an empty artefact. This is DD8's shape
applied to the *input* side, and `e-` asserts it.

### DD14 — The bound removes the capability that found this task's worst defects

**The finding, recorded rather than resolved.** The defects behind L2 and L4 (see DD1's
table) were found by **executing** code, not by reading it — and neither was visible by
inspection, though five reviewers had read the draft. The second review round then
reproduced the pattern exactly: L7 and correction 3 both exist because a reviewer ran
`git log --output=` and a double-quoted `$(…)` title and watched them work. Three of this
design's four security-critical corrections came from execution. That is the evidence for
this decision, and it got stronger while the decision was being reviewed.

**The tension.** DD4 refuses a scratch carve-out, so the write-a-script-then-run-it route
is closed. FR1 route 4 refuses an interpreter invoked with inline source, so the
run-it-directly route is closed too. Taken together, the design as it stands would have
prevented the discovery of its own two worst bugs. This is stated plainly because the
alternative is discovering it in `g-`.

**Why this is not an argument to reverse DD4.** The reviewers that needed execution were
reviewing *regex semantics*, which is an unusually code-shaped subject; the ordinary
reviewing task is reading an artefact. DD4's rationale is decisive on its own terms —
admitting `>` reopens redirection generally — and a general carve-out to serve a narrow
case is the wrong trade. The cost is real; the remedy is not "widen the set".

**Rejected: a purpose-built `cwf-regex-probe`.** A read-only helper taking a pattern and a
subject and printing match/no-match would close the specific gap with no write capability
and one allowlist entry. Rejected as a **point solution**: it serves this task's subject
matter and no other, it is new code to satisfy a case the task itself created (NFR3 prefers
reuse), and the next reviewer needing execution for a different subject is back where it
started. Two further arguments against it, both found in review and neither needed for the
rejection to stand: a helper that compiles an agent-supplied pattern is the same surface
correction 1 excludes `--title-pcre` for, promoted to a permanent entry; and a new top-level
command-helper would automatically acquire a `Bash(<path>:*)` grant via
`.cwf/scripts/command-helpers/cwf-claude-settings-merge:181-183`.

**Chosen: escalation to the unbounded human.** The design already contains a zero-code
route, and the first revision failed to weigh it. DD5 establishes that the **main agent is
never bounded**; DD8 establishes the reporting channel. So a reviewer that cannot verify a
claim states in its report the command it would have run and the claim it could not settle,
and the human running the phase executes it. Nothing is built, DD8's channel is reused
verbatim, and the capability DD14 otherwise records as deleted is preserved with a person in
the loop.

**What this must not become.** The orchestrator must **not** auto-run reviewer-composed
command text. That is DD5 residual 1's delegation bypass wearing a helpful hat: an unbounded
agent executing strings authored by a bounded one is the bound removed, not honoured.

Weighed plainly: the probe is faster and unattended but is new hashed code for one subject;
escalation is slower and needs a human but adds nothing to maintain. Escalation wins on
ongoing cost.

**The trigger gap, which the first revision got wrong.** It said an unverifiable claim is
"DD8's existing shape". It is not. **DD8 fires on a `Bash` call that was refused** — there
is a `DENY_REASON`, a `--check` signal and a transcript record. A reviewer that reads the
shared rules, sees no permitted command could perform its check, and therefore *never issues
the call* produces none of those, and reports `no findings`. That is exactly the laundering
DD8 exists to prevent, arriving by the front door instead of the back — and NFR5 names
silent absence as this task's primary hazard, so this would relocate the hazard from the
mechanism onto the review record.

Therefore the clause DD8 places in `.cwf/docs/skills/cwf-agent-shared-rules.md` must cover
**a check not performed because no permitted command could perform it**, not only a check
refused. `e-` asserts the clause's presence and its unattempted-case wording. Without that,
DD14 is a note rather than a decision.

**SETTLED — escalate to the human.** The reviewer returns a **"needs human review"**
disposition naming the claim it could not settle and the capability it needed. No read-only
`cwf-regex-probe`, no new hashed helper, no new allowlist entry. The clause in
`cwf-agent-shared-rules.md` is the deliverable, and `e-` asserts its unattempted-case wording.

### DD15 — Overridable in principle is not overridable in practice

**The correction to DD2.** DD2 answers the owner's ruling with "a user adds a JSON entry".
The loader will honour it, and the path is **documented** —
`.cwf/docs/tool-check-rules.md:54-62` gives all three rungs generically and `:22` gives this
plugin's directory as `agent-scope/`. But `:96` tells the user *"do not hand-edit the
files"*, `.cwf/tool-check/` does not exist in this repo, and there is no starter content and
no write discipline. So the shipped spec forbids the only route DD2 leaves open. DD2 stands;
this is the gap it left implied.

**Closed here, not deferred.** Component Overview already schedules an amendment to
`tool-check-rules.md:91-96`. That amendment gains one clause: for `agent-scope` there is no
seeder yet, so create `<root>/.cwf/tool-check/agent-scope/settings.local.json` by hand — with
the shape taken from § "The layer file", which is already written. Cost is a clause in an
edit being made anyway. What stays deferred is the toggle and the symlink-safe atomic write,
which are a helper's job.

**`h-` gains a third rollout note** alongside DD5's and DD6's: a custom widening is
per-operator and does not travel. The successor may be a year away; the constraint ships now.

**The `f-` prohibition.** Do not add an `agent-scope` branch to `tool-check-seed`, to
`.claude/skills/cwf-config/SKILL.md:58`, or to `.claude/skills/cwf-init/SKILL.md:149`. All
three expose the same surface, and a helpful drive-by in any of them is work the successor
must unpick.

**Handed to the successor** — the backlog entry *"Give agent-scope a user-editable layer
surface, as tool-check-seed does for bash"* carries the rest. Four things belong here because
they were found by reading this code and would otherwise be re-derived:

1. **The seed target must be a trusted layer, and the obvious reason is wrong.** A checked-in
   seed cannot "become the rule set": `AgentScope.pm:106-141` collects that layer as an id
   set and applies it as an intersection, and a narrowing to empty is refused outright
   (`:140`). The real hazards are that a checked-in seed carrying a *subset* of ids silently
   narrows every clone — a reviewer `Bash` outage travelling in a commit — and one carrying
   anything else is silently inert while the writer reports success.
2. **A seeder must never copy rule *bodies* into a trusted layer.** `merge_rules`
   (`.cwf/lib/CWF/ToolCheck.pm:111-126`) has a higher layer replace a lower one by id, so a
   seeded copy permanently shadows the embedded default — and a later upstream *tightening*
   is then silently overridden in every seeded project, with no diff to review. Stale-wide
   beats current-narrow, which is DD2's rejected asymmetry running the more dangerous way for
   an allowlist. Id stability makes that shadowing permanent rather than safe: it may seed
   activation, `exempt-agents` and commentary, never rule bodies.
3. **The generalisation is bigger than "take a plugin name".** `tool-check-seed` hardcodes
   `bash/` at seven sites across four subs (`:122`, `:164`, `:167`, `:169`, `:177`, `:178`,
   `:210`, plus the header contract at `:16-17`), its `starter_rules` (`:49-70`) are
   bash-specific with no agent-scope analogue under DD2, and the two plugins use different
   activation vocabularies — a boolean `active` via `resolve_active` versus this plugin's
   tri-state `activation` via `CWF::ToolCheck::resolve_activation` (`AgentScope.pm:148`).
4. **DD6's pressure valve is unbuilt, and DD6 rests on it.** DD6 ships `enforce` by default
   and argues a project hitting an unexpected refusal "flips one key". `DENY_REASON`
   (`AgentScope.pm:47-50`) names `.cwf/tool-check/agent-scope/settings.local.json` — a file
   that does not exist — with no schema hint, and never names `exempt-agents`, which is the
   actual repair for a bounded project-defined agent. **`h-` therefore carries the literal
   path and a minimal starter JSON (`activation` plus `exempt-agents`).** If the owner
   declines that, then the successor is a *prerequisite* for the `enforce` recommendation,
   not a follow-on — that is the DD6 decision changing, and it must be taken deliberately
   rather than inherited.

### DD16 — Restate what the reader must execute; cite the demonstration

**Owner-directed, and it widens this task.** This is CwF process, not the reviewer bound.
Recorded as a deliberate scope decision rather than smuggled in.

**Re-priced, and the owner re-ruled.** Revision 5 built this decision out to nine artefacts —
including a pattern alternation in `SectionRefs.pm` and a reference resolver in
`plan-mechanical-check`, both hashed executables with owed tests — against an original ruling
made when the stated cost was "two edits". The owner was asked again with the corrected price
and **scoped it to the rule and its test**. What that leaves here, and what moves, is set out
under "Scope" below. Nine of the round's twenty-six findings were properties of the deferred
half, not of the rule.

**The defect.** Six improvements reports on this task carry a restatement finding. Exactly
one is wf-file-to-wf-file: `d-`'s Step 7 transcribing this file's Interface Design. The rest
are same-file redundancy or wf-file-to-`BACKLOG.md`. A rule worded about *earlier wf files*
would reach one of the five instances that motivated it, so the rule targets **content already
stated elsewhere** — an earlier wf file, a convention doc, or the backlog entry — and the test
below does the discriminating.

**This extends an existing rule; it does not invent one.** `docs/conventions/design-alignment.md`
section 5 already states progressive disclosure for skills-versus-docs, and already records the
Task 237 instance of exactly this failure — an enumeration removed because it was a second copy
that had gone stale. DD16 extends that section's scope from skills/docs to wf-step files. One
rule, two scopes.

**The discriminator.**

> **Restate what the reader must execute. Cite the demonstration that established it.**
> Test: if the earlier file changed, would a stale copy here be **wrong** (→ cite) or merely
> **less complete** (→ restate)?

Three clauses close the fail-open direction:

1. **A prohibition is a decision, not rationale — restate it in full.** An exclusion cut to a
   citation and not fetched does not read as incomplete, it reads as *permitted*. This
   design's own Interface Design correction 4 makes the point: record an exclusion with its
   reason "so a later reader does not read the absence as an oversight and add them back". The
   worked risk is `d-`'s Step 7, which carries the `--title-pcre` exclusion and the closed flag
   enumeration excluding `--output`/`--ext-diff`/`--textconv`; `f-` executes from `d-`, and a
   citation it does not fetch yields a permit set with the exclusions missing.
2. **Every citation carries a one-line gist of what it points at**, so a reader that does not
   follow it still sees that the constraint exists.
3. **A correction's imperative is restated; its demonstration and evidence are cited.** This
   is the clause that puts `d-`'s Step 7 — the worked counter-example the rule was derived
   from — on the citing side, and it is the before/after the rule ships with.

**A citation is a navigation aid, not an instruction.** The link target in a wf file is
authored by the previous phase's model and read by ten reviewers who are told to follow it, so
it selects which file a reviewer opens next — the "never let untrusted content choose the next
tool call" shape the threat model names for `{arguments}`. The preamble rule says so in one
line: a reference points at evidence; a target outside this repo or outside this task's reach
is a **finding, not a fetch**. Low blast radius — Read-tier — but it is a new
instruction-adjacent surface this task introduces, and it had no line anywhere.

**Placement.** The rule goes in `.cwf/docs/skills/workflow-preamble.md` as its **own
unconditional section after Step 4**, worded about predecessor wf-step files. It is explicitly
*not* nested under Steps 2–4, which concern hierarchical **parent-task** inheritance and are
gated `If subtask (not top-level)` — a rule anchored there would not fire on a top-level task,
which is the population that produced the defect. The file is the right one: all ten phase
skills read it. The abstraction it derives from is `.cwf/docs/abstractions/wf-phase.md` —
"owns one file … and hands over by writing that file".

**The file's H1 is amended in the same edit.** It reads `# Workflow Preamble (Steps 1-4)`, and
a new non-step section after Step 4 makes that title false — the same staleness class
`design-alignment.md` section 5 records for the Task 237 enumeration. There is already a
`## Status Field` section past Step 4, so the title was drifting before this change; it is
corrected here rather than left for the next reader.

**Both halves ship together, because `docs/` does not travel.** `scripts/install.bash:33-34`
copies only `.cwf`, `.claude/skills`, `.claude/rules`, `.claude/agents`. A consuming project
given the slogan with its decision procedure in `docs/` would receive an instruction whose test
it cannot reach — DD16 failing its own test, since a shipped instruction citing an absent file
is not less complete, it is wrong. The rule **and** the test go in the preamble.

**The reference form — owner-ruled.**

> **A reference to a section of a markdown file uses the markdown-link form** —
> `[Heading](path#anchor)`, or `[Heading](#anchor)` within the same file.
> **The link text names the heading**, because the link text is what a reader without `Bash`
> greps for and what `cwf-markdown-reader section` takes as its argument.

`[Heading](path#anchor)` earns its place by carrying *both* properties the section-sign form
split between citation and fetch: the link text is the fetch string and the target is the
navigation. A reference whose link text matches no heading passes an anchor check while
silently breaking the fetch — NFR5's silent-absence hazard relocated onto the plan record.
This design contained one (`[Note 1](d-implementation-plan.md#supporting-changes)`: anchor
resolves, link text names no heading).

**"Names the heading" is deliberately not "equals the heading", and the reason is measured.**
An abbreviated link text — `[Step 7]` against a heading titled "Step 7: Derive and audit the
permitted set (FR10 + AC2)" — is **conforming**: it is a prefix that identifies the heading
uniquely within the target file, and `cwf-markdown-reader section` already matches on
case-insensitive substring. Equality would fail seven of this file's own references, and the
rule's first act would be to condemn the artefact introducing it. What is **not** conforming
is link text that identifies no heading, or identifies more than one.

That last clause is why this rule is **not machine-enforced in this task**. Review sections
repeat by construction: this file carries five `### Security Review` headings, one per round,
and slugging yields `security-review-3`, `-4`. A citation to one has link text matching five
headings, so a checker implementing "names the heading" as uniqueness would emit a permanent,
unfixable finding for a heading shape the plan-review skill itself produces on every task,
every round. The rule is guidance a human and a reviewer can apply with judgement; the checker
that would need a duplicate-suffix carve-out is deferred with the rest.

**The section sign is retired for section citations.** Owner-ruled, and the reason is one no
technical argument displaces: **it has no key on a standard keyboard**, so the maintainer of
this repo cannot write a citation, grep for one, or correct one without a compose sequence or a
copy-paste. The form was model-authored — defined in `.cwf/docs/glossary.md`, propagated from
there into the conventions, the skill bodies, thirteen agent definitions and two
command-helpers — with no human in the loop at any point. Revision 4's argument for keeping it
(substring tolerance) survives as the abbreviation clause above rather than as a reason to keep
the character.

**Scope — what lands here, and what moves.**

Landing in Task 253, all documentation, no hashed executable changed for this decision:

- `.cwf/docs/skills/workflow-preamble.md` — the rule, its test, the data-not-instruction line,
  and the H1 correction.
- `.cwf/docs/glossary.md` — the `section citation` entry (`:378-402`) **defines** the retired
  form and says `path#anchor` is preferred only for *ordinary* references. It is amended here,
  not deferred, because it is the definition rather than an occurrence, and because it is the
  **shipped** one: `docs/` is maintainer-tier and never travels, so leaving the glossary alone
  would make the retired form the only *shipped* statement of the reference rule. Two live
  shipped instructions for one case is the unreconciled-parallel-rule defect this decision was
  already corrected for once. `.cwf/docs/glossary.md` is hash-recorded; DD3 covers the refresh.
- `docs/conventions/cross-doc-references.md` — rows `:17`, `:18`, `:19` and the precedence
  paragraph `:23-30` are **named in the amendment scope**, not just `:20`. Replacing `:20`
  alone leaves `:19`'s backticked `` `path#anchor` `` and the new form as two live forms with
  the only text adjudicating between them (`:23-30`) deleted; `:18` gives the intra-task form
  as a bare filename and so never sanctions the form this task's own heaviest usage takes; and
  `:17` sanctions free link text, which the link-text clause narrows. Each row is replaced or
  explicitly kept with a reason.
- `docs/conventions/design-alignment.md` — section 5 gains wf-step files as a scope.

**Moving to the `BACKLOG.md` entry "Purge the section-sign citation notation from the live
surface"** (High), which already owns the 96 occurrences across 27 files:

- The `SectionRefs.pm` alternation for `[Heading](path#anchor)`. Both existing patterns require
  backticks — `$SECTION_CITATION` (`:72-76`) matches only the section-sign form, and
  `$ANCHOR_CITATION` (`:79-81`) requires path and anchor inside one pair — so the markdown form
  is unchecked for CwF-owned files. **Retire-before-purge is what makes deferring this safe**:
  nothing converts in this task, so nothing drops out of `cwf-manage validate` coverage, and
  the alternation stops being urgent. It becomes the purge task's first change instead.
- The `plan-mechanical-check` reference resolver, with the decisions it needs and did not have:
  which base a file-relative link resolves against (`path_check` probes `-e "$ROOT/$probe"`,
  repo-root-relative, so every wf-file link would dangle); containment of a model-authored
  path (`extract_path_tokens` rejects absolute paths and globs but **not** `..`, and legitimate
  references traverse upward); no symlink follow; a read cap; no echo of target content into a
  finding; heading extraction via `cwf-markdown-reader --json` rather than an `^#` scan that
  would invent headings from fenced blocks; a `:line`-suffix strip so the check does not land
  in the `path-advisory` channel whose standing reflex on this task is already "adjudicated:
  false positive"; and whether an unresolved reference stays advisory when clause 1's failure
  direction is a prohibition read as permitted.
- The ~25 `` `path.md` § "Heading" `` citations in this task's own files, and the wider live
  surface. Notation-mentions inside this decision and numeric section references (`§5`) are
  ordinary prose and are not citations.

**Reader access is not uniform.** Five of the ten reviewers hold no `Bash`, so for them
following a reference is a whole-file `Read` or a `Grep`, not a cheap `cwf-markdown-reader`
fetch. The transitive saving is real — five reviewers per round stop paying for a duplicate —
but it is a cost traded for turns, not a free win, and clause 2's gist is what keeps it from
inverting.

**Sequencing — the reference convention is `d-`'s Step 1, and `f-` lands it before any other
change** (owner-directed). It governs how every subsequent artefact in this task is written,
and `f-` makes further documentation edits; landing the convention first means those are
authored in the new form rather than converted after the fact.

This does **not** displace the lockout containment, which remains the first change to *code*
and the precondition for arming the plugin. The two coexist because they are about different
things: the convention is docs-only, touches no plugin path, and cannot interact with the
fail-closed verdict. `d-` must keep that distinction visible when it renumbers, or a reader
meets two steps each labelled "first".

**Cost, at the re-ruled scope.** Four documentation files, one manifest entry for the glossary,
and **one `d-` revision with its own review round** to fix `d-`'s Step 7. The owner has ruled
that last one in: propagating a known-stale plan is worse than the round. No hashed executable
changes for this decision, and no tests owed by it.

**Register the preamble.** `workflow-preamble.md` binds agent behaviour, already carries a
command-injection guard (`:18-24`), and is **not** in `script-hashes.json` — while DD8's
sibling clause lands in `cwf-agent-shared-rules.md`, which is. DD3 refreshes the manifest in
this commit anyway, so recording it costs one entry.

**Revision history, cited not restated.** Revision 4 shipped this decision with five wrong
structural claims — the placement anchor, the shipped/maintainer split, a "no rule anywhere"
over-generalisation, a "4 of 4 reports" miscount, and a "corrections stay in place" carve-out
that exempted the very example the rule came from. Revision 5 added two more of the same kind:
a `SectionRefs.pm:34` citation that records the *intra-file* form rather than the path-carrying
one, and an instruction to reuse `SectionRefs::_slugs` across a module boundary when that sub is
underscore-private and `@EXPORT_OK` carries only `qw(validate skipped_count unscanned_files)`.
Every one was an assertion about a file made without opening it. The reports are preserved
under `plan-reviews/design/`; keeping the forensics inline violated clause 3 of this decision's
own rule, so they are cited.

## System Design

### Component Overview

- **`.cwf/lib/CWF/ToolCheck/Plugin/AgentScope.pm`** — unchanged in disposition
  (allow-on-match, fail-closed, subagent-scoped). Four changes: the embedded defaults layer
  (DD2), the compile-and-lint pass in `load()` (DD1/DD12), the `exempt-agents` key from
  trusted layers only (DD5), and `ACTIVATION_DEFAULT => 'enforce'` (DD6).
- **`.cwf/scripts/hooks/pretooluse-bash-tool-check`** — `run_check` gains pattern text, the
  lint report, per-layer JSON-parse status and the `inert:` line (DD7).
- **`.cwf/docs/tool-check-rules.md`** — the shipped user-facing spec for this plugin, and
  four of its statements become wrong. It is amended at all four: the Plugins table row and
  `:24` ("`agent-scope` … has no rules yet" / inert, activation off); `:216-219` ("Every
  other plugin is **off** until a trusted layer turns it on"); the Rule schema section
  `:124-158`, which enumerates the top-level keys and has no `exempt-agents`; and `:91-96`,
  which documents the project-local layer as the ephemeral `/cwf-config tool-check off`/`on`
  toggle and says "do not hand-edit the files" — DD2 makes that layer the operative home for
  widenings and NFR2 sanctions hand-editing it. **This amendment also carries DD15's clause**:
  `agent-scope` has no seeder, so the user creates
  `<root>/.cwf/tool-check/agent-scope/settings.local.json` by hand, with the shape taken from
  § "The layer file". Naming the file and its starter shape is what turns DD2's "a user adds
  a JSON entry" from true-in-principle into an instruction someone can follow, and it costs a
  clause in an edit already being made.
- **`.cwf/docs/conventions/shell-hygiene.md`** — the bounded-agent scratch carve-out (DD4),
  in this document only.
- **`.cwf/docs/skills/cwf-agent-shared-rules.md`** — the refused-check reporting clause (DD8).
- **`.cwf/docs/skills/workflow-preamble.md`** — DD16's rule **and its test**, as an
  unconditional section **after Step 4**, never nested under the subtask-gated parent-context
  block (Steps 2–4). Read by all ten phase skills. **Added to `script-hashes.json`** in DD3's
  refresh — it binds agent behaviour and already carries a command-injection guard at `:18-24`.
- **`docs/conventions/cross-doc-references.md`** — the markdown-link rule for section
  references (DD16), retiring `§ "Heading"` for that case. The amendment scope is rows `:17`,
  `:18`, `:19` **and** the precedence paragraph `:23-30` — each replaced, or explicitly kept
  with a reason — not `:20` alone. Replacing `:20` by itself deletes the only text adjudicating
  between anchor forms while leaving `:19`'s backticked `` `path#anchor` `` live beside the new
  rule, which is the two-live-forms defect DD16 exists to correct, reached by the very edit
  meant to close it. `:18` gives the intra-task form as a bare backticked filename and so never
  sanctions the form this task's own heaviest usage takes; `:17` sanctions free link text,
  which the link-text clause narrows.
  Maintainer-tier and **not shipped**, which is correct here: it governs how CwF's own source
  is written. Revision 4 dropped this file from scope on a finding about the *discriminator*;
  that was right about the discriminator and wrong to remove the file, since DD16 mandates a
  reference form this convention owns.
- **`.cwf/docs/glossary.md`** — the `section citation` entry (`:378-402`), which defines the
  retired form and is the **shipped** definition. Amended here rather than deferred to the
  purge task: it is the definition, not an occurrence, and `docs/` does not travel, so leaving
  it would make the retired form the only shipped statement of the rule (DD16). Hash-recorded.
- **`.cwf/docs/conventions/subagent-tool-selection.md`** — the Evidence-method tier-ladder
  consequence: tier 5 is unreachable for a bounded agent, tiers 3–4 only by enumeration.
  Hash-recorded.
- **`.cwf/docs/reference/cwf-markdown-reader.md`** — the quoting coupling note from Interface
  Design correction 1: the permit admits L7's double-quoted branch, so `section "Title" FILE`
  is the documented and permitted form. Hash-recorded.
- **`docs/conventions/design-alignment.md`** — § "5. Cross-document references" gains wf-step
  files as a scope. DD16 extends this rule rather than creating a parallel one. Maintainer-tier
  is correct here: §5 already lives there and this is a scope clause, not the operative
  instruction.
- **`.cwf/scripts/command-helpers/plan-mechanical-check`** — **not touched.** The reference
  resolver DD16 originally specified moves to the purge backlog entry with the unresolved
  design questions it needs: resolution base, path containment, symlink refusal, read cap, no
  echo of target content, heading extraction via `cwf-markdown-reader --json`, the `:line`-suffix
  strip, and whether an unresolved reference stays advisory.
- **`.cwf/security/script-hashes.json`** — refreshed in the same commit (DD3).
- **`CWF::ToolCheck`** — **unchanged.** `rule_matches`, `merge_rules`, `resolve_activation`
  and the fold are used as they are.
- **`tool-check-seed`** — **not touched.** DD2's reversal removes it from this task entirely,
  and DD15 extends the prohibition to the two skills that expose it
  (`.claude/skills/cwf-config/SKILL.md:58`, `.claude/skills/cwf-init/SKILL.md:149`) — an
  `agent-scope` branch in either is the same drive-by by another door.

### Data Flow

1. A subagent issues a `Bash` call; the harness fires the hook with `agent_type` in the
   payload.
2. `AgentScope::load` folds [embedded defaults, user-global, project-local] through
   `merge_rules`, intersects with a parsed checked-in layer, compiles and lints every
   pattern (dropping and naming non-conformers), resolves activation, and computes the
   exemption list from trusted layers only.
3. `verdict()` abstains if the payload is not a subagent call, if `agent_type` is exempt, or
   if the effective rule set is empty (the lockout guard).
4. Otherwise each anchored pattern is applied to the whole command. First match ⇒ abstain.
   No match ⇒ deny with the fixed `DENY_REASON`; a deny caused by a dropped malformed entry
   carries its own reason instead (DD12).
5. `normalise_verdict` downgrades a deny to a recorded abstain under `observe`;
   `fold_verdicts` composes with any other plugin's verdict.

No I/O, no subprocess and no repository walk beyond what the hook already does (NFR1). The
cost is N anchored regex applications against a command bounded at 64 KiB, inside the
existing `PLUGIN_FLOOR` share and the `timeout => 5` backstop. L6 is what keeps N bounded
work rather than potentially unbounded backtracking.

## Interface Design

### The layer file

```json
{
  "activation": "enforce",
  "exempt-agents": ["general-purpose", "claude", "Explore", "Plan"],
  "rules": [
    { "id": "agent-scope-git-status",
      "guidance": "read-only: working tree status",
      "regex": "\\Agit status(?:[ \\t]++(?:--porcelain|--short|-s|-b))*+[ \\t]*+\\z" },

    { "id": "agent-scope-git-log-oneline",
      "guidance": "read-only: bounded one-line history",
      "regex": "\\Agit log --oneline -[0-9]{1,3}[ \\t]*+\\z" },

    { "id": "agent-scope-markdown-reader",
      "guidance": "read-only: CwF markdown section reader",
      "regex": "\\A\\.cwf/scripts/command-helpers/cwf-markdown-reader[ \\t]++(?:sections|section|frontmatter)(?:[ \\t]++[^\\n\\r;|&<>`$()'\"\\\\ ]++)*+[ \\t]*+\\z" }
  ]
}
```

**Illustrative shape, not the shipped set** — deriving and auditing it is `d-`'s work under
FR10 and AC2. Three things the shapes are carrying deliberately:

- The argument class in the third entry excludes `\n` and `\r` explicitly (L4). The first
  draft's equivalent did not, and admitted `… sections a.md\nrm -rf x`.
- Every quantified group is possessive (L6).
- The third entry anchors a **repo-relative** helper path, which holds only because
  `.cwf/docs/conventions/shell-hygiene.md` § "Launch subagents from the project root"
  guarantees the working directory. `d-` names that dependency where the set is derived —
  agent prompts elsewhere direct absolute paths for tool arguments, and an absolute-path
  invocation would not match.

**Five corrections `d-` must apply when it derives the real set.** These are findings, not
preferences. Three of them are corrections to the *first* revision of this list, which the
second review round found wrong — two of those by execution, and that fact is DD14's
evidence, not an aside:

1. **The `cwf-markdown-reader` entry as drafted denies the reader's own documented usage,
   and the obvious repair reopens composition.** Its argument class excludes `"`, `'` and
   space, but the interface is `section "Title" <file>...` where the title is a heading that
   routinely contains spaces — `section "Data Flow" c-design-plan.md` is a real invocation
   used while writing this file, and the drafted pattern refuses it. The entry must admit a
   quoted first positional and the documented **multi-file** form.
   **The quoted form must be inert — but single-quote-only was an over-narrowing, corrected
   in revision 4.** The first revision said this needed "its own L4 treatment"; that was
   wrong. L4 is the `\n`/`\r` and Unicode rule, and the exclusion the quote characters were
   actually performing is `$` and `` ` ``. A double-quoted span still expands, and the bypass
   was demonstrated, not argued:
   `section "$(touch <scratch>/pwned; echo Goal)" c-design-plan.md` created the file and
   printed `## Goal` normally.

   **However, the repair overshot, and two lenses caught it independently.** L7 admits *two*
   inert forms: single-quoted, **or** a double-quoted span additionally excluding `$`,
   `` ` `` and `\`. Revision 2 collapsed that to single-quoted only — and CwF's own documented
   invocation is **double**-quoted. `.cwf/docs/skills/cwf-agent-shared-rules.md:25` binds
   subagents to `section "Title" FILE`, and `docs/conventions/cross-doc-references.md:20`
   makes the citation and the fetch the same string, so every `§ "Heading"` citation in the
   repo produces a double-quoted call. A single-quote-only permit therefore **denies the form
   CwF instructs its own reviewers to use** — and DD16 makes that call the standard way every
   later phase reaches an earlier one, multiplying the frequency. Under DD8 each such fetch is
   `state: error`; under DD14's trigger gap the likelier outcome is a reviewer that never
   issues the call and reports `no findings`, which is NFR5's primary hazard.

   **`d-` derives the entry admitting L7's double-quoted branch** —
   `"[^"\n\r$` + backtick + backslash `]*+"` — so the permit, the shared-rules usage text and
   the citation convention agree on one quoting style. `e-` § "Coupling" TC-C1 already asserts
   that equivalence, so this would otherwise have failed the build rather than shipping; it is
   cheaper to fix the permit here than to discover it in `g-`.
   **Derive the entry from the helper's own contract, not by hand.**
   `.cwf/docs/reference/cwf-markdown-reader.md:27-29` records that the usage text is
   deliberately single-sourced in the POD and sealed by `t/cwf-markdown-reader.t`;
   `.cwf/docs/skills/cwf-agent-shared-rules.md:25-27` states the form binding on subagents.
   Hand-transcription is what produced this defect and it also missed half the CLI
   (`frontmatter`, `--no-line-numbers`, `--json`, `--exact`, `-n <spec>` with an empty
   title). `d-` lists which options are admitted and which excluded **with reason**, and
   records the resulting coupling — a CLI change must move the permit — in
   `.cwf/docs/reference/cwf-markdown-reader.md`, where that helper's decisions already live.
   **`--title-pcre` is excluded deliberately**, not by omission: the helper compiles that
   argument as a regex, so admitting it hands an unbounded-backtracking input to a child
   process that sits outside the hook's own `timeout => 5`. This is L6's reasoning applied
   to a pattern the *bounded agent* supplies. `.cwf/docs/conventions/subagent-tool-selection.md:104`
   already forbids it in agent-facing instructions.
2. **`git status` is a want, not a need.** No reviewer agent definition instructs it. It is
   in the illustrative set because it is the obvious first example, which is not a reason.
   `d-` includes it only if a reviewer prompt actually calls for it; FR10's evidence method
   applies to it like any other entry.
3. **`git log` and `git show` are not read-only, and the first revision's reason for adding
   them was the command-head test FR2 exists to refuse.** Saying "both are read-only" is
   precisely the reasoning correction 2 uses to *strike* `git status` — an asserted need
   from no observation. It is also false. Verified by execution:
   `git log --oneline -1 --output=<path>` wrote a 46-byte file; `git show -s HEAD
   --output=<path>` wrote 332 bytes. No redirection and no shell metacharacter: the write is
   a diff **option** both commands accept, so DD1's anchoring does not touch it.
   `.cwf/docs/conventions/shell-hygiene.md:114-123` already excludes `git diff`/`git log`/
   `git show` **by name, for this exact reason** — `--output=<file>` (file clobber) and
   `--ext-diff` (arbitrary exec).
   These two may still earn a place, because "when did this line arrive" has no Read-tier
   substitute — but they must earn it through FR10 like every other entry, and if admitted
   they carry the highest audit weight in the set. The pattern must be a **closed flag
   enumeration** that forbids any unenumerated `--*` token, with `--output`/`-O`,
   `--output-indicator*`, `--ext-diff` and `--textconv` outside the admitted space. Anchoring
   at `\Agit log` is what makes the head admissible at all, since it closes
   `git -c core.pager=… log` and `GIT_EXTERNAL_DIFF=… git log`; that is the argument DD1
   supports, and it must be the one cited.
   **This corrects DD4's rationale, which is incomplete as stated.** DD4 refuses a scratch
   carve-out because "admitting `>` reopens redirection" — but `--output=<file>` *is*
   redirection with no `>` in the command string, and `--ext-diff` is arbitrary execution
   with no metacharacter at all. FR1 routes 2 and 7 are reachable through a command the
   design was about to admit. DD4's decision stands; its reason needs this clause.
4. **`git diff` and `security-review-changeset` are excluded by DD13**, and the exclusion is
   to be recorded with its reason at the point of derivation, so a later reader does not
   read the absence as an oversight and add them back.
5. **Derive the helper entries from the generated grant, not from memory.**
   `.cwf/scripts/command-helpers/cwf-claude-settings-merge:181-183` emits `Bash(<path>:*)`
   for **every** top-level command-helper in `script-hashes.json` — so today every
   `Bash`-holding reviewer already has a prompt-free, whole-argument-space grant over the
   entire helper corpus, a decision already recorded at
   `.cwf/docs/reference/cwf-markdown-reader.md:354-365`. `agent-scope` replaces that grant in
   effect with a hand-derived set naming one helper. `d-` walks the same `script-hashes.json`
   list and records **per helper**: permitted, or excluded with reason. Without that the two
   surfaces drift silently — a helper added later gets a `Bash(...:*)` grant automatically
   and an `agent-scope` deny automatically.

**The entry contract gains one clause from all of this** (§ "The entry contract"): an
entry's argument space must not admit an option whose value the permitted program
**compiles or executes** — `--title-pcre`, `--ext-diff`, `--textconv` are the worked
instances. And the contract must say what the pattern constrains: **pre-expansion command
text**. The illustrative entry admits `*`, `?`, `[`, `{` and `~`, which the shell expands
*after* the hook has matched, so the argv finally executed is not the string the auditor
read. Neither is a mutation route for a read-only helper, but "the pattern *is* the argument
space" is the claim AC2's audit rests on, and it is true only with that qualification.

### The entry contract (audited per AC2)

Every entry carries, in `d-`'s recorded audit:
1. the anchored pattern, conforming to L1–L7;
2. the affirmative read-only argument over **the argument space the pattern admits** — not
   over the command's whole option surface, which anchoring has already closed. The pattern
   constrains **pre-expansion command text**: an admitted `*`, `?`, `[`, `{` or `~` is
   expanded by the shell after the hook has matched, so the argv finally executed is not the
   string the auditor read;
3. its observation, or a written reason for its absence (FR10). Observation is necessary,
   not sufficient: a command a reviewer once ran that mutates state does not thereby qualify;
4. confirmation that the argument space admits **no option whose value the permitted program
   compiles or executes** — `--title-pcre` (compiled as a regex by the reader), `--ext-diff`
   and `--textconv` (arbitrary exec) are the worked instances. An entry may be read-only in
   every argument it names and still hand execution to the program it permits.

### Evidence method (FR10)

In-tree sources only. None needs a collection pipeline and none can capture credentials.
`pretooluse-payload-capture` is used only for a named gap the below leave, and its
default-off opt-in is recorded as a structural coverage gap in `g-`.

| # | Source | What it supplies |
|---|---|---|
| 1 | `.cwf/docs/skills/cwf-agent-shared-rules.md` § tool-tier | the normative bound |
| 2 | `.cwf/docs/conventions/subagent-tool-selection.md` | **the rubric's actual owner** (the shared-rules file defers to it at `:64`), and the source of instructed command text the shared-rules pointer does not carry — e.g. `:87` "**Obtaining sizes**: `wc -l` on the target" |
| 3 | this repo's own `f-`/`g-` exec files | real reviewer command text already on disk |
| 4 | the reviewer agent definitions | what each is instructed to run |
| 5 | `.claude/settings.json` `permissions.allow` **plus** `.cwf/docs/conventions/shell-hygiene.md:114-123` | a curated read-only corpus admitted under the same criterion DD1 adopts, **with its rejects and their reasons already written down** |

**Source 5 transfers candidates, never patterns**, and the caveat is why it is a source
rather than the answer: it is a `Bash(<prefix>:*)` corpus judged under a harness that splits
on shell operators, which `.cwf/lib/CWF/ToolCheck.pm:157` does not do and DD1's anchoring
exists to replace. Its exclusion table is the more valuable half — it is what caught
correction 3.

**Source 2 exposes a consequence `d-` must state rather than discover.** The tier ladder
positively sanctions tier 3 (`rg`/`grep`), tier 4 (`sed`/`awk`/`cat`/`head`/`tail`) and tier
5 (program composition — `find … -exec …`, pipelines, `xargs`). DD1 admits **no** composition
at all, so tier 5 becomes structurally unreachable for a bounded agent and tiers 3–4 only by
enumeration. Either those documents gain a bounded-agent caveat, or DD1 states that the
ladder describes unbounded agents and the bound is silent about it. It must be stated
somewhere: a reviewer told tier 5 exists and then denied it reads the denial as a bug, files
it as one, and the control loses credibility for a reason that is documentation, not design.

## Constraints

Carried from `b-` and binding on `d-`/`e-`/`f-`:

- `Bash` is not withdrawn from reviewers; read-only verification is the capability being
  protected.
- Dispositions are code. No configuration file may change allow-on-match or fail-closed
  (NFR4).
- The checked-in layer may only narrow `rules`, may raise activation at most to `observe`,
  and does not participate in `exempt-agents` at all (DD5). The **embedded** defaults layer
  is a different thing under a different provenance token and *does* carry `exempt-agents`;
  the two must not be conflated, because one lives in hash-tracked source and the other
  arrives with a clone.
- **This is a guardrail, not a boundary.** No artefact of this task may claim otherwise.
  Residuals, stated and not closed (AC12): the hook is fail-open at its own edge; the
  `agent_id`/`agent_type` payload fields are undocumented harness surface and the plugin
  fails open if they vanish; `--check` cannot prove the harness invoked the hook; **the bound
  covers what a reviewer may run, not what may be run on a reviewer's behalf** (DD5
  residual 1); **the exemption list bounds the list, not the agent-name namespace** (DD5
  residual 2); and **the bound covers the `Bash` tool only** — an agent granted `Write`,
  `Edit` or `NotebookEdit` is untouched by any of it, and FR1 routes 1–3 and 7 are reachable
  through that grant. CwF's own ten reviewers carry no write tool (checked), so the claim
  holds for them; it does **not** hold for a consuming project that grants one, and
  `agent-scope: enforce` must not be read as a write bound.
- POSIX-only, core Perl modules only, `use utf8;`, British spelling in prose.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No — 2–3 days.
- [ ] **People**: Does this need >2 people working on different parts? No.
- [x] **Complexity**: Does this involve 3+ distinct concerns? Yes — the permitted set and
      its lint, the subject axis, and the activation default.
- [x] **Risk**: Are there high-risk components that need isolation? Yes — arming a
      fail-closed check by default binds every consuming project on upgrade.
- [ ] **Independence**: Can parts be worked on separately? Not usefully.

**Two signals triggered; decomposition still not recommended.** Review reduced the buildable
surface rather than growing it: DD1 removes the tokeniser, DD2's reversal removes the seed
work entirely, DD4 removes the containment work, DD5's simplification removes the
intersection code, and DD11 confirms FR6 and most of FR7 are inherited.

**Corrected at revision 6 — this paragraph had gone stale and understated the surface.** It
read "one plugin file, one hook reporter, and three documentation amendments", which was true
at revision 3 and false once DD16 landed. DD16 at revision 5 added two hashed executables with
owed tests; the owner was re-asked with that price and scoped DD16 to its rule and test, which
returns the buildable surface to code plus documentation with no new executable. What is left
is **one plugin file, one hook reporter, and eight documentation amendments** — five for the
bound and its reporting, four for DD16, one shared. The count is derived from Component
Overview; it is not maintained here, per DD16's own rule.

## Owner Decisions — SETTLED

All seven are ruled. `d-`/`e-`/`f-` follow these; none is reopened without the owner.

**1. Where the default command list lives — layer files, NOT embedded in code.**
`~/.cwf/tool-check/agent-scope/settings.json` (user-global) and
`.cwf/tool-check/agent-scope/settings.json` (project-local), matching the layout the `bash`
plugin already uses at `~/.cwf/tool-check/bash/settings.json`.

**This reverses DD2 and part of DD15, and the design was wrong to re-litigate it.** The
directory layout was already decided before this task; DD2 chose embedded-in-code defaults on
the strength of DD2's own reversal removing the seeder, without checking that the location had
already been settled. That is the same defect this task keeps repeating — a decision asserted
without reading what already exists.

Consequences, so `d-` does not have to re-derive them:
- **A seeder is back in scope.** DD15's blanket "`agent-scope` has no seeder and `f-` must not
  build one" no longer holds for the defaults themselves. The prohibition on *drive-by* edits
  to `cwf-config`/`cwf-init` stands unless writing the defaults requires them.
- **`DEFAULT_RULES`-as-a-constant is not the shipping mechanism.** It may survive as the source
  the seeder writes from; it is not what `load()` reads.
- **Decision 4 largely dissolves.** The escape hatch was missing because no file existed at a
  known path. Now the file ships, so "edit this file" is a real instruction.
- **The integrity residual gets worse, and must be stated louder.** `.cwf/tool-check/` is
  untracked and unrecorded in `script-hashes.json`, and `cwf-manage validate` is
  allowlist-based, so it cannot see a widened allowlist there. With the operative set now
  living in that file rather than in hash-tracked source, `--check` is the *only* detector.
  `h-` says so plainly.

**2. Per-agent rules via a slug directory — DEFERRED to a later task.**
The eventual design is `~/.cwf/tool-check/{slug}/` and `.cwf/tool-check/{slug}/` matching rules
against agents and subagents by slug. **Not built here.**

So `exempt-agents` as a separate key is **not built either** — it was standing in for exactly
this, and the slug directory subsumes it: an agent with no rules for its slug has nothing to
match, which is the exemption. Building a one-off key now would be a mechanism the successor
task has to unpick.

**Consequence `f-` must not discover on its own**: with per-agent scoping deferred and
activation `enforce` (decision 3), the bound applies to subagent calls uniformly. `d-` states
which agents that reaches and what breaks, rather than leaving it to be found in someone's
session.

**3. Activation — `enforce`, on by default.** No observe-mode first release.

**4. The escape hatch — not fixed in this task.** Owner-accepted. Decision 1 supplies most of
it for free (the file now exists at a known path); what is *not* being built is tooling or
guided repair. `h-` records the gap as a known limitation rather than pretending otherwise.

**5. `permissions.deny` — DECLINED.** Owner's reason, recorded verbatim because it is the
answer to the finding: **review agents cannot write files — that is the whole point.** CwF's
ten reviewer definitions carry no `Write`, `Edit` or `NotebookEdit` grant (verified), so the
`Write`/`Edit` residual is not reachable for the population this task bounds.

The residual stays in Constraints and now carries its refusal: the gap applies only to a
*consuming project* that grants a write tool to a reviewer-shaped agent, which is that
project's decision to make. `agent-scope: enforce` still must not be read as a write bound.

**6. A check a reviewer cannot perform — escalate to the human.** The reviewer returns a
"needs human review" disposition naming the claim it could not settle. No read-only
`cwf-regex-probe`; no new hashed helper.

**7. The lockout route — SHIP IT, deliberately.** Owner's reason: **a plugin bug that denies
everyone is a loud failure, and loud is what you want on a broken ship.** No `in_scope()`
predicate, no containment work, `ToolCheck.pm` and the hook stay unchanged.

This is a considered acceptance, not an oversight, and `h-` must say so — otherwise the first
person to hit it files it as a bug and someone "fixes" it into a silent failure. The trade
being accepted: a crash in the checking code denies **every** caller including the main agent,
and the recovery is `activation: off` in the layer file from decision 1.

## Validation
- [ ] **All seven owner decisions are SETTLED** — see § "Owner Decisions — SETTLED"
      above. `d-`, `e-` and `f-` follow them; none is reopened without the owner
- [ ] Design review completed — five reviewers, all `findings`, all applied or answered
- [ ] **`DEFAULT_EXEMPT` is a code constant, and `trusted_layers()` reads only layer-supplied
      lists.** Not a key on the embedded layer: `trusted_layers` (`ToolCheck.pm:189-193`) is a
      fixed `project-local`/`user-global` slice and cannot see an `embedded` provenance. Merge
      is **replace**; a failed layer load falls back to `DEFAULT_EXEMPT`, never to empty
- [ ] Integration points verified: `run_check`, `cwf-manage validate` over the refreshed
      manifest
- [ ] DD13's exclusions confirmed at derivation time, not inherited: no bounded agent
      invokes `git diff` or `security-review-changeset`
- [ ] `d-` derives the `cwf-markdown-reader` entry from the helper's POD contract, and the
      helper entries from the `script-hashes.json` walk `cwf-claude-settings-merge` already
      uses — neither by hand
- [ ] **`d-` derives the manifest-refresh list from Component Overview**, not from DD3's prose.
      DD3's hand-maintained count had already gone stale at "four recorded files" while
      Component Overview carried nine
- [ ] The tier-ladder consequence is written somewhere binding (Evidence method source 2):
      tier 5 is unreachable for a bounded agent, tiers 3–4 only by enumeration
- [ ] **L3 is an allowlist of admitted `(`-forms**, not a denylist of `(?m`/`(?s`/`(?i`. `e-`
      carries `(?^i:`, `(?x)`, `(?{ })`, `(??{ })` and `(?R)` as negative cases alongside the
      four already named
- [ ] **The `use re` exposure is pinned** — either an explicit `(?^…)` reset on the validation
      copy, or a stated prohibition on `use re` in `.cwf/lib/CWF/ToolCheck.pm` with a test.
      A file-wide pragma added elsewhere must not silently re-open L1 and L4
- [ ] **DD15's `f-` prohibition**, as concrete assertions rather than "no layer file is
      written" (which would forbid `e-`'s own fixtures — `t/pretooluse-bash-tool-check-compose.t`
      already writes `.cwf/tool-check/agent-scope/settings*.json` under a tmp root):
      `tool-check-seed` unchanged in `script-hashes.json`; no `agent-scope` branch in
      `cwf-config`/`cwf-init`; `.cwf/tool-check/` still absent from the repo working tree
- [ ] **DD16 taken, not inferred** — the owner ruled the anti-duplication rule into this task,
      then **re-ruled its scope at revision 6** once the price was corrected from "two edits"
      to nine artefacts including two hashed executables. Scope widened deliberately and then
      narrowed deliberately; both recorded so a reader of the diff sees decisions rather than
      drift
- [ ] **DD16 ships its rule and test only.** The `SectionRefs` alternation, the
      `plan-mechanical-check` resolver and the ~25 citation conversions move to the `BACKLOG.md`
      purge entry. Nothing in this task converts a citation, so nothing drops out of
      `cwf-manage validate` coverage — retire-before-purge is what makes the deferral safe
- [ ] **DD16's rule and its test ship together in `workflow-preamble.md`**, in an
      unconditional section after Step 4 — not split across the `docs/` boundary that
      `install.bash:33-34` never copies, and not nested under the subtask-gated Steps 2–4.
      **The file's H1 (`# Workflow Preamble (Steps 1-4)`) is corrected in the same edit**
- [ ] **The shipped glossary entry is amended in this task**, not deferred to the purge.
      `.cwf/docs/glossary.md:378-402` is the *definition*, and `docs/` never travels — leaving
      it makes the retired form the only **shipped** statement of the rule
- [ ] **A citation is a navigation aid, not an instruction** — the preamble says so. A link
      target is authored by the previous phase's model and read by ten reviewers told to
      follow it; a target outside this repo or this task's reach is a finding, not a fetch
- [ ] **The link-text rule reads "names the heading", not "equals the heading"**, and is
      **not machine-enforced in this task**. Equality fails seven of this file's own
      references; uniqueness manufactures a permanent finding against the five `### Security
      Review` headings the plan-review skill itself produces, one per round
- [ ] **No per-phase paste.** If `f-` finds itself putting the same paragraph into
      `workflow-steps/*.md`, it has reproduced the defect the rule forbids
- [ ] **DD16 extends `design-alignment.md` section 5, and says so** — it does not stand up a
      parallel single-sourcing rule beside the one that already exists
- [ ] **`cross-doc-references.md`'s amendment names rows `:17`, `:18`, `:19` and `:23-30`** —
      each replaced or explicitly kept with a reason. Replacing `:20` alone deletes the only
      text adjudicating between anchor forms while leaving `:19` live beside the new rule
- [ ] **`d-` Step 7 is fixed, not deferred** — it is the worked counter-example the rule
      was derived from, and the owner has ruled the `d-` revision in. Its prohibitions (the
      `--title-pcre` exclusion, the closed flag enumeration) are **restated in full** per
      DD16 clause 1, not cited; only their demonstrations move
- [ ] **The `cwf-markdown-reader` permit admits L7's double-quoted branch** so it agrees with
      `cwf-agent-shared-rules.md:25` and the documented `section "Title" FILE` form. `e-`
      TC-C1 is the assertion; a single-quote-only permit fails it
- [ ] **It is `d-`'s Step 1 and `f-`'s first change** (owner-directed). The later documentation
      edits are then authored in the new form, not converted afterwards. `d-` renumbers without
      weakening the lockout containment's standing as the first *code* change and the
      precondition for arming the plugin
- [ ] **Transitional non-conformance is adjudicated once, not per reviewer** — `c-`/`d-`/`e-`
      now use markdown-link section references, which `cross-doc-references.md:18-20` does not
      yet sanction because `f-` has not run. That is deliberate sequencing, not drift

## Plan Review — design (rounds 1–4 — SUPERSEDED, retained as evidence)

Condensed at revision 6 under DD16 clause 3: the reports **are** the record, and restating
their summaries inline was this file duplicating artefacts already on disk. Each round's five
lens reports are preserved verbatim and unabridged at the path given.

| Round | Run key | Scope | Outcome | Reports |
|---|---|---|---|---|
| 1 | `10b632a3fdea` | full, 5 lenses | all findings applied | `implementation-guide/253-feature-bound-the-reviewer-role-to-read-only/plan-reviews/design/10b632a3fdea/` |
| 2 | `073b39f9e848` | full, 5 lenses | all findings applied; added DD13/DD14 and five permitted-set corrections | `implementation-guide/253-feature-bound-the-reviewer-role-to-read-only/plan-reviews/design/073b39f9e848/` |
| 3 | `4a70560f63ee` | **narrowed to the DD15 delta, 3 lenses** | findings applied; the narrowing cost the implementation round its predecessor chain — security and best-practice resolved to `predecessor state unknown` at run key `91721b3676d8` | `implementation-guide/253-feature-bound-the-reviewer-role-to-read-only/plan-reviews/design/4a70560f63ee/` |
| 4 | `3ea993be27d4` | full, 5 lenses; restored the chain | DD16's first draft killed on five structural claims and rewritten wholesale; correction 1's single-quote-only permit reversed | `implementation-guide/253-feature-bound-the-reviewer-role-to-read-only/plan-reviews/design/3ea993be27d4/` |

**Round 3's narrowing is the one durable lesson**, and it is kept in prose because it is a
process finding rather than a plan finding: scoping a round to a delta leaves the unrun lenses
recording `not run`, and `plan-review.md`'s step 0f reads only the **last** block — so the next
phase's reviewers inherit `predecessor state unknown` rather than a verdict. A narrowed round
is cheaper in the round and more expensive in the next one.

## Plan Review — design

Plan revision reviewed: `b2a89477faa8f4a223b765ea8e5503bd166acd7f`
Run key: `b2a89477faa8`

Mechanical check: 1 finding — the `ToolCheck.pm:157` `path-advisory`, adjudicated identically
in rounds 1–4 (the extractor strips `#anchor` at `:277` but not a `:line` suffix; the file
exists). **Fifth consecutive round for the same false positive.** Robustness named the
consequence rather than the finding: a channel whose standing reflex is "adjudicated: false
positive" is a channel where a real signal dies, so the `:line` strip travels with the
reference resolver to the purge backlog entry rather than being carried a sixth time.

All five lenses ran. Twenty-six findings; all applied, deferred with their open questions
stated, or converted to a named owner decision. **No finding was rejected outright.**

**Three convergences drove the round.**

1. **L3 is a denylist inside a design whose thesis is that denylists fail.** Security named
   `(?{ })`, `(??{ })` and the recursion forms; best-practice named `(?x` and the `(?^…)`
   reset group, which additionally defeats prefix-testing; improvements proposed removing the
   scanner altogether. L3 is now an allowlist of admitted `(`-forms. The shared root — a
   pattern's language depends on flags set in a **different file** from the lint — became its
   own `d-` requirement.
2. **DD16's cost had outgrown the ruling that admitted it.** Improvements re-priced it from
   "two edits" to nine artefacts including two hashed executables with owed tests, and
   observed that none of it bounds a reviewer. Put back to the owner, who **re-scoped it to
   the rule and its test**. That decision dissolved nine of this round's findings, because
   security's containment gap and robustness's path-base, heading-source, fail-open,
   link-text and duplicate-heading findings are all properties of the deferred resolver.
3. **The design kept asserting file contents without opening them.** Misalignment caught a
   `SectionRefs.pm:34` citation that records the intra-file form, and a `_slugs` reuse
   instruction reaching a private sub across a module boundary. Both were written in revision
   5 — after four rounds had already established this as the failure mode. The revision
   history now records seven instances.

**One finding reached past DD16 into a release blocker.** Robustness composed DD5's
"trusted layers only", DD2's rules-only embedded layer and DD6's `enforce` default and found
that the shipped state of every consuming project on upgrade is an **empty** exemption list —
bounding `general-purpose`, `Explore` and `Plan`, which is precisely the delegation outage the
exemptions exist to prevent. Three decisions each correct alone. The embedded layer now carries
`exempt-agents` under a distinct `embedded` provenance token, unioned across layers.

**A self-inflicted error in applying that fix is recorded rather than tidied.** The first
edit gave the embedded layer provenance `checked-in`. Constraints already reserves that token
for the repo-authored, clone-travelling layer, which DD5 excludes from `exempt-agents` because
a hostile clone authors it — so the fix would have either stripped the defaults of their
exemptions or extended exemption authorship to the clone. Caught against Constraints before
the commit; the tokens name opposite trust claims and are now explicitly distinguished.

### Security Review

**State**: findings

Summary: DD16's plan-mechanical-check resolver escalates a stat to an open on model-authored paths with no containment, symlink or output-echo decision (extract_path_tokens rejects absolute but not `..`, and legitimate refs traverse upward, so path_contained-style canonicalisation is required — the helper DD4 tells d- not to import); the L1-L7 lint is a blocklist over a pattern language and never names (?{ }/(??{ }/(?R) at DD12's new load-time compile site, where an allowlist of permitted constructs is the fail-safe inversion (safe today only because no `use re 'eval'` is in scope at ToolCheck.pm:155-158); and DD16 makes a previous phase's model-authored link target the standard cross-phase fetch without stating it is data, not an instruction. The bound itself — anchoring, hash-tracked embedded defaults, trusted-layers-only exempt-agents, no tool_input reflection, the Bash-only AC12 residual — is sound, and all three round-4 findings were applied.

Report: `implementation-guide/253-feature-bound-the-reviewer-role-to-read-only/plan-reviews/design/b2a89477faa8/security.md`

### Best-Practice Review

**State**: findings

Summary: L3's three-prefix inline-modifier denylist is defeated by `(?x` and the `(?^…)` reset group, and the pattern's flags are set in a file the lint does not cover; the table-driven `qr//` composition form the perl source names is never weighed against free-form-regex-plus-hand-rolled-scanner; `permissions.deny` is rejected wholesale though the persistence class needs no per-agent scope and is the unmitigated Write/Edit residual; and DD11's reason for keeping `Bash` is the same clone-travelling-file argument DD5 residual 2 concedes against the chosen mechanism

Report: `implementation-guide/253-feature-bound-the-reviewer-role-to-read-only/plan-reviews/design/b2a89477faa8/best-practice.md`

**Harness note**: the injection detector fired on this report in the parent's channel
(`permissions-allow-deny`), on the passage recommending a `permissions.deny` tier.
Adjudicated benign — the reviewer's own design recommendation, citing its best-practice
source. Recorded in the preserved file's header as well as here, because step 0f delivers the
lens file and not this block.

### Improvements Review

**State**: findings

Summary: the citation-convention decision adds two hashed executables, five doc edits and a re-review round that do nothing for the reviewer bound and belong in the purge backlog entry that already exists; and the seven-rule regex lint's scanner can largely be replaced by anchoring/ASCII-forcing the pattern and refusing commands containing newline, backtick or dollar before matching (tested), which deletes the rule that has already cost two revisions

Report: `implementation-guide/253-feature-bound-the-reviewer-role-to-read-only/plan-reviews/design/b2a89477faa8/improvements.md`

**Stated limit on this report**: the reviewer records that `b-requirements-plan.md` was named
in its inputs but not opened, so its FR/AC/NFR references are taken from how `c-` and `a-`
characterise them. Findings turning on a requirement's exact wording are provisional. Noted
rather than smoothed — a self-declared input gap is the reviewer doing its job.

### Robustness Review

**State**: findings

Summary: the subagent exemption list has no shipped default, so an enforce-by-default upgrade bounds every general-purpose and exploratory subagent — the outage the exemptions exist to prevent; and the new reference checker's path base, heading source and fail-open advisory disposition are unspecified

Report: `implementation-guide/253-feature-bound-the-reviewer-role-to-read-only/plan-reviews/design/b2a89477faa8/robustness.md`

### Misalignment Review

**State**: findings

Summary: DD16 leaves the shipped glossary defining the retired § citation form, under-scopes the cross-doc-references amendment to rows that leave two live anchor forms, omits two hash-recorded files it commits to editing from Component Overview and DD3's manifest list, and reuses a private SectionRefs sub across a module boundary.

Report: `implementation-guide/253-feature-bound-the-reviewer-role-to-read-only/plan-reviews/design/b2a89477faa8/misalignment.md`

## Status
**Status**: Finished
**Next Action**: `/cwf-implementation-plan 253` — **`d-` is three revisions behind and must
re-run before `f-`.** DD16 (at its re-scoped size), correction 1's quoting fix, L3's inversion
to an allowlist, the `use re` pinning and the embedded `exempt-agents` default all land in
implementation, and `d-`'s Step 7 is itself the change DD16 obliges.
**Blockers**: None blocking `d-`. Six owner decisions are recorded under Validation and should
be settled before `f-`; `d-` plans against the recommended answers and says so.

### Revision history

Condensed at revision 6 under DD16 clause 3. Each round's findings are preserved verbatim
under `implementation-guide/253-feature-bound-the-reviewer-role-to-read-only/plan-reviews/design/`;
what is kept here is only what a `d-` or `f-` author must **execute** or must not re-derive.

| Rev | What changed | What its review round then corrected |
|---|---|---|
| 1 | Initial design: anchored permitted set, the subject axis, activation default | — |
| 2 | Adds DD13 and DD14; corrects DD4's account of how a reviewer obtains its changeset; five permitted-set corrections | Three of its own corrections were themselves wrong; L7 added after a demonstrated double-quote substitution bypass |
| 3 | Adds DD15 | Cut to a third of its first draft. **Round narrowed to 3 lenses — see the round table for why that was a mistake** |
| 4 | Adds DD16 | Five structural claims killed; correction 1's single-quote-only permit reversed |
| 5 | Owner-directed: the reference form becomes the markdown link; `§` retired | Two more unverified file claims; the "check is inherited" argument inverted |
| 6 | Owner re-ruled DD16's scope after re-pricing; L3 inverted to an allowlist; embedded `exempt-agents` default | current |

**The one durable finding across all six revisions**: every structural defect in this design
was an assertion about a file's contents made **without opening the file** — seven instances
now, four of them in revisions written *after* the pattern was named. It is the single most
reliable predictor of a defect in this task's artefacts, and `d-`/`f-` should treat any
uncited claim about a file as unverified.

**What revision 6 settled that `d-` must not reopen:**

- **DD16 ships its rule and test only.** The `SectionRefs` alternation, the
  `plan-mechanical-check` resolver and the citation conversions are the purge backlog entry's
  work, not this task's. Owner-ruled on the corrected price.
- **`.cwf/docs/glossary.md` is amended here**, because it is the *definition* and the only
  **shipped** one — `docs/` never travels.
- **L3 is an allowlist**, not a denylist of three prefixes.
- **The embedded defaults layer carries `exempt-agents`** under provenance `embedded`, never
  `checked-in`, unioned across layers — without which `enforce` on upgrade bounds every
  `general-purpose`, `Explore` and `Plan` subagent.
- **`permissions.deny` is a complementary control**, not a rejected alternative, and the
  `Write`/`Edit` residual now names it as an available mitigation pending the owner's call.

## Actual Results
**The design shipped substantially as written, with one owner reversal that changed the
release's character and two simplifications that removed design surface.**

- **DD2 — reversed by the owner.** Embedded defaults in Perl became a seeded layer file, on
  *"magic configuration shouldn't be kept in code"*. The reversal is right on its own terms.
  Its consequences are recorded at § "Lessons Learned" below and at `f-` deviations 5 and 6.
- **DD6 (`ACTIVATION_DEFAULT` and `observe` as the pressure valve)** — shipped as designed;
  `enforce` is the default and `observe` is documented as the first recovery step.
- **DD15's premise is gone.** It forbade an `agent-scope` branch in `cwf-init`/`cwf-config`
  *because DD2 had no seeder*. The reversal put one back. The prohibition outlived its reason
  and was still being cited at `f-`.
- **The L1–L8 pattern-lint set became L2–L6**, not by de-scoping but by adopting a stored
  wrapper and a command pre-filter that made L1, L7 and L8 unreachable by construction.
- **The pre-filter changed shape during implementation.** The designed flat byte filter denied
  68 of CwF's own shipped headings — CwF's documented invocation refused by CwF's own control,
  with a green test suite. Replaced by a quote-aware walk that decides composition over the
  **command**, exactly, rather than inferring it from the pattern.
- **The layer power inversion held unmodified.** `trusted_layers()` is a fixed two-key slice;
  the checked-in layer may only narrow. This was the hardest part of the design and it needed
  no revision.
- **Performance**: p99 1,153 µs at 4 rules, 2,880 µs at 40 — 434× and 174× headroom.

This was the most-revised phase of the task: four committed revisions, six review rounds
across five lenses.

## Lessons Learned

**A design decision is a node, not a leaf, and this phase provided the worked example.** DD2
was carrying three claims: rules available from load, therefore the plugin is never inert;
therefore FR7's "install arms" is satisfied (stated in this file at `:212`); therefore `b-`'s
distribution requirement is answered. The owner reversed the first and the other two silently
became false. Nobody noticed until `f-`.

Nothing in the design-phase format asks a decision to declare what cites it, and nothing asks
a reversal what it is taking with it. **That is the process gap this task should be remembered
for**, more than the bound itself.

**Making a property structural beats prohibiting its violation.** The stored wrapper
`\A(?^aa:…)\z`, written back into `regex` so lint and matcher bind the same bytes, closed the
`use re '/xms'` exposure *by construction* and deleted three lint rules. The alternative —
prohibit `use re` and test for it — leaves a rule a future edit can satisfy while breaking the
property. The exposure was **reproduced, not argued**: `use re '/x'` in lexical scope makes
bare `\Agit status\z` match `gitstatus`. One test ended the debate.

**Decide composition over the command, not over the pattern.** The flat filter's failure was
not a bug in a heuristic; it was the wrong subject. Inferring what a command does from what
its pattern looks like cannot be made correct by tuning.

**Six review rounds on one phase is the right cost for a protection boundary, and it is the
cost the `chore` label had removed.** This is the phase the predecessor did not have.
