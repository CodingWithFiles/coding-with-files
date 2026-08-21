# Ship cwf-markdown-reader as a CwF helper script - Design
**Task**: 247 (feature)

## Task Reference
- **Task ID**: internal-247
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/247-ship-cwf-markdown-reader-as-a-cwf-helper-script
- **Template Version**: 2.1

## Goal
Define architecture and design decisions for Ship cwf-markdown-reader as a CwF helper script.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Measurement that drove this design

The requirements phase left one question above all others: **reuse
`CWF::MarkdownParser`, or vendor a self-contained script?** It is answered by
measurement. The first round of measurement produced one answer; design review produced
evidence that reversed it. Both are recorded, because the reversal is the design.

### Round 1 — every markdown scanner in reach is broken the same way

Neither parser implements CommonMark's rule that a closing fence must be at least as long
as the opening fence.

- `.cwf/lib/CWF/MarkdownParser.pm:33,64` toggles a boolean on any line matching
  `/^```/`. No fence char, no fence length, no `~~~`, column 0 only.
- The upstream source's `parse_headings` tracks the fence **char** but not its
  **length**, closing on `/^\s{0,3}\Q$fence\E{3,}\s*$/`.

Measured against a fixture with a ```` ``` ```` example nested inside a ```` ```` ````
fence — a construct CwF's own docs use, e.g.
`.cwf/docs/skills/cwf-agent-shared-rules.md:97-102`:

| Parser | Result |
|---|---|
| upstream `markdown-reader sections` | reports the in-fence `# Not A Heading` as a real heading |
| `CWF::MarkdownParser::extract_field` on `**Status**:` | returns **`Decoy`** — the value inside the fenced example — not the real `Finished` |

The second is a **live latent defect in CwF's own status read/write path**
(`CWF::TaskState`, `CWF::Validate::Consistency`, `alignment-resolve`, and thence
`cwf-set-status` / `cwf-checkpoint-commit`). It is filed in `BACKLOG.md` as a bugfix in
its own right, because it exists whether or not this task ships.

That framed the choice as "**fix one fence scanner, or ship a second broken one**", and
the first draft of this design chose to fix it here, inside 247.

### Round 2 — that framing was wrong on two counts, both measured

**(a) There is no "one scanner" to converge on. There are six.** The first draft claimed
consolidation; the repo actually holds:

| Scanner | Fence rule | Notes |
|---|---|---|
| `CWF::MarkdownParser.pm:33,64` | naive toggle on `/^```/` | backticks only, column 0 |
| `CWF::ContextInheritance::Core.pm:40,79` | **none at all** | `/^(#{1,6})\s+(.+)$/`, fence-unaware; feeds the structural-map path |
| `context-inheritance-v2.0:89,116` / `v2.1:93,120` | none | copy-paste of the above |
| `CWF::Backlog.pm:133` `_build_fence_map` | naive toggle | self-described "single source of fence truth" for its own domain |
| `security-review-classify:192-214` | **correct length rule** | backticks only, requires a `cwf-review` info string |
| upstream `parse_headings` | char, not length | the vendoring source |

Converging `CWF::MarkdownParser` with a new CLI would leave four other answers standing
and the "one answer to what is a section" rationale unearned.

**(b) The change is not a "strict correctness improvement", as the first draft asserted.**
CommonMark opens a fence at indent ≤ 3; the current scanner only at column 0. Measured:
**120 tracked `.md` files** contain an indented fence. Every one is a region the old
scanner treats as prose and a corrected scanner treats as code — including
`.cwf/docs/conventions/tmp-paths.md`, which `alignment-resolve` reads through
`has_section`/`find_field_line` for its index entry. The consequences run *outward*:

- `alignment-resolve:229-244` — `has_section` false pushes a doc onto `@skipped`,
  deliberately quietly. A convention doc with one newly-recognised fence before its
  `## Index Entry` **silently drops out of the alignment review set**. `has_section`
  returns `0` for "no section", "unopenable" and "swallowed by a fence" alike, so no
  caller can tell them apart.
- `CWF::Validate::Consistency.pm:148` / `CWF::TaskState.pm:331` — `extract_field`
  returns the string `Unknown` on the same condition, feeding the status read **and
  write** path. `## Status` is the last section of every wf file, so an
  unclosed-fence-to-EOF rule swallows it and `cwf-set-status` reports "No **Status**:
  field found" for a file that works today.

Also load-bearing and missed by the first draft: `find_field_line` returns `@all_lines`
**layer-less by design** — `alignment-resolve:351` carries an explicit comment that
"decoding is the caller's job", and `CWF::TaskState` writes that same list back to disk.
"Signatures unchanged" does not cover byte-identity, and a shared scanner that imposed a
UTF-8 layer would double-decode one caller and risk a mangled rewrite through another.

### What round 2 changes

Folding the module fix into 247 means a feature task silently changes how 120 documents
are parsed, in a direction that fails *quiet* (fewer conventions enforced, statuses
reading `Unknown`) rather than loud. That is not a side-effect a feature task should
carry, and **Reversibility** — the fifth design priority — argues against fusing a
production bugfix to a feature so that reverting one re-introduces the other.

**D1 is therefore reversed.** See below.

## Key Decisions

### D1 — Architecture Choice: vendor a self-contained CLI with the fence rule corrected *in it*; do not touch `CWF::MarkdownParser` in this task

- **Decision**: Vendor the upstream script as
  `.cwf/scripts/command-helpers/cwf-markdown-reader`, self-contained, applying the D2
  fence correction to **its own** `parse_headings`. `CWF::MarkdownParser` is **not**
  modified here. The measured `Decoy` defect is handled by the `BACKLOG.md` entry
  already filed, as its own bugfix task whose deliverable *is* the differential sweep
  across the 120 affected files.
- **Rationale**:
  - The shipped artefact is still correct — this is not "shipping a second broken
    scanner". It is shipping the only correct general-purpose one in the tree.
  - The module fix's real cost is not the ~6 lines of fence state; it is classifying the
    delta across 120 documents and four consumers, two of which fail quiet. That is a
    task, not a sub-step, and pricing it as a sub-step is how it would get done badly.
  - Reversibility: 247 can be reverted without re-introducing a status-extraction
    regression, and the bugfix can land or revert independently.
  - It keeps NFR2's behavioural compatibility maximally — the vendored file diverges
    from upstream in one named place (the fence rule) plus the conventions edits.
- **Trade-offs, stated plainly**:
  - *Cost*: the repo carries one more markdown scanner — seven, not six — until the
    backlog bugfix lands. This is the honest price and it is why the backlog entry is
    filed at **High** priority rather than left implicit.
  - *Cost*: the "one answer to what is a section" consistency win is deferred, not won.
  - *Rejected — fix the module here* (the first draft): correct in principle, but
    couples a 120-file behaviour change to a feature task and gives the sweep no room.
  - *Rejected — rewrite the CLI over the existing lib*: throws away 482 working lines
    and NFR2's compatibility for no correctness gain.
- **This reverses a decision, so it is flagged for the owner** — see "Open for the
  owner" §1. The owner may prefer the fused version; the plan is written so that
  choosing it means re-adopting the round-1 D1 plus the sweep as an acceptance
  criterion, not a checkbox.

### D2 — The corrected fence rule (ported, not derived)

- **Decision**: The scanner records the opening fence's **character** (`` ` `` or `~`)
  and its **length**, and closes only on a line that is a run of the same character of
  **at least that length**, indented ≤ 3 spaces, with nothing else on the line. An
  **unclosed fence runs to EOF**.
- **Reference implementation, in this repo**: `security-review-classify:192-214` already
  implements exactly this rule, with its reasoning in its own comment ("This length rule
  means a shorter nested fence inside the block does not close it early"). D2 is a
  **port of working in-tree code**, not a fresh derivation from the spec — cheaper, and
  better evidence the rule is right.
- **Regex specifics** (these are correctness details, not implementation detail):
  - Use the **`/a` flag** on the fence and heading patterns. Under `PERL5OPT=-CDSLA`
    input is *decoded* text, so `\s` is Unicode-aware and U+00A0 or U+2028 after a
    ```` ``` ```` would close a fence CommonMark says stays open — reintroducing the
    exact "confident-and-wrong heading" class this design exists to remove. Either `/a`
    or an explicit `[ \t]` class.
  - Anchor with **`\z`**, not `$`: `$` also matches before a trailing newline.
- **Unclosed-fence-to-EOF is safe *here* specifically** because this scanner has only
  one consumer — the new CLI — whose three-way exit contract (D6) lets a caller tell
  nothing-matched from failure. That justification is what D1's round-2 analysis found
  does **not** transfer to `CWF::MarkdownParser`'s consumers, and it is the reason the
  rules are not shared yet.
- **Third-scanner coexistence** (required by `b-requirements-plan.md`):
  `security-review-classify` **stays separate**. It is a verifier at a trust boundary —
  it decides whether a reviewer report carries a verdict — and independent
  implementation at a verifier/producer boundary is a property worth keeping, not
  duplication to remove. Its narrower scope (backticks only, `cwf-review` info string
  required) is correct for that job.
- **Heading rule divergence, recorded**: D2 recognises ATX headings at indent ≤ 3;
  `ContextInheritance::Core.pm:49` recognises them at column 0 only and is fence-unaware.
  After this task two in-tree answers to "what is a heading" disagree on a real input
  class. Recorded here and in the backlog entry; not resolved by 247.
- **Not in scope**: 4-space-indented code blocks. The heading regex only matches at
  indent ≤ 3, so an indented block's `#` is already excluded. A second mechanism would
  say the same thing twice.

### D3 — Location and name

- **Decision**: `.cwf/scripts/command-helpers/cwf-markdown-reader`, per
  `docs/conventions/design-alignment.md` §1 (canonical helper location) and §2 (`cwf-`
  prefix, kebab-case). The location the owner named.
- **Trade-off, surfaced not resolved**: `.cwf/docs/skills/cwf-agent-shared-rules.md` and
  `.cwf/docs/conventions/subagent-tool-selection.md` place a markdown reader at **tier 2
  (Skills)**, above the Bash tiers those documents tell agents to avoid. A helper script
  is invoked *through Bash*, so shipping here demotes the capability into a tier the
  rubric discourages. **Owner-owned**; see "Open for the owner" §2.

### D4 — The `$LC_ALL`/`LANG` runtime UTF-8 block: keep

- **Decision**: Keep it. The source guards on locale and conditionally decodes `@ARGV`
  unless `${^UNICODE} & 0x20` is already set.
- **Rationale**: under a CwF install `PERL5OPT=-CDSLA` is set, the argv bit **is** set,
  and the conditional correctly skips — the block is inert in the guaranteed
  environment. It earns its keep exactly when that guarantee fails (run outside a
  CwF-configured session), which is when a non-ASCII heading argument would otherwise
  mojibake. Removing it converts graceful degradation into the Task 137 failure.
- **NFR5 amendment**: "no dependence on locale" is amended — *parsing* does not depend
  on locale; *argument decoding* falls back to it when `PERL5OPT` is absent.

### D5 — File and stream encoding

- **Decision**: Open input files with an explicit **`'<:encoding(UTF-8)'`** layer rather
  than relying on `-CD` from `PERL5OPT`, and set the same on STDOUT/STDERR when the
  `-CS` bit is absent (the existing `ensure_utf8` helper already does this).
- **Rationale**: `-CD` supplies only the lax `:utf8` layer and only when `PERL5OPT` is
  set. D4 already reasons that the CwF guarantee can be absent outside a configured
  session and keeps the argv fallback for that case; file reads have the same exposure
  and the first draft did not address it. `':encoding(UTF-8)'` also *validates*, where
  `':utf8'` does not.
- **Deliberate divergence from the house pattern, stated**: sibling modules use a bare
  `open my $fh, '<', $path` (e.g. `CWF::Versioning.pm:50`). That is correct for them —
  they hand bytes onward. This tool's output *is* text placed into an agent's context,
  so validation belongs here. This is a divergence chosen, not an inconsistency missed.
- **Invalid UTF-8 policy** (NFR5/AC6 require one): decode errors produce **one
  summarising diagnostic on STDERR and exit 2** — not per-line "does not map to Unicode"
  warning spam, and not silent replacement characters on STDOUT. Emitting substituted
  text at exit 0 is precisely the "content corruption that still exits 0" failure D6
  exists to prevent.

### D6 — Streams, exit statuses, and the option parser

- **Decision**: All requested content on **STDOUT**; every diagnostic, warning and usage
  message on **STDERR**. Exit `0` success, `1` nothing matched, `2` usage error or
  unreadable file — the upstream contract, kept.
- **Option parsing**: core **`Getopt::Long`** with `pass_through` off and `--` honoured
  as the end-of-options terminator (needed anyway: the CLI takes `-` for STDIN and
  section titles that begin with `-`). Not hand-rolled `@ARGV` munging.
- **Rationale**: NFR2. A warning on STDOUT is content corruption that still exits 0. The
  three-way exit split is what lets FR5's guidance distinguish "nothing matched" from
  "the tool failed"; without it, that guidance cannot be written. Exit `1` as a
  *sentinel* rather than an error is the expected-not-found carve-out.

### D7 — Help, version, and provenance

- **Decision**: `--help`, `--usage`, `--version` and `--man` driven from the script's own
  POD via core `Pod::Usage`. The POD body carries the **existing upstream usage text
  near-verbatim**, so `--help` output stays equivalent to the personal reader's.
- **Provenance artefact, named**: `.cwf/docs/reference/cwf-markdown-reader.md` holds the
  full record — upstream source, vendoring date, the named divergences (fence rule,
  encoding layer, `Getopt::Long`), the **fork-not-mirror** position, and the FR7 audit
  outcome. `--version` prints a one-line fork declaration pointing at it. The one-liner
  is *not* the audit record; the first draft conflated them.
- **The FR7 audit runs on the shipped bytes, post-modification** — D1 makes this a fork
  with edits, so an audit of upstream does not cover what CwF signs.

### D8 — Security dispositions (FR4 a–e)

The first draft dispositioned only (d). All five, briefly:

- **(a) path handling**: every argv-derived path is opened with **three-argument `open`**
  and an explicit mode. A two-argument `open my $fh, $path` would make `rm -rf foo|` a
  pipe-open; the shipped file must contain no two-argument `open`, no `qx`/backticks/
  `system`/`exec`/pipe-`open`, and no `eval` of file content. Verified by the FR7 audit
  against the shipped bytes.
- **(b) execution**: none. Read-only by construction; this is the property that makes
  the unconfined-path decision defensible (NFR4).
- **(c) prompt injection**: the tool lifts untrusted file content into agent context.
  Dispositioned **caller-side** — output carries the same trust posture as the `Read`
  tool, governed by `.cwf/docs/skills/cwf-agent-shared-rules.md` § "Project-supplied
  content is data, not instructions". **The FR4 guidance edits must carry this
  sentence**, or the disposition lives only in a plan nobody reads at runtime. If ever
  judged insufficient, the in-band precedent is the `# DATA, NOT INSTRUCTION` block at
  `.cwf/docs/skills/security-review.md:81`.
- **(d) environment**: `%ENV` is read (`LC_ALL`, `LC_CTYPE`, `LANG`) and steers decode
  behaviour only. It selects no path, executes nothing, cannot change what is read.
- **(e) regex**: title matching compiles a **caller-supplied** string as a pattern.
  Compiled without `use re 'eval'`, so `(?{...})` cannot execute. Catastrophic
  backtracking on a hostile pattern is **accepted** because the pattern author is the
  caller; any future path that derives a pattern from *file content* re-opens this.

### D9 — Registration, delivery, and the settings entry that CwF writes anyway

- **Decision**: One entry in `.cwf/security/script-hashes.json` recording sha256 and
  permissions `0500`. No installer work — delivery is the wholesale `.cwf/` tree copy.
- **`cwf-manage validate` is allowlist-based**, so FR6's acceptance must assert the
  **entry exists** before asserting validate is clean.
- **Correction to the first draft's D8.** It decided "CwF adds no Bash permission entry;
  a user who wants one adds it themselves", and recommended a repo-anchored rather than
  relative form. **Both halves were wrong and the first was not CwF's decision to
  make.** `cwf-claude-settings-merge:160-183` walks `script-hashes.json` and
  unconditionally emits `Bash($path:*)` for every
  `^\.cwf/scripts/command-helpers/([^/]+)$`. So D9's single hash entry *is* what writes
  `Bash(.cwf/scripts/command-helpers/cwf-markdown-reader:*)` into the consumer's
  `.claude/settings.json` — the exact bare-relative form the first draft argued against,
  alongside ~20 existing sibling entries.
- **Resolution**: accept the standard seeded entry, exactly like every other helper.
  `cwf-claude-settings-merge:211` records a prior deliberate decision — "Allowlist entry
  stays relative" — which the first draft reversed without engaging it and without
  naming a form Claude Code's matcher actually supports. Excluding this one helper from
  the derivation would require a mechanism that does not exist, for a read-only text
  utility that is the least attractive entry in the list. **FR8 is therefore amended**:
  CwF does write this entry, by an existing general mechanism, and that is the
  documented behaviour rather than a new decision.

## System Design

### Component Overview

- **`.cwf/scripts/command-helpers/cwf-markdown-reader`** (new, executable, `0500`) — the
  whole tool. Vendored CLI plus its own D2-corrected `parse_headings`. Self-contained
  apart from `Pod::Usage`, `Getopt::Long`, `Encode`, `List::Util` (all core).
- **`.cwf/docs/reference/cwf-markdown-reader.md`** (new) — provenance, divergences,
  audit outcome, agent-facing usage. Location follows the
  `.cwf/docs/skills/reference/cwf-backlog-manager.md` shape; **`design-alignment.md` §1
  has no row for a helper reference doc**, so adding one is part of this task (its own
  applies-when requires it).
- **`t/cwf-markdown-reader.t`** (new) — the FR2 fence fixture set, exit statuses, stream
  split, multi-file grouping, `--help`/`--version`, and the AC6 non-ASCII `@ARGV` case.
- **FR4 reference edits** — the "when available" hedge, the caller-class statement, and
  D8(c)'s data-not-instructions sentence.
- **Untouched by this task**: `CWF::MarkdownParser`, `CWF::ContextInheritance::Core`,
  `CWF::Backlog`, `security-review-classify`. Their divergence is recorded, not fixed.

### Data Flow

1. Agent invokes `cwf-markdown-reader <command> [title] <file>…` through Bash.
2. `Getopt::Long` parses options; each `<file>` (or `-` → STDIN) is opened with an
   explicit UTF-8 layer (D5) and read to a line list.
3. `parse_headings` applies D2's fence rule — the **only** place fence rules are applied
   *in this tool*.
4. The requested slice is computed from those records plus the line list: all headings /
   one section's extent / the frontmatter block.
5. Content → STDOUT; diagnostics → STDERR; exit status per D6.

Nothing else in the repo changes path. `CWF::TaskState` and `alignment-resolve` continue
to use `CWF::MarkdownParser` exactly as today, with the `Decoy` defect intact and filed.

### Frontmatter and headings — ownership stated

`parse_headings` **skips a leading frontmatter block** (a `---` delimiter pair at the
very start of the file) before scanning, so a `# comment` inside YAML is never reported
as a level-1 heading. FR2 requires this case and the first draft left it unowned between
`parse_headings` and `frontmatter_extent`.

## Interface Design

### Command surface (vendored unchanged — NFR2)

```
cwf-markdown-reader sections     <file>...
cwf-markdown-reader section  "<title>" <file>...
cwf-markdown-reader frontmatter  <file>...
cwf-markdown-reader --help | --usage | --man | --version
```

Options kept as upstream: `--exact`, `--no-line-numbers`, `-n`, level filters, regex
title matching, JSON output. Title match is a case-insensitive substring by default;
`""` matches every heading. `<file>` may be `-`. Multiple files group ripgrep-style.
`--` terminates options, so a title beginning with `-` is reachable.

### Exit statuses

| Status | Meaning |
|---|---|
| 0 | success — requested content emitted |
| 1 | nothing matched (a *sentinel*, not an error) |
| 2 | usage error, unreadable file, or undecodable input |

## Constraints
- `docs/conventions/perl.md`: `#!/usr/bin/env perl`, no `-C` shebang, `use utf8;`
  unconditionally, **core modules only** (`Pod::Usage`, `Getopt::Long`, `Encode`,
  `List::Util` all qualify).
- `docs/conventions/design-alignment.md` §1/§2/§3 (location, naming, audit including the
  **output-level** check); a §1 row is added for the helper reference doc.
- `docs/conventions/cross-doc-references.md` for the FR4 edits.
- Recorded permissions are an upper bound; `0500` for the executable.
- Registering the helper **necessarily** seeds a relative `Bash(...:*)` allow entry via
  `cwf-claude-settings-merge` (D9). This is not optional and not a new decision.
- Agent definitions and session-start guidance are session-cached; live verification of
  any FR4 edit needs a fresh session.

## Open for the owner

1. **D1 was reversed during review.** The first draft fixed `CWF::MarkdownParser` inside
   247; measurement then showed the fix reclassifies text as code across **120** tracked
   `.md` files and changes behaviour for four consumers, two of which fail *quiet*
   (`alignment-resolve` silently dropping docs from the alignment set;
   `extract_field` returning `Unknown` into the status **write** path). The reversal
   ships the correct scanner in the new tool and leaves the module fix to the filed
   backlog bugfix, whose deliverable is the differential sweep. **The owner may prefer
   the fused version** — the scope call was flagged as owner-owned in requirements. If
   fused, the sweep becomes an acceptance criterion (run old and new scanners over every
   tracked `.md`; diff `extract_field` for `**Status**`/`**Task**`/`**Branch**`,
   `has_section` for the index-entry regex, and the heading set; classify every delta as
   intended-fix or regression before landing) — not a validation checkbox.
2. **The tier-2 demotion (D3).** Shipping a script rather than a skill moves the
   capability from the tier the rubric prefers into one it discourages. The requirements
   phase ruled out a skill surface; that ruling and this consequence are one decision.

## Decomposition Check
- [ ] **Time**: >1 week? — **No**. D1's reversal *removed* the largest piece of work.
      1-2 days.
- [ ] **People**: >2 people? — **No**.
- [ ] **Complexity**: 3+ distinct concerns? — **No**, and fewer than the first draft:
      vendor the CLI, register it, retarget the references.
- [ ] **Risk**: components needing isolation? — **No**. D1's reversal returns the blast
      radius to "one new file plus doc edits"; the 120-file risk moved to its own task.
- [ ] **Independence**: separable parts? — **No**. Retargeting references is meaningless
      until the helper exists.

**Verdict**: 0 of 5. No decomposition.

## Validation
- [ ] Design review completed — five columns, all `findings`, all applied or answered
- [ ] Owner decision on the two "Open for the owner" items
- [ ] `prove -r t/` green — no existing test changes behaviour, since no shared code is
      modified (this is the observable that replaces the first draft's untestable
      "integration points verified")
- [ ] `cwf-manage validate` clean, with the `script-hashes.json` entry asserted present
      **before** validate is run

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

Every decision D1–D9 was implemented as designed, with two reversals recorded honestly
rather than papered over:

- **D6's option parser**: the design specified `Getopt::Long::Configure(... require_order
  ...)`. That was wrong and was reversed during exec (commit `6e52e81`). `section` takes
  its title as the first positional, so `require_order` stops parsing there and silently
  demotes every later option to a filename. The fork uses **`permute`** — which is also
  what pins `$ENV{POSIXLY_CORRECT}` out of reach, the actual security purpose the design
  wanted `Configure` for. The design reached for the right mechanism and named the wrong
  flag.
- **D5's encoding**: the design's `@ARGV` handling stayed lenient (`decode_utf8`, no
  `CHECK`) while files decoded strictly. The manual security review found this and made
  all three input doors strict. The locale *gate* was never the problem and is unchanged;
  the gate answers whether to decode, and was never a licence to decode badly.

**D1 held under direct pressure and was right to.** "Correct the fence rule in the
vendored copy; do not touch `CWF::MarkdownParser` in this task" was challenged at exec
(a reviewer wanted at minimum a pointer comment in the module). Taking it would have
broken the design's own "no diff in MarkdownParser" validation criterion, so it was
escalated to the owner rather than absorbed. The module's defect is filed as its own
backlog bugfix naming this helper's `parse_headings` as the port source.

**D8(e)'s disposition was measured, not argued.** The claim that `--title-pcre` cannot
execute code was probed with both `(?{ system(...) })` and the deferred `(??{ ... })`
form: both refused at compile time, caught by the block `eval`, exit 2, neither marker
file created.

**D9 was under-specified in one respect.** It covered registration and delivery of the
files, and correctly flagged the derived `Bash(...:*)` allowlist entry as a *decision*
rather than a side-effect. It did not say whether that derived entry reaches existing
installs — a different artefact with a different delivery path. It does (`cwf-manage:555`
re-runs the settings merge on `update`), established by reading the code at rollout.

## Lessons Learned

- **Measurement changed the design, twice, and the record kept both rounds.** Round 2
  explicitly contradicted round 1's framing rather than quietly replacing it. That is why
  the fence-rule triplication is understood as *one canonical, one converging, one
  deliberate carve-out* instead of as three-way drift.
- **Naming the right mechanism is not the same as configuring it correctly.**
  `Getopt::Long` was the right call; `require_order` was a plausible-sounding flag that
  inverted the behaviour the tool needed. A design that specifies flags should say what
  each one is *for*, because that is what makes a wrong one visible at exec.
- **A scope boundary is worth defending even when a reviewer is right about the
  underlying problem.** `CWF::MarkdownParser` really is broken. Fixing it here would have
  been a strictly larger unreviewed changeset in a task that already could not get its
  code reviewed.
- **Flagging something as "a decision, not a side-effect" is most of the value.** The
  derived allowlist entry would otherwise have shipped as an invisible consequence of
  adding a hash-registry line.
