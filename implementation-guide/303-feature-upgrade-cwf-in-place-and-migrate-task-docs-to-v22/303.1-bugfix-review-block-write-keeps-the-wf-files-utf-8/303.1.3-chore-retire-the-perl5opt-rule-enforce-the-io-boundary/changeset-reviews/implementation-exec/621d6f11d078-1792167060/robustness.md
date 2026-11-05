<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation-exec   Task: 303.1.3
     Window start: 621d6f11d07894a5fe1ab29a026d7603eb495f56   Run key: 621d6f11d078-1792167060
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

**Robustness review: 303.1.3, implementation-exec, round 3**

The prior-round input names this lens (robustness, implementation-exec, run `3da0781233d7-1792166088`), so I used it as context. I reviewed the code as it stands in `/home/matt/repo/coding-with-files/.cwf/lib/CWF/Validate/PerlConventions.pm`: `validate`, `_check_file`, `_check_calls`, `_call_exempt`, `_exemption_tally`, `_mask_code`, `_quote_op`, `_call_end`, `_call_args`, `_is_call_word`, `_literal_text` and `_find_shell_spawns`. I also read the new tests.

**Prior findings, checked against the current code**
- **Control flag leaking into a later statement:** fixed. `$control` is now set only when a `(` follows straight away, after an optional `my`/`our`/`state` and a loop variable. So no other bracket can come between, and the flag can't reach a later statement.
- **`<<~` after a term:** fixed (around line 1117). An indented heredoc is now reported as `unparsed` whatever comes before it.
- **`IO::File->new(...) || die`:** fixed. Once the `(` is seen, `_call_end` stops at the matching `)`. `_call_args` splits on the blanked copy, so a comma inside a literal doesn't split the argument. An empty or unending argument list leaves `@a` empty, which sets `$ok = 0`. Any other form fails closed. The `CWF::IO::File` style is skipped through `_qualified_ok`.
- **Unparsed files flagging their exemptions as unused:** fixed. `seen` is one shared hashref (it comes from the `%run` copy in `validate`), so the `unparsed` flag set in `_check_calls` reaches the tally. Limiting the skip to `io_boundary` is correct, because `git_z` matching happens apart from the masker.
- **Trap line:** it must now start at column 0 again.
- **`_call_exempt` named pairs:** safe. `_sub_at` always returns exactly one scalar, so the pairs can't shift.
- **`qx` change:** `qx` with a word delimiter after whitespace, and the `unparsed` result for a comment before a delimiter, both match how Perl parses quote operators. `=>` keys, `->name` and bareword subscripts are still caught before this point.

**Findings**

1. **A statement modifier with a bracketed condition still turns the bracket into a block head.** The comment at changeset lines 172–175 (file lines 1086–1089) says "as a statement modifier it has none", meaning no `(`. That is not true: a modifier can be followed by a bracket, as in `return 1 if ($a + $b) / 2 > $n;`.
   - The peek matches `if (`, so `$control` is set and the `(` closes to `head`. After `head`, the `/` branch (line 1106) starts a pattern.
   - `_delimited('/')` then runs to the next `/` anywhere later in the file, and blanks everything in between. A `system(...)` in that span drops out of the scanned text and nothing is reported. If no later `/` exists, the file is reported as `unparsed`, so the silent case needs one.
   - This is the same mis-read as last round's finding 1, reached by a different way into it. The TC-1 seeds cover only modifiers with no bracket (`if length(...)`, `if $x`).
   - I found no instance in `.cwf/`; the regex matches I got were false hits on inner parentheses. So the risk is latent, not live.
   - Suggested fix: set `$control` only where a control word can begin a statement, i.e. when `$prev eq 'stmt'`, plus the label case (`LABEL: for (`, where `$prev` is `op`). Checking `$prev ne 'term'` is not enough: in `return if (`, `return` leaves `$prev` as `op`.

2. **`->open` on an existing handle is never checked, so failing closed on a bare `IO::File->new` doesn't close the hole it was added for.** perl.md (changeset lines 279–281) and the comment at lines 213–217 justify failing closed on a bare `IO::File->new` because "a later `->open` on it cannot be followed". But `_is_call_word` rejects any word after `->` (line 1341), so no `->open` is ever checked. This one passes inside `CWF::IO`:
   ```perl
   my $fh = IO::File->new($f, '<'); $fh->open("id $x |");
   ```
   Outside `CWF::IO` the I/O-boundary rule still flags the `IO::File` word, so the exposure is limited to the module where this rule is meant to keep firing (TC-2).
   - Suggested fix: either check `->open(` calls with the same mode and literal test as `IO::File` (expect some false positives on unrelated `->open` methods, which is acceptable inside `CWF::IO`), or reword perl.md so it doesn't imply coverage that isn't there.

3. **Advisory: the code and the docs disagree about which forms are allowed.** The code accepts `use`, `require` and `no IO::File` (line 1533). The comment names `use` or `require`, and perl.md names only `use`. All three are harmless; the docs should just list the same set.

```cwf-review
state: findings
summary: a statement modifier followed by a bracketed condition (return 1 if ($a + $b) / 2 > $n) still makes the scanner read the next slash as a pattern, which can hide a system() call; ->open on an existing IO::File handle is never checked despite the docs implying it is
```