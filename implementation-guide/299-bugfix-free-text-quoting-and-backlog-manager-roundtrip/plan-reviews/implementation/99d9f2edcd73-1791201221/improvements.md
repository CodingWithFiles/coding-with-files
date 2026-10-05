<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Plan type: implementation   Task: 299
     Plan revision: 99d9f2edcd73ec783841e5f9ca590809652cc190   Run key: 99d9f2edcd73-1791201221
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 second first-differing-line locator: applied — private _first_line_diff shared by canonical_diff and normalise's per-entry count/listing.
- 2 wrong test-deletion range: applied — :294-328.

**Prior context:** I read `a-task-plan.md`, `b-requirements-plan.md` and `c-design-plan.md` in full. I also read my design-phase report in full; its marker names the improvements lens, and all three of its findings were applied (`read_regular` reuse, removing `validate_read_path_allowlist`, scratch-only base). This is the first round on this plan file, so there was no prior-round review and no change record. I did not read the eight plan-source history artefacts, because none of my findings depends on history. Eleven cited paths were not supplied because of the path cap, and none of them was needed for this lens. My findings rest on the current code:
- `.cwf/lib/CWF/Common.pm`: 196-251, 860-871, 1142-1239
- `.cwf/scripts/command-helpers/backlog-manager`: 60-99, 540-757
- `.cwf/scripts/command-helpers/cwf-checkpoint-commit`: 33, 50
- `.cwf/scripts/command-helpers/template-copier-v2.1`: 88-149
- `t/artefacthelpers.t`: 294-328
- `t/backlog-roundtrip-live.t`

Overall the plan is about the right size. It follows D1–D7 and composes existing primitives (`_scratch_levels`, `owned_and_private`, `path_contained`, `read_regular`, `printable`) rather than writing new ones. It reuses the parser for `add` and `git commit -F` for commit messages. It deletes the dead allowlist instead of leaving it behind. The work is ordered test-first. I have one reuse finding and one small error in a cited line range.

1. **Two "first differing line" locators (R3). Locations: Step 5 and Step 6 `_normalise_one`.** Step 5's `canonical_diff` finds the first differing line between a tree's source and its serialisation. Step 6 then needs the same thing per entry, twice:
   - the count of entries whose `_serialize_entry` differs from their source slice;
   - the `--dry-run` listing of each changed entry's first differing line.

   Written as planned, that is a second copy of the comparison logic: line splitting, the end-of-file sentinel and the chomping. The two copies can drift on edge cases, for example the `«end of file»` sentinel or `\r`.
   *Fix:* in Step 5, factor out one private locator over two line lists, returning `{line, got, want}` or `undef`. `canonical_diff($tree)` calls it on the whole file. `_normalise_one` calls it once per entry, on (the source slice from `header_lineno` to the next entry's heading, `_serialize_entry`), and both the count and the listing come from that one call. *Trade-off:* a slightly more general helper in `CWF::Backlog`, in exchange for one definition of "first differing line", which also matches NFR3's one-predicate intent.

2. **Wrong line range for the test deletion (Files to Modify › Tests, and Step 7).** The plan says to remove the `validate_read_path_allowlist` block at `t/artefacthelpers.t:294-310`. The block actually runs from `:294` to `:328`: lines 313-315 test a non-existent path, and lines 318-328 are the SKIP block for an unreadable file. Deleting only `:294-310` leaves calls to a deleted function, and `prove` would catch that only at Step 9.
   *Fix:* cite `:294-328`.

**Considered and not raised:**
- **The per-key subcommand lists in `%FREE_TEXT_KEYS` repeat what each `cmd_*` already knows.** They are a second copy of that knowledge, but drift fails loudly: an unlisted key is refused, never read and unlinked by mistake. That makes them cheaper to keep than to derive.
- **Three new test files instead of extending `t/common.t` and the existing `t/checkpoint-commit-*.t` files.** The repository already uses one file per concern (`t/template-copier-*.t`, `t/common-resolve-head-sha.t`).
- **Overlap between `_scratch_levels` and `owned_and_private`.** Both detect a symlinked level. The first call is still needed to get the parent and the `absent`/`not_a_repo` reasons, so the overlap costs one `lstat`.
- **The `-e` pre-check before `path_contained`.** It is needed: `path_contained` returns 0 for a missing path, and without the check a missing file would be reported as a containment failure.

```cwf-review
state: findings
summary: normalise's per-entry change count and dry-run listing would add a second first-differing-line locator beside the new canonical check instead of sharing one; the test-deletion range for the removed read-path helper stops 18 lines short
```