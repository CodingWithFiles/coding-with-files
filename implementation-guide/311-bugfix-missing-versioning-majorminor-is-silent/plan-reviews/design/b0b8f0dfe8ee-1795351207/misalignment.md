<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: design   Task: 311
     Window start: b0b8f0dfe8ee46d6a30dadb59d223156b3552bbf   Run key: b0b8f0dfe8ee-1795351207
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — D4 rows for alignment-resolve (unchanged, multi-path, shares the load_config backlog entry) and cwf-claude-settings-merge (unchanged, exact round-trip reader, refuses).
- misalignment-2: applied — the non-existent convention citation is removed; the testability argument stands alone.
- misalignment-3: applied — D6 adds a versioning-standard table row and a .claude/settings.json allowlist entry through the owner patch route.
- harness note: the parent channel flagged this report as matching the instruction-shaped pattern `settings-json`, on its passage about `.claude/settings.json` allowlisting the sibling helpers (finding 3). The committed bytes are the pre-neutralisation report; the passage is a finding, not an instruction.

I reviewed the design plan for the misalignment lens. I checked the claims that touch existing code against the repository: `CWF::Versioning` (`read_config`, `trunk_ref`, `base_path_checked`, `bump_to`), the read_json tokens and `is_not_object` in `CWF::IO`, `cwf-apply-artefacts` `derive_base_path`, `CWF::Common::version_cmp`, `printable` and `parse_semver`, `CWF::ReviewCapture`'s log append, and every `read_config` caller.

Most of the design reuses what already exists:
- The reader sits in the module that already owns `config_path`, `trunk_ref` and `base_path_checked`.
- The capture hook's sink uses the existing capture-log append.
- The seed writes through `write_json(..., mode => 'preserve')`, as `bump_to` does.
- `version_cmp` is used for ordering.
- Tags are listed NUL-split, per `docs/conventions/git-path-output.md`.
- The plan says outright that it does not reuse `parse_semver` (the dead-code "parallel implementation" heuristic is met).
- The D4 rows match the real call sites.
- The new helper's name follows the `cwf-` and kebab-case rules in `docs/conventions/design-alignment.md`.
- Hash registration with an owner-bits-only mode follows `.cwf/docs/conventions/hash-updates.md`.

Alignment set: `defects: 1` (central-template-pool, its applies-when condition is truncated). That entry does not apply here, since no template or phase set is touched. The changeset holds only task docs, so no code rubric applied. I did not consult the plan-source histories, which were not needed for this lens.

## Findings

1. **D4/D7 leave out existing parallel config readers that NFR3 covers**
   - **What's wrong:** NFR3 says reading the config without requiring versioning happens in one place. Every existing reader must either share it or have its reason recorded. D4 and D7 settle only `trunk_ref`, `derive_base_path` and `load_config`. At least two more existing readers are not mentioned:
     - `.cwf/scripts/command-helpers/alignment-resolve` `resolve_project_docs_root` (line 687) has its own reader: `-f` probe, a `.cwf/cwf-project.json` fallback, then `read_json`. It falls back to `docs` silently on an unusable config, which is the "swallowed" class FR3 names.
     - `.cwf/scripts/command-helpers/cwf-claude-settings-merge` (lines 133 and 798) reads the config through its own `read_latin1_json`.
   - **Why it matters:** D7's searches would turn these up in f-. But whether each one converges on `project_config_at`, or stays with a stated reason, is a design decision. Leaving it to f- means it is made outside review.
   - **Fix:** add a D4 row or a D7 disposition for each of them now.

2. **D5 cites a convention that does not exist**
   - **What's wrong:** D5 justifies the helper by the "`.cwf/docs/conventions/` deterministic-vs-stochastic split". No such file exists in `.cwf/docs/conventions/` or `docs/conventions/`, and no file under either `docs` tree mentions "stochastic". The citation also names a directory, not a document, against `docs/conventions/cross-doc-references.md`.
   - **Fix:** drop the citation and keep the testability argument (robustness-2), which stands on its own. Or cite a source that actually exists.

3. **D6 does not add `cwf-version-seed` where its family is documented**
   - **What's wrong:** `.cwf/docs/workflow/versioning-standard.md` lists `cwf-version-next`, `-bump` and `-tag` in its helper table (lines 81–83). D6 edits that file only at `:45`. This repo's `.claude/settings.json` also allowlists each sibling by path (lines 122–124).
   - **Fix:** add the new helper to the versioning-standard table. Decide whether it gets a matching allowlist entry. `.claude/settings.json` is write-denied to the agent, so that edit would go through the same owner-applied patch route as the SKILL.md edit.

```cwf-review
state: findings
findings: 3
summary: the design leaves alignment-resolve's and settings-merge's own config readers undecided, cites a non-existent deterministic-vs-stochastic convention, and omits the new seed helper from the version helper table
```