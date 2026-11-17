<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: design   Task: 309
     Window start: 4e42fcdfafe43d8f7956e2af6b09c85e31e49202   Run key: 4e42fcdfafe4-1794827991
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — D5 now names all three readers (`cwf-manage`, `CWF::Validate::Security`, `CWF::Upstream`) and, following the improvements finding, keeps them separate with a test pinning all three to the same fixtures; the "one definition" claim is withdrawn.
- misalignment-2: applied — the D4 pin test also checks each destination appears in `cwf-manage`'s clean-tree pathspec (cwf-manage:207), and `t/install-bash-read-tree.t`'s `%MAP` is replaced by `source_pairs()`.
- misalignment-3: applied — D1's stated exception and the Docs list now cover both passages (§ Exclusions line 282 and the cap section line 540).

I checked the design against the alignment set (the entries for perl.md, git-path-output, design-alignment and the glossary apply) and the dead-code plan-time heuristics. I verified the cited integration points in code: `derived_stub_rules` (security-review-changeset:2037), `resolve_anchor_from_baseline`, `parse_version_text` and `validate_ref_lexical` (cwf-manage:146, 288), `CWF_PAIRS` (install.bash:35) and `ref_in_task` (TaskPath.pm:157, also used by the status walk at status-aggregator-v2.1:413).

The parts that hold up:
- **D1** reuses the `derived-stub` rule shape, so nothing downstream needs a second mechanism.
- **D6**'s ref name stays out of both the per-task sweep and the status walk's `keepalive refs:` count, and its keepalive-only role matches the glossary's cwfref entry ("never a lookup path").
- **The changeset** holds only task phase files, so there was no code path to run the changeset rubric on.

Alignment-set degradation: the header shows `defects: 1` (the central-template-pool entry's applies-when was cut off). That entry doesn't bear on this design.

## Findings

1. **D5 leaves a third parser of the install record, `CWF::Validate::Security`.** D5 says moving `parse_version_text` into `CWF::Upstream` means "one definition reads the file". But `.cwf/lib/CWF/Validate/Security.pm:529–539` has its own copy of the same loop (same `#`/blank skip, same `/^(\w+)=(.*)$/` regex) to read `cwf_install_manifest_sha`. After this task there would be two parsers, not one. This is the dead-code "parallel implementation" case. Fix: have `Validate::Security` call `CWF::Upstream::parse_install_record` too, and list it under Component Overview. If not, change the D5 claim to say it covers only cwf-manage.

2. **D4's set of CwF-owned paths already exists, hard-coded, in cwf-manage.** The four destination trees appear as literals at `.cwf/scripts/cwf-manage:207` (the clean-tree `git status` pathspec) and in the recovery message at 721–722 (also the text at 187). D4 adds a Perl copy in `CWF::Upstream` and pins only that copy to `CWF_PAIRS`. That leaves the cwf-manage literals as an unpinned third copy that can drift: a new `.cwf-*` pair added to the map would be review-owned but not dirty-checked. cwf-manage already imports the module under D5. Fix: derive cwf-manage:207 from `CWF::Upstream`'s destination list, or have the pin test cover those literals too. Related: `t/install-bash-read-tree.t:122` already has a `%MAP` copy of the pairs, and the new pin test should reuse or replace it rather than add another.

3. **The "stated exception" amends one of two places that say there is no classification.** D1 amends § Exclusions (`.cwf/docs/skills/security-review.md:282`). The cap section at `security-review.md:540` says the same thing ("the helper performs no path classification of its own"), and D1 puts `derived-upstream` rules into `@cap_specs`, so that sentence also becomes false. Fix: list both places under Docs in Component Overview.

```cwf-review
state: findings
findings: 3
summary: install-record parser and the CwF-owned path list each keep an extra copy (Validate::Security, cwf-manage literals) beyond the new module; doc amendment misses the cap section's no-classification claim
```