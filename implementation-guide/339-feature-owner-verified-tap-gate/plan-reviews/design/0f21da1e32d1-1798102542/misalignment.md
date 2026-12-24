<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: design   Task: 339
     Window start: 0f21da1e32d12bf7b969267b6d935fd95d427d98   Run key: 0f21da1e32d1-1798102542
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — minor; Correct: D2 names the shared pattern
- misalignment-2: applied — minor; Correct: D3 has the test that feeds one to the other
- misalignment-3: applied — minor; Simple: D5 uses the existing list
- misalignment-4: applied — minor; Correct: D5 names the passage and the module header

I checked the plan against the alignment set, my lens's report on the requirements plan, the changeset, and the code it touches: `TrustFiles.pm`, `Seal.pm`, `CWF::IO`, `CWF::Common`, `cwf-claude-settings-merge`, `cwf-seal` and `posttooluse-owner-question-stop`. The alignment set is degraded: 1 defect, `central-template-pool`, `applies-when` truncated. That entry does not bear on this plan.

**Previous phase:** both findings are carried through. D6 states that a tap skips the owner's check of `cwf-seal` and its libraries, and it sweeps every text about the waiver of a range.

**Aligned:**
- The hook names follow the existing `<event>-<name>` pattern, and separate hooks per job match the existing set.
- `CWF::IO::capture_cmd` supports what D3 needs: list form, `/dev/null` input, a time limit that kills the process group, and `env`.
- `CWF::IO::is_answered` is reused for "was this answered".
- D4's claim holds. `CWF::Seal::parse` rejects an unknown `CwF-` trailer and skips any other line. The environment label has a precedent in `CWF_STACK_OP`.
- D5's whole-word rule matches how `TrustFiles` already bounds names, so `t/posttooluse-owner-tap.t` stays usable.
- I found no existing mechanism that already runs a command from an answer.

**Not checked:** I did not run anything against Claude Code's hook reference. The plan already leaves the refusal before a question to a live test in g-.

## Findings

1. **The hidden-character rule does not name the shared definition it should reuse**
   - Where: D2, fourth bullet ("free of control characters other than the line break, and of invisible or reordering ones"), and "Existing code", which lists the reused helpers.
   - `.cwf/lib/CWF/Common.pm` line 32 already defines `$INVISIBLE_OR_UNASSIGNED`. It is exported and used by `record_free_text_ok`. It covers format characters, default-ignorable characters, private-use and unassigned ones.
   - Without the reference, d- is likely to write a second and probably narrower character class in `CWF::OwnerTap`. `record_free_text_ok` itself does not fit, because it refuses line breaks.
   - What to do: add `CWF::Common::$INVISIBLE_OR_UNASSIGNED` to the reused items, and say in D2 that the rule is that pattern plus control characters other than the line break. It works on decoded characters only, so the hook must decode the payload first, as the question-stop hook does.
   Grade: Correct, minor

2. **The waiver command's form gets a second definition with nothing keeping the two in step**
   - Where: D3's pattern, and "Existing code", which says the command shown is the line `CWF::Seal::waive_line` prints without the `! `.
   - `waive_line` (`.cwf/lib/CWF/Seal.pm` lines 32-36) builds that text and D3 states it again as a pattern. If `waive_line` changes, every tap is refused and only a live question shows it.
   - The project already handles this case: `TrustFiles.pm` keeps a copy of the run-record names, and `t/trust-files.t` checks it against the source.
   - What to do: say in D3 that a test feeds `waive_line`'s output, less the `! `, to `CWF::OwnerTap::check` and expects acceptance. The same test can show that the `start` form is refused.
   Grade: Correct, minor

3. **The settings-merge change should use the existing no-grant list**
   - Where: D5 ("The settings merge gives that hook no permission entry") and "Existing code" ("changes by one line").
   - `cwf-claude-settings-merge` already has `%NO_AGENT_GRANT` (lines 124-141), described as "Helpers no agent runs, so none gets a grant". It is read only in the command-helper branch (line 276). The hooks branch pushes `Bash($path)` unconditionally (line 292).
   - A one-line special case for this hook's name would be a second way to say the same thing.
   - What to do: say that the hook is added to `%NO_AGENT_GRANT` and that the hooks branch reads that list before pushing the entry. The hook must still be registered, so the test guards only the push and not the whole branch. That is two small edits, not one line.
   Grade: Simple, minor

4. **The documented list of `TrustFiles` rules is not among the texts that change**
   - Where: D6, which covers only texts about the waiver of a range and § "Seal signing".
   - `.cwf/docs/skills/security-review.md` lines 679-703 ("The `TrustFiles` rule") lists each rule the plugin applies and their shared limits, and each earlier task added its rule there. D5 adds a rule, but D6's sweep would not reach this passage.
   - The header comment of `TrustFiles.pm` lists the rules too, and says its limits are stated in that document.
   - What to do: add this passage and the module header to the texts D5 changes: one clause naming `posttooluse-owner-tap`, with the same limits.
   Grade: Correct, minor

```cwf-review
state: findings
findings: 4
summary: the tap design fits the existing hooks and seal code but omits four ties to what exists: the shared invisible-character pattern, a test keeping the waiver command pattern in step with the function that prints it, the settings merge's existing no-grant list, and the documented list of agent Bash denials that gains a rule
```