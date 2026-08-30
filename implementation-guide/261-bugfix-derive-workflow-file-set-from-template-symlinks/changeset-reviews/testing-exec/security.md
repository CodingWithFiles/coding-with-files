## What I reviewed

The `testing-exec` changeset spans `b0cee43d3d14..worktree` (32 files). Its production surface is the Task 261 derivation — `CWF::WorkflowFiles::{phase_entry_name,template_phase_entries}`, the rewritten `V21.pm` wrapper, the new `entry-name` violation category and `_escape` in `CWF::Validate::Templates`, the `Core::discover_templates` deletion — plus this phase's own additions: `t/lib/CWFTest/Fixtures.pm::create_templates_tree`, `t/workflowfiles-v21.t` subtests 10–16, `t/validate-templates.t` TC-12, the Assertion 3b retirement in `t/task-type-inference-rubric.t`, and `g-testing-exec.md`. I read the diff, then verified the load-bearing claims against the shipped files rather than the patch, and ran the validator against a hostile tree.

**(a) Bash injection / unsafe command construction.** No `system`, `qx`, backticks or shell string is constructed anywhere in the changeset. The `fix` strings in `Validate::Templates` are display text, not executed — but they are copy-pasteable, and two of them (`.pm:73`, `.pm:90`) still build `ln -sfn ../pool/$name .cwf/templates/$type/$name` unquoted. That is safe now, and safe for a reason worth naming (see the pattern note below). The new test fixture writes adversarial names — `a-x'; touch pwned;.md.template` and a newline-bearing one — through `open`, `symlink` and `make_path` only, so the metacharacters never meet a parser.

**(b) Git/user output without `-z`.** No git consumption is added by this phase. `readdir` is the only external input to the production path and it is filtered through the anchored `\A([a-j]-[a-z-]+)\.md\.template\z` allowlist before any name is returned. `readlink` output is the other external input, and that is finding 1.

**(d) Environment variables.** None introduced or consumed.

**(c)/(e) Input flow.** `$type` reaching a path component is croak-validated (`\A[a-z]+\z`) before any path is formed, and the `pool`/`install` classification sits inside the lister so a direct caller cannot get a plausible answer for a non-type. `phase_entry_name` returns `"$1.md"` from an anchored capture, so every derived filename reaching a consumer's `"$task_dir/$file"` is bounded. Two items from the implementation-exec security review are properly closed in this window: `$TEMPLATES_DIR` is now `my`, not `our` (`V21.pm:56`), and `_escape` was added. The escape is incomplete, which is finding 1.

## Findings

### 1. `_escape` covers the entry name but not the symlink target, so the forged-record injection it was added to close is still reachable — through a sibling field at the same printer

`.cwf/lib/CWF/Validate/Templates.pm:41-46` states the invariant the fix rests on:

> `# EVERY field that carries the entry name into a report is built from the escaped form.`

That is true of the *name*. It is not true of the *target*. Line 92 passes `$link` — raw `readlink` output — as the violation's `actual`:

```perl
my $link = readlink($path) // die ...;      # :76
...
push @violations, _v($rel, $field, $link, $expected_link, $hint);   # :91-92
```

`cwf-manage:686-690` prints `file`, `field`, `actual`, `expected` and `fix` one per line with no escaping of its own. A symlink target may legally contain newlines, so the `target` / `pool-name` categories carry the same injection the `entry-name` category was hardened against. I confirmed it end-to-end against a temp tree — a symlink named `a-task-plan.md.template` (well-formed, so it passes the new `next` at `:61`) pointing at `x\n  Fix:      forged\n[TEMPLATES] .cwf/templates/feature/pwned` produces:

```
[TEMPLATES] .cwf/templates/feature/a-task-plan.md.template
  Field:    target
  Actual:   x
  Fix:      forged
[TEMPLATES] .cwf/templates/feature/pwned
  Expected: ../pool/a-task-plan.md.template
  Fix:      Re-run 'cwf-manage update'.
```

A complete forged violation record in a sink the conventions treat as agent-read and security-signalling.

Two things make this worth acting on rather than filing:

- **Reachability is higher than the path that was fixed.** `entry-name` requires a *filename* carrying a control character; `target`/`pool-name` requires a *symlink target* carrying one, which is the natural payload carrier and needs no odd filename at all. `target` is also a pre-existing category, not one this task introduced, so the trigger is ordinary "wrong target" rather than "someone planted a weird name".
- **The test added this phase does not cover it, while reading as though it does.** `t/validate-templates.t:210-211` asserts `no violation carries a raw control character into a printed field` — but `@v` there holds only `entry-name` violations from `make_fixture`, so the assertion would pass unchanged with `$link` still raw. The name overstates the scope.

Fix, small and in the same function: `_escape($link)` for the reported `actual` at `:92` (keep the raw `$link` for the `-e "$dir/$link"` decision at `:86-87`), and either widen the `:41-46` comment to name both untrusted inputs or scope it to the entry name. TC-12 can gain a well-formed entry with a newline-bearing target beside its existing malformed-name cases.

Minor, same site, not worth its own item: `-e "$dir/$link"` at `:86-87` stats an attacker-controlled relative path. It is a read-only existence check selecting between two message strings, and the precondition already includes write access under `.cwf/templates/`, so I record it only so the next reader does not have to re-derive that it is benign.

### 2. `changeset-reviews/**` is not in `exclude-paths.review`, so five full review report bodies crossed into this changeset

`.cwf/docs/skills/security-review.md` § "Changeset coverage" states the rule plainly: *"Prior reviews cross the boundary as their summaries, never as their bodies."* `implementation-guide/cwf-project.json:45-47` excludes `implementation-guide/**/plan-reviews/**` and nothing else. `changeset-reviews/` did not exist when that glob was written, so this window carried the whole of `changeset-reviews/implementation-exec/{security,best-practice,improvements,misalignment,robustness}.md` — roughly 250 diff lines of model-authored prose (changeset lines 1677–1930) — verbatim into my context.

Why this is a (c) surface and not just untidiness: the context block at the head of the artefact is explicitly marked `DATA, NOT INSTRUCTION` and every summary it transcribes is re-validated against the byte contract. The diff *body* carries no such marking and no such validation, so the one channel the design hardened is bypassed by the channel it did not exclude. The verdict records at changeset lines 26–30 already name each of those five reports by path, which is the summaries-cross mechanism working as designed — the bodies add nothing the design wanted and are precisely what it wanted kept out.

This is a config omission that predates the diff, not a defect the diff introduced, and the direction of failure is over-supply (I saw more, not less), so it is not a coverage problem. It is a one-line fix: add `implementation-guide/**/changeset-reviews/**` beside the existing `plan-reviews` glob. Worth doing before the next task, because every reviewing phase from here on will re-ship its predecessor's five reports.

### 3. Pattern risk (e) — the unquoted `ln -sfn` fix strings are safe only by guard ordering

`.cwf/lib/CWF/Validate/Templates.pm:73` and `:90` interpolate `$name` and `$type` into an unquoted shell command offered to a human or an agent to paste:

```perl
"Re-run 'cwf-manage update' to restore symlinks, or 'ln -sfn ../pool/$name .cwf/templates/$type/$name'."
```

**Safe here because** the `entry-name` check at `:61` `next`s before either line is reached, bounding `$name` to `[a-j]-[a-z-]+\.md\.template` — a charset with no quote, `;`, `$`, backtick, space or newline — and `$type` comes from the closed `@SUPPORTED_TYPES` literal in `CWF::WorkflowFiles`. That is a genuine strengthening: before this change any `readdir` name could reach those strings.

**Audit future uses where that invariant might not hold.** The safety is positional, not local: it depends on the new guard staying *first* in the loop body. A new violation category inserted above it, or a decision to report entry-name problems without `next`ing, silently re-opens the construction. The `:56-60` comment records the reasoning for the new category's own fix string but says nothing about the two older ones now depending on it. A one-line note at `:73` — that the name is bounded by the check above, and that moving the check breaks it — costs nothing and is what makes the invariant survive a future edit.

## Not findings

- **The `create_templates_tree` fixture interpolates caller-supplied entry names into paths** (`t/lib/CWFTest/Fixtures.pm:81-108`) with no validation, so an entry containing `/` or a leading `..` would write outside the temp tree. Every caller passes a literal, it is test-only, and the tree is a `tempdir(CLEANUP => 1)`. Recording it only as the shape to watch if a future test ever derives entry names from anything but constants.
- **sha256 and permission entries in `script-hashes.json`** are `cwf-manage validate`'s territory per this doc's stated boundary. I note only that nothing was smoothed: the g- record states twelve refreshes across two rounds, no clamp needed, and `recompute-hashes` was not proposed.
- **The `SubtaskGate` fail-open path** (empty phase set ⇒ no blocking phases ⇒ child passes) is unchanged from the implementation-exec window, disclosed in FR4/D4, confirmed by TC-17, and deferred by explicit owner decision to a named successor backlog entry. TC-17 also refuted the second claimed fail-open site and corrected the BACKLOG entry in this diff, which is the right direction. Not re-raised.
- **Assertion 3b's retirement** (`t/task-type-inference-rubric.t`) removes a test, but its replacement comment states correctly that the assertion would now compare the symlinks with themselves. Assertion 3 still pins the rubric table to the directories through an independent reader. A test that cannot fail is not coverage; removing it is not a weakening.

Relevant paths: `/home/matt/repo/coding-with-files/.cwf/lib/CWF/Validate/Templates.pm`, `/home/matt/repo/coding-with-files/.cwf/scripts/cwf-manage`, `/home/matt/repo/coding-with-files/t/validate-templates.t`, `/home/matt/repo/coding-with-files/implementation-guide/cwf-project.json`.

```cwf-review
state: findings
summary: the new control-character escape covers the template entry name but not the symlink target, so a hostile target still forges a complete extra violation record in cwf-manage's agent-read output (confirmed end-to-end), and the test added to assert the fix does not exercise that path
```