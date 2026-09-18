#!/usr/bin/env perl
#
# markdownparser.t - Unit tests for CWF::MarkdownParser
#
use strict;
use warnings;
use Test::More;
use File::Temp qw(tempdir);
use File::Find ();
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";

BEGIN { use_ok('CWF::MarkdownParser', qw(extract_field find_field_line)) }
use CWF::MarkdownParser qw(find_field_line_lines has_section fence_map
                           heading_of heading_text headings heading_extent section_bounds);
use JSON::PP ();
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
    # delimiter would classify as outside the fence. A heading-list comparison
    # structurally cannot see it: a delimiter line is not a heading. This is the
    # assertion that does.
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
    is(scalar @got, 3, 'list context yields exactly three elements');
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
    is(scalar @empty, 3, 'empty input still yields all three elements');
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

subtest 'TC-4 / TC-4a - the two expected divergences, asserted not tolerated' => sub {
    plan tests => 3;

    # TC-4: inside frontmatter the reader classifies NOTHING, so fence_map's own
    # classification is authoritative and the two legitimately disagree.
    {
        my ($rc, $out) = reader('sections', $FX->{frontmatter});
        my @read = $out =~ /^\s*\d+\s+(#{1,6} .*)$/mg;
        s/\s+\z// for @read;
        my @l = lines_of($FX->{frontmatter});
        my $f = scalar fence_map(\@l);
        my @mine;
        for my $i (0 .. $#l) {
            next if $f->[$i];
            my $t = $l[$i]; chomp $t;
            push @mine, $t if $t =~ /\A#{1,6} /;
        }
        # The fixture's fence-like line sits inside frontmatter, which the
        # reader skips entirely - its fence map starts at the frontmatter
        # boundary - and whole-file fence_map does not know about. A reader
        # that mapped the whole file would report '## Fenced Heading' here.
        is_deeply(\@read, ['## Live Heading'],
                  'frontmatter: the reader reports only the live heading');
        ok(scalar(@mine) >= scalar(@read),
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

subtest 'TC-47 - fence_opener: the grammar has ONE home (Task 275)' => sub {
    my @opens = (
        ['```',                       'a bare backtick opener'],
        ['```text',                   'with an info string'],
        ['   ```',                    'indented three'],
        ['````',                      'a longer run'],
        ['~~~',                       'a tilde opener'],
        ['~~~ split for reviewability', 'a tilde opener with trailing text'],
        ['```' . "\n",                'with a terminator, as a caller may hold it'],
    );
    my @closed = (
        ['``',              'TWO backticks — a code span. {3,} is load-bearing'],
        ['~~',              'two tildes, likewise'],
        ['    ```',         'indented FOUR — an indented code block, not a fence'],
        ['```a`b',          'a backtick in a BACKTICK info string is not an opener'],
        ['text ```',        'a delimiter that does not start the line'],
        ['',                'the empty string'],
    );
    plan tests => scalar(@opens) + scalar(@closed) + 2;

    for my $c (@opens) {
        is(CWF::MarkdownParser::fence_opener($c->[0]), 1, "opens: $c->[1]");
    }
    for my $c (@closed) {
        is(CWF::MarkdownParser::fence_opener($c->[0]), 0, "does not open: $c->[1]");
    }
    is(CWF::MarkdownParser::fence_opener(undef), 0, 'undef opens nothing');

    # The predicate and the map must not be able to disagree: they are the same
    # two patterns, and a copy that drifted would fail OPEN — admitting a value
    # fence_map later reads as an opener, desynchronising every scan after it.
    my @corpus = map { $_->[0] } (@opens, @closed);
    my @via_map = map { (fence_map([$_]))->[0] } @corpus;
    is_deeply([map { CWF::MarkdownParser::fence_opener($_) } @corpus], \@via_map,
              'fence_opener agrees with fence_map on every case above');
};

#==============================================================================
# Task 275.3 — the heading grammar, the heading list and the extent rule
#==============================================================================

my $HFX = "$FindBin::Bin/fixtures/markdown-headings";

sub fixture_lines {
    my ($name) = @_;
    open my $fh, '<:raw:encoding(UTF-8)', "$HFX/$name.md" or die "$name: $!";
    my @l = <$fh>;
    close $fh;
    return @l;
}

subtest 'TC-1 - headings agrees with the captured reader output on every fixture' => sub {
    # The .json files were captured from cwf-markdown-reader before the module
    # had a heading grammar (commit order is AC6). Hand-corrected fixtures:
    # none. The capture contradicted FR1 nowhere, including the unclosed-fence
    # case, where CommonMark also runs the fence to end of document.
    my %from = (frontmatter => 4);    # the reader's frontmatter boundary
    my @names = sort map { m{/([^/]+)\.md\z} ? $1 : () } glob "$HFX/*.md";
    plan tests => scalar @names;

    for my $name (@names) {
        my @l = fixture_lines($name);
        my $list = headings(\@l, scalar fence_map(\@l), from => $from{$name} // 0);
        my $got = [ map { { line => $_->{idx} + 1, level => $_->{level},
                            title => $_->{title} } } @$list ];
        open my $jh, '<:raw', "$HFX/$name.json" or die "$name.json: $!";
        my $want = JSON::PP->new->utf8->decode(do { local $/; <$jh> });
        close $jh;
        is_deeply($got, $want, "$name: level, title and line match the capture");
    }
};

subtest 'TC-4 - heading_extent and section_bounds against the hand-written table' => sub {
    # [fixture, heading title, start idx, end idx], 0-based. Written by hand, not
    # derived: the reader's `section` output trims blank lines and is no extent.
    my @table = (
        ['nested',          'One',        0, 12],
        ['nested',          'Two',        2, 10],
        ['nested',          'Three',      4,  8],
        ['nested',          'Four',       6,  8],
        ['nested',          'Three b',    9, 10],
        ['nested',          'Two b',     11, 12],
        ['hash-in-h2',      'Alpha',      0,  1],
        ['hash-in-h2',      'Interloper', 2,  5],
        ['hash-in-h2',      'Beta',       4,  5],
        ['fenced-backtick', 'Top',        0,  8],
        ['fenced-backtick', 'After',      7,  8],
    );
    plan tests => 2 * @table;

    for my $row (@table) {
        my ($name, $title, $start, $end) = @$row;
        my @l = fixture_lines($name);
        my $fence = scalar fence_map(\@l);
        my $list = headings(\@l, $fence);
        my ($n) = grep { $list->[$_]{title} eq $title } 0 .. $#$list;
        is_deeply([$list->[$n]{idx}, heading_extent($list, $n, $#l)], [$start, $end],
                  "$name / $title: heading_extent");
        is_deeply([section_bounds(\@l, qr/\A#+ \Q$title\E\z/, $fence)], [$start, $end],
                  "$name / $title: section_bounds");
    }
};

subtest 'TC-3 - heading_of at the edges of the grammar' => sub {
    my @yes = (
        ["# T\n",            1, 'T',          'LF terminator'],
        ["## T\r\n",         2, 'T',          'CRLF terminator never reaches the title'],
        ['## T',             2, 'T',          'no terminator'],
        [" # T\n",           1, 'T',          'one space of indent'],
        ["   ### T\n",       3, 'T',          'three spaces of indent'],
        ["#\tT\n",           1, 'T',          'tab separator'],
        ["###### T\n",       6, 'T',          'six #'],
        ["## Sub ###\n",     2, 'Sub',        'closing # run trimmed'],
        ["## T   \n",        2, 'T',          'trailing blanks trimmed'],
        ["## Hash#tag\n",    2, 'Hash#tag',   'an inner # is title'],
        ["## T\x{00A0}\n",   2, "T\x{00A0}",  'U+00A0 is not a trimmed blank'],
        ["## 0\n",           2, '0',          'a false-looking title is a title'],
    );
    my @no = (
        ["    #### T\n",     'four spaces of indent'],
        ["####### T\n",      'seven #'],
        ["##\n",             'a bare ##'],
        ["## \n",            '## with a trailing space: empty title'],
        ["#\x{00A0}T\n",     'U+00A0 is not a separator'],
        ["#T\n",             'no separator'],
        ["text # T\n",       'not at line start'],
    );
    plan tests => @yes + @no + 1;

    for my $c (@yes) {
        is_deeply([heading_of($c->[0])], [$c->[1], $c->[2]], "heading: $c->[3]");
    }
    for my $c (@no) {
        is_deeply([heading_of($c->[0])], [], "not a heading: $c->[1]");
    }
    is_deeply([heading_of(undef)], [], 'undef is not a heading');
};

subtest 'headings - argument contract' => sub {
    plan tests => 4;
    my @l = ("# A\n", "```\n", "# B\n", "```\n", "## C\n");
    my $f = scalar fence_map(\@l);
    is_deeply([map { $_->{idx} } @{ headings(\@l, $f) }], [0, 4], 'fenced lines skipped');
    is_deeply([map { $_->{idx} } @{ headings(\@l, $f, from => 1) }], [4], 'from is honoured');
    ok(!eval { headings(\@l, undef); 1 } && $@ =~ /arrayref/, 'a missing fence map croaks');
    ok(!eval { headings(\@l, $f, form => 1); 1 } && $@ =~ /unknown option/,
       'an unknown option croaks');
};

subtest 'TC-5 - section_bounds refuses a non-heading start, distinguishably' => sub {
    plan tests => 4;
    my @l = split /^/, "# T\n**Status**: secret-value\n## Status\n";
    my $f = scalar fence_map(\@l);
    my @got = eval { section_bounds(\@l, qr/^\*\*Status\*\*/, $f) };
    like($@, qr/\(not-a-heading\)/, 'croaks with the class');
    unlike($@, qr/secret-value/, 'the message carries no line content');
    is(scalar @got, 0, 'nothing is returned');
    my @absent = eval { section_bounds(\@l, qr/^## Nope/, $f) };
    ok(!$@ && !@absent, 'an absent section is the empty list, not a croak');
};

subtest 'TC-6 - fence_map records the dangling opener where it opens' => sub {
    plan tests => 7;
    my @closed_last = ("# T\n", "```\n", "x\n", "```\n");
    my (undef, $u1, $o1) = fence_map(\@closed_last);
    is($u1, 0, 'closed on the last line: not unclosed');
    ok(!defined $o1, 'and $open_idx is undef');

    my @joined = ("```\n", "x\n", "```\n", "```\n", "y\n");
    my (undef, $u2, $o2) = fence_map(\@joined);
    is($u2, 1, 'closed then reopened: unclosed');
    is($o2, 3, "\$open_idx is the dangling opener's index, not the earlier block's");

    my @single = ("# T\n", "\n", "~~~\n", "## hidden\n");
    my (undef, $u3, $o3) = fence_map(\@single);
    is($o3, 2, 'a single unclosed opener at k gives k');

    my ($s, $u) = fence_map(\@single);
    is($u, 1, 'the two-value form is unchanged');
    is(ref scalar(fence_map(\@single)), 'ARRAY', 'the scalar form is unchanged');
};

subtest 'heading_text - the text as written, where heading_of trims' => sub {
    plan tests => 6;
    is(heading_text("## Title ##\n"), 'Title ##', 'a closing # run is kept');
    is((heading_of("## Title ##\n"))[1], 'Title', '(heading_of trims it)');
    is(heading_text("  ### Name  \t\r\n"), 'Name', 'indent, trailing blanks and CRLF go');
    is(heading_text("#\tTab separated"), 'Tab separated', 'a tab separator');
    is(heading_text("##NoSpace"), undef, 'not a heading: undef');
    is(heading_text("## "), undef, 'an empty title is not a heading: undef');
};

# TC-71 - the enumeration that must precede TC-5's refusal.
#
# section_bounds croaks on a start line that matches but is not an ATX heading
# (TC-5). That refusal is only safe if no live caller can reach it, so the
# section patterns reaching these four doors are enumerated here rather than
# discovered in production: a caller naming a new pattern variable fails the set
# comparison below, in this file.
#
# WHAT THIS DOES NOT ESTABLISH. The enumeration recognises one shape — a
# single-line call whose pattern argument is a `$NAME_RE` scalar, in a file under
# the roster. A wrapped call, an inline `qr//` argument, or a caller outside
# .cwf/lib and .cwf/scripts is invisible to it and leaves the set unchanged. It
# is a tripwire for the ordinary case, not a proof of absence, and a reviewer
# adding a call site in any other shape gets no help from it. The roster is
# walked rather than globbed, and an unreadable source is fatal rather than
# skipped, so at least the silent-coverage-loss paths are closed.
#
# CWF::MarkdownParser itself is excluded: its internal calls forward the
# caller's own pattern, so they are not independent call sites.
subtest 'TC-71 - every live section-pattern call site is ATX-anchored' => sub {
    plan tests => 11;

    # The two detectors, named once so the negative controls below can exercise
    # the same code the scan uses. A tripwire nobody has seen trip is a tripwire
    # nobody knows is connected.
    my $call_re = qr/\b(?:section_bounds|has_section|find_field_line(?:_lines)?)
                     \(\s*[^,]+,\s*\$(\w+)/xa;
    # section_bounds alone takes the fence map, and takes it third. has_section
    # and find_field_line* build their own, so a third argument there is a key
    # pattern and means nothing here.
    my $is_fenceless = sub {
        my ($line) = @_;
        return $line =~ /\bsection_bounds\(/
            && $line !~ /\bsection_bounds\([^;]*,[^;]*,/;
    };

    my $root = "$FindBin::Bin/..";
    my @sources;
    File::Find::find(
        { no_chdir => 1,
          wanted   => sub {
              return unless -f $File::Find::name;
              return if $File::Find::name =~ m{/MarkdownParser\.pm\z};
              push @sources, $File::Find::name;
          } },
        "$root/.cwf/lib", "$root/.cwf/scripts");

    my (%call_site, %fenceless, %definition, %def_count);
    for my $path (@sources) {
        open my $fh, '<:encoding(UTF-8)', $path
            or die "TC-71: unreadable source $path: $!";
        my $src = do { local $/; <$fh> };
        close $fh;

        # A definition may wrap, so this one runs over the whole source.
        while ($src =~ /^\s*(?:my|our)\s+\$(\w+_RE)\s*=\s*([^;]+);/mga) {
            $definition{$1} = $2;
            $def_count{$1}++;
        }

        my $in_pod = 0;
        for my $line (split /^/, $src) {
            $in_pod = 1 if $line =~ /\A=\w+/a;
            $in_pod = 0 if $line =~ /\A=cut\b/a;
            next if $in_pod;
            next if $line =~ /\A\s*#/;
            $call_site{$1} = $path if $line =~ $call_re;
            $fenceless{$path} = $line if $is_fenceless->($line);
        }
    }

    # Negative controls: both detectors, on input whose answer is known. Without
    # these, an empty %fenceless and a five-name %call_site are equally what a
    # detector that matches nothing produces.
    ok('    my @b = section_bounds($lines, $NEW_RE, $fence);' =~ $call_re
       && $1 eq 'NEW_RE',
       'the call-site detector picks up an unrecognised pattern variable');
    ok($is_fenceless->('my @b = section_bounds($lines, $RE);')
       && !$is_fenceless->('section_bounds($lines, $RE, $fence);'),
       'the fence-map detector flags a two-argument call and passes a three');

    my @expected = qw(DISPOSITION_HEAD_RE REF_SECTION_RE SECTION_RE
                      STATUS_SECTION_RE TASK_REFERENCE_RE);

    is_deeply([sort keys %call_site], \@expected,
              'the live call sites name exactly the five known section patterns');

    # The flat %definition map is only sound while the names are unique, so that
    # is asserted rather than assumed: a second definition elsewhere in the tree
    # would silently decide which body the anchoring check below reads.
    is_deeply([grep { $def_count{$_} != 1 } @expected], [],
              'each of the five is defined exactly once in the tree');

    # One alias hop: $REF_SECTION_RE is $CWF::WorkflowFiles::TASK_REFERENCE_RE.
    for my $name (sort keys %call_site) {
        my $rhs = $definition{$name};
        $rhs = $definition{$1} if defined $rhs && $rhs =~ /\A\$(?:[\w:]*::)?(\w+_RE)\s*\z/a;
        # Either delimiter: qr{...} is the house recommendation for anything
        # long or slash-bearing, and a test that only accepted qr/.../ would
        # push a future pattern towards the wrong one to stay green.
        like($rhs, qr{\Aqr[/\{](?:\^|\\A\\)\#},
             "\$$name is anchored at an ATX heading");
    }

    # Separate property, and the one the fence-map guarantee rests on: every
    # direct section_bounds call passes a third argument. section_bounds does
    # NOT enforce this itself — an undef map scans fence-blind and returns
    # normally — so until it does, this enumeration is the only thing standing
    # between a fence-less caller and a heading read out of a fenced block.
    is_deeply([sort keys %fenceless], [],
              'and every direct section_bounds call passes a fence map');

    # The refusal these anchors keep out of reach, restated at this level: a
    # pattern that is not a heading pattern is a programming error, not a
    # missing section.
    my @l = split /^/, "# T\n**Status**: x\n";
    my $f = scalar fence_map(\@l);
    ok(!eval { section_bounds(\@l, qr/^\*\*Status\*\*/, $f); 1 }
       && $@ =~ /\(not-a-heading\)/,
       'and a non-ATX pattern is still refused by that class, not defaulted');
};

done_testing();
