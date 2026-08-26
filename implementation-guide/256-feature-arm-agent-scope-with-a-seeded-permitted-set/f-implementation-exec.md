# Arm agent-scope with a seeded permitted set - Implementation Execution
**Task**: 256 (feature)

## Task Reference
- **Task ID**: internal-256
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/256-arm-agent-scope-with-a-seeded-permitted-set
- **Template Version**: 2.1
- **Review Anchor**: 27b93663a3473a90cccf47827596a5bacfa0be61
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Actual Results" for each step
- [x] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)

Steps 1–9 as planned. Actual results below, one heading per step; deviations are
called out rather than folded into the narrative.

## Actual Results

### Step 1: Patterns first
- **Planned**: Re-read `owned_and_private` and its rationale comment, `die_err` /
  `read_settings` / `ensure_parent` / `atomic_write` / `cmd_seed`, `run_check`'s
  layers loop and `read_layers` / `read_layer_file`, and `post_install` with
  `set -euo pipefail` at `scripts/install.bash:19`.
- **Actual**: Done. Two things the read changed:
  - `AgentScope::DEFAULT_RULES` is a `use constant`, so it is **inlined at
    compile time**. This later invalidated the first shape of TC-E1 (below).
  - `read_layer_file` receives only a path, so applying the trust-dependent
    predicate meant threading provenance in from `read_layers`, which already
    has it.
- **Deviations**: None.

### Step 2: The shared predicate (DD5)
- **Planned**: Test-first in `t/tool-check.t`, then move the sub and its comment
  into `CWF::ToolCheck`, add to `@EXPORT_OK`, import it in the capture hook,
  delete the local copy, `prove -r t/` green before anything else changes.
- **Actual**: Done in that order. `TC-U6` asserts each of the six group/other
  bits **individually** rather than only `w+x` together, and every mode is set
  with an explicit `chmod`; `TC-U7` covers symlink and absent. The rationale
  comment moved with the code and gained the tool-check layer as a second
  documented caller, so it now names both inversions of the "not the boundary"
  rule rather than only the sink.
- **Deviations**: None. Note this is **net-new** coverage — the predicate had
  none in its old home.

### Step 3: Seeder safety (DD5)
- **Planned**: `die_err` gains a status argument; `HOME` canonicalisation with
  `Cwd::abs_path`; refuse on `SUDO_USER`; `ensure_parent(verify_owner => 1)` on
  existing components only, with the `bash`-path exemption recorded in the
  header; the pre-existing-target branch gains the predicate; exclusive publish
  via `link`; table-driven refusal tests; `mkrepo` gains an explicit
  `chmod 0700` on its fake `$HOME`.
- **Actual**: All of it. The exit-`4` call sites are enumerated once as
  `use constant EXIT_REFUSED => 4` and the header, `usage()` and
  `install.bash`'s `case` are written from that single enumeration.
  `TC-X1` is the table-driven subtest (six rows, one fixture shape); `TC-X2`
  asserts the symlinked target is refused and the sentinel untouched.
- **Deviations**: One addition the plan did not name. `write_json` in
  `t/tool-check-seed.t` now `chmod 0600`s what it writes, for the same reason
  `mkrepo` chmods `$HOME`: a fixture planted at the user-global layer path must
  be privately owned or the helper correctly refuses it, and under a CI default
  umask it would not be. The plan caught this for the directory and missed it
  for the file.

### Step 4: Exit contract and verification (DD3, DD4, DD13)
- **Planned**: The four-value contract, `read_settings(soft => 1)` read-back,
  `load()` inside an `eval`, `!inert && !lint_emptied`, unlink-with-checked-return
  on failure, DD13's notice on the exit-`0` path only, header and `usage()`
  updated to document all four statuses and the `3`-means-proceed inversion.
- **Actual**: All of it, as sketched in `d-`. `TC-E0` asserts exit `0` plus the
  notice naming **both** disarm scopes; `TC-A2` now asserts `is($e2, 3)` with the
  message on **stdout**; `TC-E1` asserts exit `1`, the file **gone**, and the
  "removing it" message.
- **Deviations**: **TC-E1's mechanism changed.** The plan implied forcing a bad
  set through `DEFAULT_RULES`. That cannot work — `DEFAULT_RULES` is a
  `use constant` and is inlined at compile time, so a runtime redefine never
  takes effect (the first attempt produced a prototype-mismatch warning and exit
  `0`). The test shims `AgentScope::load` instead, which is an ordinary sub and
  is the thing under test anyway: what is being asserted is "verification says
  inert ⇒ exit 1 and unlink", not "these particular rules are bad".

### Step 5: Drift report (DD9)
- **Planned**: Compare the target **file's own** rules via
  `read_settings(soft => 1)`, by field not by digest, four counts, shipped ids
  may be named and operator-authored ids may not, unparseable ⇒ message and
  exit `3` rather than `1`.
- **Actual**: All of it. `TC-D0-D3` asserts the clean case reports zero on every
  axis, that each axis is counted separately, that a **shipped** id is named,
  and — the part that matters — that the operator-authored id and both operator
  rule strings appear **nowhere** in the output.
- **Deviations**: None. Delivered in full rather than falling back to FR6's
  prose branch.

### Step 6: Hook changes (DD6, DD10, and the hardening)
- **Planned**: `->utf8` on `read_layer_file`'s decode; `owned_and_private` on the
  trusted layers in the same sub, failing to the existing `unreadable` state;
  the disarm clause on `--check`'s layers line using `$l->{path}`.
- **Actual**: All three. `TC-U8` reproduces the mojibake against a real em-dash
  and asserts the round trip; `TC-U9` asserts the disarm clause appears for an
  enforcing non-inert plugin, names both scopes, and does **not** appear for an
  inert one; `TC-U10` asserts a `0640` trusted layer contributes nothing and is
  reported `unreadable` by `--check`.
- **Deviations**: One correction to the test harness, not to the plan.
  `write_layer` / `write_settings` in `t/pretooluse-bash-tool-check.t` encoded
  with `JSON::PP->new->encode` (CHARACTERS) and printed to a `:raw` handle. That
  worked by accident for ASCII and warned "Wide character in print" the moment
  the round-trip test introduced a real em-dash. Both now use `->utf8->encode`,
  which is the same fix as DD6 on the writer side. Both also `chmod 0600`, for
  the umask reason in Step 3.

  Also added, and not in the plan: `binmode(STDOUT, ':utf8')` / `STDERR` in
  `tool-check-seed`. The helper prints rule `guidance`, which is em-dashed
  prose. In the real environment `PERL5OPT=-CDSLA` supplies the layer; under
  `prove`, which does not, every such print warned. Same layer and same reason as
  `pretooluse-bash-tool-check:507`.

### Step 7: The arming call (DD1, DD12)
- **Planned**: `-x`-guarded call in `post_install`, `errexit`-safe status
  capture, `0`/`3` continue, `4` warn and continue, anything else `die`,
  placed after the merge-helper block and before the version write; a test that
  an install **completes** on exit `3`, exercised through `post_install`.
- **Actual**: All of it, in the `local rc=0; … || rc=$?; case` form. `TC-I3` in
  `t/install-bash-reinstall.t` runs a real install then a real re-install and
  asserts: the layer is armed, the notice reaches the install output, the
  re-install **completes**, the already-armed notice appears, the behaviour
  notice does **not** repeat, and `.cwf/version` was still written.
- **Deviations**: **One safety change the plan did not anticipate, and it is the
  most important thing in this phase.** Five test files execute `install.bash`
  or `cwf-manage update` — `install-bash-reinstall.t`, `install-bash-read-tree.t`,
  `cwf-manage-update-migrate.t`, `cwf-manage-update-end-to-end.t`,
  `version-records-commit-sha.t` — and **none of them pinned `$HOME`**. With
  arming wired into `post_install`, the first `prove -r t/` after Step 7 would
  have written the create-once layer into the maintainer's real `$HOME`, using
  whatever rule set the fixture tree happened to carry, and left the real host
  unre-seedable. Each of the five now pins `local $ENV{HOME} = tempdir(...)`
  with the reason stated inline. Verified afterwards that `~/.cwf/tool-check/`
  still contains only the pre-existing `bash` layer and no `agent-scope`
  directory.

  `d-` named this hazard for Step 8's observe experiment. It applies to Step 7
  as well, and to every future test that runs the installer.

### Step 8: FR3's two instruments
- **Planned**: an **observe run** (candidate set at `activation: observe` under a
  scratch `HOME`, run this repository's reviewers, read `observe.log`, zero
  would-be-denials is AC3's bar) and a **corpus sweep** of the
  instructed-but-unobserved invocations.

- **Actual — the corpus sweep: done, and it is clean.** Swept
  `.cwf/docs/skills/cwf-agent-shared-rules.md`,
  `.cwf/docs/conventions/subagent-tool-selection.md`,
  `.cwf/docs/skills/security-review.md`, `.cwf/docs/skills/plan-review.md` and
  both exec SKILL bodies for invocations **mandated** of a bounded reviewer:

  | Instructed invocation | Where | Disposition |
  |---|---|---|
  | `cwf-markdown-reader sections <file>` | both exec skills, `plan-review.md:414`, `subagent-tool-selection.md:114` | permitted — `mdr-sections` |
  | `cwf-markdown-reader section "<Heading>" <file>` | same sites | permitted — `mdr-section-dq` |
  | `cwf-markdown-reader section '<Heading>' <file>` | `cwf-agent-shared-rules.md:76` | permitted — `mdr-section-sq` |
  | `wc -l <file>` | `subagent-tool-selection.md:114` | permitted — `wc-lines` |
  | `cwf-markdown-reader frontmatter <file>` | `cwf-agent-shared-rules.md:21` and `:76`; `subagent-tool-selection.md:35` and `:147` | **permitted — new rule `mdr-frontmatter`** (see the correction below) |
  | `rg` when the Grep tool cannot express a search | `security-review.md:12`, tier 3 | **excluded** — named as a fallback, not mandated, and `rg`'s option space includes `--pre <cmd>` (arbitrary child execution). Consistent with `AgentScope.pm:238-240`, which already records tiers 3–5 as reachable only by enumeration and enumerates none. |

  **Correction, recorded rather than quietly fixed.** The first version of this
  sweep reported `frontmatter` at **one** site and excluded it. Both halves were
  wrong, and the changeset misalignment reviewer caught it. It appears at
  **four** sites, two of them the tier-2 sentence of a shipped document —
  "For reading or searching parts of a Markdown file (sections, headings,
  **frontmatter**), prefer `.cwf/scripts/command-helpers/cwf-markdown-reader`".
  My grep required `cwf-markdown-reader <subcommand>` adjacency, so it saw only
  the table cells and none of the prose. An evidence artefact that undercounts
  its own corpus is worth as little as one that reports the wrong verdict.

  The right response was to close the gap rather than argue the exclusion:
  `frontmatter` is a real read-only subcommand of the same helper, with the same
  argument shape as its two permitted siblings, and it is named to bounded
  agents in both shipped documents. **`DEFAULT_RULES` therefore DID change** —
  one new permit, `mdr-frontmatter` — and `AgentScope.pm` is back on the
  hash-refresh list. This is the one change `d-` allowed the FR3 instruments to
  make, arrived at through the route `d-` described.

  Leaving it out was `a-`'s Risk 1 in miniature: a reviewer following the
  shipped instruction would be denied, and the denial would read as reviewer
  misbehaviour rather than as a missing permit.

  With that fixed, no mandated invocation is missing a permit.

- **Actual — the observe run: NOT RUN, and it cannot be run here.** Stated
  plainly rather than reported as a pass:
  - A subagent inherits the session's `$HOME`. A scratch `HOME` therefore does
    not reach the reviewers, so the isolated form the plan requires does not
    exist in this harness.
  - Arming the **real** `$HOME` at `activation: observe` is the one thing `d-`
    prohibits outright: create-once would consume the single write and leave the
    maintainer permanently unenforced.
  - The retrospective substitute was attempted and failed for a factual reason.
    A sweep script was written to replay every Bash command a bounded subagent
    had issued in this project through the plugin's real `verdict()` with a
    synthetic subagent payload. The corpus does not exist: all 22 stored
    transcripts under `~/.claude/projects/-home-matt-repo-coding-with-files/`
    carry `"isSidechain":false` on **every** record — **zero** sidechain entries
    — so subagent tool calls are not retained on disk in this build. The
    payload-capture sink is also empty (the knob is off). The script is at
    `<scratch>/task-256/observe-sweep.pl` and is reusable the moment a corpus
    exists.
  - **Consequence for AC3**: the "zero would-be-denials against an observed
    corpus" bar is **unmet — not failed, unattempted**. The instructed half is
    discharged in full above. `g-` owns whatever live evidence a fresh session
    can capture (`e-`'s TC-L1–L5, already marked NOT OBSERVED).

- **Rule on `git status` (DD7)**: stays **excluded**. No bounded reviewer is
  instructed to run it — the only `git status` in an agent-facing document is
  `checkpoint-commit.md:7`, which binds the **orchestrator**, and
  `plan-review.md:731`, which is a helper's own internal command. The
  two-corpora note is added to
  [The read-only command allowlist seed](../../.cwf/docs/conventions/shell-hygiene.md#the-read-only-command-allowlist-seed)
  either way, cross-referencing
  `.cwf/lib/CWF/ToolCheck/Plugin/AgentScope.pm:242-245`. It states the
  distinction the plan asked for: this corpus is a **convenience** boundary over
  an **unbounded** party, the permitted set is a **capability** boundary over a
  **bounded** one, and `git status` sits on one side and deliberately not the
  other.

### Step 9: Manifest and gates
- **Planned**: `prove -r t/` green; refresh `script-hashes.json` in this commit;
  `cwf-manage validate` clean; restore recorded modes.
- **Actual**: `prove -r t/` — **90 files, 1498 tests, all successful**.
  `cwf-manage validate` — **OK**. Both re-run after the review fixes below.
  Recorded files edited, with their `sha256` entries updated by hand in the same
  commit: `.cwf/docs/conventions/shell-hygiene.md`, `.cwf/lib/CWF/Common.pm`,
  `.cwf/lib/CWF/ToolCheck/Plugin/AgentScope.pm`,
  `.cwf/scripts/hooks/pretooluse-bash-tool-check`,
  `.cwf/scripts/hooks/pretooluse-payload-capture`,
  `.cwf/scripts/command-helpers/tool-check-seed`.
  `scripts/install.bash` and `.cwf/docs/tool-check-rules.md` are not recorded and
  are correctly absent. `.cwf/lib/CWF/ToolCheck.pm` ends the task
  **byte-identical to its pre-task state** — the predicate went to `CWF::Common`
  instead — so its manifest entry was restored rather than updated.
- **Deviations**: One permission drift, fixed on sight.
  `pretooluse-payload-capture` was at `0700` against a recorded `0500` — the
  harness's editing bump. `cwf-manage fix-security` **could not** repair it:
  it reported "repaired 0 file(s); 5 unfixable", because the same file also had
  a sha256 violation at that moment and the helper declines to touch a file
  whose content has drifted. Clamped by hand with `chmod 0500` before refreshing
  the manifest. Recorded here because it is a real gap in the fix-on-sight path:
  a file that is both edited and mode-drifted is exactly the ordinary state
  mid-task, and it is the case `fix-security` cannot serve.

## Blockers Encountered

None that stopped work. Two things were established as facts rather than worked
around, both recorded above:

1. **`DEFAULT_RULES` is compile-time inlined**, so it cannot be shimmed at
   runtime. TC-E1 shims `load` instead.
2. **No subagent-call corpus exists on disk in this build** (zero sidechain
   records across 22 transcripts, empty capture sink), so FR3's observed half
   has no input. Reported as unattempted, not as clean.

A third, worth naming because it is a lesson about this phase rather than about
the code: **twice, a fixture I changed in the same diff hid the defect that
change created** — `mkrepo`'s `chmod 0700` hid the `$HOME` gate rejecting the
real host, and `write_layer`'s `chmod 0600` hid the trusted-layer drop voiding
the disarm hatch. In both cases the fixture edit was made *because* the new code
refused the old fixture, which is precisely the moment to ask whether the code
or the fixture is wrong. A green suite proved nothing here; the reviewers did.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met — with the AC3 exception
      recorded in Step 8, which is an evidence gap, not descoped work
- [x] All requirements from b-requirements-plan.md addressed (if applicable)
- [x] All design guidance in c-design-plan.md followed (if applicable)
- [x] No planned work deferred without user approval
- [x] If work deferred: n/a — nothing deferred. FR9's release-note half is
      `h-`'s, as `b-` already assigns it.

**If deferral required**: Get user approval, document rationale, create follow-up task.

## Changeset Review

All five reviewers launched in one parallel MAP and all five returned
`findings`. Two were defects that would have shipped a feature that did not
work; the rest are recorded below with what was done about each.

### Security Review
**State**: findings
Report: `<scratch>/task-256/security-review-output-implementation-exec.out`

### Best-Practice Review
**State**: findings
Report: `<scratch>/task-256/best-practice-review-output-implementation-exec.out`

### Improvements Review
**State**: findings
Report: `<scratch>/task-256/improvements-review-output-implementation-exec.out`

### Robustness Review
**State**: findings
Report: `<scratch>/task-256/robustness-review-output-implementation-exec.out`

### Misalignment Review
**State**: findings
Report: `<scratch>/task-256/misalignment-review-output-implementation-exec.out`

**changeset-context**: present.

### Response — what changed

Every claim below was verified against the tree before it was acted on.

**Two defects. Both were mine, and both were hidden by fixtures I had changed in
the same diff.**

1. **The feature would not have engaged on most Linux hosts, including this
   one.** `resolve_home` used the full `owned_and_private` predicate on `$HOME`,
   which rejects *any* group or other bit. `HOME_MODE 0750` is the shipped
   default in `/etc/login.defs` and `/home/matt` is `0750` — verified directly.
   So the seeder exited `4`, `install.bash` logged one WARNING, the install
   reported success, and the host was never armed. Every upgrade would repeat
   it. The suite could not see it because Step 3 had set the fixture `$HOME` to
   `0700` and `TC-X1` then asserted `0750 → exit 4` **as correct behaviour**.
   Fixed: `$HOME` is now checked on the **write** bits only, which is what `b-`
   AC11 says ("not group/other-**writable**") and what the threat actually
   requires — planting the layer needs write, and the layer directory is `0700`
   by construction. The strict predicate stays on the components this helper
   creates and on the layer file. `TC-X1` is rebuilt around this: `0750` and
   `0755` now assert exit **0**, `0770` and `0707` assert **4**.

2. **My one unplanned hardening had its safety direction backwards, and I had
   written a comment asserting the opposite.** Applying `owned_and_private` to
   the trusted layers in `read_layer_file` looked like a narrowing. For
   `agent-scope` it is not: the user-global layer is the *only* layer, so
   dropping it leaves `@kept == 0` → `inert` → the lockout guard **abstains** →
   fail-**open**. One mode drift removes the bound entirely, silently — it never
   reaches `lint_emptied`, so `DROPPED_REASON` never fires. `AgentScope.pm:563-576`
   already states this principle for the checked-in clamp ("narrowing to empty
   is not narrowing, it is a full disarm") and refuses it; my path had no
   equivalent. It also silently voided the per-project disarm hatch this very
   task advertises, since a hand-created `settings.local.json` is `0644` under a
   default umask. **Reversed.** `TC-U10` now asserts the reversal, so a
   re-introduction has to argue with a test rather than with a comment. Doing it
   properly needs `load`/`verdict` to distinguish "refused for hygiene" from "no
   layer" and deny on the former — a contract change in `AgentScope.pm`,
   recorded in BACKLOG.

**Also fixed:**

3. **Exit `1` could abort an upgrade before the permission clamp** (security 2,
   robustness 2). `ensure_parent`'s symlink refusal carried the default `1` while
   its neighbour two lines down carried `4`, for the same component and the same
   class of condition — so a developer whose `~/.cwf` is symlinked into a
   dotfiles repo could not upgrade CwF at all, dying at `cwf-manage:549` with the
   tree laid down and `apply_exact_perms_or_die` never run. All `$HOME`-side I/O
   and symlink refusals reached under `verify_owner` now carry `EXIT_REFUSED`,
   and `link()`'s `EEXIST` — which means "already armed", the state the front
   door reports as `3` — now maps to `EXIT_ALREADY` instead of being fatal.
   Winning and losing that race no longer have opposite dispositions. A `TC-X1`
   row covers the symlinked `~/.cwf`.

4. **The notice and the `--check` clause contradicted the shipped escalation
   ladder** (misalignment 4). `tool-check-rules.md` says reach for `observe`
   before `off`, and names the project-local layer as the default remedy with the
   user-global one as "a deliberate choice rather than the default remedy for a
   refusal met in one repo". Both new surfaces offered only `off` and listed the
   host-wide scope **first** — walking the reader straight past both. Both now
   lead with `observe` and list project-local first. This is the item `c-`'s
   Validation reserved for owner judgement, and the reviewer was right that the
   first version got it wrong.

5. **The shipped operator doc still described the old world** (misalignment 3) —
   and `a-`, `b-` and `c-` all rest the "notice, not a gate" decision on it.
   `.cwf/docs/tool-check-rules.md` said a clean install has no layer file, told
   the operator to run the seeder by hand, said the helper "refuses to touch it
   again", and said "There is no drift detector for this yet". All four are now
   false and all four are corrected, plus the plugin table row and the
   `:338` inert claim. The refusal-to-arm population is stated there too.

6. **The predicate was hoisted into a module that declares it holds no I/O**
   (misalignment 1). `CWF::ToolCheck`'s header says "policy with **NO I/O** and
   NO git"; an `lstat` falsifies it. Moved to `CWF::Common`, beside
   `path_contained` and `scratch_dir`, which is where domain-neutral filesystem
   helpers live. Its tests moved with it to `t/common.t`. `CWF::ToolCheck` is
   consequently unchanged by this task.

7. **`$rc >> 8` in the new negative-path tests** (best-practice 3). It decodes a
   signalled death as `0`, so `TC-N3` — whose entire claim is "this does not
   wait for input" — would have **passed on a hang**. Replaced with an
   `exit_status` helper over `POSIX::WIFEXITED`/`WEXITSTATUS`, and `TC-X1`
   rebuilt to use a list-form `system` under a `local %ENV` so no path is
   interpolated into a shell string and an unset `HOME` is genuinely unset
   rather than empty (robustness 4 — the old row was labelled "HOME unset" but
   set `HOME=''`).

8. **The DD6 encoding fix had landed in one test file and not its sibling**
   (best-practice 4). `t/tool-check-seed.t`'s `write_json`/`read_json` still used
   a bare `encode`/`decode` against `:raw` handles. Both now use `->utf8`.

9. **Smaller**: the `frontmatter` permit (Step 8 above); a `log` line when the
   seeder is absent, since a silent skip defeats the point of this block
   (robustness 5); the orphaned `cmd_seed_agent_scope` doc comment moved back to
   the sub it documents (improvements 5); `return;` for `return undef`
   (best-practice 6); the new cross-doc reference rewritten in the link form the
   convention prescribes, and its bare basename made repo-relative
   (misalignment 5).

### Recorded, not fixed — with reasons

- **A write-deny on the layer path** (best-practice 1, a repeat from the
  requirements phase). This is not open: `c-` DD8 declined it on a re-derived
  reason — the main agent's write access to that file **is** the repair path
  the plugin's no-bypass posture depends on, so a deny would close the only
  route out of a bad permit. Re-raising it does not reopen it. The
  already-existing backlog entry "Add a minimum deny baseline to settings.json,
  then re-weigh the five reviewer Bash grants" is where that argument belongs.
- **`die_err` exits rather than throws** (best-practice 2). A real structural
  point — "recoverable is the caller's judgement" — and a refactor of every
  refusal path in the helper. Out of scope for a task that is arming a plugin.
- **Hoisting `read_layer`/`layer_paths` out of the hook** (improvements 1 and 2).
  Both are correct, and improvements 1 has the sharpest evidence in the diff: the
  mojibake DD6 fixed existed *because* the two copies disagreed about `->utf8`.
  Both are refactors of code this task only touches in passing.
- **`:utf8` vs `:encoding(UTF-8)`** (best-practice 5). The lax layer is the
  house pattern (`pretooluse-bash-tool-check:507`); changing it is a two-site
  decision, not a one-line fix here.
- **The exit contract written twice in prose** (improvements 3), the five
  duplicated test comments (improvements 4), `_differs` (improvements 4).
  Noted; not worth the churn against a green suite this late in the phase.

Two BACKLOG entries added: the trusted-layer re-check (finding 2's proper fix)
and `fix-security`'s inability to clamp a mode on a content-drifted file.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned
*To be captured during retrospective*
