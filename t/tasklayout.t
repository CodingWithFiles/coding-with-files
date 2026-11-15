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
#
# A LISTING is an opendir that succeeds: since Task 289.4 compare opens first and
# branches on the errno, so a failed attempt on an absent directory is not one.
our %OPENDIR_COUNT;
BEGIN {
    *CORE::GLOBAL::opendir = sub (*$) {
        my $ok = CORE::opendir($_[0], $_[1]);
        $OPENDIR_COUNT{ $_[1] }++ if $ok;
        return $ok;
    };
}

use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(mode_guard permissions_enforced);
use CWF::WorkflowFiles ();
use CWF::WorkflowFiles::V21 ();

CWFTest::Fixtures::tap_utf8();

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
        CWFTest::Fixtures::write_file("$dir/$f", "# $f\n\n## Status\n\n**Status**: Backlog\n");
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

# Task 308 D3: the fallback is '2.0' only on detector evidence
# (CWF::TaskPath::dir_is_v20); every other directory is '2.1'.
subtest 'resolve() - D3: v2.0 only on detector evidence' => sub {
    my $root = tempdir(CLEANUP => 1);
    my $hdr  = sub { "# x\n\n## Task Reference\n- **Template Version**: $_[0]\n\n## Status\n**Status**: Backlog\n" };
    my %case = (
        'empty'          => [ '2.1', sub { } ],
        'plan.md only'   => [ '2.1', sub { CWFTest::Fixtures::write_file("$_[0]/plan.md", "# p\n") } ],
        'damaged v2.1'   => [ '2.1', sub { CWFTest::Fixtures::write_file("$_[0]/c-design-plan.md", "# c\n") } ],
        'v2.0 names'     => [ '2.0', sub { CWFTest::Fixtures::write_file("$_[0]/$_", "# n\n") for qw(a-plan.md d-implementation.md) } ],
        'both name sets' => [ '2.1', sub { CWFTest::Fixtures::write_file("$_[0]/$_", "# n\n") for qw(a-plan.md c-design-plan.md) } ],
        'v2.0 names, disagreeing header' =>
            [ '2.1', sub { CWFTest::Fixtures::write_file("$_[0]/$_", $hdr->('2.1')) for qw(a-plan.md d-implementation.md) } ],
        'v2.0 names, mixed headers' =>
            [ '2.1', sub { CWFTest::Fixtures::write_file("$_[0]/a-plan.md", $hdr->('2.0'));
                           CWFTest::Fixtures::write_file("$_[0]/d-implementation.md", $hdr->('2.1')) } ],
    );
    my $n = 0;
    for my $name (sort keys %case) {
        my ($want, $build) = @{ $case{$name} };
        my $dir = "$root/" . (910 + $n++) . '-feature-d3';
        make_path($dir);
        $build->($dir);
        my $l = eval { CWF::TaskLayout::resolve($dir) };
        is($l && $l->{version}, $want, "$name -> $want") or diag $@;
        if ($name =~ /header/) {
            local $CWF::TaskPath::TRAP_BROKEN_TREE = 1;
            ok(eval { CWF::TaskPath::refuse_if_unsupported($dir); 1 },
               "$name: refuse_if_unsupported passes");
        }
    }

    my $dir = make_task_dir($root, '930-feature-err', 'a-plan.md');
    no warnings 'redefine';
    {
        local *CWF::TaskPath::detect_format = sub { die CWF::TaskPath::BrokenTree->new([]) };
        ok(!eval { CWF::TaskLayout::resolve($dir); 1 } && CWF::TaskPath::is_broken_tree($@),
           'a BrokenTree from the detector propagates');
    }
    {
        local *CWF::TaskPath::detect_format = sub { die "boom\n" };
        ok(!eval { CWF::TaskLayout::resolve($dir); 1 } && $@ eq "boom\n",
           'an unknown detector error propagates');
    }
    done_testing;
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
    CWFTest::Fixtures::write_file("$root/elsewhere.md", "# elsewhere\n\n## Status\n\n**Status**: Finished\n");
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
    # b- is created: without it an unrecorded chore falls under resolve()'s
    # Task-260 carve-out (Task 285) and b- is not in its set at all.
    my $dir  = make_task_dir($root, '911-chore-gaps', 'f-implementation-exec.md',
                             'b-requirements-plan.md');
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

subtest 'TC-C1: clamp_status_value() - an allowlist, never a repair' => sub {
    require CWF::TaskState;
    # Every value the validator accepts must pass. TaskState keeps its map
    # private, so take its two sources: the config it loads, and its default
    # names — each checked with status_is_valid, so a stale list here fails.
    my $cfg = CWF::WorkflowFiles::load_config();
    my %vals = map { $_ => 1 } keys %{ $cfg->{workflow}{'status-values'} // {} };
    my @valid = grep { CWF::TaskState::status_is_valid($_) } sort keys %vals,
        'Finished', 'Skipped', 'Testing', 'In Progress', 'Blocked', 'Backlog', 'Cancelled';
    ok(@valid >= 7, 'the accepted status set is non-trivial');
    is(CWF::TaskLayout::clamp_status_value($_), $_, "'$_' passes") for @valid;

    is(CWF::TaskLayout::clamp_status_value('A' x 32), 'A' x 32, '32 characters pass');
    for my $bad ("Done\e[31m", "Fin\x{202E}ished", 'A' x 33, ' Finished', 'Done!',
                 "In\nProgress", "Finished\n") {
        (my $shown = $bad) =~ s/[^ -~]/?/g;
        is(CWF::TaskLayout::clamp_status_value($bad), undef, "'$shown' is refused");
    }
    is_deeply([CWF::TaskLayout::clamp_status_value('Done!')], [],
              'a refusal is an empty list in list context');
    done_testing();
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

# ---------------------------------------------------------------------------
# Task 285: the recorded phase set, the FR7 discriminator, the carve-out
# ---------------------------------------------------------------------------

use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(create_task_dir add_phase_set_record write_file);
require CWF::TaskState;

sub set_of { @{ CWF::WorkflowFiles::V21::get_workflow_files($_[0]) } }

# The default fixture: an UNRECORDED task, every phase of its type present and
# Finished. Each case applies one change to it.
sub finished_task {
    my ($type) = @_;
    my $root = tempdir(CLEANUP => 1);
    return create_task_dir($root, $type, ('Finished') x 10);
}

my $REF = "# T\n\n## Task Reference\n- **Tracker ID**: internal-1\n"
        . "- **Template Version**: 2.1\n";

sub plan_with {
    my ($body) = @_;
    my $root = tempdir(CLEANUP => 1);
    my $dir  = "$root/1-bugfix-thing";
    make_path($dir);
    write_file("$dir/a-task-plan.md", $body);
    return "$dir/a-task-plan.md";
}

# Task 302.6: a record's carrier is compared by layout version, so a v2.2 task's
# record is well-formed and a 2.0 header on a v2.1 carrier is not.
subtest '_record_well_formed: carrier by layout version' => sub {
    my $wf = \&CWF::TaskLayout::_record_well_formed;
    my $rec = sub { { template_version => $_[0], names => ['a-task-plan.md'] } };
    ok($wf->('bugfix', 'a-task-plan.md', $rec->('2.1')), 'a-task-plan.md at 2.1');
    ok($wf->('bugfix', 'a-task-plan.md', $rec->('2.2')), 'a-task-plan.md at 2.2');
    ok(!$wf->('bugfix', 'a-task-plan.md', $rec->('2.0')), 'a-task-plan.md at 2.0 refused');
    ok(!$wf->('bugfix', 'a-plan.md', { template_version => $_, names => ['a-plan.md'] }),
       "a-plan.md at $_ refused") for qw(2.1 2.2);
    done_testing();
};

subtest 'TC-19: recorded_phase_set states' => sub {
    my $rps = \&CWF::WorkflowFiles::recorded_phase_set;
    my $good = "- **Phase Set**: a-task-plan.md, b-requirements-plan.md\n";

    is($rps->(plan_with($REF . "\n## Status\n"))->{state}, 'absent', 'a: no line -> absent');

    my $r = $rps->(plan_with($REF . $good . "\n## Status\n"));
    is($r->{state}, 'recorded', 'b: a well-formed line -> recorded');
    is_deeply($r->{names}, ['a-task-plan.md', 'b-requirements-plan.md'], 'b: names in order');
    is($r->{template_version}, '2.1', 'b: template version read');

    is($rps->(plan_with($REF . "- **Phase Set**: none\n"))->{state}, 'malformed',
       'c: a loose hit failing the strict shape -> malformed');
    is($rps->(plan_with($REF . "- **phase set**: a-task-plan.md\n"))->{state}, 'malformed',
       'c: a case-variant key -> malformed');
    is($rps->(plan_with($REF . $good . $good))->{state}, 'malformed', 'd: two lines -> malformed');
    is($rps->(plan_with($REF . "# Cut\n" . $good))->{state}, 'malformed',
       'e: a heading inside the section cuts it short -> malformed');
    is($rps->(plan_with($REF . "```\n" . $good))->{state}, 'malformed',
       'e: an unclosed fence -> malformed');
    is($rps->(plan_with($REF . $good . "\n## Notes\n" . $good))->{state}, 'recorded',
       'f: an out-of-section quote is ignored');

  SKIP: {
        skip 'modes do not bind root', 1 if $> == 0;
        my $p = plan_with($REF . $good);
        chmod 0000, $p;
        my $s = eval { $rps->($p)->{state} };
        chmod 0600, $p;
        is($s, 'malformed', 'g: an unreadable file -> malformed, no die');
    }

    {
        my $p = plan_with($REF);
        unlink $p;
        require POSIX;
        POSIX::mkfifo($p, 0600) or die "mkfifo: $!";
        my $s;
        my $ok = eval {
            local $SIG{ALRM} = sub { die "timeout\n" };
            alarm 2;
            $s = $rps->($p)->{state};
            alarm 0;
            1;
        };
        alarm 0;
        ok($ok && $s eq 'malformed', 'h: a FIFO -> malformed within 2 s');
    }

    {
        my $p   = plan_with($REF);
        my $tgt = "$p.target";
        write_file($tgt, $REF . $good);
        unlink $p;
        symlink($tgt, $p) or die "symlink: $!";
        is($rps->($p)->{state}, 'malformed', 'i: a symlinked plan file -> malformed');
    }

    is($rps->(plan_with($REF . $good . ('x' x 1_048_577)))->{state}, 'malformed',
       'j: over the size bound -> malformed');
    is($rps->(plan_with($REF . "- **Phase Set**: a-task-plan.md,\x{a0}b-requirements-plan.md\n"))->{state},
       'malformed', 'k: NBSP between names -> malformed');
    is($rps->(plan_with("# T\n\n## Goal\n"))->{state}, 'no-section', 'no Task Reference -> no-section');
};

subtest 'TC-9: losing f- does not switch to the v2.0 set' => sub {
    for my $recorded (0, 1) {
        my $dir = finished_task('bugfix');
        add_phase_set_record($dir, '2.1', set_of('bugfix')) if $recorded;
        unlink "$dir/f-implementation-exec.md" or die $!;
        my $c = CWF::TaskLayout::compare($dir);
        my $tag = $recorded ? 'recorded' : 'unrecorded';
        is($c->{layout}{version}, '2.1', "$tag: resolves v2.1");
        is_deeply($c->{missing}, [ { name => 'f-implementation-exec.md', reason => 'absent' } ],
                  "$tag: f- is the one missing phase");
        is_deeply($c->{off_set}, [], "$tag: nothing is off-set");
        is(scalar CWF::TaskState::state_done($dir), 25, "$tag: score 25");
    }
};

subtest 'TC-11a: the unrecorded carve-out drops a b- that has no entry' => sub {
    for my $type (qw(bugfix chore hotfix)) {
        my $dir = finished_task($type);
        unlink "$dir/b-requirements-plan.md" or die $!;
        my $l = CWF::TaskLayout::resolve($dir);
        ok(!(grep { $_ eq 'b-requirements-plan.md' } @{ $l->{files} }), "$type: b- not in files");
        is(scalar CWF::TaskState::state_done($dir), 100, "$type: 100");
    }
    my $dir = finished_task('feature');
    unlink "$dir/b-requirements-plan.md" or die $!;
    ok((grep { $_ eq 'b-requirements-plan.md' } @{ CWF::TaskLayout::resolve($dir)->{files} }),
       'TC-11b: feature keeps b-');
};

subtest 'TC-20: resolve and the well-formed rule' => sub {
    # a. a record omitting b-, b- deleted.
    my @no_b = grep { $_ ne 'b-requirements-plan.md' } set_of('bugfix');
    my $dir = finished_task('bugfix');
    add_phase_set_record($dir, '2.1', @no_b);
    unlink "$dir/b-requirements-plan.md" or die $!;
    is_deeply(CWF::TaskLayout::resolve($dir)->{files}, \@no_b, 'a: files is the record');

    # b. every malformed class falls back to the default, with one carp, and
    # never reads 100 by vacuity: j- is deleted and each bad record omits it.
    my @set = set_of('bugfix');
    my @no_j = grep { $_ ne 'j-retrospective.md' } @set;
    my %bad = (
        'duplicate name'       => [ @no_j, 'g-testing-exec.md' ],
        'out of order'         => [ reverse @no_j ],
        'carrier omitted'      => [ grep { $_ ne 'a-task-plan.md' } @no_j ],
    );
    for my $class (sort keys %bad) {
        my $d = finished_task('bugfix');
        add_phase_set_record($d, '2.1', 'a-task-plan.md');   # sets the version
        my $plan = "$d/a-task-plan.md";
        my $text = CWFTest::Fixtures::read_file($plan);
        my $line = join ', ', @{ $bad{$class} };
        $text =~ s/^- \*\*Phase Set\*\*:.*$/- **Phase Set**: $line/m;
        write_file($plan, $text);
        unlink "$d/j-retrospective.md" or die $!;
        my @w = warnings_from(sub {
            is_deeply(CWF::TaskLayout::resolve($d)->{files}, \@set, "b: $class -> the default");
            CWF::TaskLayout::resolve($d);
        });
        is(scalar(grep { /recorded phase set is malformed/ } @w), 1, "b: $class -> one carp");
        is(scalar CWF::TaskState::state_done($d), 25, "b: $class -> 25, not 100");
    }
    {
        my $d = finished_task('bugfix');
        add_phase_set_record($d, '2.1', 'a-task-plan.md');
        my $plan = "$d/a-task-plan.md";
        my $text = CWFTest::Fixtures::read_file($plan);
        $text =~ s/^- \*\*Phase Set\*\*:.*$/- **Phase Set**:/m;
        write_file($plan, $text);
        my @w = warnings_from(sub { CWF::TaskLayout::resolve($d) });
        is(scalar(grep { /malformed/ } @w), 1, 'b: an empty value -> malformed');
    }
    {
        my $d = finished_task('bugfix');
        add_phase_set_record($d, '2.0', @no_j);
        unlink "$d/j-retrospective.md" or die $!;
        my @w = warnings_from(sub {
            is_deeply(CWF::TaskLayout::resolve($d)->{files}, \@set,
                      'b: version disagreement -> the default');
        });
        is(scalar(grep { /malformed/ } @w), 1, 'b: version disagreement -> one carp');
    }

    # b'. TC-1 (Task 286): a name outside the type's CURRENT set but inside the
    # version's vocabulary is admitted, without a carp. That the record matches
    # the templates of its day is the history check's question, not this rule's.
    {
        my $d = finished_task('bugfix');
        my @rec = (@no_j, 'h-rollout.md');
        add_phase_set_record($d, '2.1', @rec);
        my @w = warnings_from(sub {
            is_deeply(CWF::TaskLayout::resolve($d)->{files}, \@rec,
                      'b\': an off-type vocabulary name is admitted');
        });
        is(scalar @w, 0, 'b\': and no carp');
    }

    # c. a record naming a phase the directory lacks.
    my $c = finished_task('bugfix');
    add_phase_set_record($c, '2.1', @set);
    unlink "$c/g-testing-exec.md" or die $!;
    is(scalar CWF::TaskState::state_done($c), 25, 'c: a recorded phase that is absent counts');

    # d. a v2.0 record.
    my $root = tempdir(CLEANUP => 1);
    my $v20 = "$root/2-feature-old";
    make_path($v20);
    my @v20set = @{ CWF::WorkflowFiles::V20::phase_set('feature')->{files} };
    for my $f (@v20set) {
        write_file("$v20/$f", "# x\n\n## Task Reference\n- **Tracker ID**: internal-2\n\n"
                            . "## Status\n**Status**: Finished\n");
    }
    add_phase_set_record($v20, '2.0', @v20set[0 .. 2]);
    my $l = CWF::TaskLayout::resolve($v20);
    is($l->{version}, '2.0', 'd: a v2.0 record resolves v2.0');
    is_deeply($l->{files}, [ @v20set[0 .. 2] ], 'd: files is the record');
};

subtest 'TC-21: the plan file is chosen by directory entry' => sub {
    my $root = tempdir(CLEANUP => 1);
    my $dir  = "$root/3-feature-mixed";
    make_path($dir);
    my @v20set = @{ CWF::WorkflowFiles::V20::phase_set('feature')->{files} };
    write_file("$dir/a-plan.md", "# x\n\n## Task Reference\n- **Tracker ID**: internal-3\n");
    add_phase_set_record($dir, '2.0', 'a-plan.md');
    write_file("$root/elsewhere.md", "# x\n");
    symlink("$root/elsewhere.md", "$dir/a-task-plan.md") or die $!;
    my $l;
    warnings_from(sub { $l = CWF::TaskLayout::resolve($dir) });
    isnt(scalar @{ $l->{files} }, 1, 'the a-plan.md record is not used');
    is($l->{version}, '2.1', 'the symlinked a-task-plan.md still selects v2.1 by -f');
};

subtest 'TC-23: the malformed-record warning' => sub {
    my $d = finished_task('bugfix');
    add_phase_set_record($d, '2.1', 'a-task-plan.md');
    my $plan = "$d/a-task-plan.md";
    my $text = CWFTest::Fixtures::read_file($plan);
    $text =~ s/^- \*\*Phase Set\*\*:.*$/- **Phase Set**: MARKER-ZX81/m;
    write_file($plan, $text);
    my @w = warnings_from(sub { CWF::TaskLayout::resolve($d) for 1 .. 3 });
    is(scalar @w, 1, 'c: once per directory across repeated calls');
    like($w[0], qr/\[CWF\] TaskLayout: task 1: recorded phase set is malformed/, 'a: names the task number');
    unlike($w[0], qr/MARKER-ZX81/, 'a: never quotes the record');
    unlike($w[0], qr/\AWarning: Unknown status/, 'c: not the unknown-status prefix');

    my $root = tempdir(CLEANUP => 1);
    my $odd  = "$root/odd-name-SLUGZ";
    make_path($odd);
    write_file("$odd/a-task-plan.md", "$REF- **Phase Set**: MARKER\n");
    my @w2 = warnings_from(sub { CWF::TaskLayout::resolve($odd, 'bugfix') });
    like($w2[0], qr/TaskLayout: recorded phase set is malformed/, 'b: no task part');
    unlike($w2[0], qr/SLUGZ|odd-name|task \S+:/, 'b: and no part of the name');
};

subtest 'record_candidate() states' => sub {
    my $rc = \&CWF::TaskLayout::record_candidate;

    my $d = finished_task('bugfix');
    my $base = File::Basename::dirname($d);
    add_phase_set_record($d, '2.1', set_of('bugfix'));
    is($rc->($d, undef, base => $base)->{state}, 'recorded', 'a well-formed record -> recorded');

    my $u = finished_task('bugfix');
    my $ubase = File::Basename::dirname($u);
    CWF::TaskState::_task_reference_set("$u/a-task-plan.md", 'Template Version',
        qr/^- \*\*Template Version\*\*:\s*([0-9.]+)\s*$/, qr/^- \*\*Template Version\*\*:/, '2.1');
    unlink "$u/b-requirements-plan.md";
    my $r = $rc->($u, undef, base => $ubase);
    is($r->{state}, 'candidate', 'no record -> candidate');
    is_deeply($r->{names}, [ grep { $_ ne 'b-requirements-plan.md' } set_of('bugfix') ],
              'names: the regular files of the resolved set, in phase order');
    is_deeply($r->{lacks}, ['b-requirements-plan.md'], 'lacks: against the full type set');
    is($r->{explained}, 1, 'explained: the carve-out took b- out of its set');

    my $lost = finished_task('bugfix');
    CWF::TaskState::_task_reference_set("$lost/a-task-plan.md", 'Template Version',
        qr/^- \*\*Template Version\*\*:\s*([0-9.]+)\s*$/, qr/^- \*\*Template Version\*\*:/, '2.1');
    unlink "$lost/j-retrospective.md";
    is($rc->($lost, undef, base => File::Basename::dirname($lost))->{explained}, 0,
       'unexplained: j- is in its set and missing');

    my $n = finished_task('bugfix');
    is($rc->($n, undef, base => File::Basename::dirname($n))->{reason}, 'not-well-formed',
       'no Template Version -> skip not-well-formed');

    is($rc->("/nonexistent/1-bugfix-x", undef, base => '/elsewhere')->{reason}, 'undeterminable',
       'outside the base -> undeterminable');
    my $die = $rc->($u, undef, base => $ubase, cmp => 'not a hash');
    is($die->{state}, 'skip', 'an internal failure is a skip, never a throw');
};

# ---------------------------------------------------------------------------
# Task 286: the vocabulary rule and the recorded type header
# ---------------------------------------------------------------------------

# Replace (or, with undef, delete) the plan file's `**Task**:` header line.
sub set_header {
    my ($dir, $header) = @_;
    my $plan = "$dir/a-task-plan.md";
    my $text = CWFTest::Fixtures::read_file($plan);
    my $new  = defined $header ? "$header\n" : '';
    $text =~ s/^\*\*Task\*\*:.*\n/$new/m or die "no header in $plan";
    write_file($plan, $text);
    return $plan;
}

subtest 'TC-3: an unsupported type falls back, with a carp' => sub {
    my $d = finished_task('bugfix');
    add_phase_set_record($d, '2.1', set_of('bugfix'));
    set_header($d, undef);
    my $l;
    my @w = warnings_from(sub { $l = CWF::TaskLayout::resolve($d, 'Feature') });
    is($l->{determined}, 0, 'the record is not used for an unsupported type');
    ok((grep { /recorded phase set is malformed/ } @w), 'and the fallback carps');
};

subtest 'TC-5: one undetermined type does not stop the others' => sub {
    my $d = finished_task('bugfix');
    my @no_b = grep { $_ ne 'b-requirements-plan.md' } set_of('bugfix');
    add_phase_set_record($d, '2.1', @no_b);
    my $real = \&CWF::WorkflowFiles::V21::pool_linked_names;
    no warnings 'redefine';
    local *CWF::WorkflowFiles::V21::pool_linked_names = sub {
        $_[0] eq 'hotfix' ? { determined => 0, files => undef } : $real->(@_);
    };
    is_deeply(CWF::TaskLayout::resolve($d)->{files}, \@no_b, 'the bugfix record still resolves');
    ok(CWF::TaskLayout::version_vocabulary('2.1')->{determined}, 'the vocabulary is determined');
};

subtest 'TC-6: a name held only as a regular file is outside the vocabulary' => sub {
    my $tree = tempdir(CLEANUP => 1);
    my $t;
    for my $type (CWF::WorkflowFiles::supported_types()) {
        $t = CWFTest::Fixtures::create_templates_tree($tree, $type,
            entries       => [ map { "$_.template" } set_of($type) ],
            regular_files => [ 'h-rollout.md.template' ]);
    }
    # Every type's h-rollout.md is a regular file, so no type links it.
    unlink map { "$t/$_/h-rollout.md.template" } qw(feature hotfix);
    for my $type (qw(feature hotfix)) {
        write_file("$t/$type/h-rollout.md.template", "# regular\n");
    }
    no warnings 'redefine';
    local *CWF::WorkflowFiles::V21::pool_linked_names = sub {
        CWF::WorkflowFiles::pool_linked_names_from_dir($t, $_[0]);
    };
    ok(!(grep { $_ eq 'h-rollout.md' } @{ CWF::TaskLayout::version_vocabulary('2.1')->{files} }),
       'h-rollout.md is not in the vocabulary');
    my $d = finished_task('bugfix');
    add_phase_set_record($d, '2.1', set_of('bugfix'), 'h-rollout.md');
    my @w = warnings_from(sub { CWF::TaskLayout::resolve($d) });
    ok((grep { /recorded phase set is malformed/ } @w), 'so a record naming it is malformed');
};

subtest 'TC-H2: a recorded type wins over a caller-supplied type' => sub {
    my $d = finished_task('bugfix');
    my $l = CWF::TaskLayout::resolve($d, 'feature');
    is($l->{type}, 'bugfix', 'the header type is used and returned');
    is($l->{determined}, 1, 'determined');
    is_deeply($l->{files}, [ set_of('bugfix') ], "and the bugfix set comes back");
};

subtest 'TC-H3: an unusable header sets aside only itself' => sub {
    my @no_b = grep { $_ ne 'b-requirements-plan.md' } set_of('bugfix');
    my %cases = (
        'wrong number'     => '**Task**: 2 (bugfix)',
        'unsupported type' => '**Task**: 1 (spike)',
        'unparseable'      => '**Task**: one (bugfix)',
    );
    for my $case (sort keys %cases) {
        my $d = finished_task('bugfix');
        add_phase_set_record($d, '2.1', @no_b);
        set_header($d, $cases{$case});
        my ($l, $r);
        my @w = warnings_from(sub {
            $l = CWF::TaskLayout::resolve($d, 'bugfix');
            $r = CWF::TaskLayout::record_candidate($d, undef, base => File::Basename::dirname($d));
        });
        is($l->{type}, 'bugfix', "$case: the directory's type");
        is_deeply($l->{files}, \@no_b, "$case: the phase-set record still applies");
        is(scalar @w, 0, "$case: no fallback carp");
        is($r->{state}, 'recorded', "$case: record_candidate state recorded");
        is($r->{type_state}, 'malformed', "$case: type_state malformed");
    }

    # 275.1 is not 275.10: the number is compared as a string.
    my $root = tempdir(CLEANUP => 1);
    my ($dir) = CWFTest::Fixtures::create_task_chain($root, [ '275.1-bugfix-x', 'Finished' ]);
    my $plan = "$dir/a-task-plan.md";
    my $text = CWFTest::Fixtures::read_file($plan);
    $text =~ s/^\*\*Task\*\*: 275\.1 /**Task**: 275.10 /m or die 'no header';
    write_file($plan, $text);
    my $rec = CWF::WorkflowFiles::recorded_phase_set($plan);
    is($rec->{type_state}, 'recorded', '275.10: the reader accepts the line');
    is(CWF::TaskLayout::_recorded_type($dir, $rec)->{type_state}, 'malformed',
       '275.10 in 275.1-…: unusable');
    $text =~ s/275\.10 /275.1 /;
    write_file($plan, $text);
    is(CWF::TaskLayout::_recorded_type($dir, CWF::WorkflowFiles::recorded_phase_set($plan))->{type_state},
       'recorded', '275.1 in 275.1-…: usable');
};

subtest 'TC-H4: no header -> recorded phase set, type_state absent' => sub {
    my $d = finished_task('bugfix');
    add_phase_set_record($d, '2.1', set_of('bugfix'));
    set_header($d, undef);
    my $r = CWF::TaskLayout::record_candidate($d, undef, base => File::Basename::dirname($d));
    is($r->{state}, 'recorded', 'state recorded');
    is($r->{type_state}, 'absent', 'type_state absent');
    is(CWF::TaskLayout::resolve($d)->{type}, 'bugfix', 'the directory type is used');
};

subtest 'TC-H8: clamp_task_path() clamps per segment' => sub {
    is(CWF::TaskLayout::clamp_task_path('275-feature-x/275.1-bugfix-y'),
       '275-feature-x/275.1-bugfix-y', 'a subtask path is kept');
    is(CWF::TaskLayout::clamp_task_path("275-feature-x/275.1-bug\nfix"), undef,
       'a bad segment withholds the whole path');
    is(CWF::TaskLayout::clamp_task_path('275-feature-x//y'), undef, 'an empty segment is refused');
    is(CWF::TaskLayout::clamp_task_path(undef), undef, 'undef is refused');
};

subtest 'Task 289.4 TC-4: report_label, the validators\' label' => sub {
    plan tests => 5;
    CWF::TaskLayout->import('report_label');
    is(report_label('1-feature-a/1.1-bugfix-b'), '1-feature-a/1.1-bugfix-b', 'a clean task path');
    is(report_label('1-feature-a', 'a-task-plan.md'), '1-feature-a/a-task-plan.md', 'with a file');
    is(report_label("1-feature-a/1.3-bugfix-a\e"), '(unprintable task path) [1/1.3]',
       'a withheld segment keeps the parsed numbers');
    is(report_label("9x-junk\e"), '(unprintable task path)', 'no number parses: the bare placeholder');
    is(report_label('1-feature-a', "a-task-plan.md\n"), '1-feature-a/(unprintable file name)',
       'a withheld file name');
};

subtest 'Task 289.4 TC-13: compare on an unreadable directory says so' => sub {
    my $root = tempdir(CLEANUP => 1);
    plan skip_all => 'chmod 0000 is not enforced here' unless permissions_enforced($root);
    # Each case its own directory: the carp is once per directory.
    my $n = 0;
    my $check = sub {
        my ($what, $lock_dir, $mode) = @_;
        my $anc = "$root/anc" . ++$n;
        # A feature task: compare resolves first, and on a directory it cannot
        # read resolve falls back to the v2.0 set, which feature has.
        my $dir = make_task_dir($anc, '7-feature-x', 'a-task-plan.md');
        my $locked = $lock_dir ? $dir : $anc;
        my $g = mode_guard($locked);
        chmod $mode, $locked or die "chmod: $!";
        my $cmp;
        my @w = warnings_from(sub { $cmp = CWF::TaskLayout::compare($dir) });
        is($cmp->{determined}, 0, "$what: determined 0");
        ok((grep { /cannot read task directory/ } @w), "$what: the cannot-read carp") or diag explain \@w;
        ok(!(grep { /missing or is not a directory/ } @w), "$what: never \"missing\"");
    };
    $check->('a 0000 ancestor', 0, 0000);
    $check->('a 0400 ancestor', 0, 0400);
    $check->('a 0400 task directory', 1, 0400);
    done_testing();
};

done_testing();
