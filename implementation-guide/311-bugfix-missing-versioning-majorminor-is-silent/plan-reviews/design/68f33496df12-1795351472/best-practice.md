<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: design   Task: 311
     Window start: 68f33496df12056663de8ba11428018df3078de0   Run key: 68f33496df12-1795351472
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- best-practice-1: applied — D1/Interface: both readers croak unless wantarray, as read_json; D4 call sites use list assignment.

I reviewed `/home/matt/repo/coding-with-files/implementation-guide/311-bugfix-missing-versioning-majorminor-is-silent/c-design-plan.md` (design) against `/home/matt/analysis/perl-best-practices/best-practice-analysis/`, mainly subroutines.md, variables.md, error-handling.md, regular-expressions.md and command-line.md. The golang, postgres and requirements sources don't apply to a design for Perl code. The claude-code sources don't either: the only agent-facing changes are a relay step in the cwf-init skill and an allowlist entry.

**Prior round:** the predecessor's marker names best-practice. Its one finding (the seed CLI) has been applied. D5 and Helper CLI now give `--help`/`-h` and refuse any other argument before the config is read, as `cwf-version-next` does. I'm not raising it again.

**Changeset:** it contains only plan and review files, so no code path needed a rubric check. The sources not supplied because of the path cap did not affect this assessment.

**Consistent with the sources:**
- `local $SIG{__WARN__}` inside the existing `eval` is a localised and initialised package-variable change (variables.md 53/54).
- The D2 and D5 regexes use `\A`/`\z` with `[0-9]`, as regular-expressions.md recommends.
- `read_config` dies with a fixed line, and the reader returns a token for an outcome its caller expects (error-handling.md).
- `_reset_config_warning` uses the leading-underscore marker for private subs (naming-conventions.md 32).

## Findings

1. **The new pair-returning readers don't say what a scalar-context call gets.** Interface Design gives `project_config_at` and `project_config` only the list form `($cfg, $why)`.
   - **The trap:** a bare two-element `return` yields the last element in scalar context, which is `$why`. So `my $cfg = project_config(...)` gets `undef` for a healthy config and the string `absent` when there is no config. A later `$cfg->{...}` then reads nothing, or dies under strict refs.
   - **Why it is likely here:** every D4 row migrates a caller that currently does `my $cfg = eval { read_config() }` in scalar context.
   - **Conflict:** subroutines.md 120 says a list-returning sub should return the obvious scalar deliberately, because an undefined scalar behaviour is a trap.
   - **Project pattern:** the library already settles this one of two ways. `CWF::IO::read_json` (`.cwf/lib/CWF/IO.pm:254`) croaks unless called in list context. Most pair returns use `wantarray ? ($v, $why) : $v` (`CWF::Common`, `CWF::TaskPath:149`). `CWF::TaskState:4443-4447` gives the reason: a comment saying "list context only" does not bind a caller, and `wantarray` does.
   - **Fix:** state in Interface Design which convention both readers follow. Either croak outside list context, as `read_json` does, or return `$cfg` in scalar context (`{}` when absent, `undef` when unusable). Have e- add one scalar-context test.

```cwf-review
state: findings
findings: 1
summary: the new config readers return a (config, reason) pair with no defined scalar-context result, so a caller migrated from the old scalar read gets the reason string instead of the config; the library's own pair-returners guard this with wantarray or a croak
```