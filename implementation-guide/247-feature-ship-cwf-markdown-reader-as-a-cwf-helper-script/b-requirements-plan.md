# Ship cwf-markdown-reader as a CwF helper script - Requirements
**Task**: 247 (feature)

## Task Reference
- **Task ID**: internal-247
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/247-ship-cwf-markdown-reader-as-a-cwf-helper-script
- **Template Version**: 2.1

## Goal
Define functional and non-functional specifications for Ship cwf-markdown-reader as a CwF helper script.

### Plan-phase corrections carried forward

Two factual claims in `a-task-plan.md` were wrong and have been corrected there:

1. **The tool-check hook does not name the home-directory reader.** That guidance lives
   in the user's own `~/.cwf/tool-check/bash/settings.json` (user-global layer); CwF
   ships the tool-check *mechanism* with no rules at all. The accurate gap is that every
   CwF reference to a markdown reader is hedged **"when available"** because CwF ships
   no reader, so in a fresh install the preference is unsatisfiable and `Read` is always
   the fallback.
2. **There is no `install.sh` and no installer wiring to do.** Install is a wholesale
   `cp -r <source>/.cwf .cwf` (`INSTALL.md:203-206`); `.cwf/install-manifest.json`
   enumerates only three artefacts and helper scripts are not among them. Delivery of a
   new helper is therefore free and already covered by `t/install-bash-read-tree.t`.
   The a-plan's dependency list named installer wiring; it does not exist.

The goal is unchanged by either.

## Functional Requirements
### Core Features

- **FR1 — CwF ships a markdown-reading capability.** A CwF install places a
  CwF-owned executable in the project that, given a markdown file, can emit (a) the
  list of headings, (b) one named heading's section including its subsections, and
  (c) the leading frontmatter block — without the caller reading the whole file.
  All three operations are in scope deliberately: the source already implements
  `frontmatter`, so trimming it would be *added* work to remove a working feature, and
  CwF's own `.claude/agents/*.md` and skill files carry YAML frontmatter a caller will
  want. (This closes the a-plan's "trim the surface?" open decision.)
  - *Acceptance*: after a fresh install into an empty project, each of the three
    operations runs against a fixture `.md` and produces the expected content; no
    path outside the installed project is consulted.

- **FR2 — Fenced code blocks are not mistaken for structure.** A `#` line inside a
  fenced block is never reported as a heading, and a section's extent is not
  terminated by one. The fixture set must cover the constructs **CwF's own corpus
  actually contains**, not just the easy case:
  - a ```` ``` ```` fence containing `# Not A Heading`;
  - a **nested four-backtick fence** wrapping a three-backtick block — present at
    `.cwf/docs/skills/cwf-agent-shared-rules.md:97-102`, and in `plan-review.md`,
    `security-review.md` and `cwf-implementation-exec/SKILL.md:144`. A parser that
    closes on any ```` ``` ```` mis-scopes every section after it;
  - an **unclosed fence running to EOF** — the normal shape of a truncated or
    `error`-state review report. The behaviour must be *defined* (run to EOF, or treat
    as literal), not left to the implementation;
  - a **tilde fence** (`~~~`), a 4-space-indented code block, and a `#` inside the
    frontmatter block.
  - *Acceptance*: each case above yields a heading list omitting the in-fence `#`, and
    the enclosing section's output includes the fence intact. This is the property that
    justifies the tool over `grep '^#'`.

- **FR3 — Distinct identity from the user-level reader.** The shipped capability is
  named `cwf-markdown-reader`, distinct from the personal skill's `markdown-reader`,
  and lives inside the project tree.
  - *Acceptance*: provable by inspection — the shipped name differs, and no installed
    CwF artefact addresses any `$HOME`-rooted path (covered by AC3's grep). The earlier
    "install modifies nothing under `~/.claude/skills/`" clause has been **dropped**: it
    is an unbounded negative-existential against real user state, the project rule
    forbids tests touching production state, and it holds by construction anyway — CwF
    cannot touch what it never addresses.

- **FR4 — CwF's own guidance names what CwF ships, and says who can reach it.**
  Every installed CwF artefact that names a markdown reader must name the CwF-shipped
  one. The set is defined by **the grep in AC3**, not by a hand-written list — a list
  here would be a second copy that has already fallen behind (it omitted
  `.cwf/docs/skills/plan-review.md`, `security-review.md`, `best-practice-review.md`
  and `.claude/agents/cwf-plan-reviewer-improvements.md`).
  - **Two exclusions, both deliberate**:
    - The **five Bash-less agent definitions** (`cwf-best-practice-reviewer-changeset`,
      `cwf-improvements-reviewer-changeset`, `cwf-misalignment-reviewer-changeset`,
      `cwf-robustness-reviewer-changeset`, `cwf-plan-reviewer-best-practice`) assert
      "there is no markdown-reader need" **because they hold no Bash and cannot execute
      a Perl helper at all**. The Bash grant is explicitly out of scope for 247, so
      retargeting those lines now would make them state something false for this task's
      whole life. They change in the follow-on task, alongside the grant.
    - `.cwf/docs/skills/security-review.md:12,14` records a **posture decision** whose
      entire justification is "Bash is retained so the reviewer can run the
      markdown-reader skill". Shipping a CwF-owned reader changes that premise. This
      one is load-bearing, not cosmetic — it must be revisited, not find-and-replaced.
  - **The guidance must state caller classes.** An executable under `.cwf/scripts/` is
    reachable only through Bash. Guidance naming the reader must say which callers can
    invoke it, and that a tool-restricted agent uses `Read`/`Grep` as its **primary and
    correct path**, not as a degraded fallback.
  - *Acceptance*: see AC3. Additionally, no Bash-less agent definition is left
    instructing a Bash-only invocation.

- **FR5 — Absence and failure degrade to a stated fallback, never to a dangling
  reference or a false empty.** Guidance that names the reader also states what to do
  when it is absent, present-but-not-executable, or exits non-zero for a reason other
  than "nothing matched" — in every case, fall back to `Read`; **never read a failure
  as an empty section.** An agent that treats a tool failure as "the section does not
  exist" silently skips content it was told to read.
  - *Acceptance*: the guidance text states the fallback and distinguishes
    nothing-matched from failure; exercised for both the deleted and the
    present-but-not-executable case (the latter is realistic — `fix-security` clamps
    modes).

- **FR6 — Registered as a CwF-owned hashed executable, positively.** The helper has an
  entry in `.cwf/security/script-hashes.json` recording its content hash and its
  minimal working permission mode.
  - *Acceptance*: **assert the entry exists first**, then assert `cwf-manage validate`
    exits clean and fails when the helper's content or mode is altered. The ordering is
    load-bearing: `validate` is **allowlist-based** — it checks only files recorded in
    `script-hashes.json` and never scans for unrecorded ones — so "validate is clean on
    a repo containing the helper" is otherwise satisfied by omitting the helper from the
    registry entirely, which is the exact failure this requirement exists to prevent.
  - Delivery needs no installer work (see the plan-phase correction above); it arrives
    via the wholesale tree copy, already covered by `t/install-bash-read-tree.t`.

- **FR7 — Provenance is recorded, and the source is audited before CwF signs it.**
  Vendoring is a supply-chain event: hash registration is CwF *vouching* for the file,
  while a clean `validate` only proves the bytes have not changed since registration —
  not that they are benign.
  - The vendored source is audited before registration for the FR4(a)–(d) surfaces:
    `open` for write, network (`Socket`, `IO::Socket`, `LWP`), `system`/`exec`/`qx`/
    backticks/pipe-`open`, `eval` of file content, `%ENV` reads, and `$0`/`@INC`
    manipulation.
  - Source, the audit outcome, and the **fork-not-mirror** position are recorded
    together — "where it came from" and "we read it before we signed it" are one record.
  - *Acceptance*: see AC7. The provenance is discoverable at the interface, not only in
    a file a maintainer must know to open (see NFR2, `--version`).

- **FR8 — The installer does not write to a consumer's Claude settings.** Whether CwF
  adds Bash permission entries to `.claude/settings.json` / `settings.local.json`, or
  registers hooks, on a consumer's behalf must be a stated decision, not a default. This
  task's position: **it does not.**
  - *Acceptance*: no installed CwF artefact or install step writes a permission entry
    or hook registration naming the reader.
  - The **form** of any allowlist entry a user adds by hand is a design-phase decision
    with a security consequence: a repo-relative entry
    (`Bash(.cwf/scripts/command-helpers/cwf-markdown-reader …)`) auto-approves whatever
    script occupies that relative path in whatever tree the agent is working in,
    including a hostile checkout. An absolute or repo-anchored form does not. The
    follow-on `PreToolUse` task will inherit whatever shape 247 documents, so it is
    decided here rather than defaulted into.

### Requirements deliberately **not** taken

Recorded so the omission is visible as a decision, not an oversight:

- **No sync mechanism with the upstream personal skill.** It is a fork from the
  vendoring point. A sync path would be a second moving part serving one machine.
- **No new Claude skill surface.** The source ships as a skill (`SKILL.md` +
  `reference.md`); CwF documents helpers under `.cwf/docs/`. Adding a skill wrapper
  would duplicate the helper's own docs and add a second name to keep in step.
  **Consequence, surfaced not resolved**: `.cwf/docs/skills/cwf-agent-shared-rules.md`
  and `.cwf/docs/conventions/subagent-tool-selection.md` place markdown-reader at
  **tier 2 (Skills)**, above the Bash tiers 3–5 those same documents tell agents to
  avoid. Shipping a script demotes the capability to a tier the rubric discourages.
  That interacts with this deliberately-not-taken decision and is **owner-owned** — it
  is raised for the owner, not settled here.
- **No behavioural extension.** Whatever the source does, the shipped reader does.
  Feature work on top is a separate task.
- **No confinement of the paths it may read.** It is a read-only text utility invoked
  by an agent that already holds the `Read` tool; a path allowlist would add a
  mechanism that confers no capability the caller lacks. See NFR4.

### Open for design — not settled here

- **Reuse vs vendor: `.cwf/lib/CWF/MarkdownParser.pm` already exists and is already
  fence-aware** (97 lines, tested by `t/markdownparser.t`, consumed by `CWF::TaskState`,
  `CWF::Validate::Consistency` and `alignment-resolve`). What CwF lacks is section-*text
  emission* and a CLI, not fence handling. The alternative is a thin CLI over an
  extended `CWF::MarkdownParser` rather than a self-contained vendored script.
  - *Vendoring wins now*: cheaper (copy, rename, register) and preserves behavioural
    compatibility with the personal reader, which NFR2 requires and a rewrite risks.
  - *Vendoring costs later*: two independent fence parsers in one repo — two places a
    fence bug can live, two answers to "what is a section", and every future markdown
    change made twice. CwF's own `## Status` writes depend on the existing one.
  - **The design phase must choose and say which**, and if it vendors, must exercise
    **both** parsers against the same FR2 fence fixtures. Arriving un-decided is the
    outcome to avoid. A related question: `security-review-classify` is a *third*
    fence-aware scanner (it extracts the `cwf-review` block from the same reports the
    reader would be pointed at) — the design should say why they coexist.
- **Does the `$LC_ALL`/`LANG`-guarded conditional `@ARGV` decode block stay?** Keeping
  it makes NFR5's "no dependence on locale" false as written; dropping it relies on
  `PERL5OPT=-CDSLA` always being present. It is a small FR4(d) surface (env vars
  steering decode behaviour) and must be named as decided in one direction.

### User Stories
- **As a CwF user on a fresh install**, I want the structured markdown reading my CwF
  agent rules tell agents to prefer to actually exist, so that the guidance is
  followed rather than always falling through to reading whole files.
- **As a CwF maintainer**, I want the reader to be a CwF-owned, hash-registered helper,
  so that its integrity is checked by the same gate as every other CwF script and it
  does not silently depend on one machine's home directory.
- **As the maintainer of a personal `markdown-reader` skill**, I want the CwF-shipped
  one to carry a different name, so that installing CwF never touches or shadows my
  own copy.

## Non-Functional Requirements
### Performance (NFR1)
- Interactive-fast for the file sizes CwF handles (its own docs, review reports,
  best-practice corpora): **≤ 1 s on a 500 KB file**.
- **No index, cache, or persistent state** — each invocation is a single pass over the
  input. This forecloses a whole class of future complexity.
- *(The former "section output is a small fraction of full-file output" bullet is
  deleted. A section extractor emits a subset by construction; measuring it yields no
  information a passing AC1 has not already given.)*

### Usability (NFR2)
- **Consistency with the source's surface**: an agent that knows the personal
  `markdown-reader` invocation should be able to use the CwF one without relearning.
  Any deliberate divergence is stated where agents will read it.
- **`--help` is generated from the script's own POD** (via core `Pod::Usage`), not
  hand-maintained. NFR2 previously asserted help-text completeness with no mechanism
  behind it; the failure mode is an option renamed in code but not in the help text.
  Generating both from one source makes the drift structurally impossible at no cost
  against NFR3's core-modules-only constraint.
- **`--version` exists and declares the fork**, so FR7's fork-not-mirror fact is
  discoverable at the interface.
- **Content on STDOUT, diagnostics on STDERR.** The tool's purpose is to place file
  content into an agent's context; a warning printed on STDOUT is indistinguishable
  from the section that was asked for — corrupted content that still exits 0.
- Errors are actionable and distinguishable **by exit status**: success,
  nothing-matched, and usage-or-unreadable are separate outcomes, not all "failure".

### Maintainability (NFR3)
- Conforms to `docs/conventions/perl.md` (which the Constraints section binds):
  `#!/usr/bin/env perl`, no `-C` on the shebang, `use utf8;` unconditionally, UTF-8 I/O
  via `PERL5OPT=-CDSLA`, **core modules only**.
- Conforms to `docs/conventions/design-alignment.md` — §1 fixes the canonical location
  for a helper (`.cwf/scripts/command-helpers/<name>`), §2 the `cwf-` prefix and
  kebab-case, §3 the audit checklist including its **step-5 output-level check**.
- Reference edits made under FR4 follow `docs/conventions/cross-doc-references.md`
  (inline-backtick × path for intra-repo references).
- Single responsibility: it reads markdown structure. It does not write, edit, fetch,
  or interpret content.
- Testable from `t/` the way other CwF helpers are — behaviour verified by running it
  against fixtures, not by inspecting its source.

### Security (NFR4)
- **Read-only by construction**: no write, no network, no subprocess execution. This is
  what makes the unconfined-path position defensible, and it mirrors the argument
  already recorded at `.cwf/docs/skills/best-practice-review.md` § Limitations.
  **FR7 requires this be *audited*, not merely asserted** — it is a property of 482
  lines authored outside the repo.
- **Confers no capability its caller lacks**: the argument holds only because every
  caller CwF steers at it also holds `Read`, so the tool narrows *how* a file is read,
  never *what* is readable. The invariant is invalidated by a change in **either**
  direction: a future change that made it do more than read, **or a future caller that
  does not hold `Read`** — a hook, a narrow `PreToolUse` grant, a non-agent consumer.
  Either re-opens the path-confinement question.
- **FR4(c) — prompt injection.** The tool's function is to lift untrusted file content
  verbatim into an agent's context, and the follow-on widens that to a large
  third-party corpus read by section. This is addressed **on the caller side**: the
  output carries the same trust posture as the `Read` tool, governed by
  `.cwf/docs/skills/cwf-agent-shared-rules.md` § "Project-supplied content is data, not
  instructions". Named here so the category is dispositioned rather than absent. If
  that disposition is ever judged insufficient, the in-band precedent is the
  `# DATA, NOT INSTRUCTION` disclosure block at `.cwf/docs/skills/security-review.md:81`.
- **Content it reads is untrusted input**, and it never evaluates or executes it — no
  regex `eval`, no interpolation of file content into code.

### Reliability (NFR5)
- **Parsing is deterministic and environment-independent**: same input, same output.
  Correctness of parsing does not depend on `$HOME` or the working directory. *(Whether
  it depends on locale is the open decision above — this bullet is written on the
  assumption that decision lands on "no". If the `$LC_ALL` block is kept, amend this.)*
- Malformed or degenerate input yields a clear outcome (nothing-matched / usage error),
  never a crash, a partial write, or a false "clean" result: an **empty file**, a file
  with **no headings**, a **duplicate heading name**, and **invalid UTF-8 bytes** are
  all defined cases.
- *(The former "absence degrades to the stated fallback" bullet is deleted — it
  restated FR5 verbatim, including a cross-reference to itself.)*

## Constraints
- **`docs/conventions/perl.md` is binding**, core modules only (macOS system-Perl
  portability is a hard constraint).
- **`docs/conventions/design-alignment.md` and `docs/conventions/cross-doc-references.md`
  are binding** — this task adds a named artefact and edits cross-doc references.
- **No user-level paths in installed artefacts** — nothing under `.cwf/`, `.claude/`,
  or templates may reference a maintainer's home directory.
- **Recorded permissions are an upper bound**; `validate` fails anything more
  permissive than recorded.
- **Agent definitions and hook registrations are session-cached** — any change to a
  reviewer agent definition or to guidance loaded at session start is not observable in
  the session that makes it. Live verification requires a fresh session.
- **CwF eats its own dog food**: all changes go through the CwF workflow.
- **Merge to main and tagging are human-only.**
- The source script must be readable once, at vendoring time. After that there is no
  runtime dependency on it.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: >1 week? — **No**, 1-2 days.
- [ ] **People**: >2 people on different parts? — **No**, single maintainer.
- [ ] **Complexity**: 3+ distinct concerns? — **No**. Vendor+register the helper, then
      retarget the references. Same small file set.
- [ ] **Risk**: high-risk components needing isolation? — **No**. Read-only text
      utility; integrity registration is routine and gated by `validate`.
- [ ] **Independence**: separable parts? — **No**. Retargeting references is
      meaningless until the helper exists.

**Verdict**: 0 of 5. No decomposition.

## Acceptance Criteria
- [ ] **AC1** (FR1): On a fresh install into an empty project, the shipped reader lists
      headings, prints a named section with its subsections, and prints frontmatter for
      a fixture file.
- [ ] **AC2** (FR2): Each fence fixture case — in-fence `#`, nested four-backtick,
      unclosed-to-EOF, tilde fence, indented code block, `#` in frontmatter — yields a
      heading list omitting the in-fence `#` and a section whose extent is not
      terminated by it. The unclosed-fence behaviour matches whatever the design
      defined. If the design vendors rather than reuses, `CWF::MarkdownParser` is
      exercised against the same fixtures and the two agree.
- [ ] **AC3** (FR3, FR4, FR8, NFR3): A repo-wide grep of installed CwF artefacts for a
      markdown-reader reference shows every one naming the CwF-shipped helper with a
      stated fallback and stated caller classes, **except** the two documented
      exclusions; no `$HOME`-rooted path appears anywhere; no install step writes a
      permission entry or hook registration. Per `design-alignment.md` §3 step 5 this
      includes an **output-level** check — generate a sample artefact and grep it —
      not a source grep alone.
- [ ] **AC4** (FR6, NFR3): The helper's entry exists in `.cwf/security/script-hashes.json`;
      `cwf-manage validate` then exits clean, and fails when the helper's content or
      mode is altered. The helper uses core modules only and conforms to
      `docs/conventions/perl.md`.
- [ ] **AC5** (NFR2): Distinct exit statuses for success / nothing-matched /
      usage-or-unreadable are exercised and observed, **and** the stream is checked —
      content on STDOUT, diagnostics on STDERR. `--help` output derives from the POD
      and `--version` declares the fork.
- [ ] **AC6** (NFR5): Degenerate inputs behave as defined — empty file, no headings,
      duplicate heading name, invalid UTF-8 bytes. **Plus a non-ASCII heading name
      passed as an argument**: this repo has already been bitten by exactly that
      (Task 137, a `→` in `@ARGV` becoming `â†'` without the `A` in `-CDSLA`), and the
      tool's primary argument *is* a heading string run against docs containing
      non-ASCII headings.
- [ ] **AC7** (FR7, NFR4): The provenance record ships and states source, audit outcome,
      and the fork-not-mirror position. The FR7 audit surfaces — write-`open`, network,
      `system`/`exec`/`qx`/backticks/pipe-`open`, `eval` of content, `%ENV`, `$0`/`@INC`
      — are statically checked against the vendored source and the result recorded.
- [ ] **AC8** (FR5): With the helper deleted, and again with it present but
      non-executable, an agent following the guidance has a defined path and does not
      read the failure as an empty section.
- [ ] **AC9** (NFR1): ≤ 1 s on a 500 KB fixture.

## Status
**Status**: Finished
**Next Action**: /cwf-design-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

Every functional requirement was implemented and is covered by `t/cwf-markdown-reader.t`
(13 subtests). The non-functional requirements held, with one qualification and one
undischarged item:

- **NFR4 (Security)** drove more of the outcome than any other requirement. Its FR4(a–e)
  framing is what made the phase-f audit systematic, and what made the *shape* of the two
  misses legible afterwards: both defects the later manual pass found were the **absence**
  of something (incomplete JSON escaping, a missing decode `CHECK`), which a token-level
  audit for dangerous constructs structurally cannot see. The requirement was not wrong;
  its instrument had a blind spot worth naming.
- **NFR5 (Reliability)** turned out to be the requirement everything else hangs off. Its
  substance reduced to one invariant — exit 1 means the input was read correctly and had
  no match; every read failure is 2 or higher — and all five defects found in this task
  were violations of that one property in five different places.
- **AC7's independent review is not discharged.** The changeset breached the review size
  cap at both exec phases, so the vendored script reached no reviewer. A manual pass
  closed part of the gap but was performed by the code's author and lacks the
  independence the requirement asks for.

The "deliberately not taken" section held under pressure: nothing in it was quietly
re-admitted during exec. The "open for design" items were all settled in `c-design-plan.md`
rather than drifting into implementation.

## Lessons Learned

- **A requirement is easier to satisfy than its instrument is to choose.** NFR4 said what
  had to be true; it did not say how to look, and the how is where the misses came from.
  Where a requirement will be discharged by an audit, naming the audit's blind spot is
  worth as much as naming the requirement.
- **Write the invariant, not the behaviour list.** NFR5 could have been a list of error
  cases to handle. Reduced to a single sentence about what exit 1 means, it became
  something seven downstream caller docs could depend on and a fifth defect could be found
  against.
- **"Requirements deliberately not taken" is load-bearing.** Recording what was declined,
  and why, is what stops it being re-litigated at exec time by whoever notices the gap.
