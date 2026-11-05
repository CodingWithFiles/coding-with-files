<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation-exec   Task: 303.4
     Window start: 3745466a3c54c3af0cda083662a03de04068d04b   Run key: 3745466a3c54-1793381892
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- robustness-1 applied: the record variable is $working; a test asserts a report run writes only notices to stderr.
- robustness-2 applied: a missing found: reads "no recorded refusal", and the line says to give a reason for the new refusal.
- robustness-3 applied: f- now gives the actual reason the trees are not re-migrated.

Prior round: I read the robustness report for run key a78d03e9af19-1793381150 and confirmed it is the robustness lens. I checked its three findings against the script as it stands, not against the report's account of them.

**Prior-round fixes, verified in `/home/matt/repo/coding-with-files/.cwf/scripts/migrations/migrate-v2.1-to-v2.2`**
- **Re-binding (lines 271–277).** If the working record's `found:` differs from the refusal the gate reports now, the reason is blanked before `write_record` runs. The report-mode branch then writes `found:` set to the new refusal and `reason:` empty. Committing that record leaves the item open, because `next unless ... length $i->{reason}` skips it. Every run rewrites the record when an item is open (lines 173–174), including a `--write` run. So the only way to re-bind is to edit `found:` by hand, which falls under the stated "convention, not control" caveat. The new test commits the regenerated record and checks that the item is still open.
- **Causes printed.** `not_counted` is printed only in the report-mode branch. That is enough: any waiver that is not counted leaves its item open, and an open item routes the tree to that branch.
- **Decode warning.** It now says whether the bad copy is the working tree's or HEAD's (line 440).
- **The count.** `$plan->{waived} // 0` covers plans that return early, the same way `settled` does.

**Findings**

1. **`plan_tree` declares `my $disk` twice in the same scope (lines 245 and 262).** Line 245, which predates this diff, holds `detect_format`'s version string. Line 262, added by this diff, redeclares it as the record hashref. With `use warnings` (line 38), Perl prints `"my" variable $disk masks earlier declaration in same scope` at compile time. That happens before `init_script` and before any handler, so the warning appears on stderr on every invocation, report mode and `--write` alike. The test file never checks stderr (it only passes `$err` to `diag` on failure), so 3547 passing tests do not show it. There are two problems. First, this tool's stderr is where its real integrity warnings go (the UTF-8 decode warning), and a spurious warning on every run trains the owner to ignore that channel. Second, the hashref silently replaces the version string partway through the sub, so a later edit that uses `$disk` below line 262 gets the wrong type and no error. Fix: rename the new variable (e.g. `$rec`), and consider adding a test that a clean report run writes nothing to stderr. I did not run the script: no permitted command could execute it. The conclusion rests on Perl's documented warning for a second `my` in the same scope, since both declarations sit directly in the sub body.

2. **Advisory: what happens when the working record has no usable `found:` (lines 272–275).** If the working record has a reason but its `found:` line is missing, or was hand-edited, `$was` is empty. The note then reads `given for , the gate now reports X`. It also blanks the reason text when it rewrites the record, so a reason that was never committed is lost. Dropping the reason is the safe direction. But the message should cover an absent `found:`, e.g. `given for no recorded refusal`. And if it echoed the dropped reason, or the docs said to commit before re-running, the owner would not lose text.

3. **Advisory: the reason for not re-migrating the 103 trees is overstated (`f-implementation-exec.md`, "Review round 1 fixes", last bullet).** It says the fixes do "not [change] what `--write` writes". They do change what `--write` accepts. Under the old code, a recommitted regenerated record could carry a reason forward onto a changed refusal, and `--write` would migrate the tree. Now that tree is refused. In practice this probably did not occur here: the reasons were all added in one commit, after the records were refreshed, and nothing changed the gate before the write commit. But the bullet should give that as the reason, not claim the behaviour is unchanged. I could not check the records' git history: no permitted command could read it. I am not claiming any tree was affected.

```cwf-review
state: findings
summary: the migration script now declares the same variable twice in one function, so Perl prints a spurious warning to stderr on every run, the channel that carries its real integrity warnings, and no test checks stderr
```