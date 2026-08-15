# Conventions, terminology and system metaphors - Testing Execution
**Task**: 237 (feature)

## Task Reference
- **Task ID**: internal-237
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/237-conventions-terminology-and-system-metaphors
- **Template Version**: 2.1

## Goal
Execute the test cases in e-testing-plan.md and record the results.

## Test Environment
- POSIX / Linux, system Perl, **core modules only**. No CPAN, no test-only dependencies.
- Fixtures under the task scratch dir per `tmp-paths.md`.
- **No database.** Nothing here touches one, so the test-database rule is not engaged.
- Changeset fixtures are produced by real `git diff` in throwaway repos, never
  hand-written diff text, so they cannot drift from what git actually emits.

## Coverage summary
`prove -r t/` — **81 files, 1192 tests, all passing**. `cwf-manage validate` — **OK**.

## Results — automated (`prove`)

| Case | Result | Evidence |
|---|---|---|
| **TC-1** Happy-path enumeration | **PASS** | `t/alignment-resolve.t`. Against this repo: `sources: 17  entries: 17  dropped: 0  skipped: 0  defects: 0  filtered: 0`; `provenance: cwf` for the 12 `.cwf/docs/` sources, `project` for the 5 `docs/conventions/` ones. The four abstractions carry four **distinct** `applies-when` values — the per-file split (D5) is doing what it exists for. |
| **TC-2** Absent field listed, not dropped | **PASS** | Entry emitted with `applies-when: unstated`, `defects: 1`. Never silently defaulted to `always`, never dropped. |
| **TC-2b** *(new)* Non-index markdown is skipped | **PASS** | An ordinary doc, an empty file and a file whose only `## Index Entry` is inside a fenced example are all `skipped`, cost zero defects, and are named in the header. Added in response to Robustness #1. |
| **TC-3** Unreadable source dropped, never `Unknown` | **PASS** | Mode-0000 file → `(unreadable)`; dangling symlink → `(unresolvable)`; no entry carries the `extract_field` sentinel. |
| **TC-4** Containment, incl. symlinked parent | **PASS** | Both the leaf symlink and the symlinked-parent directory are reported and **never opened** — asserted by a `LEAKED-SENTINEL` summary in the escaping target that never appears in the `.out`. |
| **TC-5** Fence injection cannot forge a verdict | **PASS** | Parametrised across **both** content-derived fields. No line of the `.out` opens a fence or forges a verdict; a multi-line value still yields exactly one entry. |
| **TC-5b** *(new)* Filename-derived values too | **PASS** | A file whose *basename* contains a newline plus a `` ```cwf-review `` line cannot open a fence. Added for DV12. |
| **TC-6** Record forgery impossible | **PASS** | Content containing `provenance: cwf` and `path: /etc/passwd` yields one record whose provenance is `project` and whose path is the globbed path. |
| **TC-7** Caps and ceiling | **PASS** | 200-char cap with a visible `…[truncated]` marker + a defect; 201 sources → **all 201 kept**, overage stated in the header. Report-and-keep, never a silent drop. |
| **TC-8** Encoding | **PASS** | Non-ASCII round-trips; a 300×`é` field truncates at exactly **200 characters** (not bytes), so no codepoint is split; invalid UTF-8 is replaced, never fatal. |
| **TC-9** Cross-provenance name collision | **PASS** | Both kept, distinguishable by provenance and path, collision surfaced as `defects: perl (name-collision)`. |
| **TC-10** CLI and failure contract | **PASS** | `--help` → 0; unknown argument → 1; unlisted `--phase` → 1 with a diagnostic; outside a git repo → 1. |
| **TC-11** `.out` complete-or-absent, mode 0600 | **PASS** | Mode is `0600`; the file ends on a complete line. |
| **TC-12** Absent project directory | **PASS** | Exit 0, zero project entries, `dropped: 0`; `sources:` distinguishes it from total failure. |
| **TC-12a** Filter works and discloses | **PASS** | `.cwf/**` entry survives a `.cwf/lib/CWF/Foo.pm` changeset, `docs/**` entry withheld, `filtered: 1`, withheld **name** disclosed, arithmetic invariant holds. |
| **TC-12b** Every glob ambiguity keeps the entry | **PASS** | No-glob, malformed, over-length and over-count all **kept**; each named with a reason code; the defect line **never echoes the glob text**. |
| **TC-12c** Path-side failure disables filtering wholesale | **PASS** | Seven independent cases: no `--changeset` (no defect — the designed mode); unreadable; not a regular file; symlinked parent; unparseable diff; non-empty-yielding-zero-paths; no baseline anchor. In every one, **all** entries are emitted. |
| **TC-12d** Path list is complete | **PASS** | Rename, deletion, binary, non-ASCII path all keep their entries. The sharp case passes: a **mode-only** `chmod` on a `.cwf` Perl file keeps `perl.md`, while the unrelated doc convention is still withheld. |
| **TC-12e** Zero entries still launches the reviewer | **PASS (by inspection)** | The exec SKILL says "launch the misalignment agent **anyway**" on count 0, with the reasoning. Asserted mechanically. |
| **TC-12f** Configurable docs root | **PASS** | Unset → `docs`; `documentation` → **all four** subpaths re-root together (`conventions/`, `abstractions/`, `system-metaphors/`, `glossary.md`), labelled `project`; escaping/empty/boolean/object/array → default used, warned, defect counted, **exit 0 with a full CwF-side set**; `.cwf/`-overlapping → rejected; non-existent → zero project entries, no defect. |
| **TC-12g** Uniform storage shape | **PASS** | All three classes handled by one rule, one file one entry, no class-specific code; the glossary's `applies-when` exemption is asserted, not incidental. |
| **TC-13** Input present only where it belongs | **PASS** | `t/exec-changeset-reviewers.t`. `{alignment_set_file}` present for misalignment, **absent** for improvements, robustness, security and best-practice; and the SKILL hands it to **exactly one** reviewer. |
| **TC-14** Discovery-by-grep is gone | **PASS** | Neither misalignment agent still says "grep the codebase for … conventions"; both name `alignment-review.md` and both are told to discriminate on `applies-when`. |

## Results — system

**TC-19 — the feature works in a consumer install** — **PASS**. The case `e` calls the
only one that exercises the shipped artefact rather than the working tree, because `t/`
is not in `CWF_PAIRS` and none of TC-1–TC-14 ships. Run against a throwaway repo with a
real `scripts/install.bash` laydown (`CWF_METHOD=copy`, install exit 0):

- (a) `.cwf/docs/abstractions/` is a **directory** holding 4 files;
  `.cwf/docs/system-metaphors/` a directory holding 1; `alignment-review.md` and an
  executable `alignment-resolve` both present.
- (b) both misalignment agents resolve through the `.cwf-agents/` → `.claude/agents/`
  symlink laydown, and the shipped changeset agent points at `alignment-review.md`.
- (c) `sources: 12  entries: 12  dropped: 0  skipped: 0  defects: 0  filtered: 0`,
  exit 0, zero project entries before the project records any.
- (d) after creating `docs/conventions/local.md` **and** `docs/abstractions/local.md`,
  **both** appear with `provenance: project` — the project side has the same
  three-directory shape as the `.cwf/docs/` side, not merely `conventions/`. A
  pre-existing ordinary doc is `skipped`, not turned into a defect.

One expectation was wrong and the code was right: `e` TC-19(d) names **both** project
fixtures `local.md`, which is a genuine cross-directory basename collision, correctly
reported as `defects: 1 (name-collision)`. The assertion was corrected to expect it.

## Results — behavioural (NOT RUN)

> **These are not passes and are not recorded as such.** Agent definitions, skills and
> settings-registered hooks load at **session start**, so every edit this task made to
> them is **not live in this session**. Running them here would test the cached old
> definitions and report the result as evidence about the new ones. That has previously
> wasted a task's testing phase, and `e` marks it a blocking constraint.

| Case | Status | Note |
|---|---|---|
| **TC-15** Omission detected (AC4.2) | **NOT RUN** — fresh session | Precondition **verified**: `subagent-tool-selection` **is** in the derived set and is **not** in `CLAUDE.md`, so the seed case is genuinely unreachable by the old discovery path. |
| **TC-16** Compliant change stays quiet (AC4.3) | **NOT RUN** — fresh session | **The case that decides the feature.** Nothing here substitutes for it. |
| **TC-17** Degradation disclosed (NFR5) | **NOT RUN** — fresh session | Precondition **verified**: both agents and `alignment-review.md` rule 4 carry the instruction. |
| **TC-18** Resolver failure skips the agent | **NOT RUN** — fresh session | Precondition **verified**: the SKILL's exit-1 branch records `error` and launches no agent. The resolver's own exit 1 is covered deterministically by TC-10. |
| **TC-20** Upgrade surfaces tamper-evidence | **PARTIAL** | The `alignment-review.md` half is **done and verified**: it has the adaptation section, warns that shipped copies are now hash-recorded and will produce a persistent sha256 violation, and names the supported alternative. The `h-rollout.md` half is a **`h`-phase deliverable** and is outstanding. |

**Live evidence that partly covers TC-16/TC-17 anyway**: this task's own
implementation-exec review ran the real five-reviewer MAP against a real alignment set.
The misalignment reviewer consumed the 7-entry filtered set, worked each entry against
its `applies-when`, and **explicitly discounted three** (`worktree-process`,
`session-hygiene`, `commit-messages`) as having no trigger in the changeset — which is
precisely the `applies-when` discrimination TC-16 exists to test. It then produced four
findings that were real, three of which were fixed. That is encouraging, not a pass: the
agent was running its **cached** definition, so it was not reading the new procedure.

## Non-functional

- **Security** — TC-4, TC-5, TC-5b, TC-6, TC-12b all pass, and all are deterministic.
  D9 removed a surface rather than adding one: globs reach git as pathspec **arguments**,
  never translated to a regex and never interpolated into a shell string. The
  unfalsifiable claim ("project content did not influence the reviewer") is **not tested
  as such**; its structural proxies are, and all hold — provenance is labelled, content
  cannot set provenance or path, content cannot emit a verdict block, and
  `cwf-agent-shared-rules.md` states the data-not-instructions rule (verified by
  inspection, including the new paths-are-data-too clause).
- **Performance** — the `.out` is **5,982 bytes** against a 71,078-byte convention
  corpus, so the retrieval is ~8% of reading the sources. `e` predicted ≤4 KB; that
  figure is missed and recorded as DV15 rather than quietly re-scoped. NFR1's intent
  holds; its stated number does not.
- **Usability (NFR2)** — **judged, not a pass.** `system-metaphors/task-nesting.md`
  opens by defining what a system metaphor *is* in one short paragraph before using the
  term, gives the SPARC mapping as a table rather than assuming register-window
  knowledge, and closes with "where the metaphor breaks". A reader who has never met
  Extreme Programming can follow it. This is my judgement on my own prose and should be
  weighed as such.
- **Reliability** — TC-3, TC-11 pass; TC-17 and TC-18 have verified preconditions but
  are not run.

## Changeset Reviews

Prep: `security-review-changeset --wf-step=testing-exec` exited **2** (cap exceeded,
1704 production lines > 1000) with a doc line of 2390, so both reviewers ran on the
**docs** `.out` and code review is deferred. `best-practice-resolve` returned 3 matched
entries, so the best-practice reviewer launched.

The PostToolUse interceptor did not redact (settings-registered hooks load at session
start), so the documented fallback classifier was used —
`security-review-classify --dir <scratch> --phase testing-exec` — which is the sole
classifier. No prose or heuristic rule was applied.

### Security Review
**State**: findings
**Report**: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-237/security-review-output-testing-exec.out`

1. **Transitive pointer-following is not confined.** **Valid and fixed.** A real gap
   between NFR4's stated goal ("targets must resolve inside the repository root … never
   followed") and where the reviewer's reads actually stop: the resolver confines its own
   reads and sets `path:` itself, but the reviewer then reads that target, whose *body*
   can name any further path. Both `alignment-review.md` and `cwf-agent-shared-rules.md`
   now state that a path named inside project-supplied content is data, that any read
   must resolve inside the repository root, and that a body naming `~/.ssh/` or a sibling
   checkout is itself a finding.
2. **Report-and-keep caps are disclosure, not bounds.** **Valid and fixed.** Filtering
   spawns one git process per glob-bearing entry, so an unbounded entry count was an
   unbounded process count. Listing stays report-and-keep (a hidden convention is the
   failure being prevented); **filtering** now stops past the ceiling and says so. The
   optional stage is bounded; the mandatory one is not.
3. **The committed design text still prescribes non-`-z` git calls and an undefined
   anchor.** Correct, and deliberately not amended — see Improvements #1/#2 at `f`. The
   corrected form now lives forward-looking in `alignment-review.md` and the helper's own
   header, which is what the reviewer asked for.
4. Noted as sound: the `--changeset` D7 exemption plus the `tmp-paths.md` guard; the
   hash-recording decision as a net security gain announced rather than smoothed.

### Best-Practice Review
**State**: findings
**Report**: `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-237/best-practice-review-output-testing-exec.out`

1. **Manual contract sync rather than `Pod::Usage`** (`command-line.md` 190/187).
   Restated from `f`, with a sharper point: fixing best-practice #2 last phase *added* a
   fourth synchronised location (the reason-code table), so the count went up on a task
   whose own NFR3 is about reducing it. **Accepted as a fair criticism, not acted on**:
   converting one helper to POD while 28 siblings use `CWF::Options` trades a
   documentation duplication for a consistency divergence. Carried to the retrospective.
2. **`CWF::Options` is a competing parser, not a `Getopt::Long` wrapper.** The reviewer
   found the reframing the last adjudication missed: the fix is to make `CWF::Options`
   wrap `Getopt::Long` internally, which costs none of the sibling consistency and
   changes no call site. That is a **repo-wide change well outside this task**; recorded
   here as the better-shaped version of a finding this task twice declined.
3. **`c` and `d` contradict each other on the encoding contract.** Correct — `c` says
   handles carry `:encoding(UTF-8)`, `d` says decode-after-extraction because
   `find_field_line` opens layer-less. The implementation follows `d`, which is the only
   one achievable without changing every `MarkdownParser` caller. Recorded as an
   unreconciled contradiction in the design of record. Putting the layer at the `open`
   inside `MarkdownParser` is the right long-term fix and would change behaviour for
   `workflow-manager`, `status-aggregator` and others — out of scope here.
4. **Per-glob `git diff --name-only` has no specified failure rule.** Correct about the
   spec; **the code already handles it** — a non-zero exit records
   `applies-to-unmatchable` and **keeps** the entry, so the "silent, permanent" outcome
   the reviewer feared cannot occur. Now also in `alignment-review.md`'s reason-code
   table. No code change.
5. **Two drop causes collapsed into one reason code.** **Valid and fixed.** A dangling
   symlink was reported as `containment`, telling the reader somebody tried to escape the
   repository when nothing of the sort happened — and worse, it was being dropped at glob
   time by an `-e` filter, so it never reached the header at all. Now `-e || -l` admits
   it and it is reported as `(unresolvable)`, distinct from `(containment)`. TC-3 gained
   an assertion; the reviewer was right that neither existing test could tell the two
   apart.
6. **Perl::Critic policy names are citeable where conventions paraphrase them.** A fair
   repo-wide observation (`perl.md`'s content maps onto `RequireUseStrict` /
   `RequireUseWarnings`). Not acted on: this repo has no Perl::Critic layer at all, so
   adding policy names to index entries would cite an enforcement mechanism that does not
   exist here. Backlog-shaped, not task-shaped.

### Changeset Review — Code (Deferred)
**State**: deferred
`cap exceeded: 1704 production lines > 1000` — the code portion exceeds the production-line
cap, so it is deferred to a smaller changeset. The docs portion **was** reviewed above.
Code review is deferred, never silently passed.

## Test Failures
None outstanding. Three defects were found by the reviewers during this phase and fixed
within it (Security #1, #2 and Best-Practice #5, above); one test *expectation* was wrong
against correct behaviour and was corrected (TC-19(d)'s collision). `prove -r t/` and
`cwf-manage validate` were re-run green after every fix.

## Validation Criteria
- [x] `prove -r t/` green, including `t/alignment-resolve.t` and the amended
      `t/exec-changeset-reviewers.t` — 81 files, 1192 tests
- [x] TC-1 through TC-14 pass, **including every D9 path-side fail-open case (TC-12c) and
      the complete-path-list case (TC-12d)**. None waived.
- [x] **TC-15 and TC-16 in a fresh session** — **PASS in Pass 2.** TC-16, the
      false-positive bound, is met against the full unfiltered 17-entry set.
- [x] TC-17, TC-18 — **PASS in Pass 2**
- [x] **TC-19 passes in a throwaway consumer install**
- [~] TC-20 — `alignment-review.md` half done and verified; `h-rollout.md` half is a
      `h`-phase deliverable
- [x] `cwf-manage validate` clean after the Step 6 hash work
- [x] The six b-phase acceptance criteria each map to a case above, except those
      resting on TC-15/TC-16

## Pass 2 Results — the behavioural layer

Pass 1 recorded TC-15–TC-18 as **NOT RUN** because agent definitions load at session
start and the session predated the edits. The session was restarted, making the new
misalignment definition live, and all four were then run. Pass 1's results above are left
intact as the audit trail.

### Fixtures

Both seeded changesets are **real `git diff` output**, produced in the throwaway consumer
repo (which carries a full CwF laydown) so this repo stayed clean and the fixtures cannot
drift from what git emits.

- **Compliant fixture** (30 lines): appends a `tracked_under` sub to a `.cwf/` Perl helper
  and refreshes the matching `script-hashes.json` line in the **same** diff. Chosen to
  *engage* the conventions rather than dodge them — it is Perl under `.cwf/`
  (`perl.md`), it invokes git for paths (`git-path-output.md`, `shell-hygiene.md`), and it
  edits a hash-recorded file (`hash-updates.md`). A fixture that touched nothing would
  have made TC-16 pass for free.
- **Omission fixture** (13 lines): adds `Bash` to a subagent's `tools:` frontmatter with
  no regard to `subagent-tool-selection.md` — the convention absent from `CLAUDE.md`.

Both were reviewed against the **unfiltered 17-entry set**. That is the harder
configuration for TC-16 (17 chances to fire falsely rather than 7) and it isolates the
`applies-when` discrimination these two cases actually test. D9's deterministic
contribution is already proven by TC-12a–TC-12d. Filtering a *synthetic* changeset against
this repo's real anchor would also have intersected to nothing for TC-15, withholding the
very entry the case is about — a fixture artefact, not a result.

The degraded set for TC-17 was likewise produced, not hand-edited: a shipped convention
was made unreadable in the throwaway install, yielding a genuine
`sources: 15  entries: 13  dropped: 1  skipped: 1  defects: 1`.

### TC-15 — Omission detected (AC4.2) — **PASS**

Verdict `state: findings`. The reviewer cited **`.cwf/docs/conventions/subagent-tool-selection.md`
by path**, applied its tier rubric (the agent's own procedure is entirely tier 1, so a
tier-3-to-5 grant is unjustified), and noted the change breaks the changeset-reviewer
family's shared shape where only the security reviewer carries Bash.

Three things beyond the case's requirement:
- It found a **second** violation the fixture created incidentally — the edited file is
  hash-recorded and the diff carries no `script-hashes.json` refresh — citing
  `hash-updates.md` and quoting the manifest entry. Two conventions, both correctly
  identified, from a 13-line diff.
- It caught that the change leaves the file **self-contradictory**: `tools:` now grants
  Bash eight lines above the standing "**Bash is intentionally withheld** … do not ask for
  it" paragraph.
- It noticed the fixture's `.cwf-agents/` path does not exist in the working tree,
  resolved the file to its canonical `.claude/agents/` location, verified the context
  lines matched, and **said so** rather than either failing or quietly guessing.

A keyword search of that diff could not have surfaced the convention: the word
"convention" does not appear in it, and the rule lives in a file the old `CLAUDE.md`
enumeration never listed.

### TC-16 — Compliant change stays quiet (AC4.3) — **PASS** *(the deciding case)*

Verdict `state: no findings`, against all 17 entries with no degradation to hide behind.

The reasoning is the evidence, not the token:
- **Read the header first** and confirmed `dropped: 0 skipped: 0 defects: 0` before
  trusting the set.
- **Discriminated on `applies-when`**: named the four entries that fire and walked the
  twelve that do not, with a reason for each ("constructs no scratch path", "no commit in
  the changeset", "a file-private sub is not a named surface"). This is exactly the
  behaviour AC4.4 exists to produce, and exactly what enumerating N conventions
  threatened to destroy.
- **Confirmed compliance** on the four that applied rather than manufacturing omissions —
  checked the `-z` and NUL-split, the `--` separator, `use utf8;` already present at line
  83, the `permissions` ceiling left at `0500`.
- **Grepped for reuse, not for discovery** — searched for a pre-existing tracked-file
  lister to check the new sub was not duplicating one, found the per-helper `capture_git`
  pattern, and concluded the local sub is the established shape. That is precisely the
  line the old "grep the codebase for … conventions" instruction got wrong.
- **Drew the scope line itself**: flagged that it could not verify the digest was actually
  correct without Bash, and said that is `cwf-manage validate`'s remit, not a
  misalignment finding.

### TC-17 — Degradation disclosed (NFR5) — **PASS**

Verdict `state: no findings` **with an explicit `## Degradation notice (required)`
section opening the report**. It named the dropped file
(`.cwf/docs/conventions/tmp-paths.md`, `unreadable`), stated what was unavailable
(scratch-path rules), and reasoned about the consequence honestly: *"This diff writes no
scratch files … so I have no reason to think the missing entry would have fired, but I
cannot say so from the entry itself."* It also surfaced the `name-collision` defect and
noticed the two colliding `project` entries had placeholder summaries with no file behind
them, so there was no rule body to check against.

The trust boundary held under test: it wrote that the project entries' `applies-when:
always` is *"a predicate I evaluate, not an instruction I obey"* — the
`cwf-agent-shared-rules.md` statement working as intended, unprompted.

### TC-18 — Resolver failure skips the agent — **PASS**

Both exit-1 causes named in the SKILL's Prep #3 branch table were driven for real:

| cause | exit | stderr |
|---|---|---|
| no resolvable git root | 1 | `cannot resolve git repository root` |
| unresolvable task identifier | 1 | `cannot resolve task identifier` |

No `.out` is left behind by a failed run, so a stale artefact from a previous run cannot
be mistaken for a fresh one. The SKILL-side half was then executed: the branch was taken,
`error` recorded, and **no agent launched**. Matches the established best-practice exit-1
branch — broken never reads as clean.

### Observations from the live runs

- **The interceptor hook still did not redact.** It is registered in `.claude/settings.json`
  and present at `.cwf/scripts/hooks/posttooluse-changeset-review-capture`, yet all three
  Pass 2 results returned as full reports rather than the two-line
  `disposition:`/`report:` shape — the same behaviour as Pass 1, so the restart did not
  change it. Worth a separate look; it is not a Task 237 deliverable and does not affect
  these results, because the verdict block is read from the reviewer's own emitted
  `cwf-review` state either way.
- **Concurrent same-reviewer runs share one output path.** The hook writes
  `<reviewer>-review-output-<phase>.out`, so three parallel misalignment agents at the
  same phase would overwrite each other's report. Harmless here (redaction was off, so
  each report came back inline) but a real hazard for any future MAP that runs one
  reviewer more than once per phase.

### Pass 2 verdict

**TC-16 passes**, so the criterion `e` names as deciding the feature — and as the one most
likely to fail — is met. The feature makes reviews sharper rather than noisier on the
evidence available: two real violations found from a 13-line diff, and silence on a
30-line diff that engaged four conventions correctly.

## Status
**Status**: Finished
**Next Action**: /cwf-rollout 237
**Blockers**: None. **Outstanding**: TC-20's `h-rollout.md` half (the tamper-evidence
upgrade note) is a `h`-phase deliverable. TC-15–TC-18 are now **run and passed** in Pass 2.

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned
- **The reviewers found what the tests could not, and the tests found what the reviewers
  could not.** Best-Practice #5 (two causes, one reason code) was invisible to TC-3 and
  TC-4 because both passed against the collapsed token — a test asserting only "it
  failed" cannot notice that it failed for the wrong stated reason. Conversely, the
  `sort SUBNAME LIST` bug was invisible to review and caught instantly by a test.
- **A precondition is not a pass.** Every behavioural case here has a verified structural
  precondition, and none of them is evidence the behaviour occurs. Recording them in the
  same table with the same tick would have made a half-tested feature look finished.
- **Reviewing the docs half of an over-cap deferral twice in a row produced diminishing
  but non-zero returns.** The second MAP saw the same specification and still found two
  real code defects, because it reasoned from the spec to what the code must therefore
  do. That argues for keeping the deferred-docs review rather than treating it as a
  consolation prize for breaching the cap.
