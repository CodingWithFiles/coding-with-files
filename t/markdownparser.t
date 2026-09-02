#!/usr/bin/env perl
#
# markdownparser.t - Unit tests for CWF::MarkdownParser
#
use strict;
use warnings;
use Test::More;
use File::Temp qw(tempdir);
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";

BEGIN { use_ok('CWF::MarkdownParser', qw(extract_field find_field_line)) }
use CWF::MarkdownParser qw(find_field_line_lines has_section fence_map);
use CWFTest::Fixtures qw(create_fence_fixtures);
use Encode qw(encode);
use POSIX ();
use Pod::Checker ();

#==============================================================================
# Helpers
#==============================================================================

sub write_md {
    my ($dir, $name, $content) = @_;
    my $path = "$dir/$name";
    open my $fh, '>', $path or die "Cannot write $path: $!";
    print $fh $content;
    close $fh;
    return $path;
}

my $tmp = tempdir(CLEANUP => 1);

# Status-specific regexes (same patterns TaskState will use)
my $STATUS_SECTION_RE = qr/^## (?:Current )?Status\s*$/i;
my $STATUS_KEY_RE     = qr/^\*\*Status\*\*:\s*(.+?)\s*$/;

#==============================================================================
# extract_field() — status extraction (preserves all 7 original scenarios)
#==============================================================================

subtest 'extract_field - standard Status section' => sub {
    plan tests => 1;

    my $f = write_md($tmp, 'std.md', <<'MD');
# My File

## Status
**Status**: Finished
MD
    is(extract_field($f, $STATUS_SECTION_RE, $STATUS_KEY_RE), 'Finished', 'extracts status from ## Status section');
};

subtest 'extract_field - Current Status section' => sub {
    plan tests => 1;

    my $f = write_md($tmp, 'cur.md', <<'MD');
# My File

## Current Status
**Status**: In Progress
MD
    is(extract_field($f, $STATUS_SECTION_RE, $STATUS_KEY_RE), 'In Progress', 'extracts status from ## Current Status section');
};

subtest 'extract_field - missing section returns Unknown' => sub {
    plan tests => 1;

    my $f = write_md($tmp, 'nosec.md', <<'MD');
# My File

## Goal
No status here.
MD
    is(extract_field($f, $STATUS_SECTION_RE, $STATUS_KEY_RE), 'Unknown', 'returns Unknown when no Status section');
};

subtest 'extract_field - status in code block is ignored' => sub {
    plan tests => 1;

    my $f = write_md($tmp, 'codeblock.md', <<'MD');
# My File

## Notes
```
**Status**: Fake
```

## Status
**Status**: Backlog
MD
    is(extract_field($f, $STATUS_SECTION_RE, $STATUS_KEY_RE), 'Backlog', 'ignores status patterns inside code blocks');
};

subtest 'extract_field - status outside Status section is ignored' => sub {
    plan tests => 1;

    my $f = write_md($tmp, 'wrong-section.md', <<'MD');
# My File

## Goal
**Status**: This should be ignored

## Status
**Status**: Testing
MD
    is(extract_field($f, $STATUS_SECTION_RE, $STATUS_KEY_RE), 'Testing', 'only reads status from ## Status section');
};

subtest 'extract_field - nonexistent file returns Unknown' => sub {
    plan tests => 1;

    is(extract_field('/nonexistent/path/to/file.md', $STATUS_SECTION_RE, $STATUS_KEY_RE), 'Unknown', 'returns Unknown for missing file');
};

subtest 'extract_field - trailing whitespace trimmed' => sub {
    plan tests => 1;

    my $f = write_md($tmp, 'trail.md', "## Status\n**Status**: Finished   \n");
    is(extract_field($f, $STATUS_SECTION_RE, $STATUS_KEY_RE), 'Finished', 'trailing whitespace trimmed from status value');
};

#==============================================================================
# extract_field() — non-status fields
#==============================================================================

subtest 'extract_field - Task field from Task Reference section' => sub {
    plan tests => 1;

    my $f = write_md($tmp, 'taskref.md', <<'MD');
# My Task

## Task Reference
- **Task ID**: internal-105
- **Task**: 105 (chore)
- **Branch**: chore/105-slug

## Status
**Status**: Finished
MD
    is(extract_field($f, qr/^## Task Reference/, qr/^\- \*\*Task\*\*:\s*(.+?)\s*$/),
       '105 (chore)', 'extracts Task field from Task Reference section');
};

subtest 'extract_field - Branch field from Task Reference section' => sub {
    plan tests => 1;

    my $f = write_md($tmp, 'branch.md', <<'MD');
# My Task

## Task Reference
- **Task**: 105 (chore)
- **Branch**: chore/105-slug

## Status
**Status**: Finished
MD
    is(extract_field($f, qr/^## Task Reference/, qr/^\- \*\*Branch\*\*:\s*(.+?)\s*$/),
       'chore/105-slug', 'extracts Branch field from Task Reference section');
};

#==============================================================================
# find_field_line() — returns position info for write-back
#==============================================================================

subtest 'find_field_line - returns line index and value' => sub {
    plan tests => 3;

    my $f = write_md($tmp, 'findline.md', <<'MD');
# My File

## Status
**Status**: In Progress
**Next Action**: /cwf-testing-exec
MD
    my ($idx, $val, @lines) = find_field_line($f, $STATUS_SECTION_RE, $STATUS_KEY_RE);
    ok(defined $idx, 'line index defined');
    is($val, 'In Progress', 'value extracted correctly');
    like($lines[$idx], qr/In Progress/, 'line at index contains the value');
};

subtest 'find_field_line - returns empty list for missing field' => sub {
    plan tests => 1;

    my $f = write_md($tmp, 'noline.md', "## Goal\nSome content\n");
    my @result = find_field_line($f, $STATUS_SECTION_RE, $STATUS_KEY_RE);
    is(scalar @result, 0, 'returns empty list when field not found');
};

#==============================================================================
# The Task 247 decoy — the defect this task exists to fix
#==============================================================================
#
# A ```` ```` ```` block whose interior contains a ```` ``` ```` run. The inner
# run is not a closer (a closer must be at least as long as its opener), so the
# example ## Status inside it is fenced. A /^```/ toggle flips on the inner run,
# leaves the fence early, and reads `Decoy` as the file's status.

subtest 'decoy - nested fence does not leak an example status' => sub {
    plan tests => 3;

    my $fx = create_fence_fixtures("$tmp/fence");

    is(extract_field($fx->{decoy}, $STATUS_SECTION_RE, $STATUS_KEY_RE), 'Finished',
       'reads the live status, not the one inside the nested fence');

    # The write path takes the same answer: find_field_line's index is the line
    # a status setter overwrites, so a decoy hit corrupts the example block.
    my ($idx, $val, @lines) = find_field_line($fx->{decoy}, $STATUS_SECTION_RE, $STATUS_KEY_RE);
    is($val, 'Finished', 'find_field_line agrees with extract_field');
    like($lines[$idx], qr/\A\*\*Status\*\*: Finished/,
         'the index points at the live status line, not the fenced example');
};

#==============================================================================
# The rule — TC-3, TC-4, TC-4a, TC-4b, TC-5, TC-8, TC-11, TC-12, TC-18
#==============================================================================

my $FX = create_fence_fixtures("$tmp/corpus");

sub lines_of {
    my ($p, $layer) = @_;
    open my $fh, ($layer // '<'), $p or die "$p: $!";
    my @l = <$fh>;
    close $fh;
    return @l;
}

sub reader {
    my (@args) = @_;
    my $cmd = "$FindBin::Bin/../.cwf/scripts/command-helpers/cwf-markdown-reader";
    pipe(my $r, my $w) or die "pipe: $!";
    my $pid = fork();
    die "fork: $!" unless defined $pid;
    unless ($pid) {
        close $r;
        open STDOUT, '>&', $w or POSIX::_exit(127);
        open STDERR, '>', '/dev/null' or POSIX::_exit(127);
        exec { $cmd } $cmd, @args or POSIX::_exit(127);
    }
    close $w;
    my $out = do { local $/; <$r> };
    close $r;
    waitpid $pid, 0;
    return ($? >> 8, defined $out ? $out : '');
}

subtest 'TC-4b - both delimiters classify as INSIDE, both fence characters' => sub {
    plan tests => 4;

    # The donor body has FOUR pushes, and a port that converts only two leaves
    # the OPENER pushes emitting a false state — so every fence opening
    # delimiter would classify as outside the fence. TC-3 structurally cannot
    # see it: a delimiter line is not a heading and never enters the oracle's
    # heading set. This is the assertion that does.
    for my $case (['plain-lf', 2, 4], ['tilde', 2, 4]) {
        my ($name, $open_idx, $close_idx) = @$case;
        my @l = lines_of($FX->{$name});
        my $f = scalar fence_map(\@l);
        ok($f->[$open_idx],  "$name: the OPENING delimiter is inside the fence");
        ok($f->[$close_idx], "$name: the CLOSING delimiter is inside the fence");
    }
};

subtest 'TC-5 - fence_map never writes to its argument' => sub {
    plan tests => 2;

    # Nothing in the loop writes, so this asserts a structural property rather
    # than guarding a mutation — and it is the tripwire for anyone who later
    # reintroduces a chomp or an s///, which is how two earlier drafts of this
    # work went wrong. `for my $line (@$lines)` ALIASES the caller's elements,
    # and find_field_line hands the same array to CWF::TaskState to write back.
    for my $name (qw(plain-lf crlf)) {
        my @l    = lines_of($FX->{$name});
        my @copy = @l;
        fence_map(\@l);
        is_deeply(\@l, \@copy, "$name: \@lines is byte-identical afterwards");
    }
};

subtest 'TC-8 - list, scalar and void context' => sub {
    plan tests => 6;

    my @l = lines_of($FX->{'plain-lf'});

    my @got = fence_map(\@l);
    is(scalar @got, 2, 'list context yields exactly two elements');
    is(ref $got[0], 'ARRAY', 'the first is the state arrayref');
    ok(!$got[1], 'and the second is the unclosed boolean');

    my $scalar = fence_map(\@l);
    is(ref $scalar, 'ARRAY', 'scalar context yields the arrayref, not the boolean');

    # Void context is the THIRD case: wantarray returns true, false, OR undef,
    # and a context-branching return that documents only two leaves the third to
    # whatever the if/else happens to do.
    my $ok = eval { fence_map(\@l); 1 };
    ok($ok, 'void context is harmless');

    # Empty input is ([], 0) — an arrayref and a zero, NOT an empty list. A
    # wantarray slip returning a genuinely empty list binds both to undef, and
    # `next if $fence->[$i]` then autovivifies instead of dying.
    my @empty = fence_map([]);
    is(scalar @empty, 2, 'empty input still yields two elements');
};

subtest 'TC-18 - byte and decoded input agree' => sub {
    plan tests => 1;

    # Scoped to fence_map: this invariance is a property of the ASCII-ONLY
    # patterns. It does not extend to any transform applied before them.
    my $p = "$tmp/nonascii.md";
    open my $fh, '>:raw', $p or die;
    print $fh encode('UTF-8', "# T\n\n```\n## Fenced \x{2014} heading\n```\n\n## Live\n");
    close $fh;

    my @decoded = lines_of($p, '<:encoding(UTF-8)');
    my @bytes   = lines_of($p, '<:raw');
    is_deeply(scalar fence_map(\@decoded), scalar fence_map(\@bytes),
              'the same file read as bytes and as characters yields identical maps');
};

subtest 'TC-3 - conformance with the oracle, at the lines it can rule on' => sub {
    # The reader has no per-line fence output — its fence rule is observable
    # ONLY through which headings it omits — so this compares heading-shaped
    # lines. That is the strongest comparison the oracle can answer, and the
    # bound is stated rather than hidden.
    my @cases = grep { !/\A(?:empty|frontmatter|lone-cr)\z/ } sort keys %$FX;
    plan tests => scalar @cases;

    for my $name (@cases) {
        my ($rc, $out) = reader('sections', $FX->{$name});
        my @oracle = $out =~ /^\s*\d+\s+(#{1,6} .*)$/mg;
        s/\s+\z// for @oracle;

        my @l = lines_of($FX->{$name});
        my $f = scalar fence_map(\@l);
        my @mine;
        for my $i (0 .. $#l) {
            next if $f->[$i];
            my $t = $l[$i];
            # chomp strips \n only, leaving the \r on a CRLF line — the
            # half-correct behaviour the roster records for CWF::TaskState's
            # own chomps. The oracle splits on /\r\n|\n|\r/ and has no \r to
            # leave, so the comparison needs the terminator gone, not chomped.
            $t =~ s/\x0D?\x0A?\z//;
            push @mine, $t if $t =~ /\A#{1,6} /;
        }
        is_deeply(\@mine, \@oracle,
                  "$name: unfenced heading-shaped lines match the oracle's heading set");
    }
};

subtest 'TC-4 / TC-4a - the two expected divergences, asserted not tolerated' => sub {
    plan tests => 3;

    # TC-4: inside frontmatter the reader classifies NOTHING, so fence_map's own
    # classification is authoritative and the two legitimately disagree.
    {
        my ($rc, $out) = reader('sections', $FX->{frontmatter});
        my @oracle = $out =~ /^\s*\d+\s+(#{1,6} .*)$/mg;
        s/\s+\z// for @oracle;
        my @l = lines_of($FX->{frontmatter});
        my $f = scalar fence_map(\@l);
        my @mine;
        for my $i (0 .. $#l) {
            next if $f->[$i];
            my $t = $l[$i]; chomp $t;
            push @mine, $t if $t =~ /\A#{1,6} /;
        }
        # The fixture's fence-like line sits inside frontmatter, which the
        # reader skips entirely and fence_map does not know about.
        is_deeply(\@oracle, ['## Live Heading'],
                  'frontmatter: the oracle reports only the live heading');
        ok(scalar(@mine) >= scalar(@oracle),
           'frontmatter: fence_map diverges, and the divergence is the expected one');
    }

    # TC-4a: the reader splits on /\r\n|\n|\r/a; neither readline nor split /^/
    # breaks on a lone CR. The two disagree about where LINES ARE before any
    # fence question is asked. UNCHANGED by the line-model convergence.
    {
        my @l = lines_of($FX->{'lone-cr'});
        is(scalar @l, 1,
           'lone CR: the whole file is ONE line to this module, and split /^/ does not close that');
    }
};

subtest 'TC-11 / TC-12 - has_section: unopenable, and fenced headings ignored' => sub {
    plan tests => 4;

    # TC-11: 0, not a die and not an empty return. alignment-resolve sweeps
    # whole rosters and probes readability separately; one unreadable file must
    # score 0 rather than abort the sweep.
    my $got = eval { has_section('/nonexistent/path/x.md', qr/^## Status/) };
    ok(!$@, 'a nonexistent path does not die');
    is($got, 0, 'and returns literal 0');

    # TC-12
    my $fenced = write_md($tmp, 'only-fenced-status.md',
        "# T\n\n```\n## Status\n**Status**: Nope\n```\n");
    is(has_section($fenced, qr/^## Status\s*$/), 0,
       'a file whose only ## Status is fenced has no such section');

    my $both = write_md($tmp, 'fenced-then-live.md',
        "# T\n\n```\n## Status\n```\n\n## Status\n**Status**: Real\n");
    is(has_section($both, qr/^## Status\s*$/), 1,
       'and one with a live heading after a fenced one does');
};

#==============================================================================
# Section scoping as a composition — TC-19, TC-44, TC-45, TC-46
#==============================================================================

subtest 'TC-19 - the lines-taking door exists and find_field_line delegates' => sub {
    plan tests => 3;

    my $content = "# T\n\n## Status\n**Status**: In Progress\n";
    my $p = write_md($tmp, 'door.md', $content);
    open my $fh, '<', $p or die;
    my @lines = <$fh>;
    close $fh;

    # Three arguments, and the two regexes are the CALLER's. A two-argument
    # (\@lines, $field) form would force a field-name-to-regex table inside this
    # module; asserting the arity makes a drift back to it fail rather than
    # compile.
    my @from_lines = find_field_line_lines(\@lines, $STATUS_SECTION_RE, $STATUS_KEY_RE);
    my @from_file  = find_field_line($p,            $STATUS_SECTION_RE, $STATUS_KEY_RE);
    is_deeply(\@from_lines, \@from_file, 'both entry points give identical results');
    is($from_lines[0], 3, 'the index is the live status line');
    is($from_lines[1], 'In Progress', 'and the value is the live one');
};

subtest 'TC-44 - section_bounds returns a LIST, empty on no match' => sub {
    plan tests => 5;

    my $bounds = \&CWF::MarkdownParser::section_bounds;
    my $re = qr/^## Status\s*$/;

    my @present = do {
        my @l = split /^/, "# T\n\n## Status\n**Status**: X\n\n## Next\nbody\n";
        $bounds->(\@l, $re, scalar fence_map(\@l));
    };
    is(scalar @present, 2, 'a match yields exactly two elements');
    is($present[0], 2, '$start is the heading index');
    # index 4 is the blank line before `## Next` at index 5: $end is the line
    # BEFORE the next heading, so the blank belongs to the section.
    is($present[1], 4, '$end is the last line of the section, not the next heading');

    # EMPTY list, never (undef): (undef) is a one-element list and reads as TRUE.
    my @absent = do {
        my @l = split /^/, "# T\n\n## Goal\nno status\n";
        $bounds->(\@l, $re, scalar fence_map(\@l));
    };
    is(scalar @absent, 0, 'no match yields an EMPTY list, not (undef)');

    my @fenced = do {
        my @l = split /^/, "# T\n\n```\n## Status\n```\n";
        $bounds->(\@l, $re, scalar fence_map(\@l));
    };
    is(scalar @fenced, 0, 'a match that is only inside a fence yields an empty list too');
};

subtest 'TC-45 - has_section returns literal 1 or 0' => sub {
    plan tests => 3;

    # is(), NOT ok(). The natural-looking composition
    # `defined section_bounds(...)` returns '' on a miss rather than 0, AND
    # forces scalar context where the sub's list return yields $end via the
    # comma operator. A truthiness assertion passes against '' and against the
    # wrong element, so it cannot see either defect.
    my $yes = write_md($tmp, 'lit-yes.md', "## Status\n**Status**: X\n");
    my $no  = write_md($tmp, 'lit-no.md',  "## Goal\nnothing\n");

    is(has_section($yes, $STATUS_SECTION_RE), 1, 'present => literal 1');
    is(has_section($no,  $STATUS_SECTION_RE), 0, 'absent  => literal 0, not q{}');
    is(has_section('/nonexistent/x.md', $STATUS_SECTION_RE), 0,
       'unopenable => literal 0, not q{}');
};

subtest 'TC-46 - the composition is behaviour-preserving across both callers' => sub {
    plan tests => 3;

    # The section heading appears INSIDE A FENCE FIRST and live afterwards. The
    # two subs differ in what they do after the section starts, but both take
    # the FIRST match and neither looks past it — so one $start is the line both
    # find. This is the fixture that would catch a section_bounds returning a
    # later match, or one that stopped consulting the fence map, in a single
    # assertion covering both callers.
    my $p = write_md($tmp, 'preserve.md', <<'MD');
# T

## Example
```
## Status
**Status**: Fenced
```

## Status
**Status**: Live
MD
    is(has_section($p, $STATUS_SECTION_RE), 1, 'has_section finds the live section');

    my ($idx, $val) = find_field_line($p, $STATUS_SECTION_RE, $STATUS_KEY_RE);
    is($val, 'Live', 'find_field_line reads the live value');

    my @l = do { open my $fh, '<', $p or die; my @x = <$fh>; close $fh; @x };
    my ($start) = CWF::MarkdownParser::section_bounds(
        \@l, $STATUS_SECTION_RE, scalar fence_map(\@l));
    is($start, 8, 'and both resolve to the same live heading line');
};

#==============================================================================
# TC-43 — the POD parses, and says what the contract requires
#==============================================================================

subtest 'TC-43 - the POD contract' => sub {
    plan tests => 9;

    my $mod = "$FindBin::Bin/../.cwf/lib/CWF/MarkdownParser.pm";
    my $report = '';
    open my $sink, '>', \$report or die;
    my $checker = Pod::Checker->new(-warnings => 0);
    $checker->parse_from_file($mod, $sink);
    close $sink;
    is($checker->num_errors, 0, 'Pod::Checker reports no errors') or diag $report;

    open my $fh, '<:encoding(UTF-8)', $mod or die;
    my $src = do { local $/; <$fh> };
    close $fh;
    my ($pod) = $src =~ /^__END__\s*(.*)\z/ms;
    ok(defined $pod && length $pod, 'the POD is one contiguous block after __END__');

    # Pod::Checker validates MARKUP, not section presence — POD with no NAME
    # passes it cleanly while perldoc renders a page with no name line and
    # whatis has nothing to key on. So each of these is its own assertion.
    like($pod, qr/^=head1 NAME$/m, '=head1 NAME is present');
    like($pod, qr/\bsection_bounds\b/, 'section_bounds is documented');
    like($pod, qr/\bfind_field_line_lines\b/, 'find_field_line_lines is documented');
    like($pod, qr/empty list/i, "section_bounds' empty-list return is stated");
    # One assertion per caveat, deliberately. `qr/A/ && qr/B/` evaluates the
    # left operand for truth -- a Regexp object is ALWAYS true -- and yields the
    # right, so the conjunction silently tested only the second half while the
    # test name claimed both. Two like() calls also keep the two caveats
    # independently diagnosable when one of them goes missing.
    like($pod, qr/TOCTOU/, 'fence_unclosed carries the TOCTOU reuse caveat');
    like($pod, qr/[Uu]nbounded slurp/,
         'fence_unclosed carries the unbounded-slurp reuse caveat');

    # status_set no longer calls fence_unclosed, and a POD citing a caller that
    # does not exist is worse than one citing none.
    my ($diag) = $pod =~ /^=head1 DIAGNOSTICS$(.*?)^=head1 /ms;
    unlike($diag // '', qr/status_set/,
           'DIAGNOSTICS does not name status_set as the errno consumer');
};

subtest 'TC-43b - CWF::TaskState documents SIX status_set die classes' => sub {
    plan tests => 2;

    open my $fh, '<:encoding(UTF-8)',
        "$FindBin::Bin/../.cwf/lib/CWF/TaskState.pm" or die;
    my $src = do { local $/; <$fh> };
    close $fh;

    like($src, qr/six\b.*\bfailure classes/i,
         'the DIAGNOSTICS block says six, not four');
    my ($diag) = $src =~ /=head3 DIAGNOSTICS(.*?)=cut/s;
    my @items = ($diag // '') =~ /^=item \d+\./mg;
    is(scalar @items, 6, 'and enumerates exactly six');
};

done_testing();
