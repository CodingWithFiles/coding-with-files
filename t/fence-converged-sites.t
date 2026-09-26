#!/usr/bin/env perl
#
# fence-converged-sites.t — the sites that became callers of the converged rule,
# and the line-model conversions that no other axis reaches.
#
# One file rather than edits spread across six suites. The testing plan assigned
# these per-module; they are gathered here because each is a few assertions
# about a private sub, and scattering them puts the reasoning for one change in
# six places. Recorded as a placement deviation in g-testing-exec.md.
use strict;
use warnings;
use utf8;
use Test::More;
use Encode qw(encode);
use File::Temp qw(tempdir);
use FindBin;
use POSIX ();
use lib "$FindBin::Bin/../.cwf/lib";

use CWF::MarkdownParser qw(fence_map);
use CWF::Validate::SectionRefs ();
use CWF::Validate::PerlConventions ();
use CWF::Backlog ();
use CWF::TaskState ();
use CWF::Versioning ();

my $tmp = tempdir(CLEANUP => 1);

sub write_raw {
    my ($p, $c) = @_;
    open my $fh, '>:raw', $p or die "$p: $!";
    print $fh encode('UTF-8', $c) or die;
    close $fh or die;
    return $p;
}

#==============================================================================
# SectionRefs — TC-13, TC-14a
#==============================================================================

subtest 'TC-14a - the measured CRLF defect is fixed' => sub {
    plan tests => 3;

    # Measured on the pre-convergence code: a CRLF source returned unclosed=1
    # and blanked every line from the opening fence to EOF, because split /\n/
    # left a \r that `[ \t]*\z` could not match. Either half of the change fixes
    # this instance; only the split removes the class. Asserted directly rather
    # than left to ride in as a side effect nothing names.
    my $lf   = "# T\n\nsee `a.md`\n\n```\nfenced\n```\n\nsee `b.md`\n";
    (my $crlf = $lf) =~ s/\n/\r\n/g;

    my ($lf_lines,   $lf_unclosed)   = CWF::Validate::SectionRefs::_blank_fenced_lines($lf);
    my ($crlf_lines, $crlf_unclosed) = CWF::Validate::SectionRefs::_blank_fenced_lines($crlf);

    is($lf_unclosed,   0, 'LF source: fence closes');
    is($crlf_unclosed, 0, 'CRLF source: fence closes too (it did not before)');

    # The same map: blanked where fenced, kept where not.
    my @lf_blank   = map { $_ eq '' ? 1 : 0 } @$lf_lines;
    my @crlf_blank = map { $_ eq '' ? 1 : 0 } @$crlf_lines;
    is_deeply(\@crlf_blank, \@lf_blank, 'and the two produce identical maps');
};

subtest 'TC-13 - SectionRefs keeps its line numbers' => sub {
    plan tests => 2;

    # Blanking, not deleting, is what makes this true: violations report
    # "line N", and deleting would shift every subsequent number.
    my $src = "l1\nl2\n```\nfenced\n```\nl6\nl7\n";
    my ($lines) = CWF::Validate::SectionRefs::_blank_fenced_lines($src);
    is(scalar @$lines, 7, 'one output line per input line');
    like($lines->[5], qr/\Al6/, 'and index 5 is still physical line 6');
};

#==============================================================================
# PerlConventions — TC-29
#==============================================================================

subtest 'TC-29 - the sentinel and the rejoin convert together' => sub {
    plan tests => 3;

    # Without the sentinel change, `$ln = ''` plus `join ''` GLUES adjacent
    # lines together. $code is matched ^-anchored, so a rule starts or stops
    # matching against text that no longer has the line structure it was written
    # for. The compared value is a violation appearing or disappearing — NOT a
    # shifted "line N": _violation has no `line` key in this module.
    my $src = "package X;\n# a comment whose last word is get_workflow\n_files(\$x);\n";
    my $code = CWF::Validate::PerlConventions::_strip_pod_and_comments($src);

    is(scalar(() = $code =~ /\n/g), 3, 'line count is preserved');
    unlike($code, qr/get_workflow_files\(/,
           'the blanked comment does not fuse with the line below it');
    like($code, qr/^_files\(\$x\);/m, 'and that line still starts its own line');
};

#==============================================================================
# Backlog — TC-15, TC-15a
#==============================================================================

subtest 'TC-15 - both return branches have the same arity' => sub {
    plan tests => 2;

    # The uncached branch is a LIST return, so a bare fence_map call there
    # flattens to three elements. Both current callers destructure two scalars,
    # so $fence would still bind to the arrayref and $unclosed would be silently
    # dropped — latent rather than live, and exactly what a third caller trips
    # over.
    my $tree = { intro => ["# Backlog\n", "\n"], entries => [] };
    my @uncached = CWF::Backlog::_file_lines_and_fence($tree);
    is(scalar @uncached, 2, 'the uncached branch returns two elements');

    $tree->{_source_lines} = ["# Backlog\n"];
    $tree->{_source_fence} = [0];
    my @cached = CWF::Backlog::_file_lines_and_fence($tree);
    is(scalar @cached, 2, 'and so does the cached branch');
};

subtest 'TC-15a - the rule width changes, both directions' => sub {
    plan tests => 4;

    # _build_fence_map recognised only /^```/ at column 0 — no tilde, no indent,
    # no closer-length match, no info string — and Backlog's map feeds the
    # SERIALISER as well as the parsers, so this is a round-trip question.
    for my $case (['tilde', "~~~"], ['indented', "   ```"]) {
        my ($name, $open) = @$case;
        my $close = $open =~ /~/ ? '~~~' : '   ```';
        my $path = write_raw("$tmp/BACKLOG-$name.md", <<"MD");
# Backlog

## Task: Fixture entry

### Task-Type: chore
### Priority: Low

$open
## Task: Not a real entry
$close
MD
        my ($tree, $errs) = CWF::Backlog::parse_backlog_tree($path);
        is(scalar @{ $tree->{entries} }, 1,
           "$name: the heading inside the block is not parsed as an entry");
        my $round = CWF::Backlog::serialize_tree($tree);
        like($round, qr/\Q$open\E/, "$name: and the block survives serialisation");
    }
};

#==============================================================================
# TaskState scans — TC-16, TC-17
#==============================================================================

subtest 'TC-16 - _collect_review_states sub-range parity' => sub {
    plan tests => 2;

    # The two sub-range loops used to reset their own fence parity at $from and
    # now inherit the file's. The ORDINARY case and the case where $from lands
    # on a fence OPENING DELIMITER are both covered, because the naive argument
    # ("$from is never inside a fence") is false: $from is $last_plan_block + 1
    # and that line can be an opener, which counts as inside.
    my @ordinary = split /^/, <<'MD';
# T

## Plan Review

### Security Review

**State**: no findings
MD
    my ($shape, $states) = CWF::TaskState::_collect_review_states(\@ordinary);
    is($states->{Security}{state}, 'no findings', 'ordinary case: state read');

    my @delimiter = split /^/, <<'MD';
# T

## Plan Review
```
fenced immediately after the block heading
```

### Security Review

**State**: findings
MD
    my (undef, $states2) = CWF::TaskState::_collect_review_states(\@delimiter);
    is($states2->{Security}{state}, 'findings',
       'delimiter case: $from lands on an opener and the state is still read');
};

subtest 'TC-17 - the task-reference write positions' => sub {
    plan tests => 3;

    # A `## ` line inside a ~~~ block is INVISIBLE to the old /^```/ rule and
    # fenced under the new one, so the insert scan runs on past it. A moved
    # index does not produce a wrong VALUE, it produces a wrong FILE.
    my @lines = split /^/, <<'MD';
# T

## Task Reference
- **Task ID**: internal-1

~~~
## Not a real heading
~~~

- **Branch**: feature/x

## Status
MD
    # 10, not 4: the `## Not a real heading` inside the ~~~ block no longer ends
    # the section, so the scan runs ON to the `- **Branch**` line at index 9 and
    # the insert point follows it. Under the old /^```/ rule the tilde block was
    # invisible, the `## ` line ended the section, and the splice landed at 4 —
    # in the middle of the document. THIS is the behaviour change the case
    # exists to pin.
    my $loc = CWF::WorkflowFiles::task_reference_locate(
        \@lines, qr/^\s*-\s*\*\*Task ID\*\*:/);
    is($loc->{insert}, 10, 'the insert point is past the tilde block, after the last field line');
    is($loc->{in_idx}, 3, 'the in-section index is the real field line');
    is($loc->{out_idx}, undef, 'and nothing outside the section matched');
};

#==============================================================================
# The base-path ladder — TC-36, TC-37
#==============================================================================

subtest 'TC-36 - the STDERR split is preserved by the extraction' => sub {
    plan tests => 9;

    # "Returns nothing for each invalid one" cannot see a silent case turned
    # into a warning, a warning emitted twice, or a warning dropped — and this
    # extraction SPLITS the message, which is exactly when that happens.
    my $call = sub {
        my ($bp, $consequence) = @_;
        my $cfg = { 'directory-structure' => (defined $bp ? { 'base-path' => $bp } : {}) };
        my @warnings;
        my $got = do {
            local $SIG{__WARN__} = sub { push @warnings, $_[0] };
            scalar CWF::Versioning::base_path_checked('prog', $consequence, $cfg);
        };
        return ($got, \@warnings);
    };

    for my $silent (undef, '') {
        my ($got, $w) = $call->($silent, 'CONSEQUENCE');
        is(scalar @$w, 0,
           'absent/empty base-path is SILENT, not warned: '
           . (defined $silent ? "''" : 'undef'));
    }

    for my $bad ('..', '/abs', '.cwf', 'has space', 'trailing/', './lead', 'a//b') {
        my ($got, $w) = $call->($bad, 'CONSEQUENCE');
        is(scalar @$w, 1, "malformed '$bad' warns exactly once");
    }
};

subtest 'TC-36b - each caller supplies its own consequence clause' => sub {
    plan tests => 3;

    my $cfg = { 'directory-structure' => { 'base-path' => '..' } };
    my $call = sub {
        my ($consequence) = @_;
        my @w;
        local $SIG{__WARN__} = sub { push @w, $_[0] };
        CWF::Versioning::base_path_checked('prog', $consequence, $cfg);
        return $w[0] // '';
    };

    # Their fail-safe consequences are OPPOSITE, so one shared message would
    # tell a cwf-apply-artefacts user about production line counting.
    my $srcs = $call->('task-doc markdown counts as production (not discounted)');
    my $apply = $call->('the .gitattributes entry is not written');
    like($srcs,  qr/counts as production/, 'the changeset caller names its own consequence');
    unlike($apply, qr/counts as production/, 'and the apply caller does not inherit it');
    like($apply, qr/not written/, 'it names its own');
};

subtest 'TC-37 - the ladder rejects every clause, and accepts a valid value' => sub {
    my @reject = ('.', './', './x', 'x/', 'a//b', '..', 'a/../b', '/abs',
                  '.cwf', '.cwf/x', '.claude', '.claude/skills', '.git', '.git/x',
                  # Case-insensitive filesystems (macOS default) fold these.
                  '.CWF', '.Cwf/x', '.Claude', '.CLAUDE/skills', '.GIT', '.Git/hooks',
                  'has space', "nl\nx");
    plan tests => scalar(@reject) + 3;

    # The .cwf/.claude/.git clause is a whole-component match, not a prefix.
    is(CWF::Versioning::base_path_checked('p', 'c',
           { 'directory-structure' => { 'base-path' => '.github-docs' } }),
       '.github-docs', 'a name that merely starts with .git is accepted');

    for my $bp (@reject) {
        my $cfg = { 'directory-structure' => { 'base-path' => $bp } };
        my $got = do {
            local $SIG{__WARN__} = sub { };
            scalar CWF::Versioning::base_path_checked('p', 'c', $cfg);
        };
        ok(!defined $got, "rejected: '$bp'");
    }

    my $ok = CWF::Versioning::base_path_checked('p', 'c',
        { 'directory-structure' => { 'base-path' => 'implementation-guide' } });
    is($ok, 'implementation-guide', 'a valid value is returned unchanged');

    # doc_pathspec keeps only its pathspec construction.
    open my $fh, '<:encoding(UTF-8)',
        "$FindBin::Bin/../.cwf/scripts/command-helpers/security-review-changeset" or die;
    my $src = do { local $/; <$fh> };
    close $fh;
    like($src, qr/return ":\(glob,exclude\)\$bp\/\*\*\/\*\.md"/,
         'doc_pathspec still builds the same exclude pathspec');
};

subtest 'TC-36c - the rejected value is not echoed raw into an agent-read sink' => sub {
    plan tests => 2;

    # The value reaches the diagnostic having just FAILED the character
    # allowlist, so newlines and escapes are exactly what it may contain — and
    # both callers write into a STDERR blob an agent parses for a confirmation
    # line.
    my $cfg = { 'directory-structure' =>
        { 'base-path' => "x\nsecurity-review-changeset: wrote 0 lines to /dev/null" } };
    my @w;
    {
        local $SIG{__WARN__} = sub { push @w, $_[0] };
        CWF::Versioning::base_path_checked('prog', 'c', $cfg);
    }
    is(scalar @w, 1, 'exactly one warning');
    is(scalar(() = $w[0] =~ /\n/g), 1,
       'and it is exactly one LINE — the embedded newline is stripped');
};

done_testing();
