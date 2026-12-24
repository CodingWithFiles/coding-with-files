# Security ratings of the backlog

Every entry of `BACKLOG.md` when Task 340 rated it: 377 entries, 4 of medium impact, 39 of low,
none of high, 334 no security issue. The levels are the glossary's "security impact".

How it was done: the title and opening of every entry were read, and the whole text of the 79 that could be a
security issue. The rest were also searched for security wording. The code was checked where an entry looked
out of date, not for every low rating.

## Security issues

| UID | Outcome | Impact | Title | Reason |
|---|---|---|---|---|
| `G0LgyWuvMrG3c_qsFEuPsg` | security issue | Medium | Trusted tool-check layer is never re-checked at the point of use, and the obvious fix disarms the plugin | A trusted rule file under ~/.cwf is run as code on every bounded Bash call; its owner and mode are checked when written, never when read. Needs a file that others can write |
| `w49DCgJXhahuKeL0PGfwTg` | security issue | Medium | Agent backlog flag settles a security finding below the round limit | Fixed by this task: the agent could clear a security finding with any backlog entry, and nothing said so |
| `Ypklz6V7FSfMD5flo_A09w` | security issue | Medium | The v2.2 migration's git status runs programs from the target repo's config | The migration, run by the owner outside the sandbox, starts programs named in the target repository's own git config |
| `kIW4JJUyvk6Qq3uYOd_7Wg` | security issue | Medium | Inspect what a preserved review report quotes before it is committed | A reviewer that untrusted text has led to quote a secret has it committed as written, and published by the next push. The privacy rules look for no secrets |
| `K8FN2TAIyMj2MlC-LKn-Zg` | security issue | Low | Alignment provenance 'cwf' is assigned by path, not by hash-recording | A project's own file under .cwf/docs is shown to reviewers as shipped and hash-checked; its author can already write the tree |
| `Hf8pSOX7vNh5Mgy_qNAFjw` | security issue | Low | Path B redaction loss is an injection-surface widening, not only a context cost | A reviewer's text, which quotes untrusted content, can reach the main session unfiltered |
| `XN55viU2sEOIqKdCucN6Vg` | security issue | Low | security-review.md's path-canonicalisation guidance names rel2abs, which is lexical only | The security guidance names a path check that does not resolve symlinks |
| `Bxe0CyoVg6Cz_fp2alB-yQ` | security issue | Low | Decide what a checked-in tool-check layer may do: deny-everything regex and surgical enabled:false | A cloned repository's rule layer can switch off a user's own rule; such a repository also ships the hooks themselves |
| `yCm6SxMG0gIxjeD7pLf_Jg` | security issue | Low | Add a minimum deny baseline to settings.json, then re-weigh the five reviewer Bash grants | Five reviewers that read untrusted text hold Bash with no general deny list below them |
| `PkWBZRPLGgHD2ZPCFa3u5w` | security issue | Low | Register the remaining binding .cwf/docs files in script-hashes.json | Some docs that direct the agent have no recorded hash, so validate does not report a change to them |
| `qe-WBRYW0bxrMTSmUa35YA` | security issue | Low | Give the FR5 instruction boundary a survivability control, not only detection | Nothing notices when a poisoned earlier report makes a later reviewer say it found nothing |
| `rMkM8Qtf3SPyUuevuIeBFg` | security issue | Low | A script-hashes.json entry deletion must cite the file's removal in the same commit | Removing a manifest entry silences validate as well as repairing the file would; whoever can do it can also change the hash |
| `yH0EP_OiNXl7mJHf18bNaQ` | security issue | Low | Project-local tool-check layer is trusted by path, with only .gitignore keeping it untracked | A project-local rule layer committed by force would run its Perl rules for every collaborator; needs commit rights |
| `EWlew67YzULb2QV26Xrw7w` | security issue | Low | Review anchor can start a phase window after that phase's own committed content | v2.1 tasks only: a phase file's own committed text can fall outside its review window |
| `lJCpOogiIQ2bURRfapZU8g` | security issue | Low | Review-record shape is inferred from a heading, so a plan-phase file can evade Report: corroboration | v2.1 tasks only: leaving out one heading avoids the check that a plan review's report exists |
| `uiHpmKSvQJ_GY9yWDnq_9g` | security issue | Low | agent-scope drift report never reports activation, so a disarmed host looks clean forever | The upgrade report does not say that the subagent limit is switched off; whoever runs that host switched it off |
| `qSkXkkdXGO0uELm6DEEp9Q` | security issue | Low | Pool-hop containment is guarded only at laydown, not at task creation | Creating a task would copy a template that is a symlink out of the tree; laydown already refuses one |
| `PXAmKa9XQ911ogXxq3Ho_Q` | security issue | Low | Artefact dest allowlist is a prefix match where its comment claims exact | The write allowlist also accepts names that start with an allowed file name; its paths come from the recorded manifest |
| `S0-bg5JuAQ_cbYn49IJCJw` | security issue | Low | Skill bodies bind agent behaviour but no skill file is hash- or install-registered | Skill files have no recorded hash, so validate does not report a change to them |
| `ivF_Z84lfz9sRhkQmcoGpQ` | security issue | Low | A configured clean filter can erase a changed file from the security changeset, its path list and its cap count | A git filter in the owner's own config can hide a working-tree change from the uncommitted-work checks; committed content is compared without it |
| `d2u-xbCHATnatQ-MRSTNQg` | security issue | Low | A seed-rule change never reaches an already-seeded operator, and nothing detects it | A corrected seed rule never reaches a host that is already seeded, and nothing says so |
| `h_WCDBTih7IKY48YDZBWKw` | security issue | Low | security-review-changeset diff invocations still lack the per-invocation attribute hardening | Some name and count diffs lack the flags that turn off configured diff programs; the reviewed text has them |
| `LCwQj6PBdMhjpmJNG2VopQ` | security issue | Low | Decide whether ledger-absent should gate phase closure | A phase closes with the late-report refusal off; one line says so |
| `elmI1HhIUI13aRmFJo5LWQ` | security issue | Low | permissions.deny is advisory against the agent: one wrapper defeats it and the agent can edit the rule | A deny rule stops only the plain form of a command, and the agent can edit the rule |
| `tV--U5nD6VdbP9YIOhlg9Q` | security issue | Low | Relocate CwF hook scripts outside the repo so hooks become prevention, not only detection | Hook scripts lie inside the repository, so a session can change one; validate finds it afterwards |
| `ncq0LKmms2fBUDi-4jjwdg` | security issue | Low | Lens review evidence is unbound: the integrity mechanism protects the record of absence, not the records claiming a review happened | v2.1 tasks only: hand-written review states are not bound to any report. v2.2 rounds are sealed |
| `K7AG8kh8N9IxIUHQeIwPUw` | security issue | Low | Diagnostics routed to the scratch-base log are not named by any reader-facing pointer | The docs do not name the second log, where a planted symlink at the first one would show |
| `L5EbpWUXQiIbLgnP6CHHJg` | security issue | Low | Record run-attribution as a parsed field and refuse closure unless it is ok | The late-report refusal can be off without stopping a phase from closing (same weakness as "Decide whether ledger-absent should gate phase closure") |
| `FesuOXWeA-7nASvarMtOpA` | security issue | Low | A preserved findings copy is trusted without the capture record | A preserved report changed between hand-back and sealing is not checked against the capture record |
| `bg1XUJmkXDA5Hf7rBBFhRw` | security issue | Low | Bind the capture hook scratch report write to its directory | The unsandboxed capture hook could have its write redirected by a directory swapped at the right moment |
| `ujOYFsaoqIOCLnv-QcZUiw` | security issue | Low | Bound the capture hook reads of cwf-project.json and the context block | A very long line, or a planted FIFO, could stall the capture hook |
| `rpJDEZjKwhJWteMXIgvGdw` | security issue | Low | Guard skill-argument composition with a PreToolUse hook | Only the skill's text keeps odd characters in an argument out of a composed command |
| `-ECKg6GQskV6FaiNgLCMkg` | security issue | Low | One heading and field-line character rule, bidi controls included | Headings accept characters that change how text is displayed |
| `O6kf8eNe8Txd3R0M_B8DQg` | security issue | Low | diag_path passes C1 control characters | A directory name with a C1 control character reaches the terminal unmarked |
| `Hhn2DMgtTatysvPqBsf9Fw` | security issue | Low | Task slug grammar accepts any character on read | A task directory's name may hold any character when read, so each message has to mark them |
| `f514kYOTXZwn6WXq7OzU9g` | security issue | Low | Resolve symlinks in validate_write_path_allowlist | The write allowlist does not resolve symlinks; its paths come from recorded manifests |
| `AQQ2w3g1wV_u5Ry9cuHMKw` | security issue | Low | cwf-check-tree-symlinks misses chained links and passes a missing root | The source-tree check misses a chain of symlinks; a hostile source already controls the installer |
| `W1a1FMPxnpaN8vfvC1acKg` | security issue | Low | Planning guard: read the knob before loading CwF, so a library failure honours it | The planning write guard lets the tool run when it cannot load its library (owner's decision in 303.1) |
| `D7sFlcGfCOzr_1hxHT7ytw` | security issue | Low | Review round snapshot trees take in untracked root dotfiles | v2.1 tasks only: an untracked file such as .mcp.json can be stored in a local git object |
| `izgWZxT_eaWJEPhBG4f5cg` | security issue | Low | security-review-changeset reads the main checkout's task directory from a linked worktree | Run from a linked worktree, the review helper can judge the main checkout's records |
| `FhA-TaKPDbj_j3nTXIXZsQ` | security issue | Low | pretooluse-payload-capture writes Bash payloads in plaintext outside the per-user scratch area | When switched on, payload capture writes commands as typed outside the usual scratch area, in a private directory |
| `cIupsFKJvVTk-2MDWS7Fmw` | security issue | Low | Verify the installed release against a signed tag before treating vendored files as upstream | A planted file can be set aside from review by pointing .cwf/version at a forged commit; that change itself is still reviewed |
| `1mFZm_cVsQODXNaRR3jB0Q` | security issue | Low | versioning.last_released and CWF::Common::parse_semver accept a trailing newline and non-ASCII digits | Fixed by this task: a version with a trailing newline or non-ASCII digits was accepted |

## Not security issues

| UID | Outcome | Impact | Title | Reason |
|---|---|---|---|---|
| `8xnWb99V5KOCeVfK_qb6Vw` | not one | - | `delete` echoes commit subjects unrendered | Fixed since: the subjects are now shown through display |
| `GDUWZJSG7p25e1LL45_deA` | not one | - | Task 292 review findings held for the owner | nothing in it weakens a protection or exposes private data |
| `1s6kUdDPasfr2Q44GXG8_Q` | not one | - | Task 283.2 review findings left open | nothing in it weakens a protection or exposes private data |
| `qqdyjlD7CX0aP6vSS-8U9Q` | not one | - | Task 257's test plan closes falsified by its own execution | nothing in it weakens a protection or exposes private data |
| `1QFICZsOyxJFOyJE-XvTqA` | not one | - | Decomposition check has no reviewability signal | nothing in it weakens a protection or exposes private data |
| `9ErdwrOR8XBPQip86b7-vw` | not one | - | `Devel::Cover` as a discovery instrument for helper scripts | nothing in it weakens a protection or exposes private data |
| `pjiQoUzUJDdpb95P7rNPrA` | not one | - | `Perl::Critic` under `xt/` with a security-focused theme | nothing in it weakens a protection or exposes private data |
| `5KEr19AiDOl6uO8xsr-KGg` | not one | - | Integrity demos should run against a throwaway clone, not the live tree | nothing in it weakens a protection or exposes private data |
| `jOwAXk_22yKjxOhNsofvtw` | not one | - | Fresh-session exec-review-redaction spike and gated --dir retirement | nothing in it weakens a protection or exposes private data |
| `pUeLmdwJGmg5xzwWHY9RFg` | not one | - | Make the exec-review capture path unique per concurrent run | The second report is refused and logged, not lost unnoticed |
| `jMKSvdh-bylnkpRonYBbaA` | not one | - | Add write-outcome checks at the two exec-review-capture write sites | nothing in it weakens a protection or exposes private data |
| `275zy9OMbwASarxUftiJZw` | not one | - | Task 219 cross-project friction remediation (14 seeded follow-ups) | nothing in it weakens a protection or exposes private data |
| `fAeeIQqNRSZw-f69BhQjgQ` | not one | - | plan-mechanical-check — warn on hashed path missing script-hashes.json disclosure | nothing in it weakens a protection or exposes private data |
| `OvXHRrvuzIrraK6G0CiGNw` | not one | - | Converge the three symlink-safe atomic settings-writers | nothing in it weakens a protection or exposes private data |
| `o_lNIguC69rWQq6rqjgYcg` | not one | - | Align security-review-classify discovery mode with its sibling helper's interface | nothing in it weakens a protection or exposes private data |
| `wtD3Y_mfiXUQshAsN7tDxA` | not one | - | Path-resolution audits must cover generated artefacts and all path surfaces | nothing in it weakens a protection or exposes private data |
| `0V8zHvxjFcryHsIbBUcz4w` | not one | - | Convention note — `effort`/`model` values on hash-tracked guard agents carry security weight | nothing in it weakens a protection or exposes private data |
| `ugCuHsLGFZbdaTL9H_tHBg` | not one | - | Generalised agent-frontmatter unknown-key linter | nothing in it weakens a protection or exposes private data |
| `7hwsZe7yUIv2eVhpKWFUyQ` | not one | - | Add a lost-uncommitted-work recovery runbook | nothing in it weakens a protection or exposes private data |
| `RQi6kPXvds08camhgwoBGQ` | not one | - | Security-review convention — verify tool-rule semantics against live output | nothing in it weakens a protection or exposes private data |
| `BCy_5ffagIQgzO8YC-s4CQ` | not one | - | Add a "workflow" keyword-disambiguation guard | nothing in it weakens a protection or exposes private data |
| `GYkCowSTlnLgeJT82SbQ2Q` | not one | - | Mechanical detection of `echo "EXIT: $?"` / `echo "exit=$?"` bash habit | nothing in it weakens a protection or exposes private data |
| `pIvkb48WL5wBydlCqj6uJQ` | not one | - | Tighten AC4-style grep gates to "metadata position only" | nothing in it weakens a protection or exposes private data |
| `PetvpnycpU7-nR-b8rZt7w` | not one | - | Adopt CWF::Options for backlog-manager argument parsing | nothing in it weakens a protection or exposes private data |
| `TT8pJZyS963kalkhHb7LPw` | not one | - | Collapse parse_backlog_tree/parse_changelog_tree into single parse_tree($path, $kind) | nothing in it weakens a protection or exposes private data |
| `lXwRGWvCXCeX1W3tvdblsg` | not one | - | Backfill **Baseline Commit** field in in-flight tasks' a-task-plan.md | nothing in it weakens a protection or exposes private data |
| `Eh99hclCOyWGr5kXaSW1wQ` | not one | - | Extend security-review-changeset shebang interpreter regex | nothing in it weakens a protection or exposes private data |
| `sYjwA55jGAbGUktPGtUFXg` | not one | - | Adopt `File::chdir` for test scaffolds that change directory | nothing in it weakens a protection or exposes private data |
| `0A_70_5KgtDu67uOHdj8yw` | not one | - | Standardise Placeholder Syntax in Remaining CLI Docs | nothing in it weakens a protection or exposes private data |
| `GZ6NDskexxAFj9HM83f_7Q` | not one | - | Add Slug Generation Helper Script (`cwf-slug`) | nothing in it weakens a protection or exposes private data |
| `j9H8pt6ZFR2ETVjFSracXA` | not one | - | Lift `die_msg` to a Shared `CWF::Common` Module | nothing in it weakens a protection or exposes private data |
| `0xJot6bjXuWXJQh73K2gug` | not one | - | Codify the `main() unless caller();` Testability Convention | nothing in it weakens a protection or exposes private data |
| `d9dsu67fqg669cnmvqWBBQ` | not one | - | Replace cwf-extract Skill with Helper Script | nothing in it weakens a protection or exposes private data |
| `2uj8DdhQSzq0nqAAhVbBTQ` | not one | - | Lightweight Rollout/Maintenance Templates for Internal/Developer-Tool Tasks | nothing in it weakens a protection or exposes private data |
| `TMvuFE4r8uM_MA0neDgbuA` | not one | - | Comprehensive Dead Code Audit for CWF Library Modules | nothing in it weakens a protection or exposes private data |
| `gsDySnHxHDpy10njx31wlA` | not one | - | Create Perl Idioms Documentation | nothing in it weakens a protection or exposes private data |
| `2WBmIOC0apAGcQrjXK-IFA` | not one | - | Add "Skipped-If" Conditional Logic to Workflow System | nothing in it weakens a protection or exposes private data |
| `4BdNteONAUi9wT6_AaF-7A` | not one | - | Create Integration Test for Inconclusive Inference Scenarios | nothing in it weakens a protection or exposes private data |
| `J8EZeRykaZDwAFLgONivuQ` | not one | - | Create Verification Test Pattern Templates | nothing in it weakens a protection or exposes private data |
| `5NA9PzjsX4sjiR0T7lxoqQ` | not one | - | Add Material Changes Review to Phase Commit Checklists | nothing in it weakens a protection or exposes private data |
| `lskKtVNoEucjPvgwjX_AzA` | not one | - | Add Baseline Verification Step to Implementation Planning Templates | nothing in it weakens a protection or exposes private data |
| `IwNx6LaXAicJhxigCndaEA` | not one | - | Test Edge Cases for Task Context Inference System | nothing in it weakens a protection or exposes private data |
| `czf3mjPV3o3_NMf4PCdCkQ` | not one | - | Add Status Calculation Overview to Workflow Documentation | nothing in it weakens a protection or exposes private data |
| `CdZddH5x99cJ2VG3E79hhg` | not one | - | Add Active Maintenance Cost Analysis to g-maintenance Template | nothing in it weakens a protection or exposes private data |
| `mqkVZG1m1WtT88hvODbTlQ` | not one | - | Extract CWF Argument Validation Pattern to Documentation | nothing in it weakens a protection or exposes private data |
| `Csd7T9bi8w8ez7aCC3CCOg` | not one | - | Surface Task-Level Status Label in Status Summary Line | nothing in it weakens a protection or exposes private data |
| `cQyZGWcpkwAzII64NJntiQ` | not one | - | Improve status-aggregator Error Message Clarity | nothing in it weakens a protection or exposes private data |
| `9yk4EPwuKiMA9BGzG3G1qg` | not one | - | Audit CWF Skills for Hardcoded Data | nothing in it weakens a protection or exposes private data |
| `Pkit4RholZxGjoLLaxuFKw` | not one | - | Document Workflow Phase Sequences by Task Type | nothing in it weakens a protection or exposes private data |
| `7JwXF_N74WoZH20htS6aLA` | not one | - | Add Conflict-State Regression Test for stop-uncommitted-changes-warning | nothing in it weakens a protection or exposes private data |
| `DilHfOhMukhj6DCY7Tjf_A` | not one | - | Skill Cross-Reference Linter for SKILL.md / *-extras.md Step Numbers | nothing in it weakens a protection or exposes private data |
| `CHznDd5FieawzdomkIkm0g` | not one | - | Consider parent-agent inline tool-selection rubric | nothing in it weakens a protection or exposes private data |
| `vPrgsZyrFL2QrsGAv_KxiA` | not one | - | Roll intent-CTA description convention to remaining skills | nothing in it weakens a protection or exposes private data |
| `eiTc2ZmFAg_myfeuENUcRw` | not one | - | `/cwf-delete-task` no-arg form — default to topmost stack entry | nothing in it weakens a protection or exposes private data |
| `2CWqciSZLxZGBEn_YUNL3A` | not one | - | Investigate whether cwf-init GIT_ROOT capture is redundant | nothing in it weakens a protection or exposes private data |
| `fj4QnpPqc3S3C8Hex4vuJg` | not one | - | Retrofit create_skill_symlinks with warn-on-stray + die-on-collision | nothing in it weakens a protection or exposes private data |
| `a0XzG0BLurp48EUrYIVKwg` | not one | - | Naming convention for throwaway test branches | nothing in it weakens a protection or exposes private data |
| `jNYmBRpCfCQAb4Uq4uuN5Q` | not one | - | Unify implementation-guide directory-scan helpers across CWF::Backlog and CWF::TaskContextInference | nothing in it weakens a protection or exposes private data |
| `suMZXzQezpYHZyCjsnaxmg` | not one | - | Plan-review or impl-plan should grep existing tests for contract-message strings being changed | nothing in it weakens a protection or exposes private data |
| `XU_FpvZh9e_VyN2IEzfJwg` | not one | - | Migrate cross-doc references to canonical style | nothing in it weakens a protection or exposes private data |
| `AasA1KrBJGNbZ2sY_qkf5g` | not one | - | Promote sleep 1 && git prefix to a referenced convention doc | nothing in it weakens a protection or exposes private data |
| `RafMzr9N__LSUlmNwl39wA` | not one | - | Clarify _score_progress: rename misleading $percentage param and delete stale bell-curve comment | nothing in it weakens a protection or exposes private data |
| `t58yHDZHKmEm-ZC6dhwF9A` | not one | - | Align cwf-extract skill and template-engine extraction guidance to grep+read | nothing in it weakens a protection or exposes private data |
| `EC9uyf1A5wSwFEGiKIJ5GQ` | not one | - | Fresh-session end-to-end corroboration of the cwf-review verdict container | nothing in it weakens a protection or exposes private data |
| `SbQzjucs-LZy6LPsye-IIw` | not one | - | Reclassify rules-inject.txt as consumer-owned; add seed-once artefact strategy | nothing in it weakens a protection or exposes private data |
| `Bt6JSOppcCjjGi_dNY_dGA` | not one | - | README skill-list drift guard (documented vs shipped /cwf-* set) | nothing in it weakens a protection or exposes private data |
| `LN-OdKLWtygbykfsNdYgsA` | not one | - | Retire remaining vestigial version fields (cwf-version, security.version-tracking) | nothing in it weakens a protection or exposes private data |
| `Z-_G_sIgB2bi8A4fYMp8lA` | not one | - | Extend BACKLOG-000 structural contract to CHANGELOG.md (KD5 parity) | nothing in it weakens a protection or exposes private data |
| `9s0TpQRRF7kZ5KBpEHn_eQ` | not one | - | BACKLOG-000 accepted-boundary gaps: unterminated-leading-fence masking and headerless-legacy | nothing in it weakens a protection or exposes private data |
| `D1uEGFOYwvv-_wykSguSVA` | not one | - | Confirm sandbox sets TMPDIR=/tmp/claude and verify denial (Task 199 FR7/D2) | nothing in it weakens a protection or exposes private data |
| `Hm55RzGoG2mfflthMPqLqg` | not one | - | Seed CWF's own bash tool-check rules (checked-in layer) | nothing in it weakens a protection or exposes private data |
| `KxlgHbDkMX8RiUMQkgJv7A` | not one | - | Migrate CWF::TaskPath::branch_exists off the --list glob to an exact-match rev-parse | Correctness of a branch lookup; the shell half is fixed |
| `TQnA1hzhpLFnC_Gqs9Iodg` | not one | - | Add reviewer-concurrency decision to the design-phase checklist | nothing in it weakens a protection or exposes private data |
| `ybrFf9PP3Pyb-e3yJH8hxg` | not one | - | Best-practice resolver: relevance, output format, and live-agent verification | nothing in it weakens a protection or exposes private data |
| `tdA-IQp73uWYBct05R3CIQ` | not one | - | Branding cleanup: CWF to CwF rebrand and retire residual CIG naming | nothing in it weakens a protection or exposes private data |
| `s6_568lrWLFbgusaNvgWIw` | not one | - | Best-practice tags should trigger on task content, not blanket active-tags | nothing in it weakens a protection or exposes private data |
| `AKIzsyAi1SZ0KEnEdgp7PQ` | not one | - | workflow-manager status aggregate percentage weighting | nothing in it weakens a protection or exposes private data |
| `o7hHpW_kn3DhbyY28-UC6A` | not one | - | Shared cached config read in security-review-changeset | nothing in it weakens a protection or exposes private data |
| `AIyh4f2XMd6ZY9ZugDy5Tw` | not one | - | Make CwF aware that sandbox null-routing pollutes git status | nothing in it weakens a protection or exposes private data |
| `F3gyCfBWySgR6gty5wMmGQ` | not one | - | Doc-drift check when a task changes an enforced shape | nothing in it weakens a protection or exposes private data |
| `Urvsy_vW6rVet3vDNCO2sA` | not one | - | Gate j-phase squash on child branch merged-ness (Finished does not imply merged) | nothing in it weakens a protection or exposes private data |
| `7KrnRQBPUj0gudYFKedD5A` | not one | - | Refactor tmp/working-dir handling for Claude Code sandbox compatibility (inside and outside sandbox) | nothing in it weakens a protection or exposes private data |
| `JnVfCxcieX4anSvn8ceQDw` | not one | - | Verify harness auto-approval of redirection/substitution under Bash prefix allow rules | nothing in it weakens a protection or exposes private data |
| `6yAPrBGfjGaNnrgNAX1dxw` | not one | - | Platform-specific scratch base (Linux/macOS/…) | nothing in it weakens a protection or exposes private data |
| `-aW34sqbvxfV03Da6PRLAQ` | not one | - | Standardise command-helpers on CWF::Options for argument parsing | nothing in it weakens a protection or exposes private data |
| `CIEQImJg1DX3g3RmrNL4Sw` | not one | - | Discover a deterministic/stochastic work-allocation framework for CwF | nothing in it weakens a protection or exposes private data |
| `LRkq-MHMa9qWruoZAWtBPQ` | not one | - | Make sibling project E main-versus-subagent distinction explicit | nothing in it weakens a protection or exposes private data |
| `bxq4Mcv1HUYiEK7svVetGg` | not one | - | Provision a read-only database role for analysis work | nothing in it weakens a protection or exposes private data |
| `Ekg7vA78hZb7FHMMUokxxg` | not one | - | Reviewer subagent model pinning — evidence recorded, decision open | nothing in it weakens a protection or exposes private data |
| `5GOK7xK0FTauPdjPFgu_NQ` | not one | - | Corpus-sourced context levers outside Task 238's AR set (context: fork, /rewind, /btw) | nothing in it weakens a protection or exposes private data |
| `oHAAWYjOR9vPnVjI4i0maQ` | not one | - | PreToolUse hook for quiet-command enforcement | nothing in it weakens a protection or exposes private data |
| `VosrGsYMtm-7hW61-P0lAw` | not one | - | best-practice-resolve cannot detect an incomplete corpus registration | nothing in it weakens a protection or exposes private data |
| `JMLzaU-O3tBCZ32BCexV8w` | not one | - | Sweep for deterministic work still being done by the model | nothing in it weakens a protection or exposes private data |
| `m_mlfJUph7ld_bbnCg0R_A` | not one | - | CLAUDE.md names .cwf/docs paths for doc classes without the audience split | nothing in it weakens a protection or exposes private data |
| `hG4gX5uGFCJmQFgWqB91FA` | not one | - | --expect is validated by pattern, not against the CWF::Common roster | nothing in it weakens a protection or exposes private data |
| `nyav0HaoiLDEVbIimwneSQ` | not one | - | Dead-hook pruning should use the manifest, not an -e probe | nothing in it weakens a protection or exposes private data |
| `ekbMgTSltmRpgJ0ge8O93Q` | not one | - | Two-capture-path protocol prose is duplicated across five files | nothing in it weakens a protection or exposes private data |
| `scf8yNLVnZi66jXK2QOllQ` | not one | - | Perl house style vs corpus: return undef, and undocumented public subs | nothing in it weakens a protection or exposes private data |
| `d5PqqJrIlJnBzydkR_J3Ag` | not one | - | Over-cap review defers the code a re-review exists to check | nothing in it weakens a protection or exposes private data |
| `XBQ2Dy47xEyVIts68x1EyA` | not one | - | Hook registration vs script caching is unrecorded in any convention | nothing in it weakens a protection or exposes private data |
| `Yv_KF2hGIzdCW3hxPSm6WA` | not one | - | A manifest entry is a blanket permission grant, unstated | Asks for a doc sentence; the owner-only helpers get no grant |
| `hHtY_NoiWcSigbzPCx9eYg` | not one | - | Task 239 code vs Perl corpus: option parsing and error capture | nothing in it weakens a protection or exposes private data |
| `d2LI32ACVVmBwyxvQo2CtQ` | not one | - | Async review path context cost is unsized | nothing in it weakens a protection or exposes private data |
| `CRqOnJna_b7m-tlAK3Yv3Q` | not one | - | Feed SubagentStop probe findings back to the best-practice corpus | nothing in it weakens a protection or exposes private data |
| `Xks1RPSY8kga2smkgifFmw` | not one | - | design-alignment.md has no canonical-location row for hooks | nothing in it weakens a protection or exposes private data |
| `A3e48shYcpCduyBxqVrz5w` | not one | - | Plan and t/ file TC numbering schemes collide | nothing in it weakens a protection or exposes private data |
| `XW0-iUhEOPjS8pWGhSNuvw` | not one | - | Task-doc phases restate the same design three times | nothing in it weakens a protection or exposes private data |
| `etUbl2rU7fMvnmj8y8WKQw` | not one | - | Contract/skill prose is deferred by the review cap every round and has never been reviewed | nothing in it weakens a protection or exposes private data |
| `QXXo20fjFxkzRg9bU_Ko1w` | not one | - | Correct D7's run-marker threat model — scratch_dir asserts 0700 only on creation | Corrects an old design record; the entry says it cannot be exploited |
| `qgDzLKhhIgyPEgjtDkaKdQ` | not one | - | Live-mutable hook scripts: record as a threat property, not a convenience | Asks for a doc note; the weakness is "Relocate CwF hook scripts outside the repo" |
| `SmrbcWp75qGlpn9TEzGuDg` | not one | - | Align reviewer tool grants within each MAP family so the tools prefix caches | nothing in it weakens a protection or exposes private data |
| `cwtJs3xgutI3bovXIOc7Fw` | not one | - | Settle the ENABLE_PROMPT_CACHING_1H clause Task 240 V1 left unverified | nothing in it weakens a protection or exposes private data |
| `qi2ygxZBAuunQlDdHa-LfQ` | not one | - | Settle how the harness merges deny decisions from multiple PreToolUse hooks | An experiment on how the harness merges hook answers |
| `ZH2QAfdJyfAXrUxs0NrWhA` | not one | - | Give the exec-phase improvements reviewer the trade-off and ongoing-cost prior | nothing in it weakens a protection or exposes private data |
| `rx2T1PFwaekTB6s7qo2LOA` | not one | - | Weigh inverting the improvements reviewer's input — generate the simplest design, then compare | nothing in it weakens a protection or exposes private data |
| `WO8r0tBm2-yH0tGpJ_5hzw` | not one | - | Bring the misalignment reviewer to the same data-not-instructions standard as improvements | The shared rules already say it; this repeats it for one input |
| `JFv9Y_ea7IJXy1ibfKZQ_w` | not one | - | Pin replay fixtures to a commit — a later phase can write the answer into the artefact | nothing in it weakens a protection or exposes private data |
| `PbkSqYj_TUZTqhsL6MeiDA` | not one | - | status-aggregator emits hand-interpolated JSON with no escaping and exits 0 when degraded | Fixed since: the output goes through a JSON encoder |
| `JkmB23s1kH-o41IAw5Ww7w` | not one | - | Elective-tier fetch levers for the alignment set (E1/E2/E3) | nothing in it weakens a protection or exposes private data |
| `KAhKBZ8m8A9EmLUeTKDnkA` | not one | - | The four-tier reviewer-context vocabulary is in circulation but unglossed | nothing in it weakens a protection or exposes private data |
| `UHz6wiC4F17e-6WCDEUB4A` | not one | - | Unrun — behavioural check that a narrow-grant reviewer neither requests Bash nor errors | nothing in it weakens a protection or exposes private data |
| `a4U4UZQaq08C4BjLm-ZYyA` | not one | - | Hop-3 closure fails for the reviewer doc corpus | nothing in it weakens a protection or exposes private data |
| `WYZnF98F3Htxtf-m1z2i7w` | not one | - | The withheld-Bash rule is stated at four sites beyond the five Task 249 removed | nothing in it weakens a protection or exposes private data |
| `kOPv56_2xLgHA7S_sor7EA` | not one | - | `docs/conventions/design-alignment.md` has no canonical-location row for `.cwf/docs/skills/` | nothing in it weakens a protection or exposes private data |
| `K5QTATCL3Qhgl6KAf3kYIQ` | not one | - | Section-citation checking does not reach `implementation-guide/**` | nothing in it weakens a protection or exposes private data |
| `XaYxTb9UiCpCB2afb2yxpg` | not one | - | Weigh a per-agent model: for the ten reviewer definitions | nothing in it weakens a protection or exposes private data |
| `YHevddgZAeW3tsaamRQlVQ` | not one | - | Test isolation guard: a test must not be able to write into the live scratch dir | Keeps tests out of the live scratch directory; what looked like an attack was a test |
| `ER1f2yY80vDeeo3QfsjHuA` | not one | - | changeset-review-capture.log is append-only and unbounded | nothing in it weakens a protection or exposes private data |
| `ZbWZtnvzcr7yGvoZrNnTeA` | not one | - | Stale 40-60k-per-report figure justifies the capture block gate | nothing in it weakens a protection or exposes private data |
| `w5_RgbC0OJZer-x5ghV7ug` | not one | - | security-review-classify --expect has no valid retrospective use | nothing in it weakens a protection or exposes private data |
| `_jEeafYqFDN5C-k8ikgwww` | not one | - | Changeset review verdicts carry no information: 42 of 42 are findings | nothing in it weakens a protection or exposes private data |
| `G9ixIGNJ5etvNjYNE0BfoA` | not one | - | Plan files can restate a shared agent rule more strictly and drop its qualifier | nothing in it weakens a protection or exposes private data |
| `uA1J8sS0LTjivtx3jelJRw` | not one | - | Rename subagent-tool-selection.md once it binds main-loop callers | nothing in it weakens a protection or exposes private data |
| `k7coUBgI8yG2fWaSn7-8ow` | not one | - | Lift the Markdown heading parser into CWF::Markdown so validators use it, not spawn it | nothing in it weakens a protection or exposes private data |
| `xLqk3cwEXSZENdJkmwQYMw` | not one | - | Document which files script-hashes.json tracks, and add a register path | nothing in it weakens a protection or exposes private data |
| `osIi7A0-HD5fFAN9RSBhrQ` | not one | - | Single-source the review reading and recording rules across the three consumers | nothing in it weakens a protection or exposes private data |
| `nyXK3cAJcDqF6L5veWnYgg` | not one | - | Stop-hook pathspecs do not match a preserved report's filename | nothing in it weakens a protection or exposes private data |
| `sZhiRPVbETej3I--P6AQZQ` | not one | - | Enforce the plan-review record with a Stop hook | nothing in it weakens a protection or exposes private data |
| `Tr_1e-A8D2d8lQVX9X909Q` | not one | - | wf-phase Applies-to glob does not match the step files its Applies-when names | nothing in it weakens a protection or exposes private data |
| `YFgtYijhOB8R6-Zv-ayCnw` | not one | - | An NFR may constrain the running system, not the size or shape of the artefact implementing it | nothing in it weakens a protection or exposes private data |
| `JF2tugG6qAW1mF3jWnIFcQ` | not one | - | Consolidate the five wf-layout derivations in security-review-changeset | nothing in it weakens a protection or exposes private data |
| `qe3EBbuoYbmhFPOK_E4yfg` | not one | - | Decide whether tool-check-rules.md belongs in the hash manifest | Done since: the file has a recorded hash |
| `I9hooeZXTPRfX0p40T1vSg` | not one | - | Give agent-scope a user-editable layer surface, as tool-check-seed does for bash | nothing in it weakens a protection or exposes private data |
| `l0UP4aRaCH-PkNN7H2iOPg` | not one | - | Purge the section-sign citation notation from the live surface | nothing in it weakens a protection or exposes private data |
| `fuPsMLIuU4iT2nygcp21Rw` | not one | - | Decide whether .cwf/docs/tool-check-rules.md belongs in the hash manifest | Done since: the file has a recorded hash |
| `k5IjXBtAX6bLr7FdiqhLQw` | not one | - | Per-agent scoping for agent-scope via a slug directory (~/.cwf/tool-check/{slug}/) | nothing in it weakens a protection or exposes private data |
| `yZ30evDwGsSDzcFm0rOiNQ` | not one | - | A design-decision reversal has no dependency check | nothing in it weakens a protection or exposes private data |
| `zKht-xOxcqTL7G59pg42MA` | not one | - | TC-R1b: pin the owner-accepted session-wide deny | nothing in it weakens a protection or exposes private data |
| `UK7ub-TOqcKtNUrJz3nZOA` | not one | - | The agent-scope permitted set's evidence base is prescriptive, not observed | nothing in it weakens a protection or exposes private data |
| `kerUeWQdUKgcC60hl5TpCw` | not one | - | Move markdown-target references to markdown links | nothing in it weakens a protection or exposes private data |
| `kVVF4VpX5FKXDfoW9wS90w` | not one | - | Two independent readers of the same wf review record | nothing in it weakens a protection or exposes private data |
| `Jzqxy77M3rppdBa3y2ja7A` | not one | - | Command-helper argument style has two shapes and no rule for choosing between them | nothing in it weakens a protection or exposes private data |
| `BajdE5pWe7zNx8K00-shWg` | not one | - | cwf-manage fix-security cannot clamp permissions on a file whose content also drifted | The mode is reported, only not repaired |
| `PsYQ7V-PhlPxa8fYYIen5A` | not one | - | anchor-malformed reason token is unreachable; a hand-edited anchor reads as no anchor | nothing in it weakens a protection or exposes private data |
| `riPkRQIHPhli6wIIpgI1xA` | not one | - | Installer's seeder-absent path logs NOTE where the refusal path logs WARNING | Both cases already say that the limit is not armed; only the wording of one line differs |
| `LMjzoNx6IFJ7rMcQDI8Y5Q` | not one | - | Ship transcript-based attribution for observe runs, so payload-capture is not the answer | nothing in it weakens a protection or exposes private data |
| `5u2XbLi4AYz1VlHLirPgXw` | not one | - | Observe records undercount: 14 in-scope Bash calls produced 13 records, cause unknown | A count of records, with no known unjudged call |
| `YxQPMGdE3lOORedfjrTFgA` | not one | - | Reviewers reach for Bash where a tool substitutes, so enforce costs a deny-and-retry per call | nothing in it weakens a protection or exposes private data |
| `raJ3J7acOQJdsHOUb0o8cA` | not one | - | Convention Applies-to globs fail the superset test: tmp-paths.md withheld itself from the changeset that then violated it | nothing in it weakens a protection or exposes private data |
| `WxcYF6MImr2jNjYsM5u6ZA` | not one | - | Ten Validate modules each hand-roll the same violation-hashref constructor | nothing in it weakens a protection or exposes private data |
| `ZYASrGgeQBCsEUGfbN2BeA` | not one | - | Six SHA-256 helpers for one job, and the verifier/producer carve-out is undecided | nothing in it weakens a protection or exposes private data |
| `PFQqWhH0oC6uGbOhVig2TA` | not one | - | The three cwf-version-* helpers duplicate their task-num parsing and state the subtask no-op rule four times | nothing in it weakens a protection or exposes private data |
| `4geZQTPffKjx1HtbpDvR9w` | not one | - | backlog-manager usage strings cluster, but the family is correct; only usage_main can drift | nothing in it weakens a protection or exposes private data |
| `GbaMPrMzzvxSyVG5lH7PLQ` | not one | - | Two `slurp` families across lib and tests, differing in IO layer, and they are not interchangeable | nothing in it weakens a protection or exposes private data |
| `NMD5zah79LI7KHoorO5Wcg` | not one | - | Suite-wide shared test idioms: seven helpers reimplemented across the suite, plus a second fixture-builder family | nothing in it weakens a protection or exposes private data |
| `Ay9FZP-E4w8E6fcjnx672Q` | not one | - | Repeated `subtest` bodies dominate several clusters — probably an extraction artefact, not a defect | nothing in it weakens a protection or exposes private data |
| `-mUSp8lpzpLte2UDBdeBKA` | not one | - | Cluster-derived backlog entries under-enumerate their call sites: verify completeness, not just presence | nothing in it weakens a protection or exposes private data |
| `Yt_5sLTFUpMgi1aBPoSrGA` | not one | - | Add a .cwf.local/ override root for shipped artefacts | nothing in it weakens a protection or exposes private data |
| `VzJWss0L40vA3wyG1MFwcA` | not one | - | Widen the shared-rules pointer fix to the remaining eight agent definitions | nothing in it weakens a protection or exposes private data |
| `qlW7QZnFGJtG0A-sBx_uIw` | not one | - | Share the subprocess test harness across the whole `t/` suite | nothing in it weakens a protection or exposes private data |
| `mKdfjcEJtQiTkPaDtO6eAA` | not one | - | One phase-letter definition, four independent inverse derivations | nothing in it weakens a protection or exposes private data |
| `RcWRGXIwEYD-oYBw4IQhFQ` | not one | - | Workflow-file writes do not preserve CRLF line terminators | nothing in it weakens a protection or exposes private data |
| `XAuIsYfJJoZycmBsDVfkLw` | not one | - | Declare a line-ending policy for CwF-owned paths; advise, never write, at the host root | nothing in it weakens a protection or exposes private data |
| `Os81rAm-KOw18uv1KnzDJA` | not one | - | cwf-apply-artefacts authors LF lines into a CRLF CLAUDE.md | nothing in it weakens a protection or exposes private data |
| `5RpsUPNR-cZ1bnxelXQ4eQ` | not one | - | A double-encoded em dash in task 48's retrospective | nothing in it weakens a protection or exposes private data |
| `PCNpa7kD6flLFq18A5QKTg` | not one | - | Converge the four fence-unaware context-inheritance sites and collapse their script copies | nothing in it weakens a protection or exposes private data |
| `tk911-69gm7ekP0F4jH9ZQ` | not one | - | Rollout template asks nothing about corpus migration | nothing in it weakens a protection or exposes private data |
| `bKbwEJFO8jj4-UTk_rzBnw` | not one | - | Find what is causing rework and quality escapes, and whether pre-packaged prior learning cuts turns per task | nothing in it weakens a protection or exposes private data |
| `9oQEwVje8CO-T4rUkhE-tw` | not one | - | Two config readers and two config worlds: one tiered with a trust model, one first-match-wins | nothing in it weakens a protection or exposes private data |
| `ws9n7ok3CMZ0zAnbr5NjtA` | not one | - | plan-review.md contradicts its own bare-token State rule in its worked example | nothing in it weakens a protection or exposes private data |
| `vVga27g4SHrSTEDp0t4E5Q` | not one | - | The deferred-code-review scan is whole-file, and D9 turned it into a refusal | nothing in it weakens a protection or exposes private data |
| `5mA5ivRCbL2noOE2biAtHg` | not one | - | The one helper that relaxes the closure gate is auto-derived into the Bash allow tier | The helper named here no longer exists |
| `1PQjsL9hfQAL1fpcMu90ZA` | not one | - | A design decision section can outgrow the repo own heading-addressable read path | nothing in it weakens a protection or exposes private data |
| `kYV2BHwJSP6B02ngM3LLRQ` | not one | - | alignment-resolve emits a truncated applies-when, and the plan phase adjudicates on it | nothing in it weakens a protection or exposes private data |
| `0Azo-S_tQRB4_fwF1x_e5g` | not one | - | Plan-document hygiene — three contradictions and a citation-form regression from Task 269 | nothing in it weakens a protection or exposes private data |
| `DdsKnDMd-SGhZrX-SzWwNQ` | not one | - | The three plan-reviewer round inputs are byte-identical in five agent definitions | nothing in it weakens a protection or exposes private data |
| `DVloItwJjPDLX7ZjXM890w` | not one | - | Supply the previous phase's plan file to every plan-review lens, or record why not | nothing in it weakens a protection or exposes private data |
| `NTCvyc3VUFOxNsp4hHxulw` | not one | - | Markdown-scrape guard refuses the plan-review report copy the procedure requires | nothing in it weakens a protection or exposes private data |
| `un5dOurWJOiNVE1NHg3C3w` | not one | - | Shipped SKILL.md files are outside every hash-derived corpus check | nothing in it weakens a protection or exposes private data |
| `SC8QN2ZZuZc1uYBXpsF4oA` | not one | - | The reviewer input block is copied verbatim into five agent definitions | nothing in it weakens a protection or exposes private data |
| `5W72ao-W_nTKc4RFRzwZAQ` | not one | - | parse_dirname and resolve_num anchor with ^...$, which admits a directory name ending in a newline | Fixed since: the pattern is gone |
| `vW73iHfVGcef3S4LNOmqkw` | not one | - | Planning never asks whether a fix makes a dead code path live | nothing in it weakens a protection or exposes private data |
| `JVURyqUgwhOkp3ckcv1e1g` | not one | - | Three post-census copies of the retired git-capture body, none checking the exit status | nothing in it weakens a protection or exposes private data |
| `x70WO7JjlzK2hh_h9jtnRw` | not one | - | Decide whether the git env scrub should cover the remote-facing command hooks | Whoever can set the owner's environment already has the power |
| `LiUkMXoLm4lezgWmEtoknA` | not one | - | security-review-changeset cannot be run from a test without destroying live review evidence | nothing in it weakens a protection or exposes private data |
| `pri8Rgf_i-TiZLY2rH_i2g` | not one | - | The branch_exists undef state is implemented but its four caller dispositions are untested | nothing in it weakens a protection or exposes private data |
| `Z_d5SG8lLdwf0IynqZ5dOA` | not one | - | capture_git's fork-failure path (-1) has no test, and the adapter is a homonym of the function it wraps | nothing in it weakens a protection or exposes private data |
| `g2cpi5jfnfU1LFob4vQ_rQ` | not one | - | Factor the O_NOFOLLOW open-and-slurp block, now at six copies | nothing in it weakens a protection or exposes private data |
| `hegLSMPmVMGmy9HvvQaopg` | not one | - | Give the two testing-plan rules a shipped home | nothing in it weakens a protection or exposes private data |
| `oMKCwNkgV8zNqUK1xGyorg` | not one | - | No .cwf/docs/workflow file is hash-recorded | Done since: workflow docs have recorded hashes |
| `d6Hv8wDqD6uAwhbDv-fE4Q` | not one | - | Make POD a prove gate, not a manual podchecker run | nothing in it weakens a protection or exposes private data |
| `S5E_QRuMbSmtUnf3OhkjKw` | not one | - | Mutation testing edits shipped source in the live checkout | nothing in it weakens a protection or exposes private data |
| `BYqm_e2_ndsrtqeA-4H_KA` | not one | - | Assert the return-shape contract across the whole CWF::Common family | nothing in it weakens a protection or exposes private data |
| `Yo8ec2_HZ-FkAnuvriM7gQ` | not one | - | Three second spellings around the preserve helper: tracked-path, docs-artefact name, write-once | Duplicate code; the entry finds no better route for an attacker |
| `qrY2A-oKiCuBovBciia-ew` | not one | - | Reviewers return structured findings instead of a verdict plus prose | nothing in it weakens a protection or exposes private data |
| `RgZ3jyKDDXv5mZ829rwBvw` | not one | - | Future enhancement: select phase set by project profile and changeset, not task-type label | nothing in it weakens a protection or exposes private data |
| `v6nclJIS8xkSmkgfrUk0vw` | not one | - | Gate the design phase on open decisions being decided or probed | nothing in it weakens a protection or exposes private data |
| `NgORNvIeeFFAKwoa2-6Zjw` | not one | - | Write the threat model: the adversary is the agent | nothing in it weakens a protection or exposes private data |
| `oz8gASnUC1kPzij8Al_6bw` | not one | - | Recurring discovery: re-assess every skill through the deterministic/stochastic lens | nothing in it weakens a protection or exposes private data |
| `e3-iewCEi46zLjo7ft3WZA` | not one | - | Backfill rework-rate, churn and effort metrics per task from git and sibling project E | nothing in it weakens a protection or exposes private data |
| `2bSXU7XUDsObvmzQ2ULhMw` | not one | - | workflow-manager status highlights phase files revised after they were marked terminal | nothing in it weakens a protection or exposes private data |
| `xg77bMxC3Us27sNJFhw0uQ` | not one | - | Exec review section skeleton is written by a helper at MAP launch, not by the model | nothing in it weakens a protection or exposes private data |
| `3xroBt2prbaXELZulF_HeA` | not one | - | Test-runner path refuses to run while hash-tracked files are edited but unrefreshed | nothing in it weakens a protection or exposes private data |
| `Rs3GkkFStHWQBy7BSD9KVQ` | not one | - | backlog-manager add searches existing titles before writing | nothing in it weakens a protection or exposes private data |
| `IjN-4WhoxxCHuItNDHHEaw` | not one | - | central-template-pool alignment entry is truncated, leaving template/phase-set alignment unassessed in every round | nothing in it weakens a protection or exposes private data |
| `2AILRQmFf-cTUN6k6JqYZg` | not one | - | closure_refusal does not refuse ROUND_NONE, so an unrecordable over-cap halt would close | The entry finds it unreachable |
| `eQQag8Xk7xcd297M5wDXEQ` | not one | - | disposition writers duplicate their write tail and locate the record three times; nine hand-rolled fixture dirs | nothing in it weakens a protection or exposes private data |
| `1yTimVni4tNIoaRC7_bM6A` | not one | - | A review-anchor fallback widens the changeset without warning the operator | nothing in it weakens a protection or exposes private data |
| `EVSNuZTmxCLAq15WW3_tpw` | not one | - | Four advisory findings from Task 275.1's testing round, recorded not applied | nothing in it weakens a protection or exposes private data |
| `6KJaKEjhvT-xWChqh00pOQ` | not one | - | Hoist the changeset-context first-line check into CWF::SecurityReview | nothing in it weakens a protection or exposes private data |
| `bcFrocvwqVn5C4rsDQ1_MQ` | not one | - | subagentstart-changeset-review-ledger still logs to a script-relative path | nothing in it weakens a protection or exposes private data |
| `ZjGLlet5PWZ1HDkZqDvh2A` | not one | - | Hook tests append throwaway-repo diagnostics to the real scratch-base log | nothing in it weakens a protection or exposes private data |
| `PTXIfTU8y35RkJ7Yt4EUWw` | not one | - | CHANGELOG intro accepts a malformed entry heading unflagged | nothing in it weakens a protection or exposes private data |
| `l2A24S_WYNUqslY8zLGUng` | not one | - | BACKLOG-000 and the Changelog title count bypass the shared heading rule | nothing in it weakens a protection or exposes private data |
| `Fz86rWUmYSwOS6x09Cu2TQ` | not one | - | The over-cap review route leaves no captured evidence | nothing in it weakens a protection or exposes private data |
| `M8tBNRm2hN-SP6f7f_nhGQ` | not one | - | What belongs in the review cap's denominator | nothing in it weakens a protection or exposes private data |
| `u3_UxDjr8JnMNGdWUForAw` | not one | - | section_bounds accepts an undef fence map and scans fence-blind | nothing in it weakens a protection or exposes private data |
| `Fl2jCYbACL-HYTKGt7jMJA` | not one | - | Adopt a subtask's review end, and record a manual attestation | A feature that was not built |
| `ab0ax6BnGBWWidwS0HOJ7A` | not one | - | Namespace the scratch capture path per run (deferred from Task 277) | nothing in it weakens a protection or exposes private data |
| `TMbWo6Htfs9F6Rws32U9CA` | not one | - | Task 30 d-implementation-plan.md has its Before/After blocks both reading 2.1 | nothing in it weakens a protection or exposes private data |
| `0uY6bQs8cegWgS2mYW3H3w` | not one | - | warnings_from is copied privately into a third test file | nothing in it weakens a protection or exposes private data |
| `ZCY-lr1C2d96IkUHb8mvxQ` | not one | - | detect_format warn-once memo is documented but not asserted | nothing in it weakens a protection or exposes private data |
| `HWsGAmvNnU95y4wxefWCfQ` | not one | - | A task that straddles a workflow-file format change stays half-versioned forever | nothing in it weakens a protection or exposes private data |
| `vcjVvu6mbzCs5WcZGHWjRg` | not one | - | Session-start-cached registrations need a register-first workflow step, not a risk note | nothing in it weakens a protection or exposes private data |
| `rOJ4lZjSbxolHxX1XesP2Q` | not one | - | Phase Finished stamps mask an unmet goal, and a phase cannot dissent from its own closure | nothing in it weakens a protection or exposes private data |
| `XtlOqswte6r3TOdXd9dE8Q` | not one | - | Move the three inline Baseline Commit parsers onto TaskState::baseline_get | nothing in it weakens a protection or exposes private data |
| `pcQf_ntkcA4VoaUSxdCttQ` | not one | - | Share the checkpoint commit subject between its writer and its two readers | nothing in it weakens a protection or exposes private data |
| `xuPYAwb_MIxG4DUx_-xIAQ` | not one | - | Capture log has no timestamps and no rotation | nothing in it weakens a protection or exposes private data |
| `vZcBDmU3cgR_RbKCFrcoHg` | not one | - | Three copies of _task_tree_name remain outside CWF::ReportPreserve | nothing in it weakens a protection or exposes private data |
| `jGu_-QPHQ4LFZ9GVjP8Lpg` | not one | - | Exclude BACKLOG.md and CHANGELOG.md from the review cap count | nothing in it weakens a protection or exposes private data |
| `sYaZlVD0wFLd5H0RTYWtyQ` | not one | - | Review fixes made after a phase's last review round reach the checkpoint unreviewed | Fixed since: closing refuses work done after the last round |
| `P6lKFraVTyZtiJRPQWga1w` | not one | - | Task-tree root differs across helpers in a linked worktree | nothing in it weakens a protection or exposes private data |
| `LBo0m-NDRWXZenrB5KHcxw` | not one | - | Three copier tests take a tempfile name from a freed File::Temp object | nothing in it weakens a protection or exposes private data |
| `XcufVQZESqL2jcmrXWWOrw` | not one | - | A parent task's review anchor re-measures its subtasks' code | nothing in it weakens a protection or exposes private data |
| `YrqLOrwbNcOA4iMlcfrd0Q` | not one | - | task-context-inference --verbose warns on uninitialised task fields when inconclusive | nothing in it weakens a protection or exposes private data |
| `6mhQ8hRzAKvux37hfKMyLg` | not one | - | cwf-delete-task force-deletes a surviving checkpoints branch when the task branch is gone | nothing in it weakens a protection or exposes private data |
| `eMsZMbzXGIarPlIDkM0QKQ` | not one | - | cwf-delete-task Check 7 mistakes a separate git dir for a worktree holding the task branch | nothing in it weakens a protection or exposes private data |
| `qB9J0T9P8gWwLp-ul7kyoA` | not one | - | Consistency validator task-number check never fires (header is outside Task Reference) | nothing in it weakens a protection or exposes private data |
| `zMyrEcD7UnsuIpgGCGi0Sw` | not one | - | Give CwF one reporting path for errors and warnings | nothing in it weakens a protection or exposes private data |
| `nuexFQGc5u4O9e7J9K-txQ` | not one | - | Consolidate the duplicated task-tree test fixture builders | nothing in it weakens a protection or exposes private data |
| `oOEcKJ2RxAuhTxSS8hfDQA` | not one | - | validate does not report off-set phase files in subtasks | nothing in it weakens a protection or exposes private data |
| `MGV4nkp1_9LcA-JtuN99dA` | not one | - | Remove code made unreachable by the enforced task-tree invariant | nothing in it weakens a protection or exposes private data |
| `j-nliWUKi812qHCOe1PR0w` | not one | - | Restore test coverage of duplicate task numbers in past commits | nothing in it weakens a protection or exposes private data |
| `vv3Vzr7UJ_qYmfd7w9DMQQ` | not one | - | record_candidate skips every task under a symlinked task root | nothing in it weakens a protection or exposes private data |
| `15-Lr1sKF6W2vrI0g6qP5Q` | not one | - | TC-18's leading comment in t/subtask-gate.t describes the old behaviour | nothing in it weakens a protection or exposes private data |
| `ZflSWSyUCXx-1Dx2e7w1Iw` | not one | - | One shared new_repo and task fixture builder for tests | nothing in it weakens a protection or exposes private data |
| `wNAB-DJEMcRBsND0hCr49w` | not one | - | TaskLayout::resolve reads an unreadable task directory as an unrecorded v2.0 one | nothing in it weakens a protection or exposes private data |
| `dliCiarrNCqqlYfzKf8_rw` | not one | - | Route the remaining task-number patterns through TaskPath | nothing in it weakens a protection or exposes private data |
| `Nfh9RdYGmAfX0oKShQdlzw` | not one | - | A follow-up review round has no route: hooks file it under the live phase marker | nothing in it weakens a protection or exposes private data |
| `Nbx4rLrRvvoKGhxzsOK5dg` | not one | - | backlog-manager silently accepts options its subcommand does not take | nothing in it weakens a protection or exposes private data |
| `RksrkoEY666wE1iiIACqdQ` | not one | - | Make path-allowlists overridable in cwf-project.json | nothing in it weakens a protection or exposes private data |
| `IAkf-xZIt4rXPaSP1wgnXg` | not one | - | Standardize Exit Codes to errno-Style Values | nothing in it weakens a protection or exposes private data |
| `N6nUW3xj8eeTBbDXyjB0uQ` | not one | - | Prune vestigial blocks from the live implementation-guide/cwf-project.json | nothing in it weakens a protection or exposes private data |
| `fumcF75WbV5rqdeQMjIDrA` | not one | - | resolve_num now dies on an unreadable ancestor directory; audit the helper top levels that call it | nothing in it weakens a protection or exposes private data |
| `4u1ZpnH9LDx2TofgUX43Fw` | not one | - | Payload-capture caps conflate sink bounding with measurement fidelity | What a measurement keeps; the storage is "pretooluse-payload-capture writes Bash payloads…" |
| `NzX93acLYAU0DnfHdFeNvA` | not one | - | Delete the never-used aggregate and get_workflow_status from CWF::StatusAggregator::Core | nothing in it weakens a protection or exposes private data |
| `IewuyGVQY_uZdtmU33acbg` | not one | - | `.cwf/autoload.yaml` and `/cwf-config` describe a config layer nothing reads | nothing in it weakens a protection or exposes private data |
| `Y3nOSQLVJ5h1n1HWdD_iXg` | not one | - | Subtask gate passes vacuously before planned subtasks exist | nothing in it weakens a protection or exposes private data |
| `_83VJY4F9aJ88gldAd56gg` | not one | - | Support phase-revert skill calls across the task hierarchy (child to parent, parent to child) | nothing in it weakens a protection or exposes private data |
| `2TTz4dkevItaXprDvK246w` | not one | - | TC-CONFIGCAP5 flakes when the random anchor sha contains abc | nothing in it weakens a protection or exposes private data |
| `DIYiDIBHeRW2otF9w0V4EA` | not one | - | Progressive disclosure for best-practice sources to cut reviewer token use | nothing in it weakens a protection or exposes private data |
| `QtBVmhjBGKBTehvXRJyZ8Q` | not one | - | Owner decisions must be asked in a question dialog and block until recorded | nothing in it weakens a protection or exposes private data |
| `v6ACk7fOf424OjEPnW8OfQ` | not one | - | The exec-phase Run key line is hand-copied; a helper should write it | nothing in it weakens a protection or exposes private data |
| `tffp-v5lAwusU8tue6ddBA` | not one | - | Test that every Perl helper and hook compiles without warnings | nothing in it weakens a protection or exposes private data |
| `gWK8XfgOA6XZzHTTzb2vYQ` | not one | - | Lift the round, resolutions and fake-git test helpers into CWFTest::Fixtures | nothing in it weakens a protection or exposes private data |
| `xto8RuetvU6SPZwuuZ_bZA` | not one | - | Test the documented manual keepalive-ref delete against the sweep scope | nothing in it weakens a protection or exposes private data |
| `8YiE22V-vbit4yc63WawJg` | not one | - | Best-practice reviewers read the table of contents first and use the markdown reader | nothing in it weakens a protection or exposes private data |
| `tt7UQyAX3KJSeJo3_heV5Q` | not one | - | Make text-by-default the IO contract across CwF Perl, and teach the reviewers it | nothing in it weakens a protection or exposes private data |
| `yDIKIun7w6i5NxPg2oYgQA` | not one | - | Move the sink-based command runner into CWF::IO and migrate the product's spawns to it | nothing in it weakens a protection or exposes private data |
| `G_ZplhuE70jCQkTTPsOM1w` | not one | - | Scanner reads an unspaced multiplication before a paren-less runner as a glob | nothing in it weakens a protection or exposes private data |
| `QUlozaAzkAGiev9S1HOK8Q` | not one | - | Run the test suite under several environments in parallel, one worktree each | nothing in it weakens a protection or exposes private data |
| `L3nC_k1IdL3pLhC_P_3YjQ` | not one | - | A parent's plan round window takes in its merged subtasks' code | nothing in it weakens a protection or exposes private data |
| `efvn5oSyu5leZ5FAujGkpw` | not one | - | The central-template-pool index entry's Applies-when is truncated by alignment-resolve | nothing in it weakens a protection or exposes private data |
| `POP8FA6CehnxswUQ9b65eA` | not one | - | Validate's unmigrated-tree count misses non-v2.1 subtasks under a migrated tree | nothing in it weakens a protection or exposes private data |
| `Evg-4FqzN6HUASKud612Lw` | not one | - | migrate-v2.1-to-v2.2 does not check an uncommitted migrated tree's bytes | A hand edit still shows in the commit's diff |
| `YbqeQm6OvLIGgpPWg08pPg` | not one | - | Old script installs fail validate on permissions with no documented fix | nothing in it weakens a protection or exposes private data |
| `xurauWSwXTen0Co6qEKlqQ` | not one | - | Synthesise the best of sol-loop, Full Send and Full Stop into CwF | nothing in it weakens a protection or exposes private data |
| `_C0_X3kLr360Vu9VADGuEg` | not one | - | The v2.2 migration accepts a --base-dir at the repository root and migrates nothing | nothing in it weakens a protection or exposes private data |
| `A0jN7LGROakMUobRrl8dLg` | not one | - | Read the v2.2 migration's committed record through CWF::CommittedStore | nothing in it weakens a protection or exposes private data |
| `fJCoAA2UMDl8atzq4vKauA` | not one | - | Latest-chain forward walk drops an over-cap waiver after a self-loop or revert round | nothing in it weakens a protection or exposes private data |
| `sYXJYSKF1V4Ygsnl6ReStg` | not one | - | Decide the Task 304 review-round recommendations | nothing in it weakens a protection or exposes private data |
| `AVaPwu3iLe0bwNnLPRd22Q` | not one | - | Share the v2.2 round test fixture | nothing in it weakens a protection or exposes private data |
| `qVjlKAWROY6unzmA43C9Ig` | not one | - | Check the Task 305 round-limit inversion conditions | nothing in it weakens a protection or exposes private data |
| `lfEDkpFcQfRXV2a4-imeFA` | not one | - | Show the dropped count on the status walk's flags line | nothing in it weakens a protection or exposes private data |
| `eDIblssUkJndpF7fG0MNFA` | not one | - | Remove the Task 306 old-name aliases at the next minor release | nothing in it weakens a protection or exposes private data |
| `KCMcxFK09JDahPwRrrjsGA` | not one | - | Over-cap waiver does not advance the next phase inherited review anchor | nothing in it weakens a protection or exposes private data |
| `SaDG6htX5nEHYXCPgxby6Q` | not one | - | Remove the validators' unused count accessors | nothing in it weakens a protection or exposes private data |
| `mVqTIkXG5bzW6OU7cC0nDQ` | not one | - | Revisit the .gitignore line for .cig/migration-backup | nothing in it weakens a protection or exposes private data |
| `M6lHEqt5mqsTPK1EV6Jpfg` | not one | - | cwf-record-code-review-disposition --clear reportedly removes the phase's Run key line | nothing in it weakens a protection or exposes private data |
| `UaLFFO0XdU7clj8qFfJxkw` | not one | - | backlog-manager normalise leaves runs of blank lines around legacy Update paragraphs | nothing in it weakens a protection or exposes private data |
| `xCk8xdBxubUqDbFhCKJfhg` | not one | - | An EOF-appended review round record trips the post-round-change probe | nothing in it weakens a protection or exposes private data |
| `a-7xCn6owbgK85h_ENEeLA` | not one | - | control keeps answering ask-user after the owner re-reviews a raised flag | nothing in it weakens a protection or exposes private data |
| `VKV7yC2NtIXebT0xAdjfKQ` | not one | - | Converge the multi-path config readers (load_config, alignment-resolve) on project_config | nothing in it weakens a protection or exposes private data |
| `ER1Bz0m5jWCCC0ZgkHLafw` | not one | - | CWF::IO: display() misses U+061C and zero-width format characters, and write_bytes's temp-file croak is raw | This task did the display half; what is left is the wording of an error |
| `3qjBcD53aVUnckt6OjGAuw` | not one | - | Make the security exception in the raised flag rule unambiguous | nothing in it weakens a protection or exposes private data |
| `lsU8PGeyubiaATGHc3pm7w` | not one | - | Check that security-keyed findings are graded important | nothing in it weakens a protection or exposes private data |
| `-N-RCo7PUq9ar7ywQx1jEA` | not one | - | Subtask review windows include earlier siblings' reviewed work | nothing in it weakens a protection or exposes private data |
| `ZIfUhFi87AJfj0eNp1dU1Q` | not one | - | Revisit the 1.5 size-against-plan factor | nothing in it weakens a protection or exposes private data |
| `eROHp1gaFS8FMGB5dMfmyw` | not one | - | Improvements plan reviewer omits the findings count from its verdict block | nothing in it weakens a protection or exposes private data |
| `_3Mu6wPMY71xBS0jT6EKwA` | not one | - | Test the v2.2 migration's two untested stopped-run branches | nothing in it weakens a protection or exposes private data |
| `b1mmTbCmE07KPetnXWnZ4Q` | not one | - | cwf-manage update's dirty-tree remedy leaves untracked files in place | nothing in it weakens a protection or exposes private data |
| `mDuM2zBrniOSyyh671RTsg` | not one | - | task-stack list outside a repository reports an empty stack | nothing in it weakens a protection or exposes private data |
| `3xV3v1Y4xoaV0nR1i2PzHg` | not one | - | CHANGELOG titles derived from the task directory drop dots and hyphens | nothing in it weakens a protection or exposes private data |
| `1ZFUZjuDi9I2bfc4BzGN7A` | not one | - | Controller for the retrospective close sequence | nothing in it weakens a protection or exposes private data |
| `Ki4a6IuMCvjNsILuTqwxKw` | not one | - | Move CwF settings to a layered ~/.cwf, .cwf and .cwf local layout (v3.0) | nothing in it weakens a protection or exposes private data |
| `sk0p3eA88gUfYG6PUHO_yA` | not one | - | Decide whether the sandbox temp root joins the private-location rule set | The path holds a user number only |
| `ID8AkMnIr55y6ZLkXgZPAg` | not one | - | Silence stray warnings in the test suite and in SecurityReview's warn output | nothing in it weakens a protection or exposes private data |
| `IMXCs7FVvpK7fJO-xUuq4w` | not one | - | Finish the CIG to CwF rebrand in shipped files | nothing in it weakens a protection or exposes private data |
| `6tPBCg3cpFl9xDUX_AzczA` | not one | - | review-report-preserve --refresh: pass the round context explicitly | nothing in it weakens a protection or exposes private data |
| `iFRN-Dq5_62liZp4wMteQA` | not one | - | Privacy acceptance takes one id per confirmation and never suggests accepting everywhere | How often the owner is asked; the mismatch asks again rather than letting text through |
| `JZsezCoxqrbN5P3-A6pscQ` | not one | - | Split project privacy items into project-private and project-public (cleanliness) kinds | nothing in it weakens a protection or exposes private data |
| `h3zcso8zbwOW3xAfdMc44w` | not one | - | Share the installer test harness in CWFTest::Fixtures | nothing in it weakens a protection or exposes private data |
| `877-EO3YvEbci65lsHVo-Q` | not one | - | Simplify phase review records into one disposition record | nothing in it weakens a protection or exposes private data |
| `vhVT0xInUmoFsjwbNZTSJQ` | not one | - | Judge precedent and solution size in design and review | nothing in it weakens a protection or exposes private data |
| `Zl34Q7n3rj8H1x8uqwmsxw` | not one | - | Show a phase's closing waiver to the next phase's reviewers | nothing in it weakens a protection or exposes private data |
| `cruqaiifVAKY-s5PkW0j1A` | not one | - | Let an owner decision resolve a raised finding | nothing in it weakens a protection or exposes private data |
| `E-W0xKBp8nVQAGul34uQgg` | not one | - | Remove the unreachable migration closure-waiver branch | nothing in it weakens a protection or exposes private data |
| `6GA_8luBKprNWKWUTgoP6w` | not one | - | cwf-checkpoint-commit should stage a changed BACKLOG.md | nothing in it weakens a protection or exposes private data |
| `uQ-bFapdJV6vQkmPex2MsA` | not one | - | Other CwF Write deny rules are inert too | The rules do nothing and their twins do the work |
| `qjn7Ddvdqa8DjmTdeJP08g` | not one | - | A subtask's squash commit never verifies | nothing in it weakens a protection or exposes private data |
| `Mx6KHqjzqshyWKibIckymQ` | not one | - | The history-scrub tool starts a scanner per string | nothing in it weakens a protection or exposes private data |
| `hMJSC5UvhurxidP90VgCiA` | not one | - | The interrupted-round test fails when the suite is a shell background job | nothing in it weakens a protection or exposes private data |
| `ZjKqcz98z_7ZzuHeXN4N2g` | not one | - | Check whether requirements plans get simpler after Task 336 | nothing in it weakens a protection or exposes private data |
| `pb10qF7mTjdroeNdW109wQ` | not one | - | Put the other owner-only commands behind the tap gate | nothing in it weakens a protection or exposes private data |
