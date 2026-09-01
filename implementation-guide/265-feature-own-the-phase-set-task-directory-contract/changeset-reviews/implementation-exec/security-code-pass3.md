## What I checked

The Pass 3 diff is four source changes plus their tests, their manifest digests, and the phase record. I read the two edited helpers in full around the changed regions, `CWF::TaskLayout::compare()` (the owner the `files_seen` change depends on), `extract_headers`, `CWF::TaskPath::resolve_num`/`build_glob` (the provenance of the untrusted `$parent_name`), and the only skill-side caller of either backend. I ran the two affected test files and built four throwaway fixtures to settle claims empirically rather than by reading.

**Categories (a), (b), (d)** have no surface in this diff: it constructs no shell command, uses no backticks or `system`, spawns no child, and reads no environment variable. Nothing to report.

**Category (c)** is the whole subject of the diff, and the two encode fixes are correct. `JSON::PP` is core; `use JSON::PP ()` with a fully-qualified `JSON::PP::true` imports nothing; `->canonical` removes hash-order nondeterminism from a document that gets diffed; and declining `->utf8` is right — `PERL5OPT=-CDSLA` is set project-wide (`/home/matt/repo/coding-with-files/.claude/settings.json:3`, `/home/matt/repo/coding-with-files/docs/conventions/perl.md:25`) and neither helper sets a `binmode` of its own, before or after, so the encoding exposure is unchanged by this diff.

**The `files_seen` arithmetic is correct.** `@{...} + grep {...} @{...}` — the `+` imposes scalar context on both operands, and `grep` is the rightmost term so it consumes the trailing list without gobbling anything it shouldn't. `reason` is never undef (`TaskLayout.pm:251,257` set only `absent` or `not-a-regular-file`), and `missing` is only dereferenced after the `determined` early return, so there is no undef deref and no `ne` warning.

**`_is_phase_file` is correct and non-drifting.** `lstat($path) && -f _` reuses the lstat buffer, so `-f` tests the link's own mode; both branches of the format check route through the single definition.

**The tests are not vacuous.** TC-20d and TC-20e each assert the payload round-trips byte for byte, which fails if the fixture file is never reached, so the "no injected key" and `unlike(INJECTEDSECRETHEADING)` assertions cannot pass by finding nothing. `prove t/phase-set-consumers.t t/task-state.t` → 43 tests, PASS.

**The manifest is clean.** Exactly three digests moved, for exactly the three hash-recorded files edited. `t/*.t` and `implementation-guide/**` are not registered in `script-hashes.json`, so no fourth was due.

## Findings

### 1. The same hole is live in `status-aggregator-v2.1`, confirmed by execution

`/home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/status-aggregator-v2.1:457-486` is the identical hand-built JSON emitter, fed the identical class of untrusted string: `task => $dir_name` at line 352, a task-directory basename with no filter, interpolated between literal quotes at line 462. I built a task directory named `1-feature-a", "injected": "yes` and ran the helper:

```
{
  "tasks": [
    {"task": "1-feature-a", "injected": "yes", "num": "1", "type": "feature", "progress": 0}
  ]
}
```

A forged key lands in an agent-read status map. This is not a pattern risk, it is the same defect the diff just closed twice, in a third consumer of the same class — and it is reachable without a symlink, exactly as TC-20d frames it.

The diff's own argument is what makes this a finding rather than a note. `f-implementation-exec.md` extends the fix from v2.1 to v2.0 on the grounds that *"a rule that holds in one backend and not its sibling is not a rule"*. The rule stops one helper short of the sibling that demonstrably breaks it. The record's *Still open* section defers "`status-aggregator-v2.1`'s third advisory site", which is a presence/`-f` finding — it does not name this emitter, so this is not covered by the stated carve-out.

Four further hand-built emitters matched the same grep and I did **not** verify them: `status-aggregator-v2.0`, `template-copier-v2.0`, `template-copier-v2.1`, `context-manager.d/location`. They should be audited as one set rather than one at a time.

### 2. The fix landed in the branch the workflow does not use

Both backends default to `--format=markdown` (`context-inheritance-v2.1:42`), and the only skill-side caller is `/home/matt/repo/coding-with-files/.claude/skills/cwf-new-subtask/SKILL.md:24`, which runs `context-manager inheritance <parent-path>` with no `--format=json`. The markdown branch (`context-inheritance-v2.1:326-349`, `context-inheritance-v2.0:258-276`) still interpolates every string the JSON branch now encodes — `$parent->{name}`, `$file->{name}`, `$file->{status}`, `$file->{path}`, `$sect->{title}`.

Framed per category (e): **safe here because no source string can carry a newline.** I verified both halves rather than assuming them. `extract_headers` matches `^(#{1,6})\s+(.+)$`, and `.` excludes `\n`, so a title is single-line by construction. For the parent name, I created `implementation-guide/1-feature-ev\nil` and ran the helper — the dirname parse rejects it, the parent does not resolve, and both emitters produce an empty map. Markdown has no quoting to break and no way to open a second line, so structural forgery is not reachable there today; what remains is attacker text appearing inline, which is inherent to a feature whose job is to carry parent headings to a model.

**Audit if** `extract_headers` ever gains multi-line or continuation titles, or if a parent-name source appears that is not glob-plus-parse screened. Worth the owner knowing regardless: the security property now holds in the format the workflow does not call and not in the one it does.

### 3. Minor — TC-20e's fixture comment inverts its own code

`/home/matt/repo/coding-with-files/t/phase-set-consumers.t`, TC-20e: the comment reads *"A v2.0 tree: the OLD phase names"* while the code is `map { $_->{new} } @{ CWF::WorkflowFiles::workflow_file_mappings() }`. The test is correct and non-vacuous as written. Flagging only because a maintainer reconciling the comment against the code by switching to `{old}` would move the fixture without any assertion going red, and this is a test whose whole job is to keep a sink covered.

```cwf-review
state: findings
summary: the JSON-encode fix stops one helper short — a task-directory name containing a double quote still forges keys into status-aggregator-v2.1's agent-read map (confirmed by execution), and the untouched markdown emitter is the format the only skill caller actually uses
```