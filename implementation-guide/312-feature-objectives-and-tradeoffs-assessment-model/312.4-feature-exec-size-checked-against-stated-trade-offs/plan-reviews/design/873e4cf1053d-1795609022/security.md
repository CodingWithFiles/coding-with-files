<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: security   Phase: design   Task: 312.4
     Window start: 873e4cf1053de53a90f9bfa965625bbc4f3f3184   Run key: 873e4cf1053d-1795609022
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- security-1: applied — the shas come from the measure's own `measured <n> <start> <end>` line, the window it counted, checked as 40 hex in DD3 (Correct)

Security review of the 312.4 design plan (`c-design-plan.md`), round 2.

**What I checked**
- The plan as it stands now.
- The changeset. Its only path is the plan itself, so there was no code to apply FR4(a–e) to.
- How `CWF::IO::capture_cmd` scrubs the environment.
- How `CWF::TaskState::_probe_post_round` runs `--probe` (`.cwf/lib/CWF/TaskState.pm:3303–3326`).
- The git-location variable list in `CWF::Common` (line 421).

**Last round's findings**
- security-1 is applied. DD3 now runs the measure as `$FindBin::Bin/security-review-changeset` through `capture_cmd`, discards its stderr, and accepts only the DD2 line forms. Anything else becomes `measurement failed: git error`.
- security-2 is applied. DD3 checks `--task-num` against an anchored pattern, does not echo a rejected value, and calls `resolve_num` before any file read or subprocess.

**Still sound**
- DD1/DD2 measure from one commit to another. Nothing is staged or written, and no untracked files are counted.
- The extra end-anchor checks in DD2 close the false `within` that an empty window would give.
- d- input is parsed strictly. The failure tokens are a fixed set.
- Hash entries are refreshed in the same diff as the code.

**Note for d- (not a finding)**
DD3 says "the shared env scrub". `capture_cmd`'s default scrub (`@GIT_ENV_SCRUB`) does not remove `GIT_DIR`, `GIT_OBJECT_DIRECTORY` and the like. The `--probe` call DD3 cites also passes `unset => \@GIT_LOCATION_VARS` and a `chdir`. d- should copy that call whole, not just the default scrub. A caller's environment is the author's own trust domain, and the normal run inherits it too, so this is not new attack surface.

## Findings

1. **Nothing says where the printed block's anchor shas come from**
   DD4's block prints `<start7>..<end7>`, but DD2's measure prints only `measured <n>` or a failure token. No decision says how `cwf-exec-size` gets the two shas. If it reads the f- and g- `**Review Anchor**` fields itself, it skips `resolve_anchor_recorded`'s format, ancestry and checkpoint checks. It could then copy unvalidated wf-file text into the g- record, and the shas shown might not be the window that was counted. That breaks DD3's claim that only checked values reach the block. Fix: in DD2, make the success line `measured <n> <start-sha> <end-sha>`, built from the anchors the measure already resolved. In DD3, accept only 40-hex values in that line and shorten them there. Then the shas shown are, by construction, the window that was counted.
   Grade: Correct, important

```cwf-review
state: findings
findings: 1
security: 1
summary: the size block prints the window's start and end shas but the design never says where the new helper gets them, so it could print unchecked anchor text instead of the window that was actually counted
```