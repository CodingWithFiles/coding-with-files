#!/usr/bin/env perl
#
# fence-convergence.t — the deterministic fixtures Task 266's Step 12 names,
# which a corpus scan cannot supply.
#
# A corpus axis that returns empty reads as "no risk", and for the fail-narrow
# case that is the wrong reading: D10 named the disposition heading scan (now
# _disposition_locate) as the one site that can silently advance a checkpoint
# anchor past unreviewed code, so it
# gets a fixture asserted under prove rather than a delta that happened not to
# fire.
use strict;
use warnings;
use utf8;
use Test::More;
use Encode qw(encode);
use File::Temp qw(tempdir);
use FindBin;
use File::Path qw(make_path);
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(sealed_disposition);

use CWF::TaskState ();
use CWF::MarkdownParser qw(fence_map fence_unclosed);

my $tmp = tempdir(CLEANUP => 1);

sub write_wf {
    my ($name, $content) = @_;
    my $p = "$tmp/$name";
    open my $fh, '>:raw', $p or die "$p: $!";
    # The fixture headings carry an em dash, and the handle is :raw.
    print $fh encode('UTF-8', $content) or die "$p: $!";
    close $fh or die "$p: $!";
    return $p;
}

# A complete, otherwise-passing exec review record, so the only variable in the
# fail-narrow cases below is where the deferral heading sits.
my $REVIEW = <<'MD';
## Security Review

**State**: no findings

## Best-Practice Review

**State**: no findings

## Improvements Review

**State**: no findings

## Robustness Review

**State**: no findings

## Misalignment Review

**State**: no findings
MD

subtest 'fail-narrow: a FENCED deferral heading does not defer' => sub {
    plan tests => 2;

    # It must use the HEADING. A `**State**: deferred` fixture would assert
    # nothing, because the function never reads that line.
    my $fenced = write_wf('fenced-deferral.md', <<"MD");
# Exec file

## Notes

```markdown
## Changeset Review — Code (Deferred)
```

$REVIEW
MD
    is(CWF::TaskState::review_complete($fenced, $tmp, 'f'), 1,
       'a deferral heading inside a fence is an EXAMPLE, not a deferral');

    # Written by the library's writer into a parseable task directory: a record
    # carries an identity derived from its path, and a hand-typed one does not
    # verify. The heading is still what is being tested — the writer is the one
    # source of that heading.
    my $task = "$tmp/1-bugfix-fixture";
    make_path($task);
    my $live = write_wf('1-bugfix-fixture/f-implementation-exec.md', <<"MD");
# Exec file

$REVIEW
MD
    sealed_disposition($live, 'deferred');
    is(CWF::TaskState::review_complete($live, $tmp, 'f'), 0,
       'a live deferral heading is decisive on its own');
};

subtest 'review_complete refuses to return 1 on an unclosed fence' => sub {
    plan tests => 2;

    # Everything after the opener reads as fenced, so the file would judge as
    # "no review record at all" rather than "unreviewed". This function may only
    # ever fail WIDE.
    my $p = write_wf('unclosed.md', <<"MD");
# Exec file

$REVIEW

## Notes

```markdown
an opener with no closer
MD
    open my $fh, '<', $p or die;
    my @lines = <$fh>;
    close $fh;
    is((fence_map(\@lines))[1], 1, 'fence_map reports the file unclosed');
    is(CWF::TaskState::review_complete($p, $tmp, 'f'), 0,
       'and review_complete refuses to advance the anchor');
};

subtest 'fence_unclosed separates "open fence" from "cannot read"' => sub {
    plan tests => 6;

    my $closed = write_wf('closed.md', "# x\n\n```\ny\n```\n");
    is(fence_unclosed($closed), 0, 'closed fence => 0');

    my $open = write_wf('open.md', "# x\n\n```\ny\n");
    is(fence_unclosed($open), 1, 'unclosed fence => 1');

    # Scalar undef, NOT 0: returning 0 for an unreadable file is the exact
    # conflation this function exists to remove.
    my $missing = "$tmp/no-such-file.md";
    is(fence_unclosed($missing), undef, 'nonexistent path => undef in scalar context');

    # The difference between the chosen shape and a plain `return undef` lives
    # ENTIRELY in list context, so the scalar check above cannot detect it.
    my @r = fence_unclosed($missing);
    is(scalar @r, 2, 'unopenable returns two elements in list context');
    is($r[0], undef, 'first element is the answer, and it is undef');
    ok(defined $r[1] && length $r[1], 'second element carries the errno reason');
};

subtest 'fence_unclosed checks the READ, not just the open' => sub {
    plan tests => 2;

    # `open '<', $dir` SUCCEEDS on Linux and the read then fails. An unchecked
    # slurp yields undef, fence_map splits nothing, and this would return 0 —
    # "no unclosed fence" — for a path it could not read.
    my $dir = "$tmp/a-directory";
    mkdir $dir or die "mkdir $dir: $!";
    my $scalar = fence_unclosed($dir);
    is($scalar, undef, 'a directory path => undef, not 0');
    my @r = fence_unclosed($dir);
    is(scalar @r, 2, 'and the list form carries a reason');
};

subtest 'TC-47: the INSERT path normalises too' => sub {
    plan tests => 4;

    # _task_reference_set's field-absent branch is the FIRST-TIME set, i.e. the
    # common path, and it used to re-read the file — discarding the normalised
    # lines and then scanning, splicing and writing the un-normalised array.
    #
    # OBSERVED RED against the v1.1.265 baseline before this was written; the
    # harness is committed at
    # implementation-guide/266-feature-own-markdown-fence-and-section-scanning/evidence/observe-red.pl,
    # because the fix
    # shipped inside the Steps 1-8 commit and a test written after a fix cannot
    # show it was ever broken.
    my $crlf = write_wf('tc47-crlf.md', join("\r\n",
        '# T', '', '## Task Reference', '- **Task ID**: internal-1', '',
        '## Status', '**Status**: In Progress') . "\r\n");
    CWF::TaskState::anchor_set($crlf, 'a' x 40);

    open my $fh, '<:raw', $crlf or die;
    my $got = do { local $/; <$fh> };
    close $fh;
    unlike($got, qr/\r/, 'CRLF insert: no CR survives anywhere');
    like($got, qr/- \*\*Review Anchor\*\*: a{40}\n/,
         'CRLF insert: the inserted line is LF-terminated like the rest');

    # On a lone-CR file the baseline's re-read returned ONE line, so the insert
    # point was never found and the sub croaked against a file that has the
    # section.
    my $cr = write_wf('tc47-cr.md', join("\r",
        '# T', '', '## Task Reference', '- **Task ID**: internal-1', '',
        '## Status', '**Status**: In Progress') . "\r");
    my $err = '';
    eval { CWF::TaskState::anchor_set($cr, 'b' x 40); 1 } or $err = "$@";
    unlike($err, qr/No \#\# Task Reference section/,
           'lone CR: does not croak "No ## Task Reference section"');
    is($err, '', 'lone CR: does not die at all');
};

subtest 'TC-48: the INSERT path does not weld onto an unterminated last line' => sub {
    plan tests => 5;

    # The terminator rule was applied at two of the four write sites in
    # _task_reference_set. The splice was one of the two that lacked it: when
    # the insert point is end-of-array and the file's last line has no
    # terminator, _write_normalised's `join ''` fuses them into ONE physical
    # line. The damage is not cosmetic -- _task_reference_locate is
    # `^`-anchored, so neither key is ever findable again and the next
    # anchor_set appends a duplicate.
    #
    # `## Task Reference` is deliberately the LAST section here, with no final
    # newline, because that is the only shape that reaches the defect.
    my $path = write_wf('tc48-noeol.md', join("\n",
        '# T', '', '## Status', '**Status**: In Progress', '',
        '## Task Reference', '- **Task ID**: internal-1'));   # no trailing "\n"

    CWF::TaskState::anchor_set($path, 'c' x 40);

    my $got = slurp_raw($path);

    unlike($got, qr/internal-1- \*\*/,
           'the pre-existing last line is not welded to the inserted one');
    like($got, qr/^- \*\*Task ID\*\*: internal-1$/m,
         'the pre-existing key is still on a line of its own');
    like($got, qr/^- \*\*Review Anchor\*\*: c{40}\z/m,
         'and the inserted key is a line the ^-anchored scan can see');

    # The read helper's contract is that it does not ADD a missing final
    # terminator. The insert moves the absence to the new last line rather
    # than manufacturing one.
    unlike($got, qr/\n\z/, 'the file still ends without a final terminator');

    # The real consequence: a second set must FIND the key, not append a twin.
    CWF::TaskState::anchor_set($path, 'd' x 40);
    my $again = slurp_raw($path);
    is(scalar(() = $again =~ /\*\*Review Anchor\*\*/g), 1,
       'a second set replaces the key rather than duplicating it');
};

subtest 'TC-49: the LOOSE branch also keeps the terminator state' => sub {
    plan tests => 2;

    # The fourth write site. _task_reference_set's loose branch fires when an
    # in-section line carries the key but does NOT match the strict validator --
    # a malformed value. It is the one changed site TC-48 does not reach, and it
    # went untested when the terminator rule was applied to it.
    #
    # The key line is deliberately BOTH malformed (empty value, so $strict_re
    # misses it) and the unterminated last line.
    my $path = write_wf('tc49-loose.md', join("\n",
        '# T', '', '## Status', '**Status**: In Progress', '',
        '## Task Reference', '- **Review Anchor**:'));   # no trailing "\n"

    CWF::TaskState::anchor_set($path, 'e' x 40);
    my $got = slurp_raw($path);

    like($got, qr/^- \*\*Review Anchor\*\*: e{40}\z/m,
         'the malformed line is replaced in place');
    unlike($got, qr/\n\z/,
           'and the file still ends without a final terminator');
};

subtest 'the write path round-trips non-ASCII without double-encoding' => sub {
    plan tests => 6;

    # The read and the write must be pinned at BOTH ends. A plain `open` takes
    # its layers from the ambient PERL5OPT, and measured: inside CWF::TaskState
    # that yields BYTES even with -CDSLA set, while the same call in a script
    # yields decoded characters. Paired with an unconditional encode on the
    # write, that writes every non-ASCII character double-encoded -- silently,
    # because a byte string has no wide character to warn about.
    #
    # This is a regression test for a defect that actually shipped into a
    # workflow file during this task's own execution.
    for my $case (
        ['em-dash',   "an em dash \x{2014} here",  "\xE2\x80\x94"],
        ['pm-sign',   "plus-minus \x{00B1} here",  "\xC2\xB1"],
        ['above-ff',  "beyond latin1 \x{2764}",    "\xE2\x9D\xA4"],
    ) {
        my ($name, $line, $want_bytes) = @$case;

        my $p = write_wf("encode-$name.md", <<"MD");
# T

## Task Reference
- **Task ID**: internal-1

## Status
**Status**: Backlog

$line
MD
        CWF::TaskState::status_set($p, 'In Progress');

        open my $fh, '<:raw', $p or die "$p: $!";
        my $got = do { local $/; <$fh> };
        close $fh;

        like($got, qr/\Q$want_bytes\E/,
             "$name: the original bytes survive the rewrite");
        # U+00B1 is the one that fails SILENTLY: a decoded string printed to a
        # :raw handle writes it as ONE byte, and only codepoints above U+00FF
        # raise "Wide character in print" -- exactly the wrong way round.
        unlike($got, qr/\xC3\xA2\xC2|\xC3\x82\xC2/,
               "$name: and are not double-encoded");
    }
};

#==============================================================================
# The write path — TC-2, TC-6, TC-7, TC-10, TC-20, TC-21, TC-22, TC-23,
#                  TC-24, TC-26, TC-27
#
# Sited here rather than in t/cwf-set-status.t, which the plan nominated: these
# assert CWF::TaskState's contract directly, and that file's helpers spawn the
# script through a config fixture, which adds a process boundary between the
# assertion and the thing it is about.
#==============================================================================

sub slurp_raw {
    my ($p) = @_;
    open my $fh, '<:raw', $p or die "$p: $!";
    local $/;
    my $c = <$fh>;
    close $fh;
    return $c;
}

sub wf_body {
    my ($eol, @extra) = @_;
    return join($eol,
        '# Test File', '', '## Task Reference', '- **Task ID**: internal-1', '',
        '## Goal', 'Some goal text.', @extra, '',
        '## Status', '**Status**: Backlog', '**Blockers**: None') . $eol;
}

subtest 'TC-2 - the decoy is untouched by a write' => sub {
    plan tests => 3;

    my $p = write_wf('tc2.md', <<'MD');
# T

## Example
````markdown
```
## Status
**Status**: Decoy
````

## Status
**Status**: Backlog
MD
    my $before = slurp_raw($p);
    is(CWF::TaskState::status_set($p, 'Finished'), 1, 'the write reports a change');
    my $after = slurp_raw($p);

    like($after, qr/^\*\*Status\*\*: Decoy$/m,
         'the decoy inside the fence is byte-identical');
    is(scalar(() = $after =~ /^\*\*Status\*\*: Finished$/mg), 1,
       'exactly one line changed, and it is the live one');
};

subtest 'TC-6 / TC-22 / TC-26 - terminators normalise, content survives' => sub {
    plan tests => 10;

    for my $case (['lf', "\n"], ['crlf', "\r\n"], ['cr', "\r"]) {
        my ($name, $eol) = @$case;
        my $p = write_wf("tc6-$name.md", wf_body($eol));
        CWF::TaskState::status_set($p, 'Finished');
        my $after = slurp_raw($p);

        unlike($after, qr/\r/, "$name: uniformly LF afterwards");
        # THE CONTENT ASSERTION IS THE POINT, and a terminator-only check is not
        # a substitute. A writer that normalises into a blob but parses the
        # un-normalised file sees ONE line where the blob has n, overwrites line
        # 0 and discards the document — while the terminators still come back
        # LF. That implementation passes every CRLF fixture, because CRLF
        # preserves line counts. This is the assertion that fails it.
        like($after, qr/^Some goal text\.$/m, "$name: body content survives");
        like($after, qr/^- \*\*Task ID\*\*: internal-1$/m, "$name: the task-ref line survives");
    }

    # TC-26: normalisation rewrites the terminators that exist; it does not
    # manufacture one.
    my $p = write_wf('tc26.md', "# T\n\n## Status\n**Status**: Backlog");
    CWF::TaskState::status_set($p, 'Finished');
    unlike(slurp_raw($p), qr/\n\z/, 'a file with no final terminator does not gain one');
};

subtest 'TC-7 - read-modify-read within one process' => sub {
    plan tests => 2;

    my $p = write_wf('tc7.md', wf_body("\n"));
    is(CWF::TaskState::status_get($p), 'Backlog', 'first read');
    CWF::TaskState::status_set($p, 'Testing');
    is(CWF::TaskState::status_get($p), 'Testing',
       'the second read observes the modification — no path-keyed cache');
};

subtest 'TC-20 - the mode is PRESERVED, not defaulted and not hardcoded' => sub {
    plan tests => 3;

    # BOTH fixtures are required. A single 0600 case passes identically against
    # an implementation that hardcodes 0600 — the wrong fix, since it would
    # narrow a mode a user deliberately widened. The other half of the pair is
    # now held by atomic_write_text itself: it has no default mode, so an
    # omitted `mode` croaks rather than silently publishing 0644.
    for my $mode (0600, 0640) {
        my $p = write_wf(sprintf('tc20-%04o.md', $mode), wf_body("\n"));
        chmod $mode, $p or die "chmod: $!";
        CWF::TaskState::status_set($p, 'Finished');
        is((stat $p)[2] & 07777, $mode, sprintf('%04o is preserved', $mode));
    }

    # A stat failure ABORTS rather than falling back to the default.
    my $err = '';
    eval { CWF::TaskState::status_set("$tmp/no-such-file-at-all.md", 'Finished'); 1 }
        or $err = "$@";
    like($err, qr/Cannot stat/, 'a stat failure aborts, naming the class');
};

subtest 'TC-21 - the terminator transform is NARROW' => sub {
    plan tests => 4;

    # \R is (?>\x0D\x0A|\v) and \v is vertical whitespace, so s/\R/\n/g — the
    # mechanism b- FR4a and c- D15a both name — matches SEVEN codepoints, not
    # the three the contract enumerates. Form feed is the one an ordinary
    # document plausibly carries.
    for my $case (['nel', "\x{0085}"], ['ls', "\x{2028}"], ['ff', "\x{000C}"]) {
        my ($name, $char) = @$case;
        my $p = write_wf("tc21-$name.md",
            "# T\n\nbody${char}more\n\n## Status\n**Status**: Backlog\n");
        CWF::TaskState::status_set($p, 'Finished');
        like(slurp_raw($p), qr/\Qbody${\ encode('UTF-8', $char) }more\E/,
             "$name: U+" . sprintf('%04X', ord $char) . ' survives the write unchanged');
    }

    # On the <:raw path the transform runs over BYTES, and \R matches the byte
    # 0x85 — a UTF-8 continuation byte. U+2045 is E2 81 85.
    my $p = write_wf('tc21-raw.md', "# T\n\n\x{2045}\n\n```\nopen\n");
    is(fence_unclosed($p), 1,
       'fence_unclosed answers correctly on a file whose bytes include 0x85');
};

subtest 'TC-23 - BOTH idempotent early returns normalise' => sub {
    plan tests => 4;

    # TaskState.pm's two writers have the identical bypass — they return before
    # any write — and an earlier revision of the design named only the first.
    my $s = write_wf('tc23-status.md', wf_body("\r\n"));
    is(CWF::TaskState::status_set($s, 'Backlog'), 0,
       'status_set still reports 0 (unchanged)');
    unlike(slurp_raw($s), qr/\r/,
           'and the CRLF file was normalised once anyway');

    my $r = write_wf('tc23-ref.md', wf_body("\r\n"));
    CWF::TaskState::anchor_set($r, 'c' x 40);          # first set: the insert path
    my $again = CWF::TaskState::anchor_set($r, 'c' x 40);
    is($again, 0, 'anchor_set reports 0 for an unchanged value');
    unlike(slurp_raw($r), qr/\r/, 'and the file is LF');
};

subtest 'TC-24 - a symlinked target is refused, and BEFORE the stat' => sub {
    # THE DIFFERING MODE is what makes this an ordering test rather than a
    # refusal test: stat FOLLOWS symlinks, so a stat-before--l implementation
    # reads the TARGET's mode, and with equal modes that mistake is invisible.
    my $target = write_wf('tc24-target.md', wf_body("\n"));
    chmod 0640, $target or die;
    my $link = "$tmp/tc24-link.md";

    # The capability probe runs BEFORE the plan. Test::Builder croaks "You
    # tried to plan twice" once a plan is set, so `plan tests` followed by
    # `plan skip_all` turns the graceful skip on a filesystem without symlinks
    # into a hard failure -- the degraded-environment fallback becoming the
    # thing that breaks. TC-27 below already has this ordering.
    my $have_symlink = symlink($target, $link);
    plan skip_all => 'symlinks unavailable' unless $have_symlink;
    plan tests => 3;

    my $before = slurp_raw($target);
    my $err = '';
    eval { CWF::TaskState::status_set($link, 'Finished'); 1 } or $err = "$@";

    like($err, qr/symlink/i, 'the write is refused, naming the class');
    is(slurp_raw($target), $before, 'the target is untouched');
    # rename would otherwise replace the ENTRY, destroying the link and leaving
    # the target unchanged — a different outcome, not a guarded one.
    ok(-l $link, 'and the link itself still exists');
};

subtest 'TC-27 - a failed write leaves the target byte-identical' => sub {
    plan skip_all => 'running as root: the permission check does not bite' if $> == 0;
    plan tests => 2;

    # Once both writers route through atomic_write_text neither contains a
    # print or a close — the helper owns both, checks both, and unlinks the temp
    # on failure. So "simulate a print failure" names a path that no longer
    # exists. An unwritable containing directory is a failure the caller can
    # actually trigger, and it asserts the PROPERTY (which `open '>'` could not
    # have had) rather than the mechanism.
    my $dir = "$tmp/tc27";
    mkdir $dir or die "mkdir: $!";
    my $p = "$dir/wf.md";
    open my $fh, '>:raw', $p or die;
    print $fh encode('UTF-8', wf_body("\n"));
    close $fh;
    my $before = slurp_raw($p);

    chmod 0500, $dir or die "chmod: $!";
    my $err = '';
    eval { CWF::TaskState::status_set($p, 'Finished'); 1 } or $err = "$@";
    chmod 0700, $dir;

    isnt($err, '', 'the call dies');
    is(slurp_raw($p), $before, 'and the target is byte-identical');
};

subtest 'TC-10 - six distinct failure classes, and ONE read on the failure path' => sub {
    plan tests => 8;

    my %msg;

    # 1: invalid status value
    my $ok = write_wf('tc10-ok.md', wf_body("\n"));
    eval { CWF::TaskState::status_set($ok, 'NotAStatus'); 1 } or $msg{invalid} = "$@";
    like($msg{invalid} // '', qr/Invalid status/, 'class 1: invalid status value');

    # 2: no **Status**: field
    my $nofield = write_wf('tc10-nofield.md', "# T\n\n## Goal\nnothing\n");
    eval { CWF::TaskState::status_set($nofield, 'Finished'); 1 } or $msg{nofield} = "$@";
    like($msg{nofield} // '', qr/No \*\*Status\*\*: field/, 'class 2: no status field');

    # 3: unclosed fence — checked BEFORE class 2, because an unclosed fence
    # hides the **Status** line and "no status field" would be the wrong
    # diagnosis for a file that has one.
    my $unclosed = write_wf('tc10-unclosed.md',
        "# T\n\n```\n## Status\n**Status**: Backlog\n");
    eval { CWF::TaskState::status_set($unclosed, 'Finished'); 1 } or $msg{fence} = "$@";
    like($msg{fence} // '', qr/[Uu]nclosed code fence/, 'class 3: unclosed fence');
    unlike($msg{fence} // '', qr/No \*\*Status\*\*: field/,
           'class 3 is NOT reported as class 2');

    # 6: cannot stat (a missing file reaches this, where it used to reach
    # class 2 — a deliberate change to an existing string)
    eval { CWF::TaskState::status_set("$tmp/tc10-missing.md", 'Finished'); 1 }
        or $msg{stat} = "$@";
    like($msg{stat} // '', qr/Cannot stat/, 'class 6: cannot stat');

    # 5: symlinked target
    my $link = "$tmp/tc10-link.md";
    symlink($ok, $link);
    eval { CWF::TaskState::status_set($link, 'Finished'); 1 } or $msg{link} = "$@";
    like($msg{link} // '', qr/symlink/i, 'class 5: symlinked target');

    # The messages name the CLASS only — no line number, and no echo of the
    # offending line, which is model-written markdown read by an agent.
    unlike($msg{fence} // '', qr/\*\*Status\*\*: Backlog/,
           'no message echoes a line out of the artefact');

    # The read-count half of TC-10 lives in t/status-set-one-read.t: it needs
    # *CORE::GLOBAL::open installed BEFORE CWF::TaskState is compiled, because
    # `open` is resolved at compile time. An override installed here intercepts
    # nothing and counts zero — measured, which is why it moved.
    pass('read count asserted in t/status-set-one-read.t');
};

done_testing();
