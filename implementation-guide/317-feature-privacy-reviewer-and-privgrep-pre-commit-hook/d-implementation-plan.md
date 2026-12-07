# Privacy reviewer and privgrep pre-commit hook - Implementation Plan
**Task**: 317 (feature)

## Task Reference
- **Tracker ID**: internal-317
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/317-privacy-reviewer-and-privgrep-pre-commit-hook
- **Template Version**: 2.2
- **Review Anchor**: 991bce93d80cefa4be5a2719d153ee4dfa91b2b1
- **Reviewers launched**: best-practice,improvements,misalignment,robustness,security

## Goal
Implement the c- design (C1–C9, D-O1–D-O8, with the corrections below) in c-'s four
exec parts, one commit per part, each part its own review window.

## Trade-offs
- **Spends / buys**: spends Simple (four new helpers, one library, a sixth lens, two
  hook parts, one tool-check rule) and Efficient (a scan at every round start and
  commit, seconds); buys Correct and Secure (clear privacy findings fixed by code,
  ambiguous ones put to the owner, no silent downgrade, commit-time integrity of the
  privacy code) and Useful (the owner's request).
- **Expected size**: 4000
- **Existing code (from a-)**: see c-

## Corrections to c- (owner decisions and code found while planning)
- **Project layer** (owner, d- round 1): a tracked `.cwf/settings.json` would ship to
  every install, since the installer lays down all of `.cwf/` and clears it on update
  except `CWF::KeptPaths` (`scripts/install.bash:304,357`). So the project layer is a
  `privacy` block in `implementation-guide/cwf-project.json`, the existing project-owned
  policy file. The user layer (`~/.cwf/settings.json`) keeps its target path. The move
  to one layered layout is a separate v3.0 task (backlog: "Move CwF settings to a
  layered ~/.cwf, .cwf and .cwf local layout (v3.0)").
- **No local layer in 317** (owner, d- round 1): no per-project user override
  (`.cwf/settings.local.json`) for now; it is a v3.0 deliverable, recorded in that
  backlog entry. So `external` comes only from the user layer, and c-'s local-layer
  machinery is dropped (local-path denies, ignore line, sandbox write-deny, honour
  gate, tracked-local refusal, C2's and C4's local-path stops, and the
  character-device-as-absent rule, which arose only from a denied local path).
- **No `CWF::Settings`** (owner, d- round 1): the tool-check hook has no ownership check
  to share. `pretooluse-bash-tool-check:137-157` records that Task 256's was removed
  because a refused layer there fails *open*. So a private reader inside `CWF::Privacy`
  reads the `privacy.*` keys only, and the tool-check hook's reader is unchanged. A
  refused privacy layer fails *closed*, so the ownership rule is safe there. It follows
  the write-bits test in `tool-check-seed:414-423` ("not group- or other-writable", so
  a hand-made 0644 file passes), not `CWF::Common::owned_and_private`, which rejects
  0644 and suits only paths CwF creates (it is used for the `~/.cwf/privacy/` ledger
  directory).
- **g- runs the privacy lens** (owner, d- round 1): `%PHASE_LENS_OVERRIDE`
  (`TaskState.pm:867`) for g- becomes Security, Best-Practice, Privacy.
- **The trust files and the sandbox escape hatch** (owner, d- round 2): any Bash call
  may request `dangerouslyDisableSandbox`, which a classifier can approve, so a session
  could write a trust file directly. A new built-in tool-check plugin,
  `CWF::ToolCheck::Plugin::TrustFiles`, run by `pretooluse-bash-tool-check` on every
  Bash call and registered beside `bash-rules` and `agent-scope` (:77-90), denies any
  agent Bash call naming one of exactly these paths: `~/.cwf/privacy/` (the ledger),
  `~/.cwf/settings.json` (can select an `external` scanner), `.privgrep-allow` (the
  acceptance record). It is not `BashRules`, whose denies a repeated identical command
  bypasses (`ALLOWS_REPEAT_BYPASS => 1`, `BashRules.pm:31`) and which a project-local
  `active: false` disarms. Following `AgentScope.pm:22-56`: `ALLOWS_REPEAT_BYPASS => 0`;
  its rules are fixed in code, so it is never inert; no layer's `active` or activation
  turns it off; no layer rule replaces it. It matches the home paths in each ordinary
  spelling (`~`, `$HOME`, `${HOME}`, the literal value of `$HOME`) and
  `.privgrep-allow` as a path component anywhere in the command. The rest of `~/.cwf/` and the
  privacy code under `.cwf/` are not covered: CwF development edits that code, and
  D-O7 hash-checks it at commit. The owner's `!` commands are not tool calls, so the
  owner routes are unaffected. The rule's limits are documented: the hook fails open,
  it matches strings (a computed path evades it), and its script lives in the repo.
  **Accepted risk** (owner): beyond the rule, this relies on model guardrails, pending
  evidence to the contrary; `security-review.md` records it.
- **Round discard counts toward the limit**: `_review_run_names`
  (`TaskState.pm:1754`) lists only existing directories, and the limit is counted in
  `_round_count` (:3856), which already reads the per-phase `migrated` record and
  drops its keys. Discarded keys go in the same record shape and count one each; they
  are never added to `_phase_runs` (:3240), whose last entry is taken as the latest
  round (`_plan_round_refusal` :3341, `owner_round_record`).

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.cwf/scripts/command-helpers/cwf-privgrep` (new, part 1): a port of
  `~/.claude/skills/privacy-redaction/scripts/privgrep` (out of repo, 638 lines) with
  the C9 changes, to CwF's conventions (`CWF::Validate::PerlConventions`):
  `init_script`, `CWF::IO` for the raw `open`/`sysopen` (privgrep :136, :150, :159,
  :597, :615), `CWF::Common::capture_git` for its own `git_capture` (:368-383). No
  `IO_BYTES_EXEMPT` entries are planned.
- `.cwf/privgrep/rules/core/` (new, part 1): the shipped rule sets, plus
  `core/private-term-in-token`; every file registered in `script-hashes.json`.
- `.cwf/lib/CWF/Privacy.pm` (new, part 1): settings reader, `scanner_state`, `scan`,
  `fix_clear`, `fix_region`, `intact_preserved_report`, `verify_running`, ledger reader.
- `.cwf/lib/CWF/IO.pm` `capture_cmd` (:591, part 1): gains a `timeout` option with a
  process-group kill, so `scan` keeps the one spawn path and its git-environment scrub.
- `.cwf/lib/CWF/ReportPreserve.pm` (part 1): a region locator taking the report octets
  and the round record's `body` bound, called by `author_response_line` (:704-713) and
  by `fix_region`, so the Author Response region has one parser.
- `.cwf/lib/CWF/TaskStack.pm` (part 2): `end_guard_undo` beside `end_guard`
  (:394-428): restore the status line first, then `push_task` (which refuses an ended
  task, :281).
- `.cwf/lib/CWF/TaskState.pm` (part 3): `compose_migrated_record`,
  `parse_migrated_record`, `migrated_run_keys` (:4188-4264) gain a kind (`migrated`
  counts zero, `discarded` counts one) read by `_round_count` (:3856);
  `@REVIEW_LENSES` (:839) and `%PHASE_LENS_OVERRIDE` (:867).
- `.cwf/scripts/command-helpers/cwf-checkpoint-commit` (parts 1–2): see the steps.
- `.cwf/scripts/command-helpers/cwf-privacy-check` (new, part 2): C4,
  `--staged|--message=<file>`.
- `.cwf/scripts/command-helpers/cwf-privacy-accept` (new, part 2): every write to the
  acceptance record and the ledger, including `--baseline`.
- `.cwf/lib/CWF/ToolCheck/Plugin/TrustFiles.pm` (new, part 2): the trust-file plugin,
  registered in `pretooluse-bash-tool-check` (:77-90) and in the shipped-plugin list of
  `t/tool-check-compose.t`.
- `.cwf/templates/install/githooks/pre-commit.d/15-cwf-privacy`,
  `commit-msg.d/15-cwf-privacy` (new, part 2), and their stubs: written by
  `cwf-apply-artefacts` `apply_hooks_dispatch` (:1109) through `_hooks_write` (:1363);
  verified by the dispatcher through `cwf_part_refusal` (`GitHooks.pm:175`);
  `expected_hook_parts` (:429) derives the set from the hash manifest.
- `.cwf/lib/CWF/ReportPreserve.pm` `preserve_lens` (:475), `.cwf/lib/CWF/ReviewCapture.pm`
  `_preserve_at_capture` (:488), `review-report-preserve` `copy-not-normalised`
  (:323-343) (part 2): C7.
- `.cwf/scripts/command-helpers/security-review-changeset` (part 3): C2 between the
  scratch dir (:564) and `$round_head` (:584), skipped under `--probe` (the probe
  writes nothing and exits 0 or 1, :88-98; its caller `TaskState.pm:3315-3323` reads
  any other exit as `probe-failed`). New exits 5 (privacy-ask) and 6 (privacy stop or
  scanner broken) in the table at :126-142.
- `.cwf/scripts/command-helpers/cwf-review-round-discard` (new, part 3): D-O8.
- `.claude/agents/cwf-plan-reviewer-privacy.md`,
  `.claude/agents/cwf-privacy-reviewer-changeset.md` (new, part 3): C6.
- `.cwf/scripts/command-helpers/cwf-history-scrub` (new, part 4): C8.

### Supporting Changes
- **Grants** (`cwf-claude-settings-merge`, part 2): `cwf-privgrep`,
  `cwf-privacy-accept`, `cwf-review-round-discard` and `cwf-history-scrub` go in
  `%NO_AGENT_GRANT` (:122-124); `CWF::Privacy::scan` spawns `cwf-privgrep` itself.
- **File-tool denies** (`cwf-claude-settings-merge`, part 2): a writer, outside
  `reconcile_sandbox`'s `$on` branch (the file tools are not sandboxed), adds
  `Edit`/`Write` denies for `~/.cwf/privacy/**`, `~/.cwf/settings.json` and
  `**/.privgrep-allow`. `is_cwf_read_deny` (:852), which decides what the merge owns,
  widens to those shapes and is renamed `is_cwf_owned_deny`.
- **Project policy** (part 2): `implementation-guide/cwf-project.json` gains
  `"privacy": {"scanner": "cwf", "required": true}`.
- **Exit codes**:
  - `cwf-checkpoint-commit` gains exit 5 (privacy refusal), beside 3 (child gate) and 4
    (closure gate), documented at `checkpoint-commit.md:89-133`, `glossary.md:763`,
    `cwf-implementation-exec/SKILL.md:228`, `cwf-testing-exec/SKILL.md:205` (part 2).
  - The producer's exits 5 and 6 (part 3): on 5 the orchestrator asks the owner about
    each listed finding (FR3c) and re-runs; on 6 it stops and reports the files or the
    broken scanner. Sites: `plan-review.md:29,67`,
    `cwf-implementation-exec/SKILL.md:84`, `cwf-testing-exec/SKILL.md:82`,
    `checkpoint-commit.md:132`.
- **Lens roster** (part 3): `@REVIEW_LENSES`, `%PHASE_LENS_OVERRIDE`, the `read_verdicts`
  allowlist (`security-review-changeset:2350`), `@CHANGESET_REVIEWERS` (`Common.pm:533`),
  `cwf-record-reviewers:152-153`, matchers `.claude/settings.json:76,88`,
  `subagentstart-changeset-review-ledger:33`, `subagentstop-changeset-review-capture:53`,
  `cwf-claude-settings-merge:10`, the exec skills, `fork-prompt-cache.md:257,261`,
  `plan-review.md:359`, `security-review.md:784-799`, `stop-hooks-framework.md:230,261`,
  `cwf-agent-shared-rules.md:169-170,337-344`, `glossary.md:507`. Test files are found
  at f- time by `git grep -l` over `t/` for the lens lists (`REVIEW_LENSES`,
  `CHANGESET_REVIEWERS`, the five-name alternations) and the agent names.
- **Docs** (part 3): `security-review.md` gains the commit-time residual risk (D-O7),
  the trust-file rule's limits and the accepted risk; `plan-review.md` gains the C6
  `Read(...)` deny recommendation and the privacy lens; `glossary.md` gains body bound,
  privacy step, acceptance record and ledger. No new page.
- `.cwf/security/script-hashes.json`: an entry for each new or changed hashed file,
  rule files included, by hand per `hash-updates.md:16-21`.
- `BACKLOG.md`: the sandbox temp-root gap entry and the "Two config readers and two
  config worlds" update (part 2); the two FR6 entries are retired at j-.

## Implementation Steps
Each part ends green (`prove -rQ t/`, `cwf-manage validate`), is reviewed as one
window, and is committed once. Production counts exclude `t/**` and
`implementation-guide/**` (`cwf-project.json` `security.review.exclude-paths.cap`),
against the cap of 2000 (`max-lines`).

### Part 1: scanner, library, phase-file normalisation (C9, C1, FR2) — ≈1300
- [ ] Port privgrep to `cwf-privgrep` with `redact`, `files`, `kind`,
      `core/private-term-in-token`, the unexemptable core rules, acceptances read from
      the index (`:.privgrep-allow`) and from a named revision for `history`, the
      `:message` glob, no `.privgrep-ignore`, `show` refused in repository rules, and
      `baseline` accepting in-token findings.
- [ ] `CWF::Privacy` settings reader:
  - user `~/.cwf/settings.json`: missing → absent; an owned regular file that is not
    group- or other-writable and holds valid JSON → read; anything else (an empty file,
    invalid JSON, a device via `Common.pm:403`'s classification) → an error naming
    the file;
  - project `privacy` read from `HEAD:` plus `CWF::Versioning::config_shown()`
    (`Versioning.pm:51`), never `base_path_checked` (which reads the working tree),
    classified with `project_config_at`'s tokens (absent, invalid-json, not-object); an
    unborn HEAD or a file absent at HEAD is an absent layer;
  - per-key value and layer; `external` only from the user layer; never below
    `required`.
- [ ] `scan` through `capture_cmd`. Only unattended calls get a time limit: `redact`
      and `version` 5 s (the capture hook runs them), `tree` and `history` set by the
      caller. `staged`, `message` and `files` run in a commit the owner sees or under
      an agent's own Bash timeout, so they have none; a hang is never read as clean.
      Every printed field goes through `CWF::IO::display` (`IO.pm:86`).
- [ ] In-place writes go through `CWF::IO::write_bytes(..., mode => 'preserve')`
      (`IO.pm:378-465`, which refuses a symlink or non-regular file), after checks that
      the path is inside the root, text and not hash-tracked.
      `fix_region($octets, $bound)` applies `fix_clear` to a report's Author Response
      region only, found by the `ReportPreserve` locator from the round record's
      `body` bound, leaving the bound bytes unchanged.
- [ ] `intact_preserved_report($root,$path,$source)`: the source blob ids come from
      `hash-object --no-filters` (working tree) or `ls-files -s` (index), for the
      report and its round record. It builds one blob-id set from `ls-tree -r <ref> --
      <task review dir>` (HEAD, or the checkpoints branch when it exists, from j-) and
      tests membership, which covers both the same path and a rename. Object existence
      alone never counts. `paths_differing_from_head` is left unchanged.
- [ ] `verify_running`:
  - load every module the caller uses;
  - hash the scripts, the rule-set files `cwf-privgrep` will load, and every `CWF::`
    entry in `%INC`, with `template_refusal` (`GitHooks.pm:165`) over
    `load_template_hashes` (:149) and `compute_file_sha256` (`ArtefactHelpers.pm:58`);
  - refuse an unhashed `CWF::` module or rule file;
  - then install the `@INC` hook `cwf-manage:1063-1068` uses, so a late `require` of
    an unverified `CWF/` module fails;
  - verify again after the scan.
- [ ] Ledger reader for `~/.cwf/privacy/` (dir via `owned_and_private`). An
      unreadable, malformed or symlinked ledger is broken, never empty. Trusted when
      the sandbox is on and the file-tool denies are present; otherwise every
      acceptance addition stops for the owner.
- [ ] `cwf-checkpoint-commit`: after locate (:92-102) and before the closure gate
      (:116-128), normalise locations in the phase file (FR2) and `fix_region` in the
      phase's reports.
- [ ] Tests: `t/cwf-privgrep.t`, `t/privacy.t`. `t/privacy.t` covers:
  - each settings-file kind (empty, invalid JSON, group-writable, a device → error);
  - `external` from the project layer (refused);
  - an unstaged `base-path` edit not redirecting the HEAD read;
  - the ledger with the sandbox off (not trusted), and a malformed ledger (broken);
  - a `redact` timeout (broken, not clean);
  - an unhashed module, a modified core rule file, and a late `require` (all refused);
  - a modified report at an existing path (refused), and a renamed unchanged report
    (passes);
  - an Author Response with a private location closing at checkpoint.
  
  The scanner contract test (e-) also lives here.

### Part 2: preservation, owner route, clean tree, then the commit check (C7, C3, FR4, C4, C5, D-O6/D-O7) — ≈950
In this order; nothing turns the check on until the tree is clean and reports are
fixed before sealing.
1. [ ] C7 in `preserve_lens`, capture (a timeout falls back to REDUCE and says so) and
       `review-report-preserve`, so this part's own round reports are fixed before
       they are sealed.
2. [ ] `cwf-privacy-accept`, owner-run with `!`:
   - `--id` must be 16 hex; control characters are refused in `--glob` and `--reason`
     (`record_free_text_ok`);
   - the parsed fields are echoed and a typed confirmation is read by
     `CWF::IO::read_tty_line` (`IO.pm:342`); with no terminal it refuses, as the
     waiver `--write` does (`glossary.md:822-830`);
   - a glob matching every path needs a second, explicit word;
   - it appends to the record, stages it and writes the ledger; `--baseline` runs
     `cwf-privgrep baseline` and ledgers the set.
3. [ ] Grants, file-tool denies, and the `TrustFiles` plugin.
4. [ ] Clean-up (FR4):
   - run `cwf-privgrep` over the tree, fix clear findings by the in-place write;
   - hash-tracked files are edited by hand, then their entries updated;
   - the owner approves one set with `! cwf-privacy-accept --baseline`;
   - preserved reports in history are listed for the rewrite (FR1d).
5. [ ] `cwf-privacy-check --staged|--message=<file>`: `verify_running` first; core
       refusals (a ledger miss, a lowered `privacy.*` in `cwf-project.json`); exits
       0, 1 or 2.
6. [ ] `cwf-checkpoint-commit`, after the closure gate:
   - compose the message and write the composed, encoded bytes to a private temp file
     (removed on every exit path);
   - stage the phase file and run the `git add -u` loop (:137-168), now above the
     status write (:134);
   - run `cwf-privacy-check --staged` and `--message=<temp file>`, and exit 5 on
     refusal with nothing else changed. This in-process check is kept beside the hook
     parts because it refuses before anything is written, and it covers installs
     without hooks;
   - then write the status through `end_guard`, re-add the phase file and commit;
   - if `git commit` fails (a hook refusal, anything else), run `end_guard_undo`,
     re-stage the restored phase file, and exit 1 (documented: a hook's own refusal
     shows as exit 1 with the hook's message); if the undo itself fails, warn and name
     the manual repair (the status line, `/cwf-current-task push`).
7. [ ] Hook templates and stubs; the `cwf-project.json` `privacy` block; backlog
       entries.
- [ ] Tests:
  - AC1, AC1b, AC1c;
  - a refusal leaves the phase In Progress with the stack unchanged, both by the
    pre-status check and by a commit-msg refusal, and after the latter the index copy
    of the phase file reads In Progress;
  - a TAB or newline in `--reason` is refused; no terminal → refused;
  - `TrustFiles` denies a Bash call naming each of the three paths in each spelling,
    allows one naming `~/.cwf/best-practices.json`, still denies an immediate
    identical repeat, is not disarmed by a project-local `"active": false`, and fires
    with no layer file present.

### Part 3: privacy step, lens, discard (C2, C6, D-O8) — ≈1000
- [ ] C2 in the producer (not under `--probe`); exits 5 and 6 and their handlers;
      `fix_region` in reports inside the window's excluded review run directories.
- [ ] `cwf-review-round-discard --family=<plan|changeset> --phase=<phase>
      --run-key=<key>`, owner-run with `!`, typed confirmation:
  - the directory is built by `CWF::Common::preserved_run_path`/`preserved_rel`
    (:789-812), which check family, phase and key against `$RUN_KEY_RE` (:764), then
    `lstat`ed, following no symlink;
  - refuses unless the current scan finds a *private* term in that round's preserved
    reports, naming each one; refuses a round an owner disposition names;
  - first adds the key, digest-sealed, to the phase's record with kind `discarded`,
    which `_round_count` counts; then removes the ref from `CWF::TaskPath::cwf_ref`
    with `update-ref --no-deref -d <ref> <old-oid>` as `checkpoints-branch-manager`
    `sweep_refs` (:210) does, and the directory. A re-run on a key already recorded
    with its directory present resumes the removal.
- [ ] Agents, the lens roster and the docs above.
- [ ] Tests:
  - AC2, AC3;
  - AC4: a *private* answer → stop → discard → redo; the discarded round still counts
    toward the limit, and the redone round closes and can be waived;
  - `--probe` leaves the tree byte-identical;
  - a phase with no Privacy section is refused at closure;
  - a forged `--run-key` (`../x`, a symlink) is refused;
  - a failure injected after the record write leaves the round counted, and a re-run
    completes the removal.

### Part 4: `cwf-history-scrub` (C8) — ≈800
- [ ] `rewrite <origin> <dest>`: clone, list the old objects, take the baseline and
      scan; then stop, or rewrite with `hash-object -w`, `mktree` and `commit-tree`;
      refs move last.
- [ ] Remap and recompute over the record fields below; `verify`.
- [ ] Tests: AC6, AC6b on a fixture repository; the rehearsal on a clone of this
      repository is in g-.

## Record fields the rewrite must handle (C8, FR5b–c)
| Field | Hashes | Writer → verifier | Rewrite |
|---|---|---|---|
| round `start`/`end`/`head` | tree, tree, commit ids | `review-report-preserve:755-771` → `_round_parse` | remap |
| round `masked` (v2.1 plan) | sha256 of the masked plan file | `plan-mechanical-check:255` → `security-review-changeset:1756` | recompute under guard |
| round `ignored` | `ignored_digest` (`Validate/Security.pm:464`) | `review-report-preserve:745-750` → `TaskState.pm:4068,4129` | recompute under guard |
| round `lens … body <len> <sha12>` | `body_bound` | preserve step → `cwf-record-finding-resolution:185` | recompute under guard |
| round/resolutions/migrated-or-discarded `digest` | `record_digest` (`ArtefactHelpers.pm:95`) | composers → `TaskState.pm:1547,1740` | recompute last |
| resolutions `finding <sha12>` | sha256(label) | `compose_resolutions` → `round_labels` | unchanged unless the label is redacted |
| disposition `digest-of-round` | round's `digest` | `TaskState.pm:4997` → `owner_round_record` :3271 | recompute after round |
| `Review Anchor`, `Baseline Commit` | commit ids | `anchor_set` :954 | remap |
| `Off-record evidence` | `_marker_digest` :6262 | :4615 → :3149 | recompute under guard |
| `Plan revision reviewed` | blob id of the plan | :2465 | remap |
| `refs/cwf/<task>/<run-key>` | ref → tree | `keep_end_alive` :1283 | move to the new tree |

Run keys (`sha12(rev)-epoch`, `Common.pm:881`) are directory names, so they are never
remapped (a rename would break every reference). FR5b lists them as known
abbreviations.

## Code Changes
### Before (`cwf-checkpoint-commit`, :134-180)
```perl
end_guard(... status_set Finished ...);           # :134
system('git', 'add', '--', $wf_file);             # :137
system('git', 'add', '-u', '--', $dir) for @review_dirs;
system('git', 'commit', ...);                     # :180
```

### After
```perl
my $msg     = compose_message(...);
my $msg_tmp = write_private_temp($msg);           # removed on every exit path
system('git', 'add', '--', $wf_file);
system('git', 'add', '-u', '--', $dir) for @review_dirs;
for my $mode (['--staged'], ["--message=$msg_tmp"]) {
    my $rc = system { $privacy_check } $privacy_check, @$mode;
    exit EXIT_PRIVACY if $rc != 0;                # 5; nothing written yet
}
end_guard(... status_set Finished ...);
system('git', 'add', '--', $wf_file);
if (system('git', 'commit', ...) != 0) {
    CWF::TaskStack::end_guard_undo(...)           # status first, then push_task
        or warn_manual_repair(...);
    system('git', 'add', '--', $wf_file);         # index matches the restored file
    exit 1;
}
```

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Risks
- Four review windows against the three-round limit: the fourth round needs the
  owner's re-review (owner, d- round 1).
- The trust files rest partly on model guardrails beyond the tool-check rule (owner,
  accepted risk pending evidence).
- privgrep drift, made wider by the port: the contract test is the only control.

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Review: implementation

Run key: `e0c8c045c747-1796138581`

### Best-Practice Review

**State**: findings

Summary: earlier best-practice findings stay applied; the path-comparison helper gains an optional fourth positional ref argument where Perl practice calls for a named option, and its HEAD-only name becomes inaccurate

Report: `implementation-guide/317-feature-privacy-reviewer-and-privgrep-pre-commit-hook/plan-reviews/implementation/e0c8c045c747-1796138581/best-practice.md`

### Improvements Review

**State**: findings

Summary: the preserved-report check extends a shared same-path helper when the blob-set lookup it also needs already covers that case; owner-run commit scans get a timeout plus a raise-only setting and a measuring step that only the unattended capture hook needs; an empty user settings file is a special case contradicting the invalid-JSON-is-an-error rule

Report: `implementation-guide/317-feature-privacy-reviewer-and-privgrep-pre-commit-hook/plan-reviews/implementation/e0c8c045c747-1796138581/improvements.md`

### Misalignment Review

**State**: findings

Summary: trust-file Bash rule placed in the tool-check plugin whose denies a repeated identical command bypasses; Author Response fixer has no body bound to find the region's end; status-and-stack undo has no home in the task-stack module and its order is unstated; round discard re-derives the preserved run path helper

Report: `implementation-guide/317-feature-privacy-reviewer-and-privgrep-pre-commit-hook/plan-reviews/implementation/e0c8c045c747-1796138581/misalignment.md`

### Robustness Review

**State**: findings

Summary: on a failed checkpoint commit the restore leaves a Finished status staged, says nothing about its own failure, and hides hook privacy refusals behind exit 1; the code snippet checks the caller's optional input file instead of the composed commit message; round discard deletes before recording, so an interrupted run uncounts the round from the limit

Report: `implementation-guide/317-feature-privacy-reviewer-and-privgrep-pre-commit-hook/plan-reviews/implementation/e0c8c045c747-1796138581/robustness.md`

### Security Review

**State**: findings

Summary: the planned deny rule for the privacy trust files inherits the tool-check plugin's retry-once bypass and a kill-switch a session can edit, so one retry or one edit disarms it; it also matches only the tilde spelling of the home paths

Report: `implementation-guide/317-feature-privacy-reviewer-and-privgrep-pre-commit-hook/plan-reviews/implementation/e0c8c045c747-1796138581/security.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
*To be filled upon completion*

## Lessons Learned
*To be captured during implementation*

## Review: Owner Choice (Re-review)

**State**: re-review

owner-chose-re-review

```text
round 32d1ca07e9a0-1796136577 digest-of-round b015d200e3c5
superseded re-review
digest 2bc8e6516c35
```
