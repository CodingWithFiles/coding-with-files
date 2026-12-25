<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: design   Task: 342
     Window start: bc530636368276a8f2bea49c6d7c8dce061a2e33   Run key: bc5306363682-1798202177
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- step-back: yes — four of this round's findings are about the child process, so it gets one home in `CWF::IO` and one stated contract, instead of four separate rules in the hook; reversal: none
- misalignment-1: applied — minor; a function in `CWF::IO` runs code in a child under a time limit and kills its process group (Correct)
- misalignment-2: applied — minor; the grouping is done in `BashRules::load`, so `--check` shows the order the hook uses; `merge_rules` stays, and the document's "Merge semantics" changes (Correct)

# Misalignment review: Task 342 design plan (second round)

I read the design whole. I checked it against the alignment set, the hook, `ToolCheck.pm`, `AgentScope.pm`, `BashRules.pm`, `CWF::IO`'s readers and child runners, `cwf-git-hook-dispatch`, `tool-check-rules.md` and `docs/conventions/perl.md`.

**Alignment set:** the header shows `dropped: 0` and `defects: 1` (`central-template-pool`, its `applies-when` text truncated). The design touches no template or phase set, so this does not weaken the review.

**Source history:** I did not read the three history artefacts, and no finding depends on them. I read the relevant parts of `tool-check-rules.md` as it stands now. I did not re-read `install.bash` this round.

**Last round:** all four of my findings are resolved in the current file.
- `resolve_activation` returns the deciding layer.
- The unused constants and hook branches are listed as going.
- The alarm goes, so the "never dies" contract stands.
- `resolve_home` uses `is_exposed`, and the `Common.pm` copy has a stated reason to stay.

**What aligns:**
- The exposure test as a `CWF::IO` read option fits the existing options and the single shared open.
- `CWF::ToolCheck` stays free of I/O.
- `bounds` has a real consumer, and `is_cwf_subagent_call` already holds its rule, so it need not be a second copy.
- Keeping the `budget-exhausted` and `matcher-raised` kinds reuses the existing failure vocabulary.
- D3 corrects the flag at its source and adds no second test in the hook.

## Findings

1. **The design does not say where the child-process code lives, and `CWF::IO` already has most of it.**
   - Where: D4 (second decision), the `CWF::IO` entry under "Not named by a-" ("one new read option"), and Interface Design.
   - What is wrong: `docs/conventions/perl.md` requires process I/O to go through `CWF::IO`, with no raw `pipe`, `open` or `binmode` outside it. `cwf-manage validate` enforces this (`io_boundary`, `PerlConventions.pm:1717`). The design lists only a read option for `CWF::IO`, so as written the pipe handling lands in the hook. That needs either exemption entries or a `CWF::IO` function, and the design names neither.
   - `capture_cmd` (`IO.pm:743-869`) already does the fork, pipe, time limit, kill and status decoding. It cannot be used unchanged, because it runs a program rather than a Perl sub and its `timeout` takes whole seconds only.
   - It also handles a case D4 does not mention: it puts the child in its own process group and kills the group. Suppose a trusted `perl` rule starts a program and only the child is killed. The program keeps the pipe open, and a hook that reads to end of file waits past the plugin's share.
   - What to do: name the home. The aligned choice is a function in `CWF::IO` that runs a code reference in a child under a fractional time limit. It should share `capture_cmd`'s group kill and status decoding, and end the child with `POSIX::_exit`. List it under `CWF::IO` in "Existing code", Component Overview and Interface Design. If the code stays in the hook, record the exemption and its reason, as `cwf-git-hook-dispatch` has, and state the group kill.

Grade: Correct, minor

2. **Trying trusted rules first changes a documented merge contract, and the design does not say so or where the reorder happens.**
   - Where: D4 (fourth decision, "`bash-rules` tries the rules of the two trusted layers before the checked-in ones") and the `BashRules.pm` entry.
   - What is wrong: `tool-check-rules.md:287-290` promises that a repeated `id` keeps its first-seen position, "so an override never reorders evaluation". The comment on `merge_rules` (`ToolCheck.pm:104-106`) says the same, and `t/tool-check.t:47` pins it for that function. Under D4, a project-local override of a checked-in rule moves ahead of every other checked-in rule. In the other direction, a checked-in override of a user-global rule moves behind the user's own rules. "Keeps today's order within each group" does not mention either case.
   - The place matters as well. `--check` prints the "effective ordered rule list" from the state `load` returns (hook lines 760-771). If the reorder is done in `verdict`, `--check` shows an order the hook does not use.
   - What to do: say that `BashRules::load` groups the merged list by provenance, so the hook and `--check` share one order. Leave `merge_rules` as it is, because `agent-scope` uses it too. Say that an overriding rule is placed by the layer its text comes from, and add § "Merge semantics" to the document passages that change.

Grade: Correct, minor

```cwf-review
state: findings
findings: 2
summary: The per-plugin child process has no stated home, though project convention puts process I/O in the shared I/O module, whose existing runner already handles time limits and killing the whole process group; trying trusted rules before checked-in ones breaks the documented promise that an override never reorders evaluation, and the diagnostic would print the wrong order unless the reorder happens at load
```