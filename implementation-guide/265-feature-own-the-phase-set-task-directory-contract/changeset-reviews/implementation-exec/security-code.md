I have read the full 6,303-line changeset and verified the load-bearing claims against the tree.

## What I checked

**(a) Bash injection / unsafe command construction.** No new `system($string)`, backticks, or `qx{}` anywhere in the diff. `cwf-checkpoint-commit` keeps list-form `system('git', 'commit', '-m', $msg)` while now interpolating a stem-derived `$phase_name` into `$msg` — that is a commit message, not a shell word, and no shell parses it. The new test helper in `t/versionrouter.t` uses the list form of the pipe-open (`open($p, '-|', $WM, 'status', @args, ...)`). Clean.

**(b) git/porcelain consumption.** No new git output parsing. The `security-review-changeset` changes are pure set arithmetic over an already-resolved layout.

**(c) Prompt injection via untrusted strings.** This is where the diff spends most of its security budget, and mostly well. I verified in source that the two new `CWF::TaskLayout` carps are fixed literals with all filesystem-derived data confined to the dedup key; that `WorkflowFiles.pm`'s new C4 carp interpolates `$type` only after the `/\A[a-z]+\z/` croak 45 lines earlier (ordering confirmed); and that `V20::phase_set` re-clamps `$task_type` to the same charset before showing it, falling back to a literal otherwise. The off-set classifier cannot carry a control byte to a sink at all: `phase_stem_of`'s `/\A[a-j]-([a-z-]+)(?:\.md)?\z/` and `clamp_name`'s `/\A[A-Za-z0-9._-]+\z/` both anchor with `\z`, not `\Z`, so there is no trailing-newline bypass. Finding 1 below is the exception, and it is a significant one.

**(d) Environment variables.** None added or consumed.

**Fail-open closures.** The three symlink fixes are correct and correctly reasoned. `_get_all_statuses` taking `compare()`'s `present` genuinely closes a status-injection path (`status_get` follows symlinks). The `-e` → `lstat` change in `SubtaskGate`'s legacy carve-out is right for the stated reason — `-e` stats *through* the link, so a dangling `b-` was invisible to it — and TC-27b pins the primitive rather than the outcome, which is necessary because the blocked/not-blocked answer is identical either way.

**Changeset-construction integrity.** I checked the `security-review-changeset` migration for window narrowing, since a regression there is self-concealing. `index_of` normalises with `phase_stem_of($stem) // $stem`; `'implementation-exec'` does not match the stem regex (`i` is in `[a-j]` but the next byte is `m`, not `-`), so it falls through unchanged, and all five migrated sites resolve identically to their old literal greps. The floor that makes the `--wf-step` file unexcludable is preserved. No narrowing.

**Digest provenance.** `sha256sum` rather than `Digest::SHA` maintains implementation diversity at the verifier/producer boundary, the uniqueness precondition is asserted before substitution, and `validate: OK` is the post-condition after each of the three refreshes. The refusal to build a helper for it is the right call.

The v2.0 residual (`{"progress": }` on an explicitly-named v2.0 task with an unsupported type) is an owner decision, recorded in four places, and characterised by a test whose polarity is now correct. Not a finding.

## Findings

**1. `context-inheritance-v2.1` emits a model-read JSON document by unescaped interpolation of untrusted strings — FR4(c), and it is the same sink Pass 2's symlink fix was written to protect.**

The emitter at `/home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/context-inheritance-v2.1:282-315` hand-builds JSON with `print "..\"title\": \"$sect->{title}\",\n"` and siblings. `$sect->{title}` comes from `extract_headers` (`:102-105`), which captures `/^(#{1,6})\s+(.+)$/` and applies only a trailing-whitespace trim — the heading text is otherwise verbatim. A wf-file heading of the form

```
## Done", "injected": "arbitrary
```

lands as `"title": "Done", "injected": "arbitrary",` — arbitrary key injection into the structural map an LLM consumes. A bare `"` alone makes the document unparseable. `$parent->{name}` (`:287`, `:338`) and `$file->{path}` (`:300`) carry the task-directory basename, whose slug half this task's own comments repeatedly describe as "an unfiltered slug" when arguing it out of a *stderr* line — while it goes verbatim into the JSON on the next line.

Pass 2 closed the symlink route into this sink and stated the reason precisely: "`extract_headers()` copies the target's heading lines VERBATIM into the structural map handed to a model." That is right, and the fix is right, but it narrows the attacker's choice of *file* without touching the emit. Headings of legitimately in-set files reach the same sink by the same route.

The diff also **adds** a line to this emitter — `:291`, `print ".. \"reason\": \"$parent->{reason}\",\n"` — which is safe only because `reason` is one of two hardcoded literals. Adding a line in that shape to that emitter is what makes this in-window rather than merely pre-existing, and it is exactly the argument the task already accepted for Pass 2 site 2 (`security-review-changeset:1110`, "predates Task 265; folded in at the owner's instruction because a presence rule that holds at four of five consumers is not a rule").

Remedy: emit through `JSON::PP` (core, already used in `t/versionrouter.t`), or minimally escape `\` `"` and control bytes in every interpolated string field. The `--format=json` path is the one an agent parses.

**2. `clamp_name` is display-safety only, and its comment invites wider reuse than it can bear — (e).**

`/home/matt/repo/coding-with-files/.cwf/lib/CWF/TaskLayout.pm:75-81` accepts `[A-Za-z0-9._-]+`, which admits `.`, `..`, and names beginning with `-`. Safe at both call sites, because `.cwf/lib/CWF/Validate/Workflow.pm:101,107` only interpolate the result into `log_msg` text — never a path component, never an argv element. But the function is in `@EXPORT_OK`, and the comment above it argues *for* export on the grounds that "the owner that produces the names ships the clamp that makes them safe to print." A future consumer reading that as "the clamp that makes them safe" and using it to validate a path component gets `..` through; using it to build an argv gets `-rf` through.

Safe here because the only two call sites are message interpolation; audit future uses where the result becomes a path component or a command argument. One line in the comment — that this is a printability clamp and not a path or argv validator — closes it.

**3. The `-f` exception at `resolve()` is justified by a premise that is factually false.**

`TaskLayout.pm:169-176` carries the sole written authority for an exception to the module's otherwise absolute "PRESENCE IS lstat, NEVER `-f`" rule. Its argument is that a planted symlink "can only make a v2.0 directory read as v2.1, which selects the LARGER expected set … It widens and then refuses."

The two sets are not nested — they are **fully disjoint**. v2.0 is `a-plan.md, b-requirements.md, c-design.md, …` (`WorkflowFiles/V20.pm:54-90`); v2.1 is `a-task-plan.md, b-requirements-plan.md, c-design-plan.md, …` (the `.cwf/templates/<type>/` symlinks). Not one name is shared. A flip does not widen a superset; it swaps to a different vocabulary in which every real file is invisible.

I traced both directions and the *conclusion* survives: flipping v2.0→v2.1 makes every expected name absent, so `SubtaskGate` blocks (fail-closed) and `state_done` under-reports `0`; flipping v2.1→v2.0 (a dangling symlink or directory wearing `f-implementation-exec.md`) does the same. Nothing opens. So this is a documentation defect, not a live hole — but it is the documentation of a security exception, and it is the text a future maintainer will check before deciding how far the exception reaches. A reader who verifies the premise finds it false and has no way to tell whether the exception is still sound.

Remedy: restate the reason as what is actually true — the two name sets are disjoint, so a flip in either direction makes every expected file report absent, and every consumer's failure direction on "all absent" is closed.

**4. The presence rule stops at the task-directory boundary — (e).**

`compare()` tests the directory itself with `-d $task_dir` (`TaskLayout.pm:677`), which follows symlinks, and the enumeration that feeds it has no `lstat` guard either: `CWF::TaskPath::find_children` (`:606`) is a bare `glob` with no link check. A committed symlink named `1.1-chore-child` pointing outside the task tree is `opendir`'d there, and its entries are `lstat`'d at the target.

Narrow in practice: the target must contain files with the exact phase names, and creating the entry requires commit access. But it is the same fail-open class the task just closed one level down, and the module states its rule absolutely, so the boundary is worth stating rather than leaving to be rediscovered. Safe here because the target must hold exactly-named phase files and a committer could write real ones anyway; audit if task-directory paths ever become attacker-supplied rather than enumerated.

**5. `PerlConventions` row 2 is spelling-dependent where row 1 is not, and `%PHASE_SET_OWNER` is doing double duty.**

Row 2's pattern (`PerlConventions.pm:158`) is `qr/\bCWF::WorkflowFiles::V2[01]::(?:phase_set|get_workflow_files)\s*\(/` — fully-qualified only. Row 1's is `qr/\bget_workflow_files\s*\(/`, which catches an imported call too. Today the gap is unreachable: `V20.pm` has no `Exporter` at all and `V21.pm`'s `@EXPORT_OK` is `get_workflow_files supported_types`. But adding `phase_set` to that list silently retires row 2, and nothing ties the two edits together — which is the "an exemption that protects nothing is a claim about the code that stops being true quietly" failure mode this file's own comment warns about, arriving from the other side.

Separately, `%PHASE_SET_OWNER` is the exempt set for both row 2 and row 3, so `.cwf/lib/CWF/TaskPath.pm` — which needs only the row-3 sniff exemption, being the canonical sniff's home — is also exempt from the direct-backend-call rule, for which it has no claim. A future backend call added there is permitted with no signal. Two hashes, or a per-row exempt list, costs little.

```cwf-review
state: findings
summary: context-inheritance-v2.1 builds its model-read JSON by unescaped interpolation, so a wf-file heading can inject arbitrary keys into a parent's structural map — the same sink Pass 2's symlink fix was written to protect
```