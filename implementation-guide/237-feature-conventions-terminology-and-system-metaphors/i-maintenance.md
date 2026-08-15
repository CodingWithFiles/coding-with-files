# Conventions, terminology and system metaphors - Maintenance
**Task**: 237 (feature)

## Task Reference
- **Task ID**: internal-237
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/237-conventions-terminology-and-system-metaphors
- **Template Version**: 2.1

## Goal
Define what keeps the alignment set true over time. The design point of this feature is
that the *set* needs no maintenance — it is derived at review time from the docs
themselves, so there is no list to keep in step. What does need maintenance is the
**index entry on each doc**, and that is where every failure mode below originates.

## Monitoring Requirements

There is no running service, so the template's uptime/latency/resource axes do not apply.
The observable surfaces are the resolver's header line and the reviewer's output.

### The header line is the health check
Every run emits:

```
sources: N  entries: N  dropped: N  skipped: N  defects: N  filtered: N
```

with the invariant `sources == entries + dropped + skipped + filtered`. Read it before
trusting the body — the reviewers are instructed to, and so should a maintainer.

| Field | Healthy | What a non-zero value means |
|---|---|---|
| `dropped` | `0` | A source glob matched a path that will not open — deleted, unreadable, dangling symlink, or outside the repo. Something is broken, not merely unindexed. |
| `skipped` | `0` in this repo | A markdown file exists in a doc directory with **no `## Index Entry` block**. It is invisible to every reviewer. This is the quiet one. |
| `defects` | `0` | A field breached the 200-char cap, or `alignment.project-docs-path` was unusable. The value was truncated or defaulted; the run continued. |
| `filtered` | varies | Normal. The glob pre-filter withheld entries whose `Applies-to` did not intersect the changeset. Not a fault. |

### The behavioural signal
The thing this task changed is reviewer behaviour, and the metric that matters is the
false-positive bound TC-16 tests: **findings raised against entries whose `applies-when`
the changeset never meets.** A single one is worth re-reading the consumption rule over.
A pattern of them means the rule is not holding in practice and the entry set — not the
reviewer — needs revisiting.

The complementary failure is silent and has no signal at all: a convention that *should*
have fired and did not. Nothing here detects it. It surfaces only when someone notices a
merged change that breaks a rule, which is why `skipped: 0` is worth watching — a
`skipped` doc is the mechanised version of exactly that failure.

## Maintenance Tasks

### On adding a convention, abstraction or system metaphor
Add the `## Index Entry` block **in the same change**. Without it the file is real, is
readable, is in the right directory — and is `skipped`, so no reviewer will ever see it.
Format and required fields: `.cwf/docs/skills/alignment-review.md#index-entry`.

Keep each field under 200 characters. If the rationale for a glob does not fit, it belongs
in the file body, not the field — that is what the cap taught during implementation, when
it caught its own author writing rationale into `Applies-when` and reported `defects: 8`.

### On editing a shipped convention under `.cwf/docs/`
These are now hash-recorded (see `h-rollout.md`). Refresh `.cwf/security/script-hashes.json`
in the same changeset, per `.cwf/docs/conventions/hash-updates.md`. A stale hash produces a
sha256 violation — surface it, never smooth it.

For a *project's own* rule, do not edit the shipped copy at all: record it under
`<alignment.project-docs-path>/conventions/` where it resolves as `provenance: project`.

### No periodic schedule
Deliberately none. A doc system with a monthly review cadence accumulates a review nobody
does. The triggers above are change-driven, which is when the information is actually in
someone's head. The existing dead-code audit (`.cwf/docs/dead-code-audit.md`) already
covers the periodic sweep this template's schedule section is really asking for.

### Ceilings to be aware of
`ENTRY_CEILING` is 200 entries and `GLOB_COUNT_CAP` is 20 globs per entry. Neither is close
to being hit (17 entries today). They are runaway bounds, not budgets — if either is ever
reached the right response is to ask why, not to raise the constant.

## Incident Response

### Common issues

**The reviewer reports findings against irrelevant conventions.**
Diagnosis: read the `.out` header, then the entries it names. Almost always an
`Applies-when` that says "always" where it has a real trigger — a limitation
`alignment-review.md` names explicitly and that no mechanism here can detect.
Resolution: tighten the `Applies-when` on that entry, or give it an `Applies-to` glob.

**A convention exists but the reviewer never cites it.**
Diagnosis: check `skipped` in the header. If non-zero, the file has no `## Index Entry`.
If `skipped: 0`, check whether the entry's `Applies-to` glob excluded it — remember git
`:(glob)` pathspecs are cwd-relative, so a root-relative pattern needs `:(top,glob)`.
Resolution: add the index block, or fix the glob. When unsure, omit `Applies-to`
entirely — an entry with no glob always reaches the reviewer, which is the safe direction.

**`alignment-resolve` exits 1 and the misalignment agent is skipped.**
Diagnosis: the two causes are an unresolvable git root and an unresolvable task
identifier; both print a specific message on stderr (TC-18 drives both for real).
Resolution: run the helper from the repo root with a real task number. Note the exec
skill records `error` and skips the agent rather than proceeding — a broken resolver
suppresses the review, it does not fabricate a clean one. That is the intended failure
direction, but it does mean a persistently-failing resolver silently costs coverage.

**`cwf-manage validate` reports a sha256 violation on a convention doc after upgrade.**
This is expected once, per `h-rollout.md`, for anyone who had locally edited one of the
seven newly-recorded files. It is a true report about their tree. Move the local variant
to the project location and restore the shipped copy. Do not add tooling that makes the
report go away.

### Known open issues, not caused by this task
Both were observed while running the behavioural layer and are recorded in `g`:

- **The PostToolUse interceptor does not redact reviewer results** despite being
  registered in `settings.json` and present on disk. It survived a session restart, so
  the session-cache explanation offered during Pass 1 was wrong; the cause is unknown.
  Impact here is nil — the verdict is read from the reviewer's own `cwf-review` block
  either way — but the interceptor is not doing its job.
- **Concurrent same-reviewer runs share one output path.** The hook writes a fixed
  `<reviewer>-review-output-<phase>.out`, so parallel runs of the same reviewer at one
  phase overwrite each other's report. Latent while redaction is inoperative; it becomes
  a real defect the moment the first issue is fixed.

Neither is in scope for Task 237. Both want a bugfix task; the second is the more
dangerous of the pair because fixing the first activates it.

### Escalation
Single-maintainer project — no tiers. The escalation that matters is the one written into
the reviewers: when the set is degraded, say so in a degradation notice rather than
reviewing as if it were complete (verified by TC-17).

## Follow-up Work
- **Backlogged in this task**: repoint `task-workflow.d/delete` at
  `CWF::Common::path_contained` (chore, Low). Surfaced by the improvements review;
  deliberately not done here to keep the task scoped.
- **Deferred by prior agreement**: the Task 236 token-efficiency items, which were held
  until this task landed so they can build on the new docs.
- **Suggested**: a bugfix task for the two interceptor issues above.

## Success Criteria
- [x] The health signal is defined and interpretable — header fields, with what a
      non-zero value in each actually means
- [x] The one recurring maintenance obligation is named (index entry on every new doc)
      and its silent failure mode explained
- [x] Common issues documented with diagnosis and resolution, including the two failure
      directions the design deliberately chose
- [x] Known open issues recorded, with the ordering hazard between them called out
- [x] Follow-up work either backlogged or named
- [x] No periodic schedule invented for its own sake — justified rather than left blank

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective 237
**Blockers**: None

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Maintenance for this feature reduces to one habit: every new doc in the three classes gets
an `## Index Entry` in the same change. Everything else is derived. The header line makes
adherence checkable in a single glance, and `skipped` is the field that catches the lapse.

## Lessons Learned
- A derived set moves the maintenance burden rather than removing it. There is no list to
  update, but there is now a per-file obligation, and its failure is silent — the doc
  looks fine and is simply never consulted. Making that visible as a counted `skipped`
  disposition, rather than letting an unindexed file become an entry full of `unstated`
  fields, was the single most valuable fix the exec-phase reviews produced.
- Fixing a dormant bug can activate a latent one. The interceptor's redaction failure is
  currently masking a path-collision bug; whoever fixes the first must fix the second in
  the same change or they will ship a regression that looks like it came from nowhere.
