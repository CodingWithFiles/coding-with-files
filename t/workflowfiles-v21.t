#!/usr/bin/env perl
#
# workflowfiles-v21.t - Unit tests for CWF::WorkflowFiles::V21
#
use strict;
use warnings;
use Test::More;
use File::Temp qw(tempdir);
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use Carp ();
use CWFTest::Fixtures qw(create_templates_tree);
use CWF::WorkflowFiles ();

use_ok('CWF::WorkflowFiles::V21');

# Run $code with warnings captured; returns the list of warnings emitted.
# Every environment-failure case below asserts the WARNING and not merely the
# empty return: an implementation that returns () silently would satisfy a
# return-value-only assertion, and that silence is the defect this whole task
# exists to remove.
sub warnings_from {
    my ($code) = @_;
    my @warnings;
    local $SIG{__WARN__} = sub { push @warnings, $_[0] };
    $code->();
    return @warnings;
}

subtest 'get_workflow_files() - feature task type' => sub {
    plan tests => 2;

    my $files = CWF::WorkflowFiles::V21::get_workflow_files('feature');
    ok(ref($files) eq 'ARRAY', 'returns arrayref');
    ok(grep { $_ eq 'a-task-plan.md' } @$files, 'feature includes a-task-plan.md');
};

subtest 'get_workflow_files() - v2.1 uses new file names' => sub {
    plan tests => 3;

    my $files = CWF::WorkflowFiles::V21::get_workflow_files('feature');
    ok(grep { $_ eq 'a-task-plan.md' }        @$files, 'has a-task-plan.md');
    ok(grep { $_ eq 'f-implementation-exec.md' } @$files, 'has f-implementation-exec.md');
    ok(!grep { $_ eq 'a-plan.md' }             @$files, 'does not have old a-plan.md');
};

subtest 'get_workflow_files() - v2.1 differs from v2.0' => sub {
    plan tests => 1;

    use CWF::WorkflowFiles::V20;
    my $v20 = CWF::WorkflowFiles::V20::get_workflow_files('feature');
    my $v21 = CWF::WorkflowFiles::V21::get_workflow_files('feature');
    isnt(join(',', @$v20), join(',', @$v21), 'v2.0 and v2.1 feature file lists differ');
};

# Inverted at Task 260, not deleted: this is the only loud assertion over
# phase-set membership. `b` became always-required because it is how the
# standing requirements reach a task.
subtest 'get_workflow_files() - every type includes b-requirements-plan.md' => sub {
    plan tests => 5;

    for my $type (qw(feature bugfix hotfix chore discovery)) {
        my $files = CWF::WorkflowFiles::V21::get_workflow_files($type);
        ok(scalar(grep { $_ eq 'b-requirements-plan.md' } @$files),
           "$type includes b-requirements-plan.md");
    }
};

subtest 'get_workflow_files() - all supported task types return non-empty' => sub {
    plan tests => 5;

    for my $type (qw(feature bugfix hotfix chore discovery)) {
        my $files = CWF::WorkflowFiles::V21::get_workflow_files($type);
        ok(@$files > 0, "$type returns non-empty list");
    }
};

# INVERTED at Task 265 (C4). get_workflow_files still returns an arrayref
# rather than undef here, because it maps template_phase_entries' list return —
# an empty list is this backend's existing "could not derive" answer, and it is
# what phase_set turns into determined => 0.
subtest 'get_workflow_files() - unknown type derives nothing' => sub {
    plan tests => 2;

    my $files;
    { local $SIG{__WARN__} = sub { };
      $files = CWF::WorkflowFiles::V21::get_workflow_files('nonexistent'); }
    is_deeply($files, [], 'unknown type derives an empty set, not the feature one');

    my $feature = CWF::WorkflowFiles::V21::get_workflow_files('feature');
    ok(ref($feature) eq 'ARRAY' && @$feature > 0,
       'while a supported type still answers with its set');
};

subtest 'supported_types() - returns canonical list' => sub {
    plan tests => 3;

    use CWF::WorkflowFiles::V21 qw(supported_types);
    my @types = supported_types();
    ok(@types == 5,                              'returns 5 types');
    ok((grep { $_ eq 'discovery' } @types), 'includes discovery');
    ok((grep { $_ eq 'feature'   } @types), 'includes feature');
};

subtest 'supported_types() - all types have workflow files defined' => sub {
    plan tests => 1;

    use CWF::WorkflowFiles::V21 qw(supported_types);
    my $all_have_files = 1;
    for my $type (supported_types()) {
        my $files = CWF::WorkflowFiles::V21::get_workflow_files($type);
        $all_have_files = 0 unless ref($files) eq 'ARRAY' && @$files > 0;
    }
    ok($all_have_files, 'all types from supported_types() have workflow files defined');
};

#==============================================================================
# Derivation from the template symlinks (Task 261)
#
# No test below touches .cwf/templates/ — every one builds its own tree.
#==============================================================================

# TC-2: the symlinks are the source of truth, so changing them changes the
# enumeration with nothing else edited.
subtest 'template_phase_entries() - a symlink change moves the enumeration' => sub {
    plan tests => 4;

    my $tmp = tempdir(CLEANUP => 1);
    my $dir = create_templates_tree($tmp, 'feature', entries =>
        ['a-task-plan.md.template', 'j-retrospective.md.template']);

    my @before = CWF::WorkflowFiles::template_phase_entries($dir, 'feature');
    is_deeply(\@before, ['a-task-plan.md', 'j-retrospective.md'],
        'derives the seeded set, sorted');

    open my $fh, '>', "$dir/pool/c-design-plan.md.template"
        or die "cannot create pool/c-design-plan.md.template: $!";
    close $fh;
    symlink('../pool/c-design-plan.md.template',
            "$dir/feature/c-design-plan.md.template")
        or die "cannot symlink feature/c-design-plan.md.template: $!";

    my @added = CWF::WorkflowFiles::template_phase_entries($dir, 'feature');
    is_deeply(\@added,
        ['a-task-plan.md', 'c-design-plan.md', 'j-retrospective.md'],
        'an added symlink appears, with no code edited');

    unlink "$dir/feature/j-retrospective.md.template"
        or die "cannot unlink feature/j-retrospective.md.template: $!";
    my @removed = CWF::WorkflowFiles::template_phase_entries($dir, 'feature');
    is_deeply(\@removed, ['a-task-plan.md', 'c-design-plan.md'],
        'a removed symlink disappears');

    ok(!grep({ $_ =~ /\.template\z/ } @removed),
       'returns .md names, not .template names');
};

# TC-3: derivation is not a second, quieter validator. A regular file where a
# symlink belongs is still enumerated here; CWF::Validate::Templates is what
# reports it (asserted in t/validate-templates.t).
subtest 'template_phase_entries() - a regular file is still a phase' => sub {
    plan tests => 1;

    my $tmp = tempdir(CLEANUP => 1);
    my $dir = create_templates_tree($tmp, 'chore',
        entries       => ['a-task-plan.md.template'],
        regular_files => ['b-requirements-plan.md.template']);

    my @got = CWF::WorkflowFiles::template_phase_entries($dir, 'chore');
    is_deeply(\@got, ['a-task-plan.md', 'b-requirements-plan.md'],
        'the list is unchanged by the entry not being a symlink');
};

# TC-4: missing directory - warns, returns empty.
subtest 'template_phase_entries() - missing directory warns' => sub {
    plan tests => 3;

    my $tmp = tempdir(CLEANUP => 1);
    my $dir = create_templates_tree($tmp, 'feature',
        entries => ['a-task-plan.md.template']);

    my @got;
    my @warnings = warnings_from(
        sub { @got = CWF::WorkflowFiles::template_phase_entries($dir, 'bugfix') });

    is(scalar(@got), 0, 'returns an empty list');
    is(scalar(@warnings), 1, 'warns exactly once');
    like($warnings[0], qr{\Q$dir\E/bugfix},
        'the warning names the directory it could not read');
};

# TC-6: directory present but holding nothing that is a phase entry.
subtest 'template_phase_entries() - no accepted entry warns' => sub {
    plan tests => 3;

    my $tmp = tempdir(CLEANUP => 1);
    my $dir = create_templates_tree($tmp, 'chore',
        entries => ['README', '.keep', 'notes.md']);

    my @got;
    my @warnings = warnings_from(
        sub { @got = CWF::WorkflowFiles::template_phase_entries($dir, 'chore') });

    is(scalar(@got), 0, 'returns an empty list');
    is(scalar(@warnings), 1, 'warns exactly once');
    like($warnings[0], qr/no workflow phase templates/,
        'the warning says what was wrong, not just that something was');
};

# TC-6a: the warned-set. Without it, one broken shared directory warns several
# times per task across a whole-tree sweep, which is how a real signal is
# learned as noise.
#
# The warned-set is process-scoped and has no reset, so this case depends on
# its own tempdir giving it a fresh "$dir\0$type" key. A future case in this
# file that reuses a directory and type pair will see ZERO warnings — which
# looks like a missing warning rather than a spent one.
subtest 'template_phase_entries() - warns once per process, not per call' => sub {
    plan tests => 1;

    my $tmp = tempdir(CLEANUP => 1);
    my $dir = create_templates_tree($tmp, 'feature',
        entries => ['a-task-plan.md.template']);

    my @warnings = warnings_from(sub {
        CWF::WorkflowFiles::template_phase_entries($dir, 'hotfix') for 1 .. 3;
    });
    is(scalar(@warnings), 1, 'three calls, one warning');
};

# TC-7: the type becomes a path component, so it is validated before any path
# is formed. The empty string matters most: it would otherwise list the
# templates directory itself, whose listing is non-empty and looks plausible.
subtest 'template_phase_entries() - malformed types are rejected' => sub {
    my @bad = ('..', '../pool', '/etc', 'a/b', '', 'Feature', 'feature ', undef);
    plan tests => 4 * @bad;

    # One entry, not the full ten: every assertion here is that the croak
    # fires before a path is formed, so nothing lists this tree. Writing the
    # ten names out would re-state, in the test file that proves the fact is
    # kept in one place, the very fact this task moved there.
    my $tmp = tempdir(CLEANUP => 1);
    my $dir = create_templates_tree($tmp, 'feature',
        entries => ['a-task-plan.md.template']);

    # `my $ok = eval {...; 1}; my $err = $@;` — the success sentinel is kept
    # and $@ is captured into a lexical immediately. $@ is global and a
    # destructor or nested eval unwinding can clobber it, and a false-but-
    # defined error reads as success. This is the idiom c-design-plan.md D6
    # states, applied to the code that tests the thing D6 is about.
    #
    # The prose match is a DELIBERATE pin, not an accident: D4 says the croak
    # message is a human diagnostic and not a parsing surface, so no shipped
    # caller regexes it — but a test asserting only "it threw" would pass on a
    # croak from anywhere else in the call, which is exactly what this case
    # must rule out. Reword the croak and this suite fails on purpose.
    for my $type (@bad) {
        my $label = defined $type ? "'$type'" : 'undef';

        my $ok  = eval { CWF::WorkflowFiles::template_phase_entries($dir, $type); 1 };
        my $err = $@;
        ok(!$ok, "$label is refused by the lister");
        like($err, qr/task type must match/, "$label croaks with the type contract");

        $ok  = eval { CWF::WorkflowFiles::V21::get_workflow_files($type); 1 };
        $err = $@;
        ok(!$ok, "$label is refused through the wrapper");
        like($err, qr/task type must match/, "$label croaks through the wrapper too");
    }
};

# TC-8: `pool` is an [a-z]+ sibling of the type directories holding a complete
# a-j set, so classifying anywhere but inside the lister lets a direct caller
# ask for it and get a plausible ten-entry answer.
#
# STRENGTHENED at Task 265 (C4). The guarantee this subtest exists for —
# "pool is not a task type" — is unchanged and is now served directly: pool
# resolves to NOTHING rather than to the feature set. The old assertion reached
# the right conclusion through the wrong mechanism, since answering with some
# other type's set is exactly the confident wrong answer C4 removed.
subtest 'template_phase_entries() - pool is not a task type' => sub {
    plan tests => 3;

    my $tmp = tempdir(CLEANUP => 1);
    my $dir = create_templates_tree($tmp, 'feature', entries =>
        ['a-task-plan.md.template', 'j-retrospective.md.template']);
    # Give pool/ an entry the feature set does not have, as the real tree does.
    open my $fh, '>', "$dir/pool/h-rollout.md.template"
        or die "cannot create pool/h-rollout.md.template: $!";
    close $fh;

    my (@got, @install, @warnings);
    {
        local $SIG{__WARN__} = sub { push @warnings, $_[0] };
        @got     = CWF::WorkflowFiles::template_phase_entries($dir, 'pool');
        @install = CWF::WorkflowFiles::template_phase_entries($dir, 'install');
    }

    is_deeply(\@got, [], "'pool' derives nothing — not its own contents, and "
                       . "not some other type's set either");
    is_deeply(\@install, [], "'install' likewise");
    is(scalar(grep { /not a supported task type/ } @warnings), 2,
       'each is reported separately — the warned-set is keyed on the ORIGINAL '
     . 'type, so one bad type cannot swallow the next one\'s diagnostic');
};

subtest 'template_phase_entries() - a duplicated phase letter warns but does '
      . 'NOT empty the set' => sub {
    plan tests => 4;

    # THE REGRESSION TEST FOR A GATE BYPASS. Refusing to answer here looks like
    # the safe response and is the opposite: an empty phase set reaches
    # CWF::SubtaskGate::_blocking_phases, where empty means "the child is
    # terminal". Returning () on a collision would therefore let every subtask
    # of the affected type through the gate it exists to hold. The enumerator
    # reports and still answers; the copier is what refuses.
    my $tmp = tempdir(CLEANUP => 1);
    my $dir = create_templates_tree($tmp, 'chore',
        entries => ['a-task-plan.md.template',
                    'd-implementation-plan.md.template',
                    'd-alternate-plan.md.template']);

    my @got;
    my @warnings = warnings_from(
        sub { @got = CWF::WorkflowFiles::template_phase_entries($dir, 'chore') });

    is_deeply(\@got, ['a-task-plan.md', 'd-alternate-plan.md',
                      'd-implementation-plan.md'],
        'the FULL set is returned — not empty, not deduplicated');
    is(scalar(@warnings), 1, 'warns exactly once');
    like($warnings[0], qr/phase letter 'd'/, 'the warning names the letter');
    like($warnings[0], qr/d-alternate-plan\.md\.template/,
        'and the colliding entries');
};

subtest 'template_phase_entries() - the collision warning has its own key' => sub {
    plan tests => 2;

    # Distinct warned-set key: a shared one would let whichever condition fired
    # first silence the other for the same directory. Here the directory is
    # readable and non-empty, so only the collision can speak — but a second
    # call must still be silent, which is what pins the key exists at all.
    my $tmp = tempdir(CLEANUP => 1);
    my $dir = create_templates_tree($tmp, 'hotfix',
        entries => ['a-task-plan.md.template', 'a-second-plan.md.template']);

    my @first = warnings_from(
        sub { CWF::WorkflowFiles::template_phase_entries($dir, 'hotfix') });
    my @again = warnings_from(
        sub { CWF::WorkflowFiles::template_phase_entries($dir, 'hotfix') });

    is(scalar(@first), 1, 'the first call warns');
    is(scalar(@again), 0, 'a repeat call for the same directory is silent');
};

# ---------------------------------------------------------------------------
# phase_set_from_dir - the contract hinge (Task 264)
#
# The condition space is C1-C5 (b-requirements-plan.md). Every case below
# asserts the DISCRIMINATION — determined 0 vs 1 — because the defect this
# contract removes is exactly that an empty answer and an undeterminable one
# were the same value.
# ---------------------------------------------------------------------------

# TC-1 (C1): the type directory does not exist.
subtest 'phase_set_from_dir() - C1 missing directory is undeterminable' => sub {
    plan tests => 3;

    my $tmp = tempdir(CLEANUP => 1);
    my $dir = create_templates_tree($tmp, 'feature',
        entries => ['a-task-plan.md.template']);

    my $set;
    my @warnings = warnings_from(
        sub { $set = CWF::WorkflowFiles::phase_set_from_dir($dir, 'bugfix') });

    is($set->{determined}, 0, 'determined is 0');
    is($set->{files}, undef, 'files is undef, not an empty arrayref');
    is(scalar(@warnings), 1, 'the producer warned once');
};

# TC-2 (C2): the directory exists but cannot be read. C2 shares one opendir
# branch with C1, and a mode-0000 directory is still readable by root — so this
# case SKIPS with a stated reason rather than passing quietly when the
# environment cannot produce the failure it exists to observe.
subtest 'phase_set_from_dir() - C2 unreadable directory is undeterminable' => sub {
    my $tmp = tempdir(CLEANUP => 1);
    my $dir = create_templates_tree($tmp, 'discovery',
        entries => ['a-task-plan.md.template']);

    chmod 0000, "$dir/discovery"
        or plan skip_all => "cannot chmod the type directory: $!";

    if (opendir(my $probe, "$dir/discovery")) {
        closedir $probe;
        chmod 0700, "$dir/discovery";
        plan skip_all =>
            'this process can read a mode-0000 directory (running as root?), '
          . 'so the unreadable branch cannot be reached here';
    }

    plan tests => 2;

    my $set;
    my @warnings = warnings_from(
        sub { $set = CWF::WorkflowFiles::phase_set_from_dir($dir, 'discovery') });

    is($set->{determined}, 0, 'determined is 0');
    is(scalar(@warnings), 1, 'the producer warned once');

    chmod 0700, "$dir/discovery";
};

# TC-3 (C3): the directory is readable and holds nothing that is a phase entry.
subtest 'phase_set_from_dir() - C3 no phase entry is undeterminable' => sub {
    plan tests => 3;

    my $tmp = tempdir(CLEANUP => 1);
    my $dir = create_templates_tree($tmp, 'chore',
        entries => ['README', '.keep', 'notes.md']);

    my $set;
    my @warnings = warnings_from(
        sub { $set = CWF::WorkflowFiles::phase_set_from_dir($dir, 'chore') });

    is($set->{determined}, 0, 'determined is 0');
    is($set->{files}, undef, 'files is undef');
    is(scalar(@warnings), 1, 'the producer warned once');
};

# TC-4 (C4): a well-formed type that is not a supported type. INVERTED at Task
# 265 — this is the one condition in the space that answered confidently and
# wrongly, and the "over-blocks rather than opening the gate" argument the old
# assertion rested on was answering the wrong question. Over-blocking on
# somebody else's phase set is not a safe default; it is a wrong denominator
# that reads as a real measurement everywhere downstream.
subtest 'phase_set_from_dir() - C4 unsupported type is undeterminable' => sub {
    plan tests => 4;

    my $tmp = tempdir(CLEANUP => 1);
    my $dir = create_templates_tree($tmp, 'feature',
        entries => ['a-task-plan.md.template', 'j-retrospective.md.template']);

    my ($set, @warnings);
    {
        local $SIG{__WARN__} = sub { push @warnings, $_[0] };
        $set = CWF::WorkflowFiles::phase_set_from_dir($dir, 'widget');
    }

    is($set->{determined}, 0,     'determined is 0');
    is($set->{files},      undef, 'files is undef, never []');
    ok((grep { /not a supported task type/ } @warnings),
       'C4 gained a diagnostic — it had none, because it used to succeed');

    # The remedy has to name something that WORKS. "Add it to cwf-project.json
    # supported-task-types" is inert: @SUPPORTED_TYPES is a hardcoded literal
    # and the config list is what Validate::Config checks against it, so an
    # operator following that advice still gets determined => 0.
    ok((grep { /SUPPORTED_TYPES/ && /templates/ } @warnings),
       'and the remedy names the symlink set AND the source list, not the config');
};

# TC-5 (C5): the producer croaks on a malformed type. The hinge must RETURN,
# not die — this is the condition that today propagates an uncaught exception
# all the way out of the subtask gate.
subtest 'phase_set_from_dir() - C5 malformed type returns rather than dies' => sub {
    plan tests => 4;

    my $tmp = tempdir(CLEANUP => 1);
    my $dir = create_templates_tree($tmp, 'feature',
        entries => ['a-task-plan.md.template']);

    my ($set, $ok);
    my @warnings = warnings_from(sub {
        $ok = eval { $set = CWF::WorkflowFiles::phase_set_from_dir($dir, 'Bug-Fix'); 1 };
    });

    ok($ok, 'it returned rather than propagating the croak');
    is($set->{determined}, 0, 'determined is 0');
    is($set->{files}, undef, 'files is undef');
    is(scalar(@warnings), 1, 'the caught error was carped');
};

# TC-6: diagnostic hygiene. The claim that $err is safe to emit verbatim is a
# property of the CURRENT croak texts, not of the code — so it is asserted here
# rather than trusted, and a later die interpolating a path or an entry name
# fails this case instead of leaking into model-visible stderr.
subtest 'phase_set_from_dir() - C5 diagnostic carries no filesystem-derived text'
      => sub {
    plan tests => 3;

    my $tmp = tempdir(CLEANUP => 1);
    my $dir = create_templates_tree($tmp, 'feature',
        entries => ['a-task-plan.md.template']);

    my @warnings = warnings_from(sub {
        eval { CWF::WorkflowFiles::phase_set_from_dir($dir, 'Hot_Fix') };
    });

    unlike($warnings[0], qr/Hot_Fix/, 'the offending type does not appear');
    unlike($warnings[0], qr{\Q$dir\E}, 'the templates directory does not appear');
    my $prefixes = () = $warnings[0] =~ /\[CWF\]/g;
    is($prefixes, 1, 'the [CWF] prefix appears exactly once, not twice');
};

# TC-6b: the same invariant under $Carp::Verbose, which is the half that keeping
# the croak texts literal does NOT secure. carp emits Carp's RENDERING of the
# message, and in verbose mode that is longmess — a stack dump carrying each
# frame's arguments, i.e. the templates directory and the offending type.
# PERL5OPT='-CDSLA -MCarp=verbose' sets it process-wide and satisfies
# CWF::Common::check_perl5opt, which only asserts /-C/. Without this case TC-6
# passes while documenting a guarantee that holds only by default.
subtest 'phase_set_from_dir() - C5 diagnostic is clean under $Carp::Verbose'
      => sub {
    plan tests => 2;

    my $tmp = tempdir(CLEANUP => 1);
    my $dir = create_templates_tree($tmp, 'feature',
        entries => ['a-task-plan.md.template']);

    my @warnings = warnings_from(sub {
        local $Carp::Verbose = 1;
        eval { CWF::WorkflowFiles::phase_set_from_dir($dir, 'Verbose_Type') };
    });

    unlike($warnings[0], qr/Verbose_Type/,
        'the offending type does not reach stderr through longmess');
    unlike($warnings[0], qr{\Q$dir\E},
        'nor does the templates directory');
};

# TC-7: the warned-set key. One carp per DISTINCT bad type: not one per call
# (eleven consumers would flood model context), and not one per process (one
# context-free line standing for N different failures).
subtest 'phase_set_from_dir() - C5 warns once per distinct type' => sub {
    plan tests => 2;

    my $tmp = tempdir(CLEANUP => 1);
    my $dir = create_templates_tree($tmp, 'feature',
        entries => ['a-task-plan.md.template']);

    my @repeat = warnings_from(sub {
        eval { CWF::WorkflowFiles::phase_set_from_dir($dir, 'Repeat-Me') } for 1 .. 3;
    });
    my @other = warnings_from(sub {
        eval { CWF::WorkflowFiles::phase_set_from_dir($dir, 'Other-Type') };
    });

    is(scalar(@repeat), 1, 'three calls with one bad type warn once');
    is(scalar(@other), 1, 'a different bad type is not silenced by the first');
};

# TC-9: the invariant. determined => 1 NEVER carries an empty files list —
# a determined-but-empty set is what reads as "terminal" to the subtask gate.
subtest 'phase_set_from_dir() - determined is never empty' => sub {
    my @types = CWF::WorkflowFiles::supported_types();
    plan tests => 2 * @types;

    for my $type (@types) {
        my $set = CWF::WorkflowFiles::V21::phase_set($type);
        is($set->{determined}, 1, "$type is determined against the real tree");
        ok(scalar(@{ $set->{files} }) > 0, "$type carries a non-empty files list");
    }
};

# TC-8: context identity. The defect's own shape — a list-context answer that
# collapses — must not recur one layer up. One scalar can only be one scalar.
subtest 'phase_set_from_dir() - same result in list and scalar context' => sub {
    plan tests => 2;

    my $tmp = tempdir(CLEANUP => 1);
    my $dir = create_templates_tree($tmp, 'feature',
        entries => ['a-task-plan.md.template']);

    my $scalar = CWF::WorkflowFiles::phase_set_from_dir($dir, 'feature');
    my ($list) = CWF::WorkflowFiles::phase_set_from_dir($dir, 'feature');
    is_deeply($list, $scalar, 'determined case is context-identical');

    my $s2;
    my ($l2);
    warnings_from(sub {
        $s2 = CWF::WorkflowFiles::phase_set_from_dir($dir, 'bugfix');
        ($l2) = CWF::WorkflowFiles::phase_set_from_dir($dir, 'bugfix');
    });
    is_deeply($l2, $s2, 'undeterminable case is context-identical');
};

# ---------------------------------------------------------------------------
# Task 286: the pool-linked names (the version vocabulary's per-type half)
# ---------------------------------------------------------------------------

subtest 'TC-4: pool_linked_names_from_dir() keeps only live pool links' => sub {
    my $pl = \&CWF::WorkflowFiles::pool_linked_names_from_dir;
    my $root = tempdir(CLEANUP => 1);
    my $dir  = create_templates_tree($root, 'feature',
        entries       => [ 'a-task-plan.md.template', 'b-requirements-plan.md.template' ],
        regular_files => [ 'c-design-plan.md.template' ]);
    my $type_dir = "$dir/feature";

    # A wrong target (an existing pool file under another name) and a dangling
    # link spelled exactly as classify_entry wants.
    symlink('../pool/a-task-plan.md.template', "$type_dir/d-implementation-plan.md.template")
        or die "symlink: $!";
    symlink('../pool/e-testing-plan.md.template', "$type_dir/e-testing-plan.md.template")
        or die "symlink: $!";

    is_deeply($pl->($dir, 'feature'),
              { determined => 1, files => [ 'a-task-plan.md', 'b-requirements-plan.md' ] },
              'valid links kept; regular file, wrong target and dangling link dropped');

    my $none = create_templates_tree(tempdir(CLEANUP => 1), 'chore',
        regular_files => [ 'a-task-plan.md.template' ]);
    is($pl->($none, 'chore')->{determined}, 0, 'zero pool links -> undetermined, not empty');

    is($pl->($dir, 'pool')->{determined}, 0, 'an unsupported type is never listed');
    is($pl->($dir, 'bugfix')->{determined}, 0, 'a missing type directory -> undetermined');

    require CWF::Validate::Templates;
    {
        no warnings 'redefine';
        local *CWF::Validate::Templates::classify_entry = sub { die "boom\n" };
        is($pl->($dir, 'feature')->{determined}, 0,
           'a classify_entry die -> undetermined, not a dropped name');
    }

    is_deeply(CWF::WorkflowFiles::V21::pool_linked_names('feature'),
              CWF::WorkflowFiles::pool_linked_names_from_dir(
                  "$FindBin::Bin/../.cwf/templates", 'feature'),
              'the V21 wrapper answers as the core over the real directory');
    ok(CWF::WorkflowFiles::V21::pool_linked_names('feature')->{determined},
       'and the real feature directory is determined');
};

done_testing();
