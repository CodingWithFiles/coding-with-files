# Ship cwf-markdown-reader as a CwF helper script - Maintenance
**Task**: 247 (feature)

## Task Reference
- **Task ID**: internal-247
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/247-ship-cwf-markdown-reader-as-a-cwf-helper-script
- **Template Version**: 2.2

## Goal
Record what this task leaves behind that someone must keep true, and — equally — what
looks like an ongoing obligation but deliberately is not.

## What is *not* a maintenance obligation

Worth stating first, because it is the largest thing a reader will assume.

**There is no upstream sync.** `.cwf/docs/reference/cwf-markdown-reader.md` §"Fork, not
mirror" settles this: the helper is a fork, no resync process exists, and *a change to
the origin is not a reason to change this file*. The recorded pristine sha256 is
archaeology, not a drift alarm — nobody should be diffing against it on a schedule and
nobody should file a task when it stops matching. Vendoring normally creates a standing
sync burden; this one was designed not to, and that design only holds if the next
maintainer does not helpfully reintroduce it.

**No telemetry, alerting, on-call, SLA, scaling or capacity work exists** for a ~600-line
Perl script invoked synchronously by agents. The template's uptime/latency/KPI scaffolding
has no referent here and has been removed rather than filled with plausible-looking
numbers.

## Standing obligations

### 1. Edits require a same-commit hash refresh
The helper and its reference doc are both in `.cwf/security/script-hashes.json`. Any
source change must refresh the matching `sha256` **in the same commit**
(`.cwf/docs/conventions/hash-updates.md`); deferring it defeats the integrity check.
Two task-specific traps, both hit during this task:

- **Restore mode to the recorded `0500`, not a bumped `0700`.** Recorded permissions
  are an upper bound to `validate` as of Task 170, so leaving a script at `0700` after
  editing it now *fails* validate.
- **A stale digest or over-permissive mode fails `validate` inside every cloned install**,
  which surfaces as four unrelated test files dying with `Failed to clone file:///…`.
  This looked environmental twice during phase g and was not. If clone-based tests fail
  en masse, check the helper's mode and digest before suspecting the sandbox.

### 2. The fence rule is triplicated — and one copy must stay divergent
Three copies of "which lines are inside a fence" now exist. The full table is in the
reference doc; the maintenance-relevant part is that they are **not** all headed for
convergence:

- `cwf-markdown-reader` — canonical.
- `CWF::MarkdownParser.pm` — known-wrong, converges via the filed backlog bugfix, which
  names this helper's `parse_headings` as the port source.
- `security-review-classify` — **a deliberate carve-out that must stay independent.**

The hazard is specific and predictable: a future maintainer doing exactly the right
thing by instinct — "three copies of one rule, let's unify them" — would silently
destroy the independence of the verifier that classifies subagent output. A verifier
sharing an implementation with the thing it verifies stops being independent evidence.
If a convergence task is ever raised, it covers two copies, never three.

### 3. Seven instruction sites now steer agents at this helper
`cwf-agent-shared-rules.md`, `subagent-tool-selection.md`, `plan-review.md`,
`security-review.md`, `cwf-plan-reviewer-improvements.md`, and both exec SKILLs tell
agents to reach for it. Consequences to hold onto:

- **A break degrades rather than fails.** Every one of those sites documents `Read`/`Grep`
  as the fallback, and for an agent without Bash that path is primary and correct, not a
  degraded mode. So a helper defect will not announce itself loudly — it will quietly
  make report-reading worse.
- **The exit-code contract is load-bearing across all seven.** The POD states it: exit 1
  means the input was read correctly and had no match; every way of *failing to read* is
  2 or higher; so 1 — and only 1 — is a trustworthy absence. Any future change that lets
  a read failure exit 1 breaks all seven callers at once, silently. This is the invariant
  to protect above any other property of the file.

### 4. Carry the deferred verifications
Neither could be executed from the authoring session; both need a human in the right
context, and both will evaporate if not carried:

- **TC-39** — confirm in a *fresh* session that an agent reaches for the helper by its
  new path. Agent definitions and skills are session-cached, so the authoring session
  structurally cannot test this.
- **TC-34 write path** — re-run `cwf-claude-settings-merge` for real in a session without
  the `.claude/settings.json` bind mount. Verified `--dry-run` only.

## Common Issues and Runbook

| Symptom | Diagnosis | Resolution |
|---|---|---|
| Permission prompt on first use in a user's install | Manual-copy install path (`INSTALL.md` §"Copy the CWF files directly") lays down files without running `cwf-claude-settings-merge`, so the derived `Bash(...:*)` allowlist entry is absent | Run `cwf-claude-settings-merge`, or `cwf-manage update`. **Not** a defect in this task — pre-existing for every helper CwF has added |
| `cwf-manage validate` reports a `sha256` mismatch on this helper | The file was edited without the same-commit digest refresh — or it was tampered with | **Surface it. Never smooth it.** Do not propose `recompute-hashes` or any tooling that turns a tampering signal into a no-op. Establish which of the two it is first |
| `validate` reports a permission violation | Mode is above the recorded `0500` ceiling | Fix on sight: `cwf-manage fix-security`. Note it clamps (`actual & recorded`) and cannot *raise* a bit — a too-restrictive mode must be restored by hand |
| Four clone-based test files fail with `Failed to clone file:///…` | Almost certainly this helper's mode or digest, failing `validate` inside each cloned install | See §1. Check mode and digest before suspecting the environment |
| A caller reports "found nothing" on input it should have matched | The failure-disguised-as-absence class. Check whether the input was malformed (bad UTF-8, unreadable file) | Treat as a defect in the helper, not a usage error. Exit 1 on unreadable input is precisely what this task exists to prevent |
| A new `use strict`/`use warnings` violation appears at `validate` | The preamble rule added here scans `.cwf/scripts` and `.cwf/lib/CWF` only (`PerlConventions.pm:52`) — so this is a *user-authored* script under `.cwf/scripts` | Add the two pragmas. Grandfathering exists (`@GRANDFATHERED`) but is deliberately a source edit, visible in review |

## Periodic Maintenance

- **Dead-code audit** (`.cwf/docs/dead-code-audit.md`) — normal cadence. One named
  candidate: `--title-pcre` is the file's only `eval`, and the fork-not-mirror position
  has already retired the compatibility argument for keeping it. Its removal is an open
  owner decision carried out of rollout, not a maintenance action to take unilaterally.
  Meanwhile it is bounded by a rule in the reference doc: **no agent-facing instruction
  may build the pattern from `{arguments}`, task text, or file content.** That rule is
  the mitigation; if it is ever relaxed, the option must go.
- **No dependency updates.** Core Perl modules only, by constraint — there is no
  dependency surface to patch.

## Success Criteria
- [x] The non-obligation (no upstream sync) recorded as loudly as the obligations
- [x] Integrity-refresh discipline recorded with the two traps this task actually hit
- [x] The one fence copy that must *not* converge named explicitly
- [x] Exit-code contract identified as the cross-caller invariant
- [x] Deferred verifications carried rather than dropped
- [ ] TC-39 executed in a fresh session
- [ ] TC-34 write path executed outside the bind mount

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None. The two unchecked criteria are carried follow-ups, not blockers.

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

The template asked for monitoring, alerting, scaling and SLAs. None of it has a referent
for a script invoked synchronously by agents, so the substance of this phase turned out
to be the opposite exercise: identifying which apparent obligations are real and which
are template gravity.

The most valuable output is the negative one. "Vendored code needs a sync process" is
true often enough to be a reflex, and the design deliberately spent the fork-not-mirror
decision to avoid it. That decision lives in the reference doc; without it restated here
as an explicit non-obligation, the reflex would eventually reinstate the burden the
design paid to remove.

The second is the carve-out warning. Of the three fence-rule copies, two converge and
one must not — and the one that must not is indistinguishable from the others to anyone
who has not read why it exists. That is a defect waiting to be introduced by good
instincts, which is the kind hardest to catch in review.

## Lessons Learned

- **Record non-obligations, not just obligations.** A maintenance doc that lists only
  what must be done leaves every plausible-sounding un-listed chore available to be
  invented later. "There is no upstream sync, and a change to the origin is not a reason
  to change this file" is the highest-value sentence in this file.
- **Deliberate duplication needs a warning at the point where someone would remove it.**
  The reference doc explains why `security-review-classify`'s copy is a carve-out; that
  is the right place for the reasoning, but the person who will delete it is reading a
  maintenance list, not an architecture note.
- **Name the invariant, not just the behaviour.** Seven caller sites depend on the exit
  ladder, and none of them would break loudly. Writing down *which single property* must
  never change is worth more than re-describing what the tool does.
