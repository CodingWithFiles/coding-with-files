# Hash Updates

## Index Entry
- **Summary**: Refresh a file's `script-hashes.json` entry in the same task and commit as the edit itself; surface integrity violations, never smooth them.
- **Applies-to**: .cwf/**, .claude/**
- **Applies-when**: a change modifies any file recorded in `.cwf/security/script-hashes.json`, or changes a file's permissions.

## Convention

Hash refreshes happen in the same task — and the same commit — as the underlying file modification. A refresh deferred to a later task, to retrospective, or to a "release-boundary cleanup" is a process error, not a tidy-up.

## Why

Each `sha256` entry in `.cwf/security/script-hashes.json` signs the file at the moment a maintainer last reviewed it. A deferred refresh by an unrelated task means the signature was never matched to its intent — recomputing later silently absorbs whatever shape the file has now, including changes nobody re-reviewed. The friction from `cwf-manage validate` IS the integrity check working; smoothing it is the failure mode.

## How (mechanical, in order)

1. Make the source edit.
2. `sha256sum <path>` to compute the new digest.
3. Edit the matching `sha256` entry in `.cwf/security/script-hashes.json` in the same commit.
4. `cwf-manage validate` to confirm clean.

## Recorded permissions are a ceiling

A manifest entry's `permissions` value is an **upper bound**, not an exact target. `cwf-manage validate` flags a file only when it is *more* permissive than recorded (carries a bit outside the recorded mask, including setuid/setgid/sticky); a file *less* permissive than recorded is always allowed. `cwf-manage fix-security` repairs by **clamping** — it clears the excess bits (`actual & recorded`) and never raises a bit.

**Every recorded mode carries owner bits only** (`(recorded & 077) == 0` — the parentheses
are not decoration: in Perl `==` binds tighter than `&`, so the unbracketed form is the
precedence trap that collapses to a constant, which is exactly the class of bug this rule
exists alongside). That is what makes the recorded value *reachable*: git preserves only the execute bit, so a checkout lands a file at `0666 & ~umask` (or `0777 & ~umask`), and clamping that gives back the recorded mode exactly — under **any** umask — precisely when the recorded mode has no group or other bits. A recorded `0444` breaks this: under `umask 0077` the checkout gives `0600`, the clamp gives `0400`, and the file sits permanently below a value it can never reach. The rule is therefore not a style preference but the condition under which "clamp then validate" converges.

A file sitting *below* its recorded mode is reported by `cwf-manage validate` as restrictive drift — named, but deliberately outside the exit code, because a ceiling means less-permissive is allowed. Reporting it is only quiet enough to be useful because of the owner-only rule above.

When a hash refresh also records or changes a `permissions` value, that value MUST carry owner bits only, and MUST NOT carry setuid/setgid/sticky. For an **executable** entry the group/other prohibition was always absolute; for a **data** entry it now is too — a recorded `0444` is not "a data file that legitimately keeps group/other read", it is an unreachable ceiling. Lib `.pm` modules carry no `permissions` key and are excluded from the check.

## Fix permission drift on sight

When `cwf-manage validate` (or the checkpoint helper that runs it) reports a **permission** violation — a file more permissive than its recorded ceiling — repair it immediately by running:

    cwf-manage fix-security

Do not defer it as "out of scope", "not part of this task", or "a separate backlog item". Permission drift is a security-relevant exposure (an excess group/other write or execute bit, or a setuid/setgid/sticky bit); leaving it set because the surrounding task is about something else is the failure mode this rule exists to stop. The repair is one clamp command and belongs to whoever observes the drift.

**The boundary — what is and is not fix-on-sight.** Permission clamping is the **only** integrity violation an agent repairs on sight, because clamping can only *clear* excess bits (`actual & recorded`), never raise them or alter content — see "Recorded permissions are a ceiling" above. A **sha256/content** violation is the opposite: it signals the file's bytes no longer match what was last reviewed. It is NOT auto-repairable — surface it, never smooth it (see "What NOT to build" below). Never recompute a hash to clear a `validate` warning.

**Persistence — this is a working-tree action, not a commit.** Git records only `100755`/`100644`, so the `0500`-vs-`0700` distinction is invisible to it. Clamping the perms leaves `git status` clean and produces no committable diff; the fix persists in the working tree, not in a commit. Do not promise a git-persisted fix where none exists (see "Recorded permissions are a ceiling" for the mode model).

**The rationalisation to refuse.** Task 182 deferred a `cwf-claude-settings-merge` permission clamp "as a separate backlog item"; Task 174 deferred a clamp likewise. Both left a recorded-ceiling exposure standing across task boundaries for no benefit — the clamp would have cost one command. When you catch yourself reaching for "I'll let permissions drift, it isn't part of this task", that is the exact reflex to override: run `cwf-manage fix-security` now.

## Plan-time disclosure

Any implementation plan whose Files-to-Modify list includes a hashed path MUST list `.cwf/security/script-hashes.json` as a Supporting Change. The check is one grep against `.cwf/security/script-hashes.json` — perform it during d-plan, not at f-exec when validate fires.

## Pre-refresh verification

When refreshing a hash, first verify with

    git log --oneline <last-hash-set-commit>..HEAD -- <path>

that the intervening commits are the known, intended modifications — **per file**, not assumed-shared baselines. Tasks that touched a hashed path without refreshing its entry create per-file drift; a baseline that "looks shared" across two paths can in fact be two different commits. Use `--` to separate revision range from path. If scripting the verification, use `-z` per `docs/conventions/git-path-output.md`.

## Carve-out (narrow, invariant-guarded)

A task whose explicit deliverable IS a hash-table change (fixing prior drift) doesn't need to "match" an unrelated source edit. The carve-out is only safe when ALL of the following hold:

1. The dedicated task names every drifted entry it intends to refresh in its plan.
2. The dedicated task verifies per-file pre-refresh via `git log <last-hash-set-commit>..HEAD -- <path>` and documents the result.
3. The dedicated task contains no other source edits to the drifted files.
4. The originating commit(s) of the drift are explicitly named in the task.

Without all four, the carve-out does not apply. "Dedicated hash-fix task" is not a self-applied label.

## What NOT to build (principle, not enumeration)

Any tool, flag, or mode whose effect is to silence `cwf-manage validate` output without first surfacing it to a human is forbidden. Concrete anti-patterns this covers: a `recompute-hashes` helper; an auto-update hook; a `validate --fix` mode; a `validate --ignore=<path>` flag; a `validate --baseline=HEAD` flag. New surface that smooths a tampering signal into a no-op falls under the same prohibition even when not enumerated here.

`cwf-manage update-phase-baseline` (Tasks 287, 307) is not one of these. What it covers is fixed in code (`CWF::PhaseBaseline`'s kind list): never-blocking report lines — off-set files, the `no-templates` and `root-commit` history lines, applied phase-set approvals (each keyed on its approved set and type, so a re-approval prints again), unrecorded phase sets, unusable type headers, unmigrated phase files, retired and renamed CONFIG keys, unresolved citation targets and unscanned files. Never a violation, a security line, either store's integrity line, a line saying a check did not run, or a file or citation outside the repository. An approvals-*store* line is integrity and is never baselinable; an applied approval is a reported line and is. A person runs it in a terminal and sees every entry it writes; it refuses when any source ran only partly. The file applies only once committed, every change to it (and to the approvals file) is always in the changeset review, so every waiver is in a reviewable diff. Waived warnings stay visible: a plain `validate` run prints one summary count, `--verbose-baseline` lists each, and `--verbose` prints them in full. See the glossary's [phase baseline](../glossary.md#phase-baseline).

## Historical example

Task 147 (commit `246e6c4`) added two `CWF::Backlog` public helpers, one private helper, and 4 lines in `cmd_retire`, but did not refresh the two hash entries. Task 148 discovered the drift mid-flow but, correctly, did not absorb it — the side-quest fix was rebased out before squash and the drift left visible to `cwf-manage validate` as the explicit signal. Task 149 refreshes the hashes properly, with this convention doc as its co-deliverable.

Tasks 139 (`d3d7b86`) and 140 (`f833bbf`) are the positive control: both touched `backlog-manager` and refreshed its `sha256` entry in the same commit. The convention is achievable; Task 147 is the outlier.
