<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: implementation-exec   Task: 303.1.3
     Window start: 3da0781233d766179d6e18f457b6faad9cd081f3   Run key: 3da0781233d7-1792166088
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

**Robustness review: 303.1.3, implementation-exec, round 2**

I read the prior round's robustness report. Its marker names this lens, so it is valid input.

**What I checked**
- The changes to `.cwf/lib/CWF/Validate/PerlConventions.pm` in the changeset, and the module as it now stands:
  - the new lexer states (`_mask_code`, lines 1006–1167 of the file);
  - `_quote_op` and `_delimited`;
  - `_call_end`, `_call_text`, `_closer` and `_sub_at`;
  - `_find_shell_spawns`, including the new `IO::File` branch;
  - the post-walk `_exemption_tally`.
- The hook change, `CWF::IO::init_script` and the test changes.
- Against the tree: there are no prototyped or signature subs under `.cwf`, and no `IO::File` or `<<~`.

**What the last round raised, and where it stands**
1. **Scripts that skip `init_script`.** Closed. `_check_init_script` runs on every walked script, and both post-checkout copies now call it inside their existing `eval`. A test covers it, including a call that appears only in a comment.
2. **The lexer misreading code silently.** Mostly closed:
   - `else`, `BEGIN` and `sub NAME` blocks now end as statements, and so do blocks after a control word's condition.
   - `print STDERR <<EOT` is now read as a heredoc.
   - A bare `<<WORD` after a term, with a `WORD` line following, is now reported as `unparsed`.
   - `perl.md` now says the scanner is heuristic outside the forms it lists.
   - What is left is `sub NAME(...) {`, which is still read as a subscript. That is not in the tree, and the doc now admits it.
3. **Stale exemptions that went unreported.** Closed. The tally now runs once, after the walk, and a test covers a walked file that is not Perl.
- `_closer` keeps `_island_end`'s old behaviour. The bare `return` in `_call_text` does not change any caller: each list-context `[$off, _call_text(...)]` still yields an undefined `$text`. The tests now use `local` for the exemption tables, which is safe if a test dies.

**Findings**

1. **The new `$control` flag can carry past the statement it belongs to, and then hide code from the shell-spawn check.** The diff sets it at changeset line 505 (file line 1075). It is cleared only by an opening bracket (line 1147) or a `;` (line 1162), never by a `}`.
   - A control word used as a modifier without parentheses therefore arms the next `(` it reaches, and that bracket now ends as `head` rather than a term. After `head`, a `/` starts a pattern.
   - Example within one statement: `return if length($s) / 2 > $n;`
   - Example across a block: `sub f { return 1 if $x }` followed by `my $avg = ($a + $b) / 2;`.
   - In both, `_delimited('/')` runs to the next `/` anywhere later in the file, and `_mask_interp` blanks everything in between. A `system("sh -c $y")` in that span disappears from the scanned text, and nothing is reported as `unparsed`.
   - This is new: before this diff, a `)` always ended as a term.
   - Suggested fix (one line): set `$control` only when a `(` follows the word, allowing for `my`/`our`/`state` and a loop variable. For example, `_peek(qr/\A\s*(?:(?:my|our|state)\s+)?(?:\$\w+\s*)?\(/)` in place of the plain assignment.

2. **`<<~WORD` after a term is still read silently as code.** The check that reports it as `unparsed` (changeset lines 541–545) only runs when the previous token is not a term.
   - So `print $fh <<~EOT` falls through to the generic path, and the heredoc body is lexed as code.
   - An apostrophe in prose in the body ("don't") then opens a string that blanks real code up to the next `'`.
   - The same line without `$fh` is reported as `unparsed`, so the outcome depends on the filehandle form.
   - Suggested fix: after a term, report `<<~` as `unparsed` when a quote or an identifier follows it. Keeping `<<~$y` out of that leaves room for the shift-of-complement reading.

3. **`IO::File` in a shell-spawn position passes unless the call text ends in `)`** (changeset lines 699–709).
   - `_call_end` does not stop at the `)` of `->new(...)`: it runs on to the `;`.
   - So `IO::File->new("id $x |") || die ...`, a `//` fallback, or a chained `->getline` all fail the `\)\s*\z` anchor, and the `else` branch sets `$ok = 1`. The indirect form `new IO::File "cmd |"` passes the same way.
   - Outside `CWF::IO`, the I/O-boundary rule flags every use of `IO::File` anyway. But TC-2 claims this rule still fires inside `CWF::IO`, and there `|| die` is the usual idiom.
   - Suggested fix: find `->(new|open)(` and match its bracket with `_closer`. When `->new` or `->open` is present but cannot be read, fail (`$ok = 0`) rather than pass.

4. **Minor.**
   - **Misleading cascade from `unparsed`.** A file reported as `unparsed` returns early from `_check_calls`, so the post-walk tally then reports its exemption entries as `exemption_unused` too. The fix text for those says to "Remove or fix … it is stale", which pushes a maintainer to delete valid exemptions while the real fault is in the scanner. Suggested fix: skip the tally for files that are `unparsed`.
   - **The trap-line check now accepts indentation.** `_check_hook_trap`'s match now allows leading whitespace (changeset line 229). An indented trap line inside a sub that is never called satisfies a check whose comment says the line counts "only where it runs".

**Outside this lens.** The `init_script` fix text and comment (changeset lines 251–262 and 753–755) say it "decodes STDIN, STDOUT, STDERR and @ARGV as UTF-8". `CWF::IO::init_script` (`/home/matt/repo/coding-with-files/.cwf/lib/CWF/IO.pm`, lines 39–47) does something different:
- it sets STDIN to `:raw`;
- it encodes `@ARGV` elements back to bytes;
- it puts the UTF-8 encoding layer only on STDOUT and STDERR.

```cwf-review
state: findings
summary: the new control-word flag carries past its statement, so a later "(…) / 2" is read as a regex that hides a system() call; <<~ after a filehandle variable and IO::File->new("cmd |") || die still pass silently
```