#!/usr/bin/env perl
#
# review-round-headings.t - a heading inserted inside a review round (Task 275.3,
# c- D5 and D6, AC5a).
#
# Before: a lens section ended only at `^#{2,4} `, and the last `## Plan Review`
# block only at `^## `. So a `# x` or `##### x` above a `**State**:` line credited
# that State to the lens above it, and a `# x` inside a plan block did not end the
# block. Now any heading ends a lens, and a State stranded by a non-lens heading of
# another level — an orphan — makes the round undecidable, as does a level-1
# heading inside the last Plan Review block. Undecidable refuses closure.
#
# The guard that matters as much as the fixes: a same-level sibling heading owns
# its State lines. The code-review disposition section is one, so an exec file
# with lens sections followed by a disposition must not read undecidable.
#
use strict;
use warnings;
use utf8;

use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use FindBin;
use Cwd qw(getcwd);
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(sealed_disposition);

use CWF::TaskState qw(
    closure_refusal closure_refusal_explain review_round_state plan_review_header_get
    plan_review_states_get ROUND_COMPLETE ROUND_UNDECIDABLE REFUSAL_UNDECIDABLE_HEADING
);

# CWF::WorkflowFiles::load_config caches its first read for the whole process and
# searches cwd-relative names, so the one config every case here needs is placed
# before anything reads it: refuse closure on `findings`.
my $ROOT = tempdir(CLEANUP => 1);
make_path("$ROOT/implementation-guide");
{
    open my $fh, '>', "$ROOT/implementation-guide/cwf-project.json" or die $!;
    print $fh '{"workflow":{"closure":{"refuse-on-states":["findings"]}}}' . "\n";
    close $fh;
}
my $ORIG = getcwd();
chdir $ROOT or die "chdir: $!";
END { chdir $ORIG if defined $ORIG }

my @LENSES = ('Security', 'Best-Practice', 'Improvements', 'Robustness', 'Misalignment');
my $ROSTER = join(',', map { lc } @LENSES);

my $seq = 0;
sub wf {
    my (%opt) = @_;
    my $dir = "$ROOT/" . ++$seq . '-bugfix-fixture';
    make_path($dir);
    my $name = $opt{name} // 'f-implementation-exec.md';
    my $text = "# Thing - Phase\n\n## Task Reference\n- **Task ID**: internal-1\n"
             . (defined $opt{roster} ? "- **Reviewers launched**: $opt{roster}\n" : '')
             . "- **Template Version**: 2.1\n\n"
             . $opt{body}
             . "\n## Status\n**Status**: In Progress\n";
    open my $fh, '>:encoding(UTF-8)', "$dir/$name" or die $!;
    print $fh $text;
    close $fh;
    return "$dir/$name";
}

# Exec shape. Security's State follows $between; every other lens is clean.
sub exec_body {
    my ($between, $security_state) = @_;
    my $out = "## Security Review\n\n$between**State**: $security_state\n\n";
    $out .= "## $_ Review\n\n**State**: no findings\n\n" for @LENSES[1 .. $#LENSES];
    return $out;
}

# Plan shape, with $above placed after the block heading and above every lens.
sub plan_body {
    my ($above, $security_state) = @_;
    my $out = "## Plan Review — implementation\n\n${above}Run key: `deadbeefcafe`\n\n";
    for my $lens (@LENSES) {
        my $s = $lens eq 'Security' ? $security_state : 'no findings';
        $out .= "### $lens Review\n\n**State**: $s\n\n";
    }
    return $out;
}

sub quiet(&) { local $SIG{__WARN__} = sub { }; return $_[0]->() }

subtest 'AC5a regressions: a heading between a lens and its State' => sub {
    my @cases = (
        [ '# x',        "# x\n\n" ],
        [ '##### x',    "##### x\n\n" ],
    );
    plan tests => 2 * @cases;
    for my $c (@cases) {
        my ($name, $between) = @$c;
        my $f = wf(roster => $ROSTER, body => exec_body($between, 'findings'));
        is(quiet { review_round_state($f, $ROOT, 'f') }, ROUND_UNDECIDABLE,
           "$name above the State: undecidable, not credited to the lens");
        ok(defined quiet { closure_refusal($f, 'f') }, "$name: closure refuses");
    }
};

subtest 'AC5a regression: an orphan State behind a deeper heading is not dropped' => sub {
    plan tests => 4;
    # The lens has its own clean State; a `### Notes` subsection then carries a
    # `findings` one. Dropped, the round reads complete-and-clean and closes over
    # the configured state.
    my $f = wf(roster => $ROSTER,
               body => exec_body('', 'no findings')
                     =~ s/(## Best-Practice Review)/### Notes\n\n**State**: findings\n\n$1/r);
    my @warned;
    my $round = do { local $SIG{__WARN__} = sub { push @warned, @_ }; review_round_state($f, $ROOT, 'f') };
    is($round, ROUND_UNDECIDABLE, 'an orphan State makes the round undecidable');
    like(join('', @warned), qr/orphan-state/, 'and the class is named');
    # Closure refuses, naming the cause rather than the roster (exec review round 2).
    my ($class, $detail) = quiet { closure_refusal($f, 'f') };
    is($class, REFUSAL_UNDECIDABLE_HEADING, 'as undecidable-heading');
    like(closure_refusal_explain($class, $detail), qr/orphan-state at line \d+/,
         'and the message names the line');
};

subtest 'AC5a regression: a SAME-level heading between a lens and its State' => sub {
    plan tests => 9;
    # Found at the exec changeset review: the first cut exempted every heading at
    # the lens level, so an inserted `### Notes` in a plan block (or `## Notes` in
    # an exec file) stripped a `findings` State silently. Only the exec shape's
    # disposition section owns State lines.
    my $plan = wf(name => 'd-implementation-plan.md', roster => $ROSTER,
                  body => plan_body('', 'findings')
                        =~ s/(### Security Review\n\n)/$1### Notes\n\n/r);
    my @warned;
    my $round = do { local $SIG{__WARN__} = sub { push @warned, @_ };
                     review_round_state($plan, $ROOT, 'd') };
    is($round, ROUND_UNDECIDABLE, 'plan shape: `### Notes` strands the State');
    like(join('', @warned), qr/orphan-state at line \d+/, 'and the class names the line');
    my ($pclass, $pdetail) = quiet { closure_refusal($plan, 'd') };
    is($pclass, REFUSAL_UNDECIDABLE_HEADING,
       'plan shape: closure refuses as undecidable-heading');
    like(closure_refusal_explain($pclass, $pdetail), qr/orphan-state at line \d+/,
         'and the message names the line');

    my $exec = wf(roster => $ROSTER, body => exec_body("## Notes\n\n", 'findings'));
    is(quiet { review_round_state($exec, $ROOT, 'f') }, ROUND_UNDECIDABLE,
       'exec shape: `## Notes` strands the State');
    ok(defined quiet { closure_refusal($exec, 'f') }, 'exec shape: closure refuses');

    my $l1 = wf(name => 'd-implementation-plan.md', roster => $ROSTER,
                body => plan_body("# x\n\n", 'no findings'));
    my @w1;
    { local $SIG{__WARN__} = sub { push @w1, @_ }; review_round_state($l1, $ROOT, 'd') }
    like(join('', @w1), qr/level1-in-block at line \d+/, 'level1-in-block names its line too');
    my ($class, $detail) = quiet { closure_refusal($l1, 'd') };
    is($class, REFUSAL_UNDECIDABLE_HEADING, 'level1-in-block refuses as undecidable-heading');
    like(closure_refusal_explain($class, $detail), qr/level1-in-block at line \d+/,
         'and the message names the line');
};

subtest 'AC5a guards: headings that already ended a lens still do' => sub {
    my @cases = (
        [ '#### Detail',          "#### Detail\n\n" ],
        [ 'empty-title marker',   "#### \n\n" ],
    );
    plan tests => 2 * @cases;
    for my $c (@cases) {
        my ($name, $between) = @$c;
        my $f = wf(roster => $ROSTER, body => exec_body($between, 'no findings'));
        isnt(quiet { review_round_state($f, $ROOT, 'f') }, ROUND_COMPLETE,
             "$name above the State: never complete");
        ok(defined quiet { closure_refusal($f, 'f') }, "$name: closure refuses");
    }
};

subtest 'AC5a: a level-1 heading inside the last Plan Review block' => sub {
    plan tests => 6;
    for my $roster (undef, $ROSTER) {
        my $label = defined $roster ? 'roster present' : 'roster absent';
        my $f = wf(name => 'd-implementation-plan.md', roster => $roster,
                   body => plan_body("# x\n\n", 'findings'));
        is(quiet { review_round_state($f, $ROOT, 'd') }, ROUND_UNDECIDABLE,
           "$label: undecidable, never ROUND_NONE");
        ok(defined quiet { closure_refusal($f, 'd') }, "$label: closure refuses");
    }

    my $text = do {
        my $f = wf(name => 'd-implementation-plan.md', body => plan_body("# x\n\n", 'findings'));
        open my $fh, '<:encoding(UTF-8)', $f or die $!;
        local $/;
        <$fh>;
    };
    is_deeply(plan_review_states_get($text), {},
              'plan_review_states_get reads unknown, never a partial map');
    is_deeply([plan_review_header_get($text)], [1, undef],
              'a run key outside the narrowed block is unusable, not a first round');
};

subtest 'AC5a guard: a disposition section after the lenses is not an orphan' => sub {
    plan tests => 2;
    my $f = wf(roster => $ROSTER, body => exec_body('', 'no findings'));
    sealed_disposition($f, 'waived');
    my $text = do { open my $fh, '<:encoding(UTF-8)', $f or die $!; local $/; <$fh> };
    like($text, qr/^## Changeset Review\b.*\n+\*\*State\*\*: waived$/m,
         'the fixture carries a same-level disposition section with its own State');
    isnt(quiet { review_round_state($f, $ROOT, 'f') }, ROUND_UNDECIDABLE,
         'and the round is not undecidable');
};

subtest 'AC5a guard: a clean round is unchanged' => sub {
    plan tests => 2;
    my $exec = wf(roster => $ROSTER, body => exec_body('', 'no findings'));
    is(quiet { review_round_state($exec, $ROOT, 'f') }, ROUND_COMPLETE, 'exec shape: complete');
    my $plan = wf(name => 'd-implementation-plan.md', roster => $ROSTER,
                  body => plan_body('', 'no findings'));
    is(quiet { review_round_state($plan, $ROOT, 'd') }, ROUND_COMPLETE, 'plan shape: complete');
};

done_testing;
