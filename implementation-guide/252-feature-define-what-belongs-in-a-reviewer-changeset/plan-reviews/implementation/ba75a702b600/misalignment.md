<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Plan type: implementation   Task: 252
     Plan revision: ba75a702b6002edf21931fbbce3fc9c4ab19b2c4   Run key: ba75a702b600
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 (the ordering deviation is justified by a constraint that does not exist, and breaks the one
  that does): applied, and verified before applying — `SectionRefs::_scoped_files:173-179`
  enumerates `.cwf/*.md`, `.cwf/*.md.template` and four `.claude/` patterns; `docs/conventions/`
  matches none. Meanwhile `glossary.md:261` and the intra-file citers at `security-review.md:40`
  and `:346` are in scope and are broken by M1. The ordering is inverted: the glossary and the
  intra-file citers move **with** M1, and `cross-doc-references.md:20` is unordered. This was the
  single most consequential finding of the run — the sequence was built around it backwards.
- 2 (M1 names one edit but the rule replaces two whole sections): applied — § "Changeset
  reduction" (`:47`) and § "The disclosure block" (`:80`) are named in the M1 row.
- 3 (`CWF::TaskState` writer): applied — see robustness 3.
- 4 (manifest removal, and M7's trailing recompute contradicts `hash-updates.md`): applied — the
  sweep is gone; digests refresh in the step that edits the file, and the final step is a gate.
  The point that a blanket end-of-task recompute is the shape the convention names as smoothing is
  taken directly.
- 5 (the rename audit is scoped to one token; the surface carries three names): applied — M6 now
  audits `changeset-reduction`, the output key `reduction:`, and `reduction_state`, and must state
  what the output key becomes.
- 6 (§ "disclosure block" is the term the change most directly falsifies): applied — added to the
  M1 glossary row with its two inbound links at `:219` and `:226`.
- 7 (`-z` not carried into any step or test): applied — a clause in M4 and a line in the exclusions
  coverage block.

Read the predecessor report — its marker names `Reviewer: misalignment / Plan type: design / Task: 252`, my lens. Its five findings are all applied in `c-design-plan.md` (D1.4 two record shapes + `deferred`; D1.1 `CWF::MarkdownParser`/`CWF::TaskState`; D4's base-path discount and `$doc_body`; the `-z` constraint; D7 restored). None re-raised. Alignment set: 17 entries, `dropped: 0  defects: 0` — no degradation. Firing here: `hash-updates.md`, `glossary.md` (unconditional), `design-alignment.md`, `cross-doc-references.md`, `git-path-output.md`, `perl.md`.

Note on tooling: Grep/Glob are absent from this session's grant and the Bash sandbox failed with `bwrap: loopback: Failed RTM_NEWADDR`; I ran the verification greps with the sandbox disabled. `/sandbox` manages those restrictions.

## Findings

**1. The one deviation the plan argues for is justified by a constraint that does not exist, and the constraint that does exist is the one it breaks.** § "Order of work" defers M6 because `docs/conventions/cross-doc-references.md:20` cites § "changeset reduction" and "`CWF::Validate::SectionRefs` checks section citations". It does not check that file. `SectionRefs::_scoped_files` enumerates exactly `.cwf/*.md`, `.cwf/*.md.template`, `.claude/agents/cwf-*.md`, `.claude/rules/cwf-*.md`, `.claude/skills/cwf-*/*.md`, `.claude/skills/cwf-*.md` (`.cwf/lib/CWF/Validate/SectionRefs.pm:175-179`). `docs/conventions/` is outside every pattern, so renaming the glossary heading cannot turn `validate` red through that citer.

The real in-scope citation runs the other way and M1 breaks it: `.cwf/docs/glossary.md:261` cites `` `.cwf/docs/skills/security-review.md` § "Changeset reduction" ``. `glossary.md` matches `.cwf/*.md`, so the moment M1 retires that heading, `validate` is red — and stays red for M2 through M5, because the glossary fix is deferred to M6. Same for the intra-file citer `security-review.md:346` (`§ "Changeset reduction"`), in scope as the citing file itself. Action: swap the ordering claim. The glossary citer at `:261` and the intra-file citer at `:346` must move **with** M1, not five steps later; `cross-doc-references.md:20` is unscanned and can move whenever.

**2. M1's row names one edit to `security-review.md` but the rule replaces two whole sections it does not mention.** The row covers § "Changeset coverage" (`:25`) and the `:39-41` correction. Unaddressed: `### Changeset reduction` (`:47`) — the section the D-rule supersedes — and `#### The disclosure block` (`:80`), which D2.1 collapses into the single context block. Two script comments also cite the former by section (`security-review-changeset:33`, `security-review-classify:74`). Action: name both headings and their four citers in M1's row, so the § 3 rename audit has something to check against.

**3. `CWF::TaskState` has no generic field writer, so M3 adds one — and the module is absent from § "Files to modify".** M3 says the anchor is written "through `CWF::TaskState`". Its only writer is `status_set` (`.cwf/lib/CWF/TaskState.pm:234-254`), which validates the value against `cwf-project.json` status-values, hard-codes `$lines[$line_idx] = "**Status**: $new_status\n"`, and dies `No **Status**: field found` otherwise. Writing `**Review Anchor**` needs a new exported sub (and, if `status_set` is not refactored onto it, a second in-file writer inside one module — the parallel-implementation heuristic in `dead-code-audit.md` § Plan-time heuristics). `.cwf/lib/CWF/TaskState.pm` is hash-registered (`script-hashes.json:217`) and appears in no table in the plan. Action: add it to § Files to modify with the sub it gains, and state whether `status_set` is rebased onto the general writer or left as a second path.

**4. Deleting `CWF::ChangesetReduction` requires removing a manifest entry, which no step names — and M7 is the wrong shape for it.** The module is registered at `.cwf/security/script-hashes.json:172`. M5 deletes the file; M7 says "recompute digests for every changed registered file", which is not the operation a deletion needs (entry removal) and would leave `validate` reporting a recorded-but-missing path. Separately, a trailing digest sweep contradicts `.cwf/docs/conventions/hash-updates.md` ("Refresh a file's entry in the same task **and commit** as the edit itself") — M1 already refreshes its own digests, so M1 and M7 are two different policies in one plan, and if M2–M6 are separate commits each is red until M7. A blanket end-of-task recompute is also the shape that convention names as smoothing. Action: fold digest refresh into each step that edits a registered file, drop M7 to a final `cwf-manage validate` gate, and name the `script-hashes.json` entry **removal** explicitly in M5.

**5. The rename audit is scoped to one token, but the shipped surface carries three related names.** M5 audits "the **token**" (`changeset-reduction`) and the Validation criteria pin the same string. A grep for it will not find the consumer-facing output key `reduction: present|absent|unreadable` (`security-review-classify:379`, documented at `:73-78`, `:242-243`) or the sub `reduction_state` (`:265`) — and that key is read by the exec SKILLs (`:145`). Per `docs/conventions/design-alignment.md` § 3 the audit is over every name other artefacts refer to. Action: name `reduction:` and `reduction_state` alongside `changeset-reduction` in M5 and in the Validation criteria, and say what the output key becomes.

**6. M6's glossary list is missing the term the change most directly falsifies.** M6 retires § "changeset reduction" and § "review point" and adds § "changeset context". `.cwf/docs/glossary.md:274` § "disclosure block" defines it as "the run of `#`-prefixed lines a **reduced** changeset carries at its head" and states the classifier "emits `reduction: absent`" — both untrue after D2/D2.1. It also has two inbound links (`glossary.md:219`, `:226`). `glossary.md` is the one alignment entry with no `applies-when`. Action: add § "disclosure block" to M6 and fix the two inbound links.

**7. Minor — the `-z` obligation the design added is not carried into any step or test.** `c-design-plan.md` § Constraints and § Data flow pin `-z` on every path-emitting call because `CWF::Validate::PerlConventions` enforces it for captured `diff`/`status`/`ls-files`. M4 adds "per-rule enumeration for disclosure and floor" (steps 5–6, `4 + R` new calls) with no mention of `-z` or NUL-split, and § "Test coverage" has no case for it. `validate` green catches it, but late. Action: one clause in M4 and one line in the exclusions test block.

Relevant paths: `/home/matt/repo/coding-with-files/.cwf/lib/CWF/Validate/SectionRefs.pm`, `/home/matt/repo/coding-with-files/.cwf/lib/CWF/TaskState.pm`, `/home/matt/repo/coding-with-files/.cwf/docs/glossary.md`, `/home/matt/repo/coding-with-files/.cwf/docs/skills/security-review.md`, `/home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/security-review-classify`, `/home/matt/repo/coding-with-files/.cwf/security/script-hashes.json`, `/home/matt/repo/coding-with-files/.cwf/docs/conventions/hash-updates.md`.

```cwf-review
state: findings
summary: The plan orders its whole sequence around a validate breakage that cannot happen — SectionRefs does not scan docs/conventions/ — while the citation it does break (glossary.md's section citation into security-review.md) is left red from M1 until M6; and M3 writes the anchor "through CWF::TaskState", whose only writer is status-specific, so the plan adds a sub to a hash-registered module it never lists among the files it modifies.
```