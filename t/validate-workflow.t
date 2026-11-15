#!/usr/bin/env perl
#
# validate-workflow.t - Unit tests for CWF::Validate::Workflow
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";

CWFTest::Fixtures::tap_utf8();

BEGIN { use_ok('CWF::Validate::Workflow', qw(validate)) }

# Explicit, not transitive. CWF::Validate::Workflow uses it, so the clamp
# assertions below would pass without this line — until the day the validator
# stops using it and those assertions start testing a package that is not there.
use CWF::TaskLayout ();

sub write_md {
    my ($path, $content) = @_;
    CWFTest::Fixtures::write_file($path, $content);
}

#==============================================================================
# validate()
#==============================================================================

subtest 'validate() - missing implementation-guide returns empty list' => sub {
    plan tests => 1;

    my $tmp = tempdir(CLEANUP => 1);
    my @v = validate($tmp);
    is(scalar @v, 0, 'no implementation-guide → no violations');
};

subtest 'validate() - valid md file returns no violations' => sub {
    plan tests => 1;

    my $tmp = tempdir(CLEANUP => 1);
    my $dir = "$tmp/implementation-guide/1-feature-test";
    make_path($dir);
    write_md("$dir/a-task-plan.md", "# Plan\n\n## Status\n**Status**: Backlog\n");

    my @v = validate($tmp);
    is(scalar @v, 0, 'valid status → no violations');
};

subtest 'validate() - file missing Status section returns violation' => sub {
    plan tests => 2;

    my $tmp = tempdir(CLEANUP => 1);
    my $dir = "$tmp/implementation-guide/2-feature-test";
    make_path($dir);
    write_md("$dir/a-task-plan.md", "# Plan\n\n## Description\nSome text.\n");

    my @v = validate($tmp);
    ok(@v > 0, 'missing Status section → violation');
    like($v[0]{actual}, qr/missing/, 'actual describes missing section');
};

subtest 'validate() - unknown status returns violation' => sub {
    plan tests => 2;

    my $tmp = tempdir(CLEANUP => 1);
    my $dir = "$tmp/implementation-guide/3-feature-test";
    make_path($dir);
    write_md("$dir/a-task-plan.md", "# Plan\n\n## Status\n**Status**: GibberishStatus\n");

    my @v = validate($tmp);
    ok(@v > 0, 'unknown status → violation');
    is($v[0]{actual}, 'GibberishStatus', 'actual shows the bad status value');
};

subtest 'validate() - all known statuses are valid' => sub {
    plan tests => 7;

    for my $status ('Backlog', 'In Progress', 'Testing', 'Finished', 'Blocked', 'Skipped', 'Cancelled') {
        my $tmp = tempdir(CLEANUP => 1);
        my $dir = "$tmp/implementation-guide/10-feature-test";
        make_path($dir);
        write_md("$dir/a-task-plan.md", "# Plan\n\n## Status\n**Status**: $status\n");

        my @v = validate($tmp);
        is(scalar @v, 0, "\"$status\" is a valid status");
    }
};

subtest 'validate() - sidecar artefacts in a task dir are not workflow files' => sub {
    plan tests => 4;

    # Task 251 added preserved plan-review reports alongside the wf files. They are not
    # phases, carry no status, and must not be reported as wf files missing one.
    my $tmp = tempdir(CLEANUP => 1);
    my $dir = "$tmp/implementation-guide/20-feature-test";
    make_path($dir);
    write_md("$dir/a-task-plan.md", "# Plan\n\n## Status\n**Status**: Finished\n");
    write_md("$dir/requirements-review-reports.md", "## Security Review\n\nno status here\n");
    write_md("$dir/design-review-reports.md",       "## Security Review\n\nno status here\n");

    my @v = validate($tmp);
    is(scalar @v, 0, 'sidecar review-reports files produce no violation');

    # The exclusion must be by shape, not by that one filename: any non-phase .md is out.
    write_md("$dir/NOTES.md", "# Scratch notes\n");
    @v = validate($tmp);
    is(scalar @v, 0, 'an arbitrary non-phase .md is not checked either');

    # ...and it must not silence a real workflow file.
    write_md("$dir/b-requirements-plan.md", "# Reqs\n\n## Description\nNo status.\n");
    @v = validate($tmp);
    is(scalar @v, 1, 'a letter-prefixed wf file missing Status is still caught');
    like($v[0]{file}, qr/b-requirements-plan\.md$/, 'the violation names the wf file');
};

subtest 'validate() - bare v1.0 workflow names are still checked' => sub {
    plan tests => 2;

    my $tmp = tempdir(CLEANUP => 1);
    my $dir = "$tmp/implementation-guide/21-feature-test";
    make_path($dir);
    write_md("$dir/plan.md", "# Plan\n\n## Description\nNo status.\n");

    my @v = validate($tmp);
    is(scalar @v, 1, 'v1.0 bare name has no letter prefix but is still a wf file');
    like($v[0]{file}, qr/plan\.md$/, 'the violation names it');
};

#==============================================================================
# The off-set report (Task 265)
#==============================================================================

subtest 'off_set_files() - a phase-shaped file outside the type set is reported' => sub {
    plan tests => 4;

    my $tmp = tempdir(CLEANUP => 1);
    my $dir = "$tmp/implementation-guide/30-chore-leftover";
    make_path($dir);
    # v2.1 marker, so the layout resolves against the v2.1 chore set.
    for my $n (qw(a-task-plan.md f-implementation-exec.md)) {
        write_md("$dir/$n", "# $n\n\n## Status\n**Status**: Backlog\n");
    }
    # chore has no c- phase. Real, readable, expected by nothing.
    write_md("$dir/c-design-plan.md", "# c\n\n## Status\n**Status**: Backlog\n");
    # Not phase-shaped: silent, with no allowlist saying so.
    write_md("$dir/README.md", "# readme\n");
    write_md("$dir/design-notes.md", "# notes\n");

    my @v = validate($tmp);
    my @r = CWF::Validate::Workflow::off_set_files();

    is(scalar @r, 1, 'one directory reported');
    is_deeply($r[0]{names}, ['c-design-plan.md'], 'and it names the off-set file');
    is($r[0]{task}, '30-chore-leftover', 'against the task directory it is in');

    # REPORTED, NEVER BLOCKING. An off-set file is not evidence of damage — a
    # task predating a phase-set change carries them legitimately — so it must
    # not reach the exit code. (c-design-plan.md carries a valid status, so any
    # violation here would be the off-set report leaking into @violations.)
    is(scalar @v, 0, 'and it is NOT a violation');
};

subtest 'off_set_files() - an unprintable name is counted, never echoed' => sub {
    plan tests => 4;

    my $tmp = tempdir(CLEANUP => 1);
    my $dir = "$tmp/implementation-guide/31-chore-hostile";
    make_path($dir);
    for my $n (qw(a-task-plan.md f-implementation-exec.md)) {
        write_md("$dir/$n", "# $n\n\n## Status\n**Status**: Backlog\n");
    }

    # A phase-shaped name carrying a control byte. It matches the phase-name
    # convention through the [a-z-] class, so it IS classified off-set — and
    # then must not be rendered. An escaped rendering would still put
    # attacker-chosen structure in front of whoever reads the report.
    my $nasty = "c-design\x01plan.md";
    my $made = eval { write_md("$dir/$nasty", "# x\n"); 1 };
    plan skip_all => 'filesystem rejects control bytes in names' unless $made;

    validate($tmp);
    my @r = CWF::Validate::Workflow::off_set_files();

    # The name does not match /\A[a-j]-[a-z-]+\.md\z/ (the \x01), so it is not
    # phase-shaped at all and is silent. That is the correct disposition and the
    # assertion says so rather than pretending the clamp was exercised.
    my $all = join ' ', map { (@{ $_->{names} }, $_->{task}) } @r;
    unlike($all, qr/\x01/, 'no control byte reaches the report');

    # NON-VACUITY, and it is what makes this subtest survive a widening of the
    # off-set regex. Today NFR4's "no unclamped name is echoed" is discharged by
    # the phase-name convention, not by the clamp — so the assertion above would
    # pass even if clamp_name were deleted. This pins the reason: the hostile
    # name is silent because it is not phase-shaped. The day the convention
    # widens, this assertion fails and points at the clamp becoming load-bearing.
    ok(!(grep { $_ eq $nasty } map { @{ $_->{names} } } @r),
       'the hostile name is silent because it is not phase-shaped — '
     . 'if this ever fails, the clamp below has become the only defence');

    # The clamp itself, exercised directly, since the filesystem route above
    # cannot reach it: a name can only be off-set if it is phase-shaped, and
    # phase-shaped names cannot carry control bytes. The clamp is therefore
    # defence in depth, and is asserted as such rather than assumed.
    is(CWF::TaskLayout::clamp_name("c-design\x01plan.md"), undef,
       'the clamp refuses a control byte outright');
    is(CWF::TaskLayout::clamp_name("c-design-plan.md"), 'c-design-plan.md',
       'and passes a good name unchanged');
};

#==============================================================================
# off_set_scan() and the row's path - Task 287, e- TC-17
#==============================================================================

use CWFTest::Fixtures qw(mode_guard permissions_enforced);

sub v21_task {
    my ($dir, @extra) = @_;
    make_path($dir);
    write_md("$dir/$_", "# $_\n\n## Status\n**Status**: Backlog\n")
        for qw(a-task-plan.md f-implementation-exec.md), @extra;
}

subtest 'off_set_scan() - listed, dirs, unchecked; the row path' => sub {
    local $SIG{__WARN__} = sub {};                 # compare carps on the undetermined dir
    my $tmp = tempdir(CLEANUP => 1);
    my $ig = "$tmp/implementation-guide";
    v21_task("$ig/40-chore-plain", 'c-design-plan.md');
    v21_task("$ig/41-chore-a b", 'c-design-plan.md');
    v21_task("$ig/42-nosuchtype-x");

    validate($tmp);
    my $s = CWF::Validate::Workflow::off_set_scan();
    is($s->{listed}, 1, 'listed');
    is_deeply([ sort keys %{ $s->{dirs} } ], [ '40-chore-plain', '41-chore-a b', '42-nosuchtype-x' ],
              'dirs: every task directory listed');
    is_deeply($s->{unchecked}, { '42-nosuchtype-x' => 1 }, 'an undetermined compare is unchecked');

    my %row = map { ($_->{path} // 'UNDEF') => $_ } CWF::Validate::Workflow::off_set_files();
    is($row{'40-chore-plain'}{task}, '40-chore-plain', 'a printable directory: path is its name');
    is($row{UNDEF}{task}, '(unprintable task directory)', 'a withheld directory: path is undef');

    $s->{dirs}{injected} = 1;
    ok(!CWF::Validate::Workflow::off_set_scan()->{dirs}{injected}, 'the accessor returns a copy');

  SKIP: {
        skip 'directory modes are not enforced here', 1 unless permissions_enforced("$ig/40-chore-plain");
        my $guard = mode_guard("$ig/40-chore-plain");
        chmod 0000, "$ig/40-chore-plain";
        validate($tmp);
        ok(CWF::Validate::Workflow::off_set_scan()->{unchecked}{'40-chore-plain'},
           'a directory that cannot be listed is unchecked');
    }

    my $empty = tempdir(CLEANUP => 1);
    validate($empty);
    is_deeply(CWF::Validate::Workflow::off_set_scan(), { listed => 0, dirs => {}, unchecked => {} },
              'reset between runs; no task tree: not listed');

  SKIP: {
        skip 'directory modes are not enforced here', 1 unless permissions_enforced($ig);
        my $guard = mode_guard($ig);
        chmod 0000, $ig;
        validate($tmp);
        is(CWF::Validate::Workflow::off_set_scan()->{listed}, 0, 'an unlistable task tree: listed is 0');
    }
};

#==============================================================================
# unrecorded_count() - Task 285, e- TC-30a
#==============================================================================

use CWFTest::Fixtures qw(add_phase_set_record);
require CWF::WorkflowFiles::V21;

# A task every phase of which is present, with a Template Version header and no
# Phase Set line: exactly what the migration would record.
sub unrecorded_task {
    my ($ig, $num, $type) = @_;
    my $dir = "$ig/$num-$type-t$num";
    make_path($dir);
    for my $f (@{ CWF::WorkflowFiles::V21::get_workflow_files($type) }) {
        write_md("$dir/$f", "# x\n**Task**: $num ($type)\n\n## Task Reference\n"
                          . "- **Template Version**: 2.1\n\n## Status\n**Status**: Finished\n");
    }
    return $dir;
}

sub count_for {
    my ($tmp) = @_;
    local $SIG{__WARN__} = sub {};
    validate($tmp);
    return CWF::Validate::Workflow::unrecorded_count();
}

subtest 'unrecorded_count() - counts what the migration would record' => sub {
    my $tmp = tempdir(CLEANUP => 1);
    my $ig  = "$tmp/implementation-guide";
    unrecorded_task($ig, 1, 'bugfix');
    unrecorded_task($ig, 2, 'chore');
    my $r = unrecorded_task($ig, 3, 'bugfix');
    add_phase_set_record($r, '2.1', @{ CWF::WorkflowFiles::V21::get_workflow_files('bugfix') });
    is(count_for($tmp), 2, '2 unrecorded + 1 recorded -> 2 (none has an off-set file)');

    add_phase_set_record("$ig/1-bugfix-t1", '2.1',
                         @{ CWF::WorkflowFiles::V21::get_workflow_files('bugfix') });
    add_phase_set_record("$ig/2-chore-t2", '2.1',
                         @{ CWF::WorkflowFiles::V21::get_workflow_files('chore') });
    is(count_for($tmp), 0, 'all recorded -> 0');
};

subtest 'unrecorded_count() - symlinks are never counted' => sub {
    my $tmp = tempdir(CLEANUP => 1);
    my $ig  = "$tmp/implementation-guide";
    my $d = unrecorded_task($ig, 1, 'bugfix');
    rename "$d/a-task-plan.md", "$tmp/plan.md" or die $!;
    symlink("$tmp/plan.md", "$d/a-task-plan.md") or die $!;
    is(count_for($tmp), 0, 'a symlinked plan file -> 0');

    # A task reached through a symlinked directory is a broken tree (Task 289.2).
    my $tmp2 = tempdir(CLEANUP => 1);
    my $real = unrecorded_task("$tmp2/elsewhere", 1, 'bugfix');
    make_path("$tmp2/implementation-guide");
    symlink($real, "$tmp2/implementation-guide/1-bugfix-t1") or die $!;
    local $CWF::TaskPath::TRAP_BROKEN_TREE = 1;
    eval { count_for($tmp2) };
    isa_ok($@, 'CWF::TaskPath::BrokenTree', 'a task reached through a symlinked directory');
};

# Task 289.4 (exec review): the walk starts at the resolved root, but the
# off-set and record checks are still given the root as configured, so a
# symlinked implementation-guide/ is judged as the migration judges it.
subtest 'unrecorded_count() - under a symlinked root, as the migration sees it' => sub {
    my $tmp  = tempdir(CLEANUP => 1);
    my $real = "$tmp/real-ig";
    unrecorded_task($real, 1, 'bugfix');
    symlink($real, "$tmp/implementation-guide") or die $!;
    is(count_for($tmp), 0, 'a task under a symlinked root is skipped (task-dir-symlink), not counted');
};

subtest 'unrecorded_count() - bad directories do not stop validate' => sub {
    my $tmp = tempdir(CLEANUP => 1);
    my $ig  = "$tmp/implementation-guide";
    unrecorded_task($ig, 1, 'bugfix');
    # Not task-shaped, so not a task and not a breach (a task-shaped bad name is
    # a broken tree since Task 289.2).
    make_path("$ig/not-a-task");
    write_md("$ig/not-a-task/a-task-plan.md", "# x\n");
    my $u = unrecorded_task($ig, 2, 'bugfix');
  SKIP: {
        skip 'modes do not bind root', 1 if $> == 0;
        chmod 0000, "$u/a-task-plan.md";
        is(count_for($tmp), 1, 'an unparseable name and an unreadable plan file: validate returns');
        is(CWF::Validate::Workflow::malformed_type_headers(), 0,
           'an unreadable plan file is not reported as a bad type header');
        chmod 0600, "$u/a-task-plan.md";
    }
};

# Task 286: the record's second half, the recorded-type header.
sub set_plan_header {
    my ($dir, $header) = @_;
    my $plan = "$dir/a-task-plan.md";
    my $text = CWFTest::Fixtures::must_read_text($plan);
    my $new = defined $header ? "$header\n" : '';
    $text =~ s/^\*\*Task\*\*:.*\n/$new/m or die "no header in $plan";
    write_md($plan, $text);
}

subtest 'TC-H4/H7: a missing header is counted once; an unusable one has its own line' => sub {
    my $tmp = tempdir(CLEANUP => 1);
    my $ig  = "$tmp/implementation-guide";
    my @set = @{ CWF::WorkflowFiles::V21::get_workflow_files('bugfix') };
    my $a = unrecorded_task($ig, 1, 'bugfix');
    add_phase_set_record($a, '2.1', @set);
    set_plan_header($a, undef);
    is(count_for($tmp), 1, 'a recorded phase set with no header -> counted');
    is(CWF::Validate::Workflow::malformed_type_headers(), 0, 'and not as unusable');

    my $b = unrecorded_task($ig, 2, 'bugfix');
    set_plan_header($b, undef);
    is(count_for($tmp), 2, 'no phase set and no header -> counted ONCE, not twice');

    my $c = unrecorded_task($ig, 3, 'bugfix');
    add_phase_set_record($c, '2.1', @set);
    set_plan_header($c, '**Task**: 4 (bugfix)');
    is(count_for($tmp), 2, 'a wrong-number header is not counted as unrecorded');
    is(CWF::Validate::Workflow::malformed_type_headers(), 1, 'but is reported as unusable');
    is_deeply([ sort(CWF::Validate::Workflow::unrecorded_tasks()) ], [ '1-bugfix-t1', '2-bugfix-t2' ],
              'unrecorded_tasks names what the count counts');
    is_deeply([ CWF::Validate::Workflow::malformed_type_header_tasks() ], [ '3-bugfix-t3' ],
              'malformed_type_header_tasks likewise');
};

subtest 'Task 307: unmigrated_tasks, pool_read, undetected_format_tasks' => sub {
    local $SIG{__WARN__} = sub {};
    my $tmp = tempdir(CLEANUP => 1);
    my $ig  = "$tmp/implementation-guide";
    unrecorded_task($ig, 1, 'bugfix');
    my $mixed = unrecorded_task($ig, 2, 'bugfix');
    write_md("$mixed/e-testing-plan.md", "# x\n\n## Task Reference\n- **Template Version**: 2.2\n\n"
                                       . "## Status\n**Status**: Finished\n");
    validate($tmp);
    ok(CWF::Validate::Workflow::pool_read(), 'the pool version was read');
    is(CWF::Validate::Workflow::unmigrated_count(), scalar(CWF::Validate::Workflow::unmigrated_tasks()),
       'the count is the list size');
    is_deeply([ CWF::Validate::Workflow::unmigrated_tasks() ], [ '1-bugfix-t1' ], 'a v2.1 tree is listed');
    is_deeply([ CWF::Validate::Workflow::undetected_format_tasks() ], [ '2-bugfix-t2' ],
              'a tree whose format is refused is undetected, not unmigrated');
    validate(tempdir(CLEANUP => 1));
    is_deeply([ CWF::Validate::Workflow::unmigrated_tasks(), CWF::Validate::Workflow::undetected_format_tasks() ],
              [], 'reset between runs');
};

subtest 'Task 308: unsupported_tasks' => sub {
    local $SIG{__WARN__} = sub {};
    my $tmp = tempdir(CLEANUP => 1);
    my $ig  = "$tmp/implementation-guide";
    my $v20 = \&CWFTest::Fixtures::create_v20_task;
    unrecorded_task($ig, 1, 'bugfix');
    $v20->("$ig/3-feature-old");
    my $parent = unrecorded_task($ig, 4, 'bugfix');
    $v20->("$parent/4.1-feature-oldsub");
    my $mixedsub = "$parent/4.2-bugfix-mixed";
    make_path($mixedsub);
    write_md("$mixedsub/a-task-plan.md", "# x\n\n## Task Reference\n- **Template Version**: 2.1\n\n## Status\n**Status**: Backlog\n");
    write_md("$mixedsub/f-implementation-exec.md", "# x\n\n## Task Reference\n- **Template Version**: 2.2\n\n## Status\n**Status**: Backlog\n");
    make_path("$parent/4.3-bugfix-empty");
    write_md("$parent/4.4-bugfix-notes/notes.md", "# notes\n");
    validate($tmp);
    is_deeply([ sort(CWF::Validate::Workflow::unsupported_tasks()) ],
              [ '3-feature-old', '4-bugfix-t4/4.1-feature-oldsub' ], 'top-level and nested v2.0 tasks');
    my @undetected = CWF::Validate::Workflow::undetected_format_tasks();
    ok((grep { $_ eq '4-bugfix-t4/4.2-bugfix-mixed' } @undetected),
       'a subtask format refusal is undetected');
    ok(!(grep { m{/4\.[34]-} } @undetected),
       'an empty or notes-only subtask directory is not undetected');
    {
        no warnings 'redefine';
        local *CWF::WorkflowFiles::pool_version = sub { die "no pool\n" };
        validate($tmp);
    }
    ok(!CWF::Validate::Workflow::pool_read(), 'the pool read failed');
    is(scalar(CWF::Validate::Workflow::unsupported_tasks()), 2, 'and the count is not zeroed');
};

#==============================================================================
# Subtask recursion, unreadable directories, clamped labels - Task 288
#==============================================================================

my $NO_STATUS = "# x\n\n## Description\nNo status.\n";
my $OK_STATUS = "# x\n\n## Status\n**Status**: Backlog\n";

# Make each directory (relative to $ig) and put a file in it.
sub tree {
    my ($ig, %files) = @_;
    for my $rel (sort keys %files) {
        my ($dir) = $rel =~ m{\A(.*)/[^/]+\z};
        make_path("$ig/$dir");
        write_md("$ig/$rel", $files{$rel});
    }
}

sub run_validate {
    my ($tmp) = @_;
    local $SIG{__WARN__} = sub {};                 # compare carps on undetermined dirs
    return validate($tmp);
}

sub readable_labels { map { $_->{file} } grep { $_->{field} eq '**Readable**' } @_ }

subtest 'TC-V1: subtask and sub-subtask Status are checked' => sub {
    plan tests => 3;
    my $tmp = tempdir(CLEANUP => 1);
    my $ig  = "$tmp/implementation-guide";
    tree($ig, '1-feature-a/a-task-plan.md' => $OK_STATUS,
              '1-feature-a/1.1-bugfix-b/b-requirements-plan.md' => $NO_STATUS,
              '1-feature-a/1.1-bugfix-b/1.1.1-chore-c/c-design-plan.md' => $NO_STATUS);
    my @v = run_validate($tmp);
    is(scalar @v, 2, 'one violation per missing Status');
    is($v[0]{file}, '1-feature-a/1.1-bugfix-b/b-requirements-plan.md', 'the subtask file is named');
    is($v[1]{file}, '1-feature-a/1.1-bugfix-b/1.1.1-chore-c/c-design-plan.md',
       'the sub-subtask file is named');
};

subtest 'TC-V2: sidecars and plan-reviews/ are not checked' => sub {
    plan tests => 1;
    my $tmp = tempdir(CLEANUP => 1);
    my $ig  = "$tmp/implementation-guide";
    tree($ig, '1-feature-a/a-task-plan.md' => $OK_STATUS,
              '1-feature-a/1.1-bugfix-b/a-task-plan.md' => $OK_STATUS,
              '1-feature-a/1.1-bugfix-b/notes.md' => $NO_STATUS,
              '1-feature-a/1.1-bugfix-b/plan-reviews/design/x/security.md' => $NO_STATUS,
              '1-feature-a/1.1-bugfix-b/plan-reviews/4177-123/a-task-plan.md' => $NO_STATUS);
    is(scalar(run_validate($tmp)), 0, 'no violation');
};

subtest 'TC-V3: unparseable subtask and its child are both checked' => sub {
    plan tests => 2;
    my $tmp = tempdir(CLEANUP => 1);
    my $ig  = "$tmp/implementation-guide";
    tree($ig, '1-x/9x-junk/a-task-plan.md' => $NO_STATUS,
              '1-x/9x-junk/9x.1-y/a-task-plan.md' => $NO_STATUS);
    my @v = run_validate($tmp);
    is(scalar @v, 2, 'both reported');
    is_deeply([map { $_->{file} } @v],
              ['1-x/9x-junk/a-task-plan.md', '1-x/9x-junk/9x.1-y/a-task-plan.md'], 'by task-path');
};

subtest 'TC-V4: unreadable directories are WORKFLOW **Readable** violations' => sub {
    my $tmp = tempdir(CLEANUP => 1);
    my $ig  = "$tmp/implementation-guide";
    tree($ig, '1-feature-x/a-task-plan.md'                 => $OK_STATUS,
              '1-feature-x/1.1-bugfix-locked/a.md'         => $OK_STATUS,
              '1-feature-x/1.2-bugfix-nosearch/a.md'       => $OK_STATUS,
              '1-feature-x/1.3-bugfix-a b/a.md'            => $OK_STATUS,
              '1-feature-x/1.4-bugfix-fine/a-task-plan.md' => $NO_STATUS,
              '8x-junk/8x.1-bugfix-locked/a.md'            => $OK_STATUS);
    plan skip_all => 'chmod 0000 is not enforced here'
        unless permissions_enforced("$ig/1-feature-x/1.1-bugfix-locked");
    plan tests => 6;
    my @g = map { mode_guard("$ig/$_") } '1-feature-x/1.1-bugfix-locked', '1-feature-x/1.2-bugfix-nosearch',
                                         '1-feature-x/1.3-bugfix-a b', '8x-junk/8x.1-bugfix-locked';
    chmod 0000, "$ig/1-feature-x/1.1-bugfix-locked", "$ig/1-feature-x/1.3-bugfix-a b",
                "$ig/8x-junk/8x.1-bugfix-locked" or die "chmod: $!";
    chmod 0400, "$ig/1-feature-x/1.2-bugfix-nosearch" or die "chmod: $!";

    my @v = run_validate($tmp);
    is_deeply([readable_labels(@v)],
              ['1-feature-x/1.1-bugfix-locked/', '1-feature-x/1.2-bugfix-nosearch/',
               '(unprintable task path) [1/1.3]/', '8x-junk/8x.1-bugfix-locked/'],
              'unreadable, unsearchable, unprintable and under-unparseable subtasks all reported');
    my ($r) = grep { $_->{field} eq '**Readable**' } @v;
    is($r->{category}, 'WORKFLOW', 'category');
    like($r->{fix}, qr/\ACannot read task directory 1-feature-x\/1\.1-bugfix-locked — its subtree was NOT validated\./,
         'Consistency wording');
    ok((grep { $_->{file} eq '1-feature-x/1.4-bugfix-fine/a-task-plan.md' } @v),
       'the readable sibling is still checked');

    # Top-level pair: an unreadable parseable directory, an unsearchable unparseable one.
    my $t2 = tempdir(CLEANUP => 1);
    my $ig2 = "$t2/implementation-guide";
    tree($ig2, '5-feature-locked/a-task-plan.md' => $OK_STATUS,
               '9x-junk/a-task-plan.md'          => $OK_STATUS,
               '9x-junk/9x.1-y/a-task-plan.md'   => $NO_STATUS);
    my @g2 = map { mode_guard("$ig2/$_") } qw(5-feature-locked 9x-junk);
    chmod 0000, "$ig2/5-feature-locked" or die "chmod: $!";
    chmod 0400, "$ig2/9x-junk" or die "chmod: $!";
    @v = run_validate($t2);
    is_deeply([readable_labels(@v)], ['5-feature-locked/', '9x-junk/'],
              'both top-level directories are reported');
    is_deeply(CWF::Validate::Workflow::off_set_scan(),
              { listed => 1, dirs => { '5-feature-locked' => 1, '9x-junk' => 1 },
                unchecked => { '5-feature-locked' => 1, '9x-junk' => 1 } },
              'off_set_scan() is unchanged from the pre-fix module');
};

subtest 'TC-V5: symlinks keep the walk inside the tree (guard)' => sub {
    my $tmp = tempdir(CLEANUP => 1);
    my $ig  = "$tmp/implementation-guide";
    my $out = tempdir(CLEANUP => 1);
    tree($out, 'sub/a-task-plan.md' => $NO_STATUS, 'top/1.1-bugfix-real/a-task-plan.md' => $NO_STATUS,
               'loose/a-task-plan.md' => $NO_STATUS);
    tree($ig, '1-feature-a/a-task-plan.md' => $OK_STATUS,
              '1-feature-a/1.2-bugfix-real/a-task-plan.md' => $OK_STATUS);
    # Links not named like a task are ignored; one named like a task is a broken
    # tree (Task 289.2).
    plan skip_all => 'symlink unsupported'
        unless eval { symlink("$out/sub", "$ig/1-feature-a/linkdir") };
    symlink("$out/top", "$ig/linked") or die "symlink: $!";
    symlink("$out/loose/a-task-plan.md", "$ig/1-feature-a/1.2-bugfix-real/b-requirements-plan.md")
        or die "symlink: $!";
    plan tests => 2;
    is(scalar(run_validate($tmp)), 0,
       'no symlinked directory, anything below one, or symlinked phase file is read');
    symlink("$out/top", "$ig/2-feature-linked") or die "symlink: $!";
    local $CWF::TaskPath::TRAP_BROKEN_TREE = 1;
    eval { run_validate($tmp) };
    isa_ok($@, 'CWF::TaskPath::BrokenTree', 'a symlink named like a task');
};

subtest 'TC-V6: the top-level reports stay top-level' => sub {
    plan tests => 4;
    my $tmp = tempdir(CLEANUP => 1);
    my $ig  = "$tmp/implementation-guide";
    my $top = unrecorded_task($ig, 1, 'feature');
    add_phase_set_record($top, '2.1', @{ CWF::WorkflowFiles::V21::get_workflow_files('feature') });
    my $sub = "$top/1.1-chore-sub";
    make_path($sub);
    for my $f (@{ CWF::WorkflowFiles::V21::get_workflow_files('chore') }, 'c-design-plan.md') {
        write_md("$sub/$f", "# x\n**Task**: 1.1 (chore)\n\n## Task Reference\n"
                          . "- **Template Version**: 2.1\n\n## Status\n**Status**: Finished\n");
    }
    run_validate($tmp);
    is_deeply([CWF::Validate::Workflow::off_set_files()], [], 'no subtask off-set file');
    is_deeply([sort keys %{ CWF::Validate::Workflow::off_set_scan()->{dirs} }],
              ['1-feature-t1'], 'off_set_scan dirs: top level only');
    is(CWF::Validate::Workflow::unrecorded_count(), 0, 'the unrecorded subtask is not counted');
    is(CWF::Validate::Workflow::malformed_type_headers(), 0, 'no subtask header counted');
};

subtest 'TC-V7: a top-level phase file is checked exactly once (guard)' => sub {
    plan tests => 1;
    my $tmp = tempdir(CLEANUP => 1);
    tree("$tmp/implementation-guide", '1-feature-a/a-task-plan.md' => $NO_STATUS);
    is(scalar(run_validate($tmp)), 1, 'one violation, not one per pass');
};

subtest 'TC-V8: the task root' => sub {
    my $root_v = sub {
        my @v = grep { $_->{field} eq '**Readable**' } run_validate($_[0]);
        return @v == 1 && $v[0]{file} eq 'implementation-guide/' && $v[0]{category} eq 'WORKFLOW';
    };

    my $t_file = tempdir(CLEANUP => 1);
    write_md("$t_file/implementation-guide", "not a directory\n");
    ok($root_v->($t_file), 'a regular file at the root is a root violation');

  SKIP: {
        my $t = tempdir(CLEANUP => 1);
        skip 'symlink unsupported', 2 unless eval { symlink("$t/nowhere", "$t/implementation-guide") };
        ok($root_v->($t), 'a dangling root link is a root violation');

        my $t2   = tempdir(CLEANUP => 1);
        my $real = tempdir(CLEANUP => 1);
        tree($real, '1-feature-a/a-task-plan.md' => $OK_STATUS,
                    '1-feature-a/1.1-bugfix-b/b-requirements-plan.md' => $NO_STATUS);
        symlink($real, "$t2/implementation-guide") or die "symlink: $!";
        my @v = run_validate($t2);
        is_deeply([map { $_->{file} } @v], ['1-feature-a/1.1-bugfix-b/b-requirements-plan.md'],
                  'a symlinked valid root: no root violation, and its subtasks are checked');
    }
  SKIP: {
        my $t  = tempdir(CLEANUP => 1);
        my $ig = "$t/implementation-guide";
        tree($ig, '1-feature-a/a-task-plan.md' => $OK_STATUS);
        skip 'chmod 0000 is not enforced here', 2 unless permissions_enforced($ig);
        my $g = mode_guard($ig);
        chmod 0000, $ig or die "chmod: $!";
        ok($root_v->($t), 'an unreadable root is a root violation');
        chmod 0400, $ig or die "chmod: $!";
        ok($root_v->($t), 'an unsearchable (non-empty) root is a root violation');
    }
    done_testing();
};

subtest 'TC-V9: an unsafe top-level name never reaches a violation' => sub {
    my $tmp = tempdir(CLEANUP => 1);
    my $ig  = "$tmp/implementation-guide";
    my @names = ("1-x\e[31m", "2-y\x{202E}z");
    plan skip_all => 'filesystem rejects these names'
        unless eval { tree($ig, map { ("$_/a-task-plan.md" => $NO_STATUS) } @names); 1 };
    plan tests => 3;
    my @v = run_validate($tmp);
    is(scalar @v, 2, 'both reported');
    ok(!(grep { my $x = $_; grep { /\e|\x{202E}/ } @$x{qw(file actual fix)} } @v),
       'no ESC or U+202E in file, actual or fix');
    ok(!(grep { $_->{file} ne '(unprintable task path)/a-task-plan.md' } @v),
       'each label is the placeholder plus the file name');
};

subtest 'TC-V10: an unsafe subtask segment keeps its task numbers' => sub {
    my $tmp = tempdir(CLEANUP => 1);
    my $ig  = "$tmp/implementation-guide";
    plan skip_all => 'filesystem rejects these names'
        unless eval { tree($ig, '1-feature-ok/a-task-plan.md' => $OK_STATUS,
                                "1-feature-ok/1.1-bugfix-a\e/a-task-plan.md" => $NO_STATUS,
                                "1-feature-ok/1.2-bugfix-b\e/a-task-plan.md" => $NO_STATUS); 1 };
    plan tests => 2;
    my @v = run_validate($tmp);
    is_deeply([map { $_->{file} } @v],
              ['(unprintable task path) [1/1.1]/a-task-plan.md',
               '(unprintable task path) [1/1.2]/a-task-plan.md'], 'distinct labels with numbers');
    ok(!(grep { my $x = $_; grep { /\e/ } @$x{qw(file actual fix)} } @v), 'no ESC in any field');
};

subtest 'TC-V10a: a phase file name ending in a newline is withheld' => sub {
    my $tmp = tempdir(CLEANUP => 1);
    plan skip_all => 'filesystem rejects this name'
        unless eval { tree("$tmp/implementation-guide", '1-feature-a/a-task-plan.md' => $OK_STATUS,
                           "1-feature-a/1.1-bugfix-b/a-task-plan.md\n" => $NO_STATUS); 1 };
    plan tests => 2;
    my @v = run_validate($tmp);
    is_deeply([map { $_->{file} } @v], ['1-feature-a/1.1-bugfix-b/(unprintable file name)'],
              'the file part is withheld');
    ok(!(grep { my $x = $_; grep { /\n/ } @$x{qw(file actual fix)} } @v), 'no newline in any field');
};

subtest 'TC-V11: an unsafe Status value is withheld' => sub {
    my @values = ("In\e[2JProgress", "Fin\x{202E}ished",
                  'This is a sixty character long printable sentence for tests.');
    plan tests => 2 * @values;
    for my $s (@values) {
        my $tmp = tempdir(CLEANUP => 1);
        tree("$tmp/implementation-guide", '1-x/a-task-plan.md' => "# x\n\n## Status\n**Status**: $s\n");
        my @v = run_validate($tmp);
        is($v[0]{actual}, '(withheld)', 'actual is withheld');
        ok(index($v[0]{fix}, $s) < 0 && $v[0]{fix} !~ /\e|\x{202E}/,
           'fix carries none of the raw text');
    }
};

subtest 'TC-V12: an ordinary invalid value, named by task-path' => sub {
    plan tests => 3;
    my $tmp = tempdir(CLEANUP => 1);
    tree("$tmp/implementation-guide", '1-x/a-task-plan.md' => "# x\n\n## Status\n**Status**: Done\n");
    my @v = run_validate($tmp);
    is($v[0]{file}, '1-x/a-task-plan.md', 'file is relative to implementation-guide/');
    is($v[0]{actual}, 'Done', 'a safe value is shown');
    is($v[0]{fix}, 'Change **Status**: Done to a valid value in 1-x/a-task-plan.md', 'fix uses the label');
};

# Task 289.4 (TC numbers: its e-testing-plan.md).
subtest 'TC-5/5b (AC2): a symlinked phase file is not read, at any depth' => sub {
    my $tmp = tempdir(CLEANUP => 1);
    my $out = tempdir(CLEANUP => 1);
    my $ig  = "$tmp/implementation-guide";
    tree($out, 'bogus.md' => "# x\n\n## Status\n**Status**: Bogus\n");
    tree($ig, '1-feature-a/b-requirements-plan.md' => $OK_STATUS,
              '1-feature-a/1.1-bugfix-b/b-requirements-plan.md' => $OK_STATUS);
    plan skip_all => 'symlink unsupported'
        unless eval { symlink("$out/bogus.md", "$ig/1-feature-a/a-task-plan.md") };
    symlink("$out/bogus.md", "$ig/1-feature-a/1.1-bugfix-b/a-task-plan.md") or die "symlink: $!";
    plan tests => 1;
    is_deeply([map { $_->{file} } run_validate($tmp)], [], 'no violation for either link');
};

subtest 'TC-8 (S2): the root and the scan report (guard)' => sub {
    my $root_only = sub {
        my @v = run_validate($_[0]);
        return @v == 1 && $v[0]{file} eq 'implementation-guide/' && $v[0]{field} eq '**Readable**';
    };
  SKIP: {
        my $t   = tempdir(CLEANUP => 1);
        my $out = tempdir(CLEANUP => 1);
        write_md("$out/f", "x\n");
        skip 'symlink unsupported', 1 unless eval { symlink("$out/f", "$t/implementation-guide") };
        ok($root_only->($t), 'a root linked to a file: the one root violation');
    }
  SKIP: {
        my $t  = tempdir(CLEANUP => 1);
        my $ig = "$t/implementation-guide";
        tree($ig, '1-feature-a/a-task-plan.md' => $OK_STATUS, '2-feature-b/a-task-plan.md' => $OK_STATUS);
        skip 'chmod 0000 is not enforced here', 4 unless permissions_enforced($ig);
        for my $mode (0000, 0400) {
            my $g = mode_guard($ig);
            chmod $mode, $ig or die "chmod: $!";
            ok($root_only->($t), sprintf('a %04o root: the one root violation', $mode));
            is(CWF::Validate::Workflow::off_set_scan()->{listed}, 0, sprintf('a %04o root: listed 0', $mode));
        }
    }
    done_testing();
};

done_testing();
