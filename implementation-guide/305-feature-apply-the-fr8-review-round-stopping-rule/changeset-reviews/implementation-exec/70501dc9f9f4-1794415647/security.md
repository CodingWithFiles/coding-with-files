<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: security   Phase: implementation-exec   Task: 305
     Window start: 70501dc9f9f4f74857220b137b46897ca31bf470   Run key: 70501dc9f9f4-1794415647
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response
- security-1: applied — the integrity count now diffs the working tree against the round end, not E, and is read whenever the probe returns detail, so neither an exclusion nor files 0 hides it.
- security-2: applied — the JSON omits the free-text detail; condition is a closed-set key.
- security-3: applied — ignored_digest and _manifest_at drop the git location variables.

## Security review: Task 305, implementation-exec changeset

I read the whole changeset at `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-305/security-review-changeset-implementation-exec.out` and checked it against `security-review.md` § "Threat categories" (a)–(e). I also read the surrounding code in `security-review-changeset` (`probe_measure`, the E-tree build and its exclusion reset), `TaskState.pm` (`_probe_post_round`, `_one_cause`), `Validate/Security.pm` (`verified_paths`) and `cwf-record-finding-resolution`. There was no prior round. The empty new-file entries for root dotfiles and `.claude/{hooks,routines,workflows,…}` are the sandbox's null-routed bind mounts, so I did not count them as content.

**(a) Shell injection.** Every new spawn uses list form: `git check-ignore -z --stdin` via `capture_cmd`, `ls-tree`/`cat-file` via `pinned_git`, `rev-parse` and the `diff --name-only -z` calls via `capture_git`/`$live`. Manifest paths reach git only as `:(top,literal)` pathspecs. I found no shell parsing anywhere.

**(b) Git output and input validation.** All new git output is read with `-z` and split on NUL, and check-ignore takes NUL-separated stdin. The new record grammars (`$LENS_DETAIL_RE`, `$ROUND_LIMIT_RE`, `$ROUND_IGNORED_RE`, `$SECURITY_LINE_RE`) are anchored, `/a`, and bounded. `--finding` is still pinned to `<lens>-[1-9][0-9]*`, so `$n` is always defined. `author_response_line` uses `\Q$label\E:`, so `security-1` cannot match `security-10`.

**(c) Prompt injection.** The design's main control holds: the reason for a `dropped` flag is read only from the author's region between the stub and the body bound, and the bound is hash-checked against the round record. A line in the reviewer's own body therefore cannot supply a reason. The `note agent-closed` labels and the control/refusal lines are built from validated tokens and pass through `_one_cause`/`one_line`. One weakening is finding 2.

**(d) Environment variables.** The new code adds no env-var inputs. Finding 3 is about inherited git location variables.

**(e) Pattern risks.** Manifest `path` values are not validated by `verified_paths`. `integrity_set`/`ignored_digest` use them only for `-l`, `realpath`, `lstat` and hashing. Symlink targets are kept only when inside the root, and a `..` path makes git exit 128, which becomes `unreadable`. Safe here because these paths are only read, never written or deleted. Audit any future caller that writes, chmods or deletes through `integrity_set` output.

The fail-closed handling is otherwise sound:
- `limit_decision` turns every die into `owner/unreadable`.
- `integrity_set` dies on a missing or invalid manifest, and the callers catch only `$MANIFEST_FAILURE`.
- `lstat_class` treats an unknown file type as unreadable.
- Security designations can only be added, never removed.
- `dropped`, `backlog` and g-phase `applied` on a security finding all go to the owner.

Finding 1 is the exception.

## Findings

1. **The post-round integrity check misses changes in excluded paths, so an agent close can proceed past them.** Two defects combine:
   - (i) In the probe, E is built *after* `capture_git('reset', '-q', $anchor, '--', @reset)` (`security-review-changeset` ~775–782), so every path an active exclusion rule matches is reset to the round end. `integrity_changed` then diffs `$tip..$end_tree`, which cannot see a worktree edit to such a path. Its own comment ("Measured apart from the changeset's membership, so no exclusion hides one") is therefore false for the worktree side.
   - (ii) `_probe_post_round` (`TaskState.pm` ~3289–3292) returns the `integrity` field only `if $1 > 0`. When `files` is 0 it returns `(undef)`, and `_limit_decision` steps 8–9 run only `if (defined $class)`. Both `integrity <n>` and `integrity unreadable` are discarded whenever no non-excluded file changed. This also contradicts the comment "A manifest that cannot be read is `unreadable`, never 0", and the probe tests already produce `files 0 … integrity unreadable`.

   The combined effect: if an active exclusion rule matches an integrity-relevant path, an edit to that path after the round is invisible. This holds whether the edit is staged or not, because `files` also excludes `@body_specs` on the index side. The phase then agent-closes on a hashed script or instruction file nobody reviewed. The exclusion floor protects only the wf file and `cwf-project.json`. A project-configured rule such as `**/*.md` or `.claude/**` would cover hashed `.cwf/docs` or agent files.

   Fix: in `_probe_post_round`, return the change class when `$1 > 0 || $4 ne '0'`, and handle `unreadable` there. Compute `integrity_changed` against a tree written *before* the exclusion reset, or against the worktree directly. Add a test with an exclusion rule covering a manifest-recorded path.

2. **The agent-read status JSON now carries free-text `detail`, and a comment claiming it carries none sits above that code.** `limit_code_review_json` was inserted between `code_review_json`'s comment block ("FIELD BY FIELD … The reader returns no reason text by construction, and this names no field that could carry one") and `code_review_json` itself (`status-aggregator-v2.1` ~674–682). The new function emits `detail`, a one-lined die/cause string. Safe here because `detail` is built by helpers from validated record tokens, round keys, lens names and config-problem text. Audit future uses if any cause starts to include file or report content. Move the comment back onto `code_review_json`, and on the new function say explicitly that `detail` is helper-composed.

3. **The inherited git environment is cleared for some new git calls but not others.** `_limit_decision` deliberately unsets `@GIT_LOCATION_VARS` for its `rev-parse`, and the probe is spawned with them unset. But `ignored_digest` (`capture_cmd` for `git check-ignore`) and `_manifest_at` (via `pinned_git`) inherit `GIT_DIR`, `GIT_WORK_TREE` and `GIT_INDEX_FILE`. Safe here because neither runs inside a git hook today. Even so, a digest computed with one set of these variables and compared against one computed with another reads a different repository's ignore rules or index. Audit any future caller in a hook, or anywhere these variables may be set, or pass `unset => \@GIT_LOCATION_VARS` in both helpers.

```cwf-review
state: findings
findings: 3
security: 1,2,3
summary: at the round limit, a change after the round to a hashed or settings file goes uncaught when a project exclusion rule covers that file, because the probe resets excluded paths before measuring and discards the integrity count whenever no other file changed, so the agent can close the phase on unreviewed script edits
```