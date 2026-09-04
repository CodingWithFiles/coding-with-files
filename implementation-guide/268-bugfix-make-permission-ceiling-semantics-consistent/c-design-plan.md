# Make permission ceiling semantics consistent - Design
**Task**: 268 (bugfix)

## Task Reference
- **Task ID**: internal-268
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/268-make-permission-ceiling-semantics-consistent
- **Template Version**: 2.1
- **Review Anchor**: 93ebb29294b43cc4002054cf84c3c995e121aac3
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Define architecture and design decisions for Make permission ceiling semantics consistent.

Resolves the open decisions `b-requirements-plan.md` names, and the ones
`a-task-plan.md` § Open Decisions left for this phase. Locators were re-verified against
the tree at this phase; per the requirements file's § "Locators are locators" they are
navigation aids, not specification.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's `b-requirements-plan.md`:
`R1`–`R4` rank the outcome, these rank how to reach it. See
`.cwf/docs/workflow/workflow-steps/design.md` for how the two lists relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## The observation the whole design turns on

A recorded mode is *exactly* reachable — the ordinary checkout-then-clamp sequence produces
the recorded mode itself — if and only if the recorded mode carries **owner bits only**.

Checkout gives `0666 & ~umask` (plus the exec bit); the clamp gives `checkout & recorded`.
Measured across the three recorded values in use:

| recorded | umask 0022 checkout → clamp | umask 0077 checkout → clamp | exactly reachable |
|----------|-----------------------------|-----------------------------|-------------------|
| `0500`   | `0755` → `0500`             | `0700` → `0500`             | both umasks       |
| `0700`   | `0755` → `0700`             | `0700` → `0700`             | both umasks       |
| `0444`   | `0644` → `0444`             | `0600` → `0400`             | **`0022` only**   |

So the environment-dependence this task exists to kill is not a property of the ceiling
model, of `validate`, or of TC-8. It is a property of the **group/other bits in `0444`** —
the only recorded value in the manifest that carries any. The 46 `0500` and 8 `0700`
entries have never been umask-dependent and never needed to be.

That single fact answers four of the five scope items at once, and it is why the design
below is smaller than the requirements suggest. The same principle governs the write half:
**a mode with owner bits only is environment-independent**, which is why D4's create branch
resolves to `0600` rather than to something derived from umask.

## Key Decisions

### D1 — Record owner-only modes. `0444` → `0400`, all 35 entries.

- **Decision**: every recorded `permissions` value becomes owner-only. In practice that is
  the 35 `0444` entries → `0400` (10 × `.claude/agents/*.md`, 22 × `.cwf/docs/*`, plus
  `.cwf/install-manifest.json`, one `.cwf/lib` and one `.cwf/templates` entry). `0500` and
  `0700` are already owner-only and are unchanged.
- **Rationale**: it makes recorded modes exactly reachable under both reference umasks, so
  `recorded == converged` becomes an invariant instead of a coincidence. AC1's two arms then
  agree by construction rather than by an assertion that has to be worded carefully, and
  AC2's "no recorded mode requires a permissive umask" is satisfied at the source rather
  than asserted about the result. It also discharges FR3's burden-of-proof test: nothing
  reads an agent definition or a CwF doc as group or other — the harness reads them as the
  invoking user — so the `044` bits were never carrying anything.
- **Why `0444` was there at all**: inherited, not chosen. `git` cannot preserve group/other
  bits (only the exec bit), so a `0444` recorded value has never survived a clone; it has
  been re-established solely by `fix-security`/laydown, and only under a permissive umask.
- **Confirmed a pure data change**: no hard-coded `0444` exists anywhere in `.cwf/scripts`,
  `.cwf/lib`, `scripts/install.bash` or the templates, and `install-manifest.json` carries
  no mode fields — so there is no second manifest to keep in step.
- **Trade-off, stated rather than assumed**: the ceiling is a *budget*, and narrowing it
  forbids a legitimate configuration — a multi-user checkout that wants group-readable docs
  can no longer have one without tripping `validate`. Accepted, because that configuration
  is unreachable today anyway (git will not carry the bits, and laydown's `exact` pass sets
  the recorded mode), and because the project's stated position puts the burden on the wider
  mode. If it is ever wanted, it is a deliberate widening with an argument attached — which
  is exactly the shape this task is trying to restore.
- **Reversibility**: high. One value in one JSON file per entry; reverting is a rerun of the
  hash-update path.

### D2 — TC-8 asserts the ceiling, defined **locally**, and proved against an over-permissive fixture.

- **Decision**: replace TC-8's floor with a ceiling assertion, parenthesised and masked:
  `is(file_perms($dst) & ~$recorded & 07777, 0, ...)`. `~` in Perl is a full-width
  complement, so the `& 07777` is load-bearing, not decoration.
- **Where it lives — corrected from the first draft of this design.** It is defined in
  `t/cwf-manage-fix-security.t`, beside the `file_perms` and `_read_recorded_perms` helpers
  it needs and which are already local to that file. **Not** in `t/lib/CWFTest/Fixtures.pm`.
  Three reviewers converged on why the first placement was wrong, and the reasons are worth
  keeping rather than just the outcome:
  - The consumer count was wrong. A ceiling assertion needs a *recorded mask*, so its only
    candidates are the two files that read the manifest. `t/validate-security.t` asserts
    through violation **counts**, not mode masks, and FR5's new assertions are exact
    equality (`a 0400 destination is still 0400`), which this assertion cannot express. That
    is one consumer, not four.
  - `Fixtures.pm` is a pure builder module that does not `use Test::More`. Exporting an
    `is()`-calling assertion from it would make its ten-plus consumers depend on a test
    context, and would leave its header enumeration stale.
  - A shared assertion would also need `local $Test::Builder::Level = $Test::Builder::Level + 1`
    or every diagnostic reports a line inside the library rather than the calling `.t` —
    degrading exactly the assertion this task exists to add.
  - Sharing the assertion without sharing `_read_recorded_perms` would move the one-line
    part and leave the multi-line JSON reader to multiply, which is the opposite of the goal.
- **This is a deliberate variance from `b-requirements-plan.md` NFR3**, which pre-decided the
  shared-helper placement on the premise that FR2, FR4 and FR5 would land assertions in at
  least three more files. That premise does not hold. Recorded as a variance rather than
  applied silently; if the FR4 drift test does land in `t/validate-security.t`, the right
  move is to extract all three helpers into a `CWFTest::Perms` that owns the manifest-mode
  vocabulary — not to drop one assertion into the fixtures module.
- **The assertion must be shown to bite** (FR2's second acceptance half, carried here as a
  design obligation rather than left for the testing phase): it is exercised against a
  deliberately over-permissive fixture and fails there. This matters more than usual because
  D2 concedes below that the assertion goes green without being correct.
- **Rationale**: `validate` and `fix-security` both implement the ceiling, so the test is
  the odd one out — the contradiction is resolved by moving the single dissenting assertion,
  not by changing two implementations.
- **Trade-off**: with D1 in place, `0400`-recorded files at `0400` satisfy a floor *and* a
  ceiling, so TC-8 would go green without this change. It is still made, because a green
  test that encodes the wrong semantic is what hid this for eight entries — D1 removes the
  symptom, D2 removes the trap. That concession is also why the bite demonstration above is
  mandatory: a replacement whose bite is undemonstrated repeats the original defect's shape.

### D3 — Under-permissive drift is reported, not blocking, reusing the pattern already in `cmd_validate`.

- **Decision**: `CWF::Validate::Security` records entries whose mode is *below* recorded and
  exposes them through an accessor, in the same shape as
  `CWF::Validate::SectionRefs::unscanned_files()` and
  `CWF::Validate::Workflow::off_set_files()`. `cmd_validate` emits them with `log_msg` in the
  same "reported, not a violation" idiom, **outside the exit code**. No new subcommand, no
  new reporting shape, no `category` on a violation record.
- **One aggregated line, not one per entry.** Both precedents aggregate — `unscanned_files`
  emits a count and a joined list. A per-entry line would be a third shape, and on a
  mis-converged tree it would put 35 informational lines ahead of the violations an operator
  is looking for.
- **An entry already reported as a missing-file violation is not also reported as drift.** A
  file that does not exist has no mode; the existence violation is the whole finding.
- **Never auto-raised.** `fix-security` is unchanged: it still clamps and only clamps. A
  report is the whole of the response.
- **Why this is now quiet rather than permanently noisy** — the objection that decided the
  shape: before D1, under `umask 0077` *every* `0444`-recorded file converges to `0400`, so
  an under-permissive report would be permanently non-empty for anyone running a restrictive
  umask. That is a gate that never clears, i.e. the exact failure this task exists to close,
  reintroduced one layer out. With D1, converged **is** recorded, so a file below recorded is
  a genuine anomaly. **D3 is only defensible because D1 lands with it**; it must not be
  implemented alone.
- **The quietness claim is scoped, and pinned by a test.** Silent *under the two reference
  umasks*: a umask masking owner-write (e.g. `0277`) leaves a checkout at `0500` against the
  8 recorded `0700` entries, so the report is non-empty there by construction. That is
  harmless but must be stated, or the first operator outside the reference pair reads a
  permanent report as a defect. The invariant gets an acceptance of its own: **on a tree
  converged by `fix-security` under either reference umask, the accessor returns empty** —
  otherwise a future recorded value carrying a group/other bit silently reintroduces the
  permanently non-empty report and nothing goes red.
- **Rationale**: this is the branch FR4 offers, chosen over "record the invisibility as
  by-design" because the drift was real (Tasks 238, 243, 247, and six files observed live
  while planning this task) and because after D1 it can be reported without noise.
- **Trade-off**: `validate`'s output grows a class of line an operator must learn to read as
  informational. Mitigated by using the wording and placement of two existing precedents
  rather than a new one.

### D4 — `atomic_write_text` gains one value, `mode => 'preserve'`, and loses its default.

- **Decision**: two changes to `CWF::ArtefactHelpers::atomic_write_text`:
  1. `mode` accepts the string `'preserve'` in addition to a numeric mode.
  2. `mode` becomes **required**. There is no default.

- **The discriminator is explicit, because both obvious Perl spellings are wrong.**
  - Required-ness is tested with `exists $opts{mode}`, never truth: `$opts{mode} or croak`
    would reject the legitimate `mode => 0`.
  - The string branch is `defined $opts{mode} && $opts{mode} eq 'preserve'` — an exact
    match. Any other non-numeric value **croaks**; it must not fall through to a mode. A
    typo (`mode => 'preserv'`) is a caller error, not a silent numification.
  - A numeric-looking *string* is rejected for the same reason: `mode => '0600'` numifies to
    decimal 600 (`01130`) with no warning, which would land an arbitrary mode on a host file.
    Numeric modes must be numeric literals.

- **`'preserve'` resolution — four branches, all named**:
  - **Regular file** → `st_mode & 07777 & ~07000 & ~022`. Three maskings, each for a reason:
    `07000` so setuid/setgid/sticky are never carried onto the new inode; `022` so
    `'preserve'` can only ever *narrow*, which is what its name promises — without it, a
    destination sitting at `0666` keeps `0666` after CwF writes it, and the helper's whole
    purpose is that it never leaves a file wider than it should be.
  - **Symlink** → `croak`. See the scoping and rationale below.
  - **Absent** → **`0600`**, not `0666 & ~umask()`. There is no host mode to preserve, so
    least privilege applies; and per the observation this design turns on, an owner-only
    mode is environment-independent, so the create path stops depending on umask exactly as
    D1 makes the read path stop depending on it. This also resolves the contradiction two
    reviewers found between a project-layer `.claude/settings.json` created at `0644` and a
    `$HOME`-layer one created at `0600` — both are now `0600`.
  - **Exists but is neither** (directory, FIFO, socket, device) → `croak`. Without this
    branch the mode is `undef` and `chmod undef` is a warning plus mode `0`, not a refusal.

- **The symlink refusal is scoped to the `'preserve'` branch only.** Numeric-mode callers
  keep today's semantics, where temp+rename deliberately *replaces* a planted symlink rather
  than writing through it — three call sites (`backlog-manager`, `security-review-changeset`,
  `plan-mechanical-check`) document their reliance on exactly that. An unconditional refusal
  would convert "harmlessly replaced" into "every CwF command that writes here aborts", an
  availability defect triggerable with one `ln -s`.
- **And the rationale is corrected, because it is the sentence a future reader will use to
  decide whether the refusal can be relaxed.** The hazard is *not* "following the link reads
  the target's mode" — `lstat` does not follow. It is that `lstat` on a symlink reports
  `0777`, so preserving it would publish a **world-writable regular file**.
- **Caller-side symlink checks stay.** `backlog-manager` already refuses symlinks and tracks
  an open follow-up to close the TOCTOU window properly with `O_NOFOLLOW` in the helper. An
  `lstat`-then-rename check narrows that window; it does not close it, and does not
  discharge that follow-up.
- **Failures are `croak`, not `die`.** All three new failures — missing `mode`, a
  non-regular or symlinked destination under `'preserve'`, a failed `chmod` — are
  caller-context faults, so they must report the *caller's* line. A `die` inside the helper
  names a line in the helper, which is useless to the caller who omitted `mode`, and D4's
  whole mechanism is that the next caller is told what they did. `Carp` is core.
- **`atomic_write_json` passes `%opts` through unchanged** and so inherits all of it.

- **Why the default is removed rather than changed**: the requirements forbid swapping
  `0644` for `0600`, and the reason generalises — *any* default is a value a future caller
  inherits without deciding.
- **The alternative considered and rejected, recorded so it is closed rather than
  unconsidered**: defaulting `mode` to `'preserve'` would cost zero call-site churn and give
  a forgetful future caller never-widen behaviour instead of `0644`. It is rejected because
  it is *silent*: a caller that should have chosen a fixed mode would instead get a mode
  determined by whatever happened to be on disk. The required argument is the mechanism by
  which the next caller is forced to decide — "explicit over implicit".

- **Full change census** (the first draft said "five call sites"; that counted production
  only):
  - 5 production callers that omit `mode` — see D5.
  - 1 production caller to convert from the hand-rolled idiom — `CWF::TaskState` (D5).
  - 2 test callers in `t/artefacthelpers.t` that omit `mode`, one of which **asserts the
    default being deleted** (`'atomic_write_json sets default mode 0644'`). Under D4 those
    subtests would *die*, which is a suite abort rather than a red test. The assertion is
    inverted: an omitted `mode` croaks with a named message. That inverted assertion is the
    only thing making D4's "the next caller cannot repeat this defect" enforceable.
  - 1 contract comment on `atomic_write_text` stating `mode => 0644 (default)`, which
    becomes false.
  - 1 stale comment in `t/fence-convergence.t` referencing the `0644` default.

### D5 — Four host-owned destinations take `'preserve'`; the fifth is CwF publishing its own content.

- **`'preserve'`** — genuinely host-owned, where the right behaviour is "leave the mode as I
  found it": `cwf-apply-artefacts`'s line-additive writer (host `.gitignore` /
  `.gitattributes`), `cwf-apply-artefacts`'s sentinel-block writer (host container file such
  as `CLAUDE.md`), `cwf-claude-settings-merge` (`.claude/settings.json`), and `CWF::Backlog`
  (`BACKLOG.md`).
- **Numeric `0600`** — `cwf-apply-artefacts`'s `_install_file`. **Corrected from the first
  draft**, which miscategorised it as host-owned. It is the per-file writer for the
  `cwf-rules-bundle` tree: CwF-shipped content, sha256-verified against `install-manifest.json`
  immediately before the write. Only the *path* is host-side; the content and its trust level
  are CwF's, and `.cwf-rules/*.md` binds agent behaviour — the same class as a script.
  `'preserve'` there would keep a widened mode on agent-binding content, and `.cwf-rules/` is
  not in `script-hashes.json`, so no clamp path would ever narrow it back. `0600` rather than
  today's `0644` follows D1's owner-only principle for content only the invoking user reads.
- **`CWF::TaskState`'s existing stat-and-pass idiom becomes `mode => 'preserve'`** — the
  sixth site, and the one that proves the affordance is not speculative: it is a hand-rolled
  copy of exactly this behaviour, written because the vocabulary did not exist.

### D6 — `tool-check-seed`'s own writer is ruled **out**, by name, with evidence.

**Corrected from the first draft of this design, which ruled it in on a false premise.** The
requirements phase described `tool-check-seed` as using its writer "for host settings files",
and the first draft repeated that without re-checking. Verified: all four `atomic_write` call
sites write **CwF-owned** paths — `{root}/.cwf/tool-check/bash/settings.json`,
`{root}/.cwf/tool-check/bash/settings.local.json` (twice), and the `$HOME` agent-scope layer
`$HOME/.cwf/tool-check/agent-scope/settings.json`. None writes `.claude/settings.json`.

- **Decision**: out of scope, which is what `b-requirements-plan.md` FR5 § "Bounding the
  headline" already exempts — CwF-owned artefacts written to a mode CwF chose. Its
  `owned_and_private` guard already refuses any destination that is not owner-private.
- **The first draft's reason for ruling it in was also wrong** and is corrected rather than
  quietly dropped: it argued that ruling it out would be "a ninth backlog entry in all but
  name". It would not. FR5 asks for the writer to be ruled in or out **by name**, and FR6
  constrains the *backlog cluster*; a decision recorded in the changeset is neither an entry
  nor a deferral.
- **Residual, stated rather than hidden**: a `0400` file under `.cwf/tool-check/` gets
  owner-write restored the next time CwF rewrites it. Against fixing that: it touches a
  `0500` hash-tracked script (manifest refresh, new test) and creates a second divergent
  `preserve` implementation to keep in step with the one in `ArtefactHelpers` — for a file
  CwF creates, owns, and already refuses to touch when it is not owner-private.

- **The writer census, corrected.** There are **four** write boundaries, not two:
  `CWF::ArtefactHelpers::atomic_write_text`, `tool-check-seed::atomic_write`, and the
  hand-rolled `chmod 0600`-before-rename in `CWF::TemplateCopier::Core` and in
  `template-copier-v2.1`. Exactly one is ruled in (`ArtefactHelpers`). The other three are
  CwF-owned and exempt for the reason the requirements phase recorded.
  (`cwf-claude-settings-merge` delegates to `ArtefactHelpers` and is not a separate writer.)

### D7 — `exact` mode: the invariant is *laydown*, not *installer* — stated, and held by a detector.

The security column was right that `_apply_recorded_perms(..., 'exact')` **raises** and is
reachable from `cwf-manage update`, an ordinary command. Verified: `cmd_update` calls
`apply_exact_perms_or_die` — but it does so **immediately after executing `install.bash`**,
as the last step of a laydown, and that is its only call site.

- **Decision**: no gate is added. The invariant is stated precisely instead: *`exact` runs
  only as the final step of a laydown, whether that laydown came from a fresh install or from
  `cwf-manage update`; there is no path that reaches it without one.* The earlier requirements
  draft's "reserved for install-time laydown" was false as written and is corrected rather
  than quietly reworded.
- **And it is held rather than merely documented.** A comment does not notice when a third
  caller appears, and this is the one raising path in the system. A test asserts
  `apply_exact_perms_or_die` has exactly its known call sites — a source grep in a `.t` is
  enough, and is the difference between a documented invariant and a held one.
- **Rationale for no gate**: the property that makes clamping agent-runnable is that
  *repair* never raises. `exact` is not repair; it is provisioning, and it raises only to a
  mode the manifest already records. A gate would protect against a call site that does not
  exist — and the detector above is what notices if one ever does.
- **Consequence of D1**: after D1, `exact` and the clamp converge to the same value under
  both reference umasks, so the raising branch stops being reachable in practice.

### D8 — The model is stated once: glossary defines, `hash-updates.md` binds, `CLAUDE.md` and `DESIGN.md` point.

- **Authoritative home, split by kind** (the decision FR1 forces): `.cwf/docs/glossary.md`
  gains entries for **recorded permissions**, **ceiling** and **clamp** — it is the stated
  source of truth for what a word means in this system and today carries none of the three.
  `.cwf/docs/conventions/hash-updates.md` keeps the **procedure** (fix-on-sight, the
  executable-entry prohibition, what not to build) and cites the glossary for the definitions.
- **The false sentence goes.** `hash-updates.md` § "Recorded permissions are a ceiling"
  currently says *"Working perms therefore match the recorded value"*. After D1 that becomes
  true — but it was asserted before it was, so it is rewritten to state *why* it is true
  (owner-only recorded modes are exactly reachable) rather than left to be accidentally
  correct.
- **And the stale exemplar in the same file goes with it.** `hash-updates.md` also says
  *"Data entries legitimately keep group/other read (e.g. `0444`)"*. After D1 no `0444` entry
  exists, so the file this decision makes authoritative would document a state D1 abolished —
  and its "legitimately keep" framing reads as permission for the widening D1 argues against.
  The prohibition on write/execute is kept; the `0444` exemplar and the "legitimately"
  framing are replaced with D1's owner-only rule.
- **`CLAUDE.md` § Security Model keeps a statement, but not an enumeration.** The first draft
  corrected the value list (`…0400` read-only data); that is still a list of values that goes
  stale on the next mode change, which is the second home FR1 exists to close. It is replaced
  with the invariant D1 establishes, which cannot go stale and is what a session actually
  needs to act correctly: **every recorded mode is owner-only; recorded permissions are a
  ceiling; repair only ever clears bits** — plus the pointer. Trade-off: a reader loses the
  at-a-glance "which modes exist" fact and must open the glossary or the manifest for it.
  That is the right loss, and it makes FR3's "consequential edit" clause a one-off rather
  than a standing obligation on every future mode change.
- **`DESIGN.md` § Security Model is the fourth home, and it was missing from the first
  draft's audit.** It restates the model in its own words and carries the same enumeration
  (`0700`/`0500` executables, `0444` read-only data) that D1 falsifies. It is sharper than
  the `CLAUDE.md` case because `DESIGN.md` states of *itself* that it "links to the
  operational sources instead of copying them, so there is one place to maintain each fact" —
  the restatement already contradicts the file's own rule. Reduced to a pointer.
- **Code comments stay.** `CWF::Validate::Security`'s header states the model at the lines
  that implement it, correctly. Turning that into a cross-file pointer moves the explanation
  away from the code a reader is standing on.
- **`.cwf/docs/skills/security-review.md`** is checked and made consistent or left alone;
  the audit result is recorded either way, including "none found".

### D9 — The ceiling arithmetic is **not** lifted into a new module.

- **Decision**: `CWF::Validate::Security` keeps `excess = actual & ~recorded & 07777`;
  `cwf-manage::_apply_recorded_perms` keeps `want = actual & recorded`. Neither moves. Each
  gains a one-line comment naming the other as the paired operation.
- **Rationale**: they are two *different* operations (detect excess; clear excess), not one
  expression duplicated, and there are two occurrences — under the Rule of Three, and
  "duplication is cheaper than the wrong abstraction". A `CWF::Permissions` module for two
  one-line expressions is more moving parts than it removes (R3).
- **NFR3's hard requirement is still met**: it must not become three. The third occurrence
  was going to be the test suite; D2 keeps it to a single definition in the one file that
  consumes it.
- **Reversibility**: if a fourth site ever appears, the module is a mechanical extraction
  from two named lines.

## System Design

### Component Overview
- **`.cwf/security/script-hashes.json`** — the recorded modes. D1 changes 35 values; nothing
  else about the file changes.
- **`CWF::Validate::Security`** — detection. Keeps the ceiling check unchanged; gains
  accumulation of under-permissive entries and an accessor for them (D3).
- **`cwf-manage` `cmd_validate`** — reporting. Gains one aggregated `log_msg`, outside the
  exit code, beside the two that already exist (D3).
- **`cwf-manage` `_apply_recorded_perms`** — repair and provisioning. Unchanged behaviour;
  gains comments naming `exact`'s single call site and the paired arithmetic (D7, D9).
- **`CWF::ArtefactHelpers::atomic_write_text`** — the write boundary that is ruled in. Gains
  `'preserve'`, loses its default, owns the four-branch resolution, the `croak`s and the
  preserve-branch symlink refusal (D4).
- **`cwf-apply-artefacts`, `cwf-claude-settings-merge`, `CWF::Backlog`, `CWF::TaskState`** —
  callers stating intent (D5).
- **`t/cwf-manage-fix-security.t`** — TC-8's ceiling assertion, its over-permissive bite
  fixture, and the FR4 drift test (D2, D3).
- **`t/artefacthelpers.t`** — two mode-less callers to update and the default-mode assertion
  to invert (D4).
- **Documentation** — glossary (definitions), `hash-updates.md` (procedure), `CLAUDE.md` and
  `DESIGN.md` (invariant + pointer) (D8).

### Data flow — the read path
1. `git checkout` sets a mode from the user's umask.
2. `cwf-manage validate` compares each recorded entry: excess bits → **violation** (exit 1);
   missing bits → **report** (aggregated `log_msg`, exit unchanged); equal → silent.
3. `cwf-manage fix-security` clears excess bits only. After D1 the result equals the recorded
   mode under both reference umasks, so step 2 is silent on the next run.
4. `cwf-manage update` lays down and then applies exact recorded modes — the only path that
   raises, and only to a recorded value, and only as a laydown's final step.

### Data flow — the write path
1. A caller names its intent: a numeric mode, or `'preserve'`. Omitting it croaks.
2. `'preserve'` → `lstat` the destination. Regular file → `mode & 07777 & ~07000 & ~022`.
   Symlink → croak. Absent → `0600`. Anything else → croak.
3. Content is written to a same-directory temp file, `chmod`ed to the resolved mode, and
   renamed over the destination. A failed `chmod` unlinks the temp and croaks — the
   destination is never left at a mode the caller did not ask for.

## Interface Design

### `atomic_write_text($path, $blob, %opts)`
```
mode  (required; tested with `exists`, so mode => 0 is legal)
  absent              -> croak
  'preserve'          -> regular file: st_mode & 07777 & ~07000 & ~022
                         symlink:      croak  (lstat reports 0777; preserving
                                               would publish a world-writable file)
                         absent:       0600
                         other type:   croak
  numeric literal     -> that mode
  any other string    -> croak  ('0600' numifies to decimal 600 silently)
```
`atomic_write_json` forwards `%opts` unchanged. All failures are `Carp::croak`, so they
report the caller's line.

### `CWF::Validate::Security::under_permissive()`
```
returns a list of { path, actual, recorded } for entries whose mode is
strictly below the recorded mask. Reset per validate() run, like the
existing SectionRefs accessors. Entries already reported as a missing-file
violation are excluded. Never a violation; never in the exit code.
Emitted as ONE aggregated log_msg line with a count and joined paths.
```

### Ceiling assertion (local to `t/cwf-manage-fix-security.t`)
```
assert_ceiling($path, $recorded, $label)
  -> is(file_perms($path) & ~$recorded & 07777, 0, $label)
```
Parenthesised, masked to `07777`, one definition, exercised against an over-permissive
fixture so it is demonstrably capable of failing.

## Constraints
Carried from `b-requirements-plan.md` § Constraints, restated because each is a prohibition:
do not `chmod` files up to a recorded mode to green a gate; do not require a umask; do not
close this by recording it more precisely; do not relax TC-8's floor without a replacement
detector in the same change; never recompute a hash to clear a `validate` warning.

Design-specific:
- **D1 and D3 land together.** D3 alone produces a permanently non-empty report under a
  restrictive umask — the failure this task exists to close.
- **D2 and D3 land together**, per FR4's sequencing constraint: TC-8's floor is the only
  detector that has ever fired for restrictive drift, so its replacement ships in the same
  change.
- **D4's required-`mode` change and the `t/artefacthelpers.t` update land together**, or the
  suite aborts rather than failing.
- Changing 35 recorded modes changes 35 manifest entries; the hash-update convention applies
  and the sha256 values are untouched (a mode is not content).
- Perl core only (`Carp` is core); POSIX; `use utf8;` in every `.cwf/` Perl file.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? If yes, consider decomposition
- [ ] **People**: Does this need >2 people working on different parts? If yes, consider decomposition
- [x] **Complexity**: Does this involve 3+ distinct concerns? If yes, consider decomposition
- [ ] **Risk**: Are there high-risk components that need isolation? If yes, consider decomposition
- [x] **Independence**: Can parts be worked on separately? If yes, consider decomposition

Two signals now, down from three. The **Risk** signal clears: D1 makes the read half a data
change plus one report, and the write half's risk is bounded by a required argument that
fails loudly, at the caller's line, rather than silently. The owner's single-task decision
stands, and the design's own sequencing constraints (D1+D3, D2+D3, D4+tests) argue against
splitting: the halves that look separable are the ones that must ship together.

## Validation
- [ ] Design review completed
- [ ] Architecture approved by team
- [ ] Integration points verified

## Plan Review — design

Plan revision reviewed: `6a3f8392be143eb3940eecfb4014db69ee7ef169`
Run key: `6a3f8392be14`

### Security Review

**State**: findings

Summary: D5 treats cwf-apply-artefacts:512 as host-owned when it is the writer for CwF's own sha-pinned .cwf-rules bundle, so 'preserve' would keep a widened mode on agent-binding content no clamp path covers; 'preserve' is specified with no group/other ceiling and D6 removes tool-check-seed's existing 0600 narrowing on the hook-enforcement settings file; the symlink die needs scoping to the preserve branch or it breaks three documented safe-replace sites; D7's laydown-only invariant is comment-only with no detector.

Report: `implementation-guide/268-bugfix-make-permission-ceiling-semantics-consistent/plan-reviews/design/6a3f8392be14/security.md`

### Best-Practice Review

**State**: findings

Summary: preserve's create branch makes a CwF-created project-layer .claude/settings.json 0644 under the reference umask while D6 insists 0600 is right for the same class of file at the $HOME layer, an unargued widening on the installation trust boundary; the mode parameter's number-vs-'preserve'-vs-absent discriminator is unspecified and both obvious Perl spellings misfire on mode => 0 and on a numeric-looking string; the three new helper failures are die rather than croak so they name the helper's line instead of the offending call site; and D2 drops the requirements phase's demonstration that the replacement ceiling assertion actually bites

Report: `implementation-guide/268-bugfix-make-permission-ceiling-semantics-consistent/plan-reviews/design/6a3f8392be14/best-practice.md`

### Improvements Review

**State**: findings

Summary: design rules a second file-writer into scope on the belief it writes host-owned files when all four of its destinations are CwF's own, places a shared test assertion in a fixtures module on a consumer count of four that the suite bears out as one, and keeps a value enumeration in the session-loaded instruction file where the newly-established owner-only invariant would never go stale

Report: `implementation-guide/268-bugfix-make-permission-ceiling-semantics-consistent/plan-reviews/design/6a3f8392be14/improvements.md`

### Robustness Review

**State**: findings

Report: `implementation-guide/268-bugfix-make-permission-ceiling-semantics-consistent/plan-reviews/design/6a3f8392be14/robustness.md`

### Misalignment Review

**State**: findings

Summary: D8 closes three homes for the permission model and misses a fourth in DESIGN.md that carries the very 0444 enumeration D1 falsifies, plus a stale 0444 exemplar inside hash-updates.md itself; D2 shares the ceiling assertion but leaves the manifest reader to multiply across four test files, and D4's caller census omits two mode-less test callers and the assertion that pins the default it deletes

Report: `implementation-guide/268-bugfix-make-permission-ceiling-semantics-consistent/plan-reviews/design/6a3f8392be14/misalignment.md`

**Mechanical check**: 0 findings.

**One reviewer disagreement, settled against the tree.** The security column's F2 asserted that
`tool-check-seed` writes `.claude/settings.json` layers; the improvements column asserted that
all four of its destinations are CwF-owned paths under `.cwf/tool-check/`. Improvements is
correct — verified directly. The rest of security F2 (that `'preserve'` needs a group/other
ceiling) is independent of that error and was applied.

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan 268
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
The design shipped essentially as written — D1–D9 all landed — with **one decision
reversed** and one deviation, both recorded in `f-implementation-exec.md`:

- **Reversed**: the `chmod` failure site in `atomic_write_text` was designed to `croak`
  ("the mode came from the caller"). It ships as plain `die`. By the time `chmod` runs the
  mode has already been validated by `_resolve_mode`, so a failure there is `EPERM`/`EROFS`
  — environmental, and the caller's line explains nothing about it. This phase produced ten
  live `chmod failed: Read-only file system` events under the sandbox as the counter-example.
- **Deviation**: the `stat` in `CWF::TaskState::_read_normalised_for_write` stays. Its
  *mode result* went (that rule now lives in one place), but the call is retained for
  diagnostic class 6, which three existing assertions pin.

The design's scoping of the symlink/non-regular refusals to `'preserve'` **only** proved
correct: two numeric call sites rely on replace-the-destination semantics, and a blanket
refusal would have been a silent behaviour change.

## Lessons Learned
- **A design decision is a hypothesis, and exec is where it meets evidence.** The `croak`
  choice was defensible on paper and wrong in practice; the reversal came with a live
  counter-example rather than a preference.
- **Vocabulary design paid off.** Giving `atomic_write_text` three explicit intents
  (numeric / `'preserve'` / required-not-defaulted) and making `mode` mandatory turned an
  invisible class of bug — a write silently widening a host file — into a compile-time-ish
  error at every call site.
- **Naming where an abstraction leaks matters.** `'preserve'` needed its own failure
  vocabulary (`ENOENT` alone means absent); the design's single default would have let
  `EACCES` narrow a host-owned file.
