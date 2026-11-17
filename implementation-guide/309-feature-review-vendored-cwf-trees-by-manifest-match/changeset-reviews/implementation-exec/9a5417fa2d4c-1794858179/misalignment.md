<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 309
     Window start: 9a5417fa2d4ca0eefcc6907bb7237f050a9c3119   Run key: 9a5417fa2d4c-1794858179
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — both new test files call `CWFTest::Fixtures::tap_utf8()`; t/test-suite-io.t passes with them tracked.
- misalignment-2: applied — `$SHA_RE` is `$CWF::Common::REV_RE`.
- misalignment-3: applied — the install-refs paragraph now follows "It is a count of what stands…", which is back with the status-walk sentence.
- misalignment-4: applied — the four new references are markdown links (glossary, INSTALL.md, two in security-review.md).

Misalignment review: Task 309 implementation-exec changeset

**Set degradation.** The header shows `defects: 1`: the `central-template-pool` entry's applies-when is truncated. This change adds or edits no template, does not change which files a task type receives, and does not touch a phase set, so the entry probably does not apply. Because the condition is cut off, I could not judge it in full. `wf-phase` was filtered out by its glob.

**What I checked and found aligned.**
- **Hash records (`hash-updates.md`).** All four edited hashed files were refreshed. `Upstream.pm` is registered without `permissions`, the same way as the other lib `.pm` entries. `scripts/install.bash` has no hash record.
- **Git path output (`git-path-output.md`).** Every git command that emits paths passes `-z` and splits on NUL.
- **Perl in the product (`perl.md`).** `Upstream.pm` has `use utf8;`, uses `split /^/`, does no raw I/O and spawns no shell. All its git calls go through `pinned_git`.
- **Reuse in the helper.** The changeset helper reuses what it already had. `upstream_rules` takes `derived_stub_rules`' rule shape and `$SAFE_RULE`; the reset uses the existing `argv_batches`. `write_tree()` pulls out a block that was already there, and the new notes join the existing list.
- **Pair list.** `source_pairs()` is now the one Perl copy of the install pairs. A test pins it to `CWF_PAIRS` and to cwf-manage's pathspec, and `t/install-bash-read-tree.t` now uses it.
- **Baseline parse.** `TaskState::baseline_from_lines` reuses the existing parser instead of adding a new regex, which settles the design-round finding about it.
- **Worktrees in tests (`worktree-process.md`).** The test that runs `git worktree add` follows about a dozen existing tests.
- **Not raised:** `parse_install_record` and `ref_ok` are the owner-accepted c- D5 decision, as `f-implementation-exec.md` records.
- **Observation, not a finding:** the partial-clone config check copies `CWF/PhaseSetHistory.pm:208-210` almost exactly. This is the second copy, so under the Rule of Three it is not yet a reason to share it.

## Findings

1. **The two new test files never call `tap_utf8()`.** Neither `t/upstream-classify.t` nor `t/upstream-pins.t` calls `CWFTest::Fixtures::tap_utf8()`; a Grep of both files finds no match. `docs/conventions/perl.md` § "The test suite (`t/`)" requires it in every `t/*.t`. `t/test-suite-io.t:82,101` enforces it on the live tree, but builds its file list with `git ls-files`. Both files are untracked now, so `prove` passes today and will fail once the phase commit tracks them.

2. **`$SHA_RE` redefines the shared `$REV_RE`.** `.cwf/lib/CWF/Upstream.pm` defines its own `qr/\A[0-9a-f]{40}\z/aa`, which is exactly `$CWF::Common::REV_RE` (`.cwf/lib/CWF/Common.pm:731`). That variable is exported so callers do not respell the literal; the comment at `Common.pm:727-730` says so. `security-review-changeset:883` and `plan-mechanical-check:239` both import it with a note saying so, and `TaskState.pm` uses `$CWF::Common::REV_RE` directly. `Upstream.pm` already loads `CWF::Common`, so it can use the shared variable instead.

3. **The glossary insertion breaks up an existing paragraph.** The new "The install refs." paragraph went into `.cwf/docs/glossary.md` § cwfref between "The status walk's `keepalive refs:` line counts the refs that still stand…" (line 534) and its follow-on "It is a count of what stands, not a record that a sweep ran." (line 541). That sentence now closes the install-refs paragraph and reads as if it described the install refs. Its source, `status-aggregator-v2.1:410`, shows it belongs to the status-walk count. The new paragraph should go after line 541.

4. **New cross-references use the retired `§` form or plain prose instead of links.** `docs/conventions/cross-doc-references.md` (Task 253 supersession) says to write new references as markdown links. The new text has:
   - `glossary.md`: "(security-review.md § Exclusions, derived-upstream)", plain prose, while the entry's own `**See**:` line just below uses a link.
   - `INSTALL.md`: "`.cwf/docs/skills/security-review.md` § The changeset context block".
   - `security-review.md`, within the same file: "See § The changeset context block" and "(§ Exclusions)", where the convention wants `[…](#anchor)`.

   Existing `§` citations are exempt; these four are new.

```cwf-review
state: findings
findings: 4
summary: new test files skip tap_utf8 so test-suite-io fails once tracked; Upstream respells the shared 40-hex regex; glossary insert orphans a status-walk sentence; new doc refs not in link form
```