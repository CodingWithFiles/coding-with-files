#!/usr/bin/env perl
#
# tasklayout.t - Unit tests for CWF::TaskLayout
#
# One file, not several: the existing splits in t/ track separate MODULES
# (workflowfiles vs workflowfiles-v20), not function groups within one.
#
use strict;
use warnings;
use utf8;

# Counted opendir, installed BEFORE CWF::TaskLayout is compiled so its call site
# is bound to the override. NFR1's claim is structural — "one directory listing
# per compare" — and timing can never catch its violation: a second readdir per
# call is invisible against page-cache variance on a 265-task sweep and would
# surface only as a slow regression nobody attributes to this change.
#
# Keyed on the path so the templates-directory listing that phase_set does one
# layer down (pre-existing, not this module's) is not counted as ours.
our %OPENDIR_COUNT;
BEGIN {
    *CORE::GLOBAL::opendir = sub (*$) {
        $OPENDIR_COUNT{ $_[1] }++;
        return CORE::opendir($_[0], $_[1]);
    };
}

use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use CWF::WorkflowFiles ();
use CWF::WorkflowFiles::V21 ();

use_ok('CWF::TaskLayout');

# Run $code with warnings captured; returns the list of warnings emitted.
# Every diagnostic case below asserts the WARNING and not merely the return
# shape: an implementation that answers undeterminable in silence would satisfy
# a return-value-only assertion, and that silence is the defect this module
# exists to remove.
sub warnings_from {
    my ($code) = @_;
    my @warnings;
    local $SIG{__WARN__} = sub { push @warnings, $_[0] };
    $code->();
    return @warnings;
}

# A v2.1 task directory holding $files. f-implementation-exec.md is what
# resolve() detects v2.1 by, so it is created unless a test says otherwise.
sub make_task_dir {
    my ($root, $name, @files) = @_;
    my $dir = "$root/$name";
    make_path($dir);
    for my $f (@files) {
        open(my $fh, '>', "$dir/$f") or die "$dir/$f: $!";
        print $fh "# $f\n\n## Status\n\n**Status**: Backlog\n";
        close $fh;
    }
    return $dir;
}

# DERIVED, not written out. A literal list here would be a fresh hardcoded copy
# of the very fact this module exists to own — and t/lib/CWFTest/Fixtures.pm
# records having removed exactly that literal for exactly that reason. Re-adding
# it inside the task that owns the phase set would be the sharpest possible
# version of the defect.
my @FEATURE = @{ CWF::WorkflowFiles::V21::get_workflow_files('feature') };

# ---------------------------------------------------------------------------
# resolve
# ---------------------------------------------------------------------------

subtest 'resolve() - a complete v2.1 feature directory' => sub {
    plan tests => 5;

    my $root = tempdir(CLEANUP => 1);
    my $dir  = make_task_dir($root, '900-feature-complete', @FEATURE);

    my $l = CWF::TaskLayout::resolve($dir);
    is($l->{determined}, 1,        'determined');
    is($l->{type},       'feature', 'type sniffed from the dirname');
    is($l->{version},    '2.1',     'version detected from f-implementation-exec.md');
    is(ref $l->{files},  'ARRAY',   'files is an arrayref');
    ok(@{ $l->{files} } > 0,        'and is never empty when determined');
};

subtest 'resolve() - the caller-supplied type wins over the dirname' => sub {
    plan tests => 2;

    my $root = tempdir(CLEANUP => 1);
    my $dir  = make_task_dir($root, '901-feature-typed', 'f-implementation-exec.md');

    my $l = CWF::TaskLayout::resolve($dir, 'chore');
    is($l->{type}, 'chore', 'the passed type is used as given, not re-sniffed');
    ok(!(grep { $_ eq 'c-design-plan.md' } @{ $l->{files} }),
       "and it is the passed type's set that comes back");
};

subtest 'resolve() - v2.0 detected by the absence of f-implementation-exec.md' => sub {
    plan tests => 2;

    my $root = tempdir(CLEANUP => 1);
    my $dir  = make_task_dir($root, '902-feature-old', 'a-plan.md', 'e-testing.md');

    my $l = CWF::TaskLayout::resolve($dir);
    is($l->{version}, '2.0', 'version is 2.0');
    ok((grep { $_ eq 'e-testing.md' } @{ $l->{files} }),
       'and the v2.0 backend supplied the names');
};

subtest 'resolve() - an unparseable dirname is undeterminable, not "feature"' => sub {
    plan tests => 5;

    my $root = tempdir(CLEANUP => 1);
    my $dir  = make_task_dir($root, 'not-a-task-directory', 'f-implementation-exec.md');

    my $l;
    my @w = warnings_from(sub { $l = CWF::TaskLayout::resolve($dir) });

    is($l->{determined}, 0,     'determined => 0');
    is($l->{files},      undef, 'files => undef, never []');
    is($l->{type},       undef, 'type => undef');
    is($l->{version},    undef, 'version => undef');
    ok((grep { /does not carry a task type/ } @w),
       'and it says so rather than answering silently');
};

subtest 'resolve() - undeterminable carries no filesystem-derived text' => sub {
    plan tests => 2;

    my $root = tempdir(CLEANUP => 1);
    # A directory name carrying text that must not reach a diagnostic. The
    # dedup key is what holds it; the message is a fixed literal.
    my $dir = make_task_dir($root, "evil\$(whoami)-name", 'f-implementation-exec.md');

    my @w = warnings_from(sub { CWF::TaskLayout::resolve($dir) });
    ok(@w, 'a warning was emitted');
    ok(!(grep { /evil/ } @w), 'and the directory name is not in it');
};

# Inherited from t/task-state.t, which pinned these two conditions against
# CWF::TaskState::phase_set before Task 265 retired that wrapper into this
# module. The conditions are unchanged; only the owner moved.

# AC7. The defect being fixed is a list-context return that collapses to
# nothing; reproducing that shape at the seam would reintroduce it one layer up.
subtest 'resolve() - same result in list and scalar context' => sub {
    plan tests => 3;

    my $root = tempdir(CLEANUP => 1);
    my $dir  = make_task_dir($root, '913-bugfix-context', 'f-implementation-exec.md');

    my $scalar = CWF::TaskLayout::resolve($dir, 'bugfix');
    my ($list) = CWF::TaskLayout::resolve($dir, 'bugfix');

    is_deeply($list, $scalar, 'the two contexts agree');
    is($scalar->{determined}, 1, 'and the answer is determined');
    ok(scalar @{ $scalar->{files} } > 0, 'carrying a non-empty set');
};

# The C5 path through the real dispatch: a malformed type must come back as
# undeterminable rather than propagating the producer's croak out of the seam.
subtest 'resolve() - a malformed type returns rather than dies' => sub {
    plan tests => 3;

    # v2.1 dispatch specifically: v2.0 reads a literal and cannot reach the
    # producer, so a v2.0 directory would pass this case vacuously.
    my $root = tempdir(CLEANUP => 1);
    my $dir  = make_task_dir($root, '914-bugfix-malformed-type',
                             'f-implementation-exec.md');

    my ($set, $ok);
    {
        local $SIG{__WARN__} = sub { };
        $ok = eval { $set = CWF::TaskLayout::resolve($dir, 'Bug-Fix'); 1 };
    }

    ok($ok, 'it returned');
    is($set->{determined}, 0, 'determined is 0');
    is($set->{files}, undef, 'files is undef');
};

# ---------------------------------------------------------------------------
# compare
# ---------------------------------------------------------------------------

subtest 'compare() - present, missing and off_set' => sub {
    plan tests => 5;

    my $root = tempdir(CLEANUP => 1);
    my $dir  = make_task_dir($root, '903-chore-partial',
                             'a-task-plan.md', 'f-implementation-exec.md',
                             'c-design-plan.md',            # off-set for chore
                             'README.md', 'notes.txt');     # silent
    make_path("$dir/plan-reviews");                          # silent

    my $c = CWF::TaskLayout::compare($dir);
    is($c->{determined}, 1, 'determined');
    is_deeply([ sort @{ $c->{present} } ],
              [ 'a-task-plan.md', 'f-implementation-exec.md' ],
              'present lists only expected regular files');
    is_deeply($c->{off_set}, [ 'c-design-plan.md' ],
              'off_set is the phase-shaped file that is not in this type\'s set');
    ok((grep { $_->{name} eq 'j-retrospective.md' && $_->{reason} eq 'absent' }
             @{ $c->{missing} }),
       'an expected file that is not there is missing/absent');
    ok(!(grep { $_ =~ /README|notes|plan-reviews/ } @{ $c->{off_set} }),
       'sidecars, plain files and directories are silent, not reported');
};

subtest 'compare() - presence is lstat, never -f' => sub {
    # Plan after the symlink probe: `plan tests` before `plan skip_all` croaks
    # "You tried to plan twice", making the degraded-environment fallback fail
    # hard instead of skipping.
    my $root = tempdir(CLEANUP => 1);
    my $dir  = make_task_dir($root, '904-feature-links', 'f-implementation-exec.md');

    # A live symlink to a real, readable file. -f would say "present"; that is
    # the fail-OPEN this test exists to pin shut, because CWF::SubtaskGate reads
    # "present and terminal" as "this child does not block its parent".
    open(my $fh, '>', "$root/elsewhere.md") or die $!;
    print $fh "# elsewhere\n\n## Status\n\n**Status**: Finished\n";
    close $fh;
    symlink("$root/elsewhere.md", "$dir/a-task-plan.md")
        or plan skip_all => 'symlinks unavailable on this filesystem';
    plan tests => 3;

    # A dangling symlink, and a directory wearing an expected name.
    symlink("$root/nowhere.md", "$dir/b-requirements-plan.md") or die $!;
    make_path("$dir/c-design-plan.md");

    my $c = CWF::TaskLayout::compare($dir);
    my %reason = map { $_->{name} => $_->{reason} } @{ $c->{missing} };

    is($reason{'a-task-plan.md'}, 'not-a-regular-file',
       'a LIVE symlink to a real file is malformed, not present');
    is($reason{'b-requirements-plan.md'}, 'not-a-regular-file',
       'a dangling symlink is malformed');
    is($reason{'c-design-plan.md'}, 'not-a-regular-file',
       'a directory wearing an expected name is malformed');
};

subtest 'compare() - the two missing reasons are distinguished' => sub {
    plan tests => 2;

    my $root = tempdir(CLEANUP => 1);
    my $dir  = make_task_dir($root, '905-feature-reasons', 'f-implementation-exec.md');
    make_path("$dir/a-task-plan.md");

    my $c = CWF::TaskLayout::compare($dir);
    my %reason = map { $_->{name} => $_->{reason} } @{ $c->{missing} };

    # The split is a DIAGNOSTIC requirement, not a disposition one: both block
    # identically, but telling an operator a file they can see in `ls` is
    # "missing" is a tool they will disbelieve.
    is($reason{'a-task-plan.md'},     'not-a-regular-file', 'on disk but wrong kind');
    is($reason{'j-retrospective.md'}, 'absent',             'genuinely not there');
};

subtest 'compare() - exactly one directory listing per call (NFR1)' => sub {
    plan tests => 2;

    my $root = tempdir(CLEANUP => 1);
    my $dir  = make_task_dir($root, '906-feature-counted', @FEATURE);

    # WHAT A FAILURE HERE MEANS. This asserts a syscall count, so it is coupled
    # to the implementation by design — NFR1 made "one listing per call" a
    # requirement, and no timing test can catch a second one. But that coupling
    # cuts both ways: a count of 2+ is the regression this guards against, while
    # a count of 0 most likely means `compare` was re-implemented over `glob` or
    # File::Find and is still doing one listing. The first needs fixing; the
    # second needs this counter taught about the new call.
    %OPENDIR_COUNT = ();
    CWF::TaskLayout::compare($dir);
    is($OPENDIR_COUNT{$dir}, 1, 'compare() lists the task directory exactly once');

    my $absent = "$root/907-feature-absent";
    %OPENDIR_COUNT = ();
    warnings_from(sub { CWF::TaskLayout::compare($absent) });
    ok(!$OPENDIR_COUNT{$absent}, 'and does not list a directory that is not there');
};

subtest 'compare() - a missing task directory is undeterminable, with a literal carp' => sub {
    plan tests => 4;

    my $root = tempdir(CLEANUP => 1);
    my $dir  = "$root/908-feature-gone";

    my $c;
    my @w = warnings_from(sub { $c = CWF::TaskLayout::compare($dir) });

    is($c->{determined}, 0,     'determined => 0');
    is($c->{present},    undef, 'present => undef');
    is($c->{off_set},    undef, 'off_set => undef');
    ok(!(grep { /908-feature-gone/ } @w),
       'the carp text is literal — the directory name is the dedup key, not the message');
};

subtest 'compare() - an undeterminable layout short-circuits' => sub {
    plan tests => 3;

    my $root = tempdir(CLEANUP => 1);
    my $dir  = make_task_dir($root, 'unparseable-name', 'f-implementation-exec.md');

    my $c;
    warnings_from(sub { $c = CWF::TaskLayout::compare($dir) });

    is($c->{determined},        0, 'determined => 0');
    is($c->{missing},       undef, 'missing => undef, never []');
    is($c->{layout}{determined}, 0, 'and the layout it could not resolve is carried');
};

# ---------------------------------------------------------------------------
# the iterator
# ---------------------------------------------------------------------------

subtest 'index_of() - three answers' => sub {
    plan tests => 4;

    my $root = tempdir(CLEANUP => 1);
    my $dir  = make_task_dir($root, '909-feature-idx', @FEATURE);
    my $l    = CWF::TaskLayout::resolve($dir);

    is(CWF::TaskLayout::index_of($l, 'task-plan')->{index}, 0, 'a stem resolves');
    is(CWF::TaskLayout::index_of($l, 'a-task-plan.md')->{index}, 0,
       'and so does a full name — callers hold both shapes');
    ok(CWF::TaskLayout::index_of($l, 'no-such-phase')->{unknown},
       'a stem outside the set is unknown');
    ok(CWF::TaskLayout::index_of({ determined => 0 }, 'task-plan')->{undeterminable},
       'an undeterminable layout is undeterminable, not unknown');
};

subtest 'next_phase() - four answers, none of them a bare undef' => sub {
    plan tests => 6;

    my $root = tempdir(CLEANUP => 1);
    my $dir  = make_task_dir($root, '910-feature-next', @FEATURE);
    my $l    = CWF::TaskLayout::resolve($dir);

    my $n = CWF::TaskLayout::next_phase($l, 'task-plan');
    is($n->{name},   'b-requirements-plan.md', 'the next name');
    is($n->{letter}, 'b',                      'its letter');
    is($n->{stem},   'requirements-plan',      'its stem');

    ok(CWF::TaskLayout::next_phase($l, 'retrospective')->{last},
       'the final phase answers last, which is by design and not an anomaly');
    ok(CWF::TaskLayout::next_phase($l, 'rollout-nope')->{unknown},
       'a stem outside the set answers unknown');
    ok(CWF::TaskLayout::next_phase({ determined => 0 }, 'task-plan')->{undeterminable},
       'an unresolved layout answers undeterminable');
};

subtest 'next_phase() - the successor is the next of the SET, not the next letter' => sub {
    plan tests => 2;

    my $root = tempdir(CLEANUP => 1);
    my $dir  = make_task_dir($root, '911-chore-gaps', 'f-implementation-exec.md');
    my $l    = CWF::TaskLayout::resolve($dir);

    # chore has no c-. Walking the alphabet would answer 'c-design-plan.md'.
    my $n = CWF::TaskLayout::next_phase($l, 'requirements-plan');
    ok($n->{name}, 'there is a successor to b- in a chore set');
    isnt($n->{letter}, 'c', 'and it is not c-, which chore does not have');
};

subtest 'phases_before() - the whole prefix, in set order' => sub {
    plan tests => 4;

    my $root = tempdir(CLEANUP => 1);
    my $dir  = make_task_dir($root, '912-feature-before', @FEATURE);
    my $l    = CWF::TaskLayout::resolve($dir);

    is_deeply(CWF::TaskLayout::phases_before($l, 'c-design-plan.md')->{names},
              [ 'a-task-plan.md', 'b-requirements-plan.md' ],
              'every phase before this one, in order');
    is_deeply(CWF::TaskLayout::phases_before($l, 'task-plan')->{names}, [],
              'the first phase has an empty prefix, not undef');
    ok(CWF::TaskLayout::phases_before($l, 'nope')->{unknown},   'unknown propagates');
    ok(CWF::TaskLayout::phases_before({ determined => 0 }, 'task-plan')->{undeterminable},
       'undeterminable propagates');
};

# ---------------------------------------------------------------------------
# the clamp and the union
# ---------------------------------------------------------------------------

subtest 'clamp_name() - refuses rather than escapes' => sub {
    plan tests => 6;

    is(CWF::TaskLayout::clamp_name('a-task-plan.md'), 'a-task-plan.md', 'a good name passes');
    is(CWF::TaskLayout::clamp_name("a-x\n.md"),  undef, 'a newline is refused');
    is(CWF::TaskLayout::clamp_name("a-x\x01.md"), undef, 'a control byte is refused');
    is(CWF::TaskLayout::clamp_name('a' x 256),   undef, 'over NAME_MAX is refused');
    is(CWF::TaskLayout::clamp_name('a-x$(id).md'), undef, 'shell metacharacters are refused');
    is(CWF::TaskLayout::clamp_name(undef),       undef, 'undef is refused');
};

subtest 'phase_names_union() - covers both format eras' => sub {
    plan tests => 4;

    my $u = CWF::TaskLayout::phase_names_union();
    is(ref $u, 'ARRAY', 'arrayref');

    # CWF::Validate::TemplateRefs asserts exactly these three and refuses to run
    # without them, so a v2.1-only union would take the validator down rather
    # than quietly narrow it.
    for my $must (qw(a-task-plan.md f-implementation-exec.md e-testing.md)) {
        ok((grep { $_ eq $must } @$u), "union carries $must");
    }
};

done_testing();
