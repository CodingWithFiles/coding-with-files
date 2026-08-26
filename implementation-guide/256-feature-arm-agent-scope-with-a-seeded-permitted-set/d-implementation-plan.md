# Arm agent-scope with a seeded permitted set - Implementation Plan
**Task**: 256 (feature)

## Task Reference
- **Task ID**: internal-256
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/256-arm-agent-scope-with-a-seeded-permitted-set
- **Template Version**: 2.1
- **Review Anchor**: 01e1e749484a8e37e64da08839cff5a0a5ee7eee
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Implement `c-design-plan.md` DD1–DD12: arm `agent-scope` from `install.bash`'s
`post_install`, make the seeder safe and self-verifying, fix the hook's decode, and record
the two-corpora note — with the hash manifest refreshed in the same commit.

**Inherited prohibitions, restated in full — a prohibition reduced to a citation reads as
permission:**
- **Create-once stays create-once. Do not turn `seed-agent-scope` into a merge.**
- **No deny reason gains the disarm key, a layer path, or any layer content.** The four
  reason constants in `AgentScope.pm` are not touched by this task.
- **Widening stays trusted-layer-only.**
- **Do not weaken the bound to make a test or a verification pass.**
- **Never run the Step 8 observe experiment against the real `$HOME`.** Seeding is
  create-once: a layer written at `activation: observe` consumes the one write and leaves
  the host permanently unenforced with `--check` reporting a layer present.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/lib/CWF/ToolCheck.pm` — add `owned_and_private`, exported via `@EXPORT_OK`. Moved
  verbatim from the capture hook, semantics unchanged (DD5).
- `.cwf/scripts/hooks/pretooluse-payload-capture` — delete the local `owned_and_private`,
  import it from `CWF::ToolCheck` (the file already does `use CWF::ToolCheck qw(cap_text)`
  at `:62`). Behaviour unchanged (DD5).
  - **Deletes**: owned_and_private
- `.cwf/scripts/command-helpers/tool-check-seed` — the bulk of the work (DD3, DD4, DD5,
  DD9): `die_err` gains a status argument; `HOME` canonicalisation and safety check;
  target-file check; `verify_owner` on `ensure_parent`; exclusive publish via `link`;
  four-value exit contract; post-write verification with unlink-on-failure; drift report on
  the exit-`3` branch; and the header and `usage()` text that document all of it.
- `.cwf/scripts/hooks/pretooluse-bash-tool-check` — `->utf8` on `read_layer_file`'s decode
  (DD6); `owned_and_private` applied to the trusted (`perl`-capable) layers in the same sub
  (see Step 6); the disarm clause on the layers line in `run_check` (DD10).
- `scripts/install.bash` — one guarded seeder call in `post_install` with DD12's status
  handling, written in an `errexit`-safe form.

### Supporting Changes
- `.cwf/docs/conventions/shell-hygiene.md` — the two-corpora note, cross-referencing
  `AgentScope.pm`'s existing "separate surface" comment (DD7).
- `t/tool-check-seed.t` — TC-A2's stderr assertion becomes a stdout assertion; `mkrepo`
  gains an explicit `chmod 0700` on its fake `$HOME`; new subtests for the exit contract,
  the safety refusals, the unlink-on-failed-verification, and the drift counts.
- `t/tool-check.t` — coverage for `owned_and_private` in its new home. It has **none**
  today; this is net-new coverage the move creates rather than inherits.
- `t/pretooluse-bash-tool-check.t` — the non-ASCII round-trip, the disarm clause, and the
  layer-ownership refusal.
- `t/pretooluse-payload-capture.t` — must stay green after the local sub is deleted.
- `.cwf/security/script-hashes.json` — refreshed for every recorded file above.
  `scripts/install.bash` is **not** recorded and is correctly absent from this list.

**Not modified**: `.cwf/lib/CWF/ToolCheck/Plugin/AgentScope.pm`. `DEFAULT_RULES` changes
only if the FR3 instruments say so, which happens in `f-` after the observe run — not as a
planned edit here. If they say nothing, the file is untouched and drops off the hash-refresh
list.

## Implementation Steps

### Step 1: Patterns first
- [ ] Re-read `owned_and_private` (`pretooluse-payload-capture:110-123`) and its rationale
      comment (`:100-109`) — the comment moves with the code, since it is what stops a
      future reader treating the predicate as the trust boundary.
- [ ] Re-read `die_err` (`tool-check-seed:112`), `read_settings` and its `soft` mode
      (`:117-143`), `ensure_parent` / `atomic_write` (`:145-184`), and `cmd_seed`
      (`:208-239`) for the report-line idiom.
- [ ] Re-read `run_check`'s layers loop (`pretooluse-bash-tool-check:589-602`) and
      `read_layers` / `read_layer_file` (`:133-158`).
- [ ] Re-read `post_install` and `log`/`die` (`scripts/install.bash:38-39`, `:271-303`) and
      note `set -euo pipefail` at `:19`.

### Step 2: The shared predicate (DD5), test-first
- [ ] Add a `t/tool-check.t` subtest for `owned_and_private`: owned+0700 dir passes,
      owned+0600 file passes, **any** group or other bit fails, wrong type fails, symlink
      fails, absent fails. **Set every mode explicitly with `chmod`, never by relying on the
      ambient umask** — this is a mode assertion, and a test inheriting `0022` would pass or
      fail for the wrong reason.
- [ ] Move the sub and its comment into `CWF::ToolCheck.pm`; add to `@EXPORT_OK`.
- [ ] Change the capture hook's `use CWF::ToolCheck qw(cap_text)` to also import it; delete
      the local copy. `prove -r t/` green before anything else changes.

### Step 3: Seeder safety (DD5), test-first
- [ ] **`die_err` gains a status argument**, defaulting to `1`. This is the precondition for
      the whole exit contract: today it hardcodes `exit 1` (`tool-check-seed:112`) and every
      refusal in the file routes through it, so the safety refusals below would exit `1` —
      which DD12 maps to a fatal install, the outcome the design deliberately rejected for
      host-hygiene conditions. Enumerate the exit-`4` call sites **once**, and derive the
      header text, `usage()` and `install.bash`'s `case` from that one enumeration rather
      than maintaining three copies.
- [ ] `cmd_seed_agent_scope`: canonicalise `HOME` with core `Cwd::abs_path` **before**
      deriving any path. That collapses four conditions to three — unset/empty,
      `abs_path` returned `undef`, predicate failed — because `abs_path` yields an absolute
      `..`-free path or nothing. State in the header that it also resolves symlinks, so the
      ownership assertion lands on the referent: correct for this check, but a property
      worth naming rather than leaving silent.
- [ ] **Refuse (`4`) when `SUDO_USER` is set.** `sudo` with `env_reset` gives `HOME=/root`,
      which passes owner, mode, absoluteness and `..`-freeness — the seeder writes a valid
      layer into `/root`, exits `0`, and the caller reports armed while the invoking
      operator's host is not. `sudo -E` is already covered by the euid check; this is the
      other variant, and exit `0` meaning "armed" is what makes silence unacceptable.
- [ ] `ensure_parent($base, $plugin_dir, verify_owner => 1)` — the predicate applies to
      **already-existing** components only; created ones stay 0700. The `bash` path calls it
      without the option: record that exemption **in the header**, beside the write-discipline
      paragraph it qualifies, not only in a test.
- [ ] The pre-existing-target branch (`:257`) gains the predicate check before it can report
      "already armed".
- [ ] **Exclusive publish via `link`, decided here rather than left to `f-`.** `atomic_write`
      gains an opt-in `exclusive` mode that writes the temp exactly as now and then
      `link($tmp, $file)` instead of `rename`, unlinking the temp afterwards. `link` fails
      `EEXIST` when the target exists — a planted symlink included — so create-once becomes
      a filesystem property rather than a window between `-e` and `rename`, **and** the
      temp+atomic-publish discipline the header promises (`:44-48`) survives. The rejected
      alternative is opening the *final* path `O_CREAT|O_EXCL`: it looks smaller and is
      worse, because a crash or signal mid-write then leaves a truncated file that
      create-once refuses to replace forever — the permanently-inert host DD4's unlink and
      DD5 both exist to prevent. `cmd_seed`'s three existing calls keep the `rename` path
      byte-identical.
- [ ] Tests: one table-driven subtest over (setup, expected exit) covering the three `HOME`
      conditions, `SUDO_USER` set, each unsafe pre-existing component, and an unsafe
      pre-existing target — same fixture for every row. Plus: `link` fails on an existing
      target, and on a symlink at the target path. **Assert the `EEXIST` behaviour rather
      than assuming it — it has not been exercised in this tree.**
- [ ] `mkrepo` (`t/tool-check-seed.t:39`) creates its fake `$HOME` with `make_path` and no
      mode, so it inherits `0777 & ~umask` — `0700` under the maintainer's `umask 0077`,
      `0755` on a CI default. Once the predicate applies to `HOME`, `0755` fails and every
      agent-scope subtest exits `4`. Add an explicit `chmod 0700`, and a subtest asserting a
      `0755` `HOME` **does** exit `4`, so the predicate is asserted rather than inherited.

### Step 4: Exit contract and verification (DD3, DD4), test-first
- [ ] Tests: exit `0` on a clean host, **with DD13's notice on stdout naming both disarm
      scopes**; exit `3` on an armed host with the already-exists notice on **stdout** and
      **without** DD13's notice; exit `1` when the written file verifies inert, **and the
      file is gone afterwards**; the same two assertions when the read-back will not parse
      and when `load()` throws.
- [ ] Update TC-A2: the `/already exists/` match moves from stderr to stdout, and
      `isnt($e2, 0)` becomes `is($e2, 3)` — assert the contract, not merely non-zero.
- [ ] Post-write verification: `read_settings($path, soft => 1)` — **soft, not the default
      fatal mode.** In fatal mode a symlinked, non-regular or unparseable read-back calls
      `die_err`, which `exit`s (an `eval` cannot trap it, per its own note at `:120-123`),
      so the process would leave without reaching the unlink: a stranded create-once host
      that can never be re-seeded. `undef` is a verification failure.
- [ ] Wrap the file as a single `{ provenance => 'user-global', decoded => ... }` layer,
      call `AgentScope::load()` **inside an `eval`** so a throw funnels into the same
      failure branch, and require `!$state->{inert}` and `!$state->{lint_emptied}`.
- [ ] **On success, print DD13's notice** — on the exit-`0` path only. Four things, in
      order: (1) bounded subagents are now confined to an allowlist for `Bash` where they
      were not before, in those behavioural terms and not as "wrote a layer file"; (2)
      nothing gained capability and the main agent is unaffected; (3) the file's path;
      (4) both scopes of the off switch — `activation: "off"` in the user-global layer
      (host-wide) or in `{root}/.cwf/tool-check/agent-scope/settings.local.json` (that
      project only), plus `--check` to see what is in force. The existing exit-`0` text
      about the file being untracked and invisible to `cwf-manage validate` stays; it is
      about integrity, and this is about behaviour.
- [ ] **Do not repeat the notice on the exit-`3` path.** Nothing changed on an already-armed
      host, and the run's genuinely new information is Step 5's drift counts; a notice
      reprinted on every upgrade trains the reader to skip the line that matters.
- [ ] On failure: report each `dropped` entry's `id` and `why`, then `unlink` **and check
      its return** — the header claims every syscall is checked, and this is the one whose
      failure is unrecoverable for the host. On a failed unlink, say so loudly with the
      path, because the operator must then remove it by hand. Exit `1`.
- [ ] Header block (`:6-20`, `:44-48`) and `usage()` (`:93-110`): document all four statuses,
      state that `3` here means *proceed* — unlike `3` in `cwf-checkpoint-commit`,
      `workflow-manager.d/gate` and `task-context-inference`, where it means stop — note
      where the existing `exit 2` (missing or unknown subcommand) sits, and state that any
      other status is an unhandled fault.

### Step 5: Drift report (DD9), test-first
- [ ] Tests: an armed host whose set matches ships reports zero drift; a deleted permit
      reports one absent; an added permit reports one local; a shipped id whose `regex` was
      edited reports one regex-differing; one whose `guidance` was edited reports one
      guidance-differing. Assert **no operator-authored id and no rule text** appears.
- [ ] **Compare the target file's own rules, read via `read_settings($path, soft => 1)` —
      not `load()`'s effective set.** Two reasons, both of which make the naive version
      wrong rather than merely imprecise: `load()` writes the *wrapped* pattern back into
      `regex` (`AgentScope.pm:612`, `wrap_pattern` at `:457-460`), so comparing it against
      raw `DEFAULT_RULES` reports **every** id as differing — noise on exactly the case the
      report exists to certify clean; and the effective set is composed across layers, so a
      project-local layer in whatever repo the install happens to run in would change the
      reported drift for a file in `$HOME` it has nothing to do with. DD4 settled the same
      scoping question the other way round for the same reason: verify the file, not the
      host. `undef` from the soft read is *not* exit `1` — report "present, unparseable; run
      `--check`" and exit `3`, since the seeder's own message instructs operators to
      hand-edit this file.
- [ ] Compare by field, not by digest: the seeder writes a fixed three-key projection
      (`id`, `guidance`, `regex` — `:274-276`), so `ne` on `regex` and on `guidance` is the
      whole comparison. **No `Digest::SHA`** — nothing here is stored, printed or compared
      across processes, and the two existing users in the tree are file-integrity manifests
      where the digest crosses a persistence boundary.
- [ ] Report **four counts**: absent, local, regex-differing, guidance-differing. Splitting
      the last two costs nothing against the counts-only constraint and separates a cosmetic
      edit from the one that can widen what a bounded agent may run.
- [ ] Naming rule, stated because Step 4 and Step 5 look inconsistent otherwise: ids that
      come from **our** `DEFAULT_RULES` may be named (Step 4's dropped-rule report, and the
      absent/differing sets here are ours by construction); ids that exist **only** in the
      operator's file may not, because those are attacker- or operator-authored bytes that
      are not filtered through `valid_rule_id` on the kept path. The `local` count is
      therefore a count and nothing more.

### Step 6: Hook changes (DD6, DD10, and one hardening), test-first
- [ ] Test: a layer file whose `guidance` carries a non-ASCII character round-trips through
      seed → `--check` without mojibake. Currently reproducible against the shipped
      em-dashes (`AgentScope.pm:283`, `:297`, `:307`, `:316`).
- [ ] Add `->utf8` to `read_layer_file`'s decode. Comment that this applies to the `bash`
      plugin's layers too — a deliberate consequence, not a side effect for `f-` to find.
- [ ] **Apply `owned_and_private` to the trusted (`perl`-capable) layers in
      `read_layer_file`, failing to the existing `unreadable` state.** The seeder's check is
      a one-time install-time assertion; the hook's read is where the file is actually
      compiled, and a `perl` rule from a trusted layer reaches `compile_perl`'s `eval`
      (`.cwf/lib/CWF/ToolCheck.pm:137`) on **every** bounded Bash call. A layer that becomes
      foreign-owned or group-writable *after* seeding is exactly the case the capture hook's
      own comment says the other guards miss. The predicate is one `lstat` and replaces the
      existing `-e` / `-f` / `-l` stats, so the hot path does not grow.
      **Owner-visible behaviour change**: a host whose layer file is currently, say, `0644`
      loses its rules — narrowing for `agent-scope` (safe direction) and dropping rules for
      `bash` (fail-open, also safe), but it *is* a change with a population. `h-` states it.
- [ ] Test: `--check` on a non-inert enforcing plugin prints the disarm clause; on an inert
      or `off` plugin it does not. Attach it to the existing layers line using `$l->{path}`
      — do not re-derive the path.

### Step 7: The arming call (DD1, DD12)
- [ ] **`install.bash` runs under `set -euo pipefail` (`:19`), so the status handling must
      be written in a form `errexit` does not swallow.** A bare `"$seed_helper"
      seed-agent-scope` followed by `local rc=$?` is an *untested* command: a non-zero exit
      kills the script before `rc` is read, so exit `3` — the ordinary status on every
      re-install and every `cwf-manage update` after the first — would abort the install,
      and on the upgrade path die at `.cwf/scripts/cwf-manage:549`, before
      `run_apply_artefacts`, `run_settings_merge` and `apply_exact_perms_or_die`. That is
      the half-applied-upgrade-with-no-permission-clamp hazard DD12 exists to prevent,
      reintroduced by the shell rather than the policy. The merge-helper idiom Step 1 points
      at (`:290`) is `"$merge_helper" || die …`, which *is* `errexit`-safe; a bare call plus
      `case` is not.
- [ ] `-x`-guarded call; `0`/`3` → continue; `4` → warn and continue; anything else → `die`.
- [ ] `log` already emits the `[CWF]` prefix (`:38`), so pass an unprefixed string.
- [ ] Placement: after the merge-helper block, before the version-file write — a failed arm
      must not leave a recorded version the install did not fully reach.
- [ ] Test that an install **completes** when the helper exits `3`, exercised through
      `post_install` and not only through the helper.

### Step 8: FR3's two instruments (`f-` runs them; this step fixes how)
- [ ] **Isolation first, and it is not optional.** Run the observe experiment under a
      **scratch `HOME`**, never the real user-global path. Seeding is create-once and Step 3
      makes that a filesystem property: a layer written at `activation: observe` on the real
      host consumes the one write and leaves the maintainer permanently unenforced, with
      `--check` reporting a layer present and no supported route back to `enforce`.
- [ ] **Observe run**: candidate set at `activation: observe` in the scratch `HOME`, run this
      repository's own reviewers, read the `observe.log` sink. Zero would-be-denials is
      AC3's bar.
- [ ] **Corpus sweep**: read `.cwf/docs/skills/cwf-agent-shared-rules.md` and
      `.cwf/docs/conventions/subagent-tool-selection.md` for invocations they *mandate* of
      bounded reviewers; each is permitted, or excluded with a reason. This is the
      instructed-but-unobserved half and is **not** answered by the observe run.
- [ ] Any resulting `DEFAULT_RULES` change is subject to DD7's exclusion: no permit whose
      command's own output names the layer path or the `activation` key.
- [ ] Rule on `git status` per DD7 and record the outcome; add the two-corpora note to
      `shell-hygiene.md` either way, cross-referencing `AgentScope.pm:242-245`.

### Step 9: Manifest and gates
- [ ] `prove -r t/` green.
- [ ] Refresh `script-hashes.json` for every recorded file changed, in this commit.
- [ ] `cwf-manage validate` clean. A permission violation is fix-on-sight
      (`cwf-manage fix-security`); a sha256 violation is surfaced, never smoothed.
- [ ] After editing any hashed script, restore its **recorded** mode (0500 for the helpers
      and hooks here), not a bumped 0700 — recorded permissions are a ceiling.

## Code Changes

Only the two places where getting it wrong is silent are sketched.

### DD4 — the verification, with every exit routed through the unlink
```perl
    atomic_write($path, encode_settings({ activation => 'enforce',
                                          rules      => \@rules }),
                 exclusive => 1);                  # link(), not rename() -- Step 3

    # SOFT. In the default fatal mode a symlinked, non-regular or unparseable
    # read-back calls die_err, which EXITS -- leaving the create-once file on
    # disk, permanently inert and impossible to re-seed. Every failure path out
    # of here must reach the unlink below.
    my $back = read_settings($path, soft => 1);
    my $st   = defined $back
             ? eval { (CWF::ToolCheck::Plugin::AgentScope::load(
                          [ { provenance => 'user-global', decoded => $back } ]))[0] }
             : undef;
    if (!$st || $st->{inert} || $st->{lint_emptied}) {
        ... report each $st->{dropped} entry's id and why, when we have one ...
        unlink($path)
            or print STDERR "[CWF] ERROR: $PROG: could not remove $path: $!\n"
                          . "  Remove it by hand: it is inert and create-once "
                          . "will not replace it.\n";
        return 1;
    }
```
The single-element layer list is deliberate: this verifies **the file**, not the host. A
checked-in layer that narrows, or a project-local layer that shadows ids, is `--check`'s
question.

### DD12 — the caller, in an `errexit`-safe form
```bash
    local seed_helper=".cwf/scripts/command-helpers/tool-check-seed"
    if [[ -x "$seed_helper" ]]; then
        # `set -e` is on (:19). A bare call would exit the script on ANY non-zero
        # status, including 3 -- the ordinary "already armed" case on every
        # re-install and every upgrade.
        local rc=0
        "$seed_helper" seed-agent-scope || rc=$?
        case "$rc" in
            0|3) ;;                       # armed, or already armed -- proceed
            4)   log "WARNING: could not arm agent-scope on this host; run \
'.cwf/scripts/hooks/pretooluse-bash-tool-check --check' to see the state" ;;
            *)   die "tool-check-seed seed-agent-scope failed (exit $rc)" ;;
        esac
    fi
```
`log` supplies the `[CWF]` prefix itself (`:38`). `4` continues because the condition is in
`$HOME` and unrelated to the rest of the install; a `die` here on the `cwf-manage update`
path lands before `run_apply_artefacts`, `run_settings_merge` and
`apply_exact_perms_or_die` (`.cwf/scripts/cwf-manage:549-560`), leaving an upgrade with the
tree laid down and the permission clamp never run. The warning is loud because the cost of
continuing is a host left unbounded.

## Test Coverage
**See e-testing-plan.md for complete test plan.** The steps above are test-first by
construction; `e-` owns the case matrix, the FR8 fresh-session procedure and what cannot be
tested here.

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results.**

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Three things here are the most likely to be quietly dropped, so they are named:
- **Step 8's corpus sweep.** The instructed-but-unobserved half of FR3, with no green/red
  signal of its own. Skipping it reproduces Task 253's unquoted-title failure.
- **Step 4's header and `usage()` update.** An exit contract documented only in a plan file
  is not a contract.
- **Step 5, the drift report.** FR6 explicitly permits discharge in prose instead. If Step 5
  slips, **cut it to FR6's prose branch and say so in `f-`** — do not ship a half-built
  comparator.
- **DD13's notice reaching `h-`'s release notes.** The stdout half has a test; the release-
  note half has none, and it is the half that matters on the `cwf-manage update` path,
  where an agent runs the installer and stdout never reaches a person. `h-` owes it
  (`b-` FR9 acceptance (b)).

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Plan Review — implementation

Plan revision reviewed: `c5a51d9a39a50b4e7dd8c6cfe40d687082e25664`
Run key: `c5a51d9a39a5`

### Security Review

**State**: findings

Summary: install.bash's `set -euo pipefail` makes DD12's exit-code case unreachable, so the ordinary exit-3 aborts the install before apply_exact_perms_or_die; DD4's read-back uses read_settings in fatal mode and exits without the unlink it depends on; the newly shared owned_and_private is never applied at the hook's perl-capable layer read; and Step 8's observe run would burn the create-once slot on the real host.

Report: `implementation-guide/256-feature-arm-agent-scope-with-a-seeded-permitted-set/plan-reviews/implementation/c5a51d9a39a5/security.md`

### Best-Practice Review

**State**: findings

Summary: die_err's unconditional `exit 1` collides with the new four-value contract, so a HOME-side safety refusal exits 1 not 4 and install.bash's `*` branch kills the install DD12 promises to continue; and DD4's verification exits past its own unlink on a fatal read_settings refusal or a throwing load(), with the unlink itself unchecked, leaving exactly the stranded inert allowlist the unlink exists to prevent

Report: `implementation-guide/256-feature-arm-agent-scope-with-a-seeded-permitted-set/plan-reviews/implementation/c5a51d9a39a5/best-practice.md`

### Improvements Review

**State**: findings

Summary: Step 5 specifies a Digest::SHA content digest that is never printed or persisted, where a two-field string compare over the seeder's own id/guidance/regex projection does the whole job; Step 3 leaves the exclusive-create mechanism as an unmade either/or and the direct O_CREAT|O_EXCL option reinstates the partial-file window that link($tmp,$file) under atomic_write's opt-in flag avoids; Step 3's five HOME refusal conditions collapse to three under core Cwd::abs_path, taking the test list with them

Report: `implementation-guide/256-feature-arm-agent-scope-with-a-seeded-permitted-set/plan-reviews/implementation/c5a51d9a39a5/improvements.md`

### Robustness Review

**State**: findings

Summary: the installer runs under errexit so the seeder's "already armed" exit aborts every re-install and upgrade before the permission clamp, and the planned safety refusals exit 1 rather than 4 because they reuse a helper that hardcodes 1, turning host-hygiene conditions back into fatal installs

Report: `implementation-guide/256-feature-arm-agent-scope-with-a-seeded-permitted-set/plan-reviews/implementation/c5a51d9a39a5/robustness.md`

### Misalignment Review

**State**: findings

Summary: the drift comparison reads the loader's rewritten pattern and would report universal false drift, the new exit-4 refusals have no path through the file's single error exit, the write sketch names a third writer that drops the file's temp+rename discipline, and the installer sketch double-prefixes log output

Report: `implementation-guide/256-feature-arm-agent-scope-with-a-seeded-permitted-set/plan-reviews/implementation/c5a51d9a39a5/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*
