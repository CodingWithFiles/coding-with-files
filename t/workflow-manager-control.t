#!/usr/bin/env perl
#
# workflow-manager-control.t - Task 293 FR4 (e-testing-plan.md TC-4.1 .. TC-4.8)
#
# `control` names the next skill from the task's own phase set, so a phase skill
# never suggests a successor its task type does not have.
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use File::Basename ();
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(run_cmd write_file);
use CWF::WorkflowFiles ();

CWFTest::Fixtures::tap_utf8();

require CWF::WorkflowFiles::V21;

my $ROOT    = "$FindBin::Bin/..";
my $CONTROL = "$ROOT/.cwf/scripts/command-helpers/workflow-manager.d/control";
my $SLUG    = 'zqxslugmarker';

sub phase_file {
    my ($status, $version) = @_;
    $version //= '2.1';
    return "# t\n\n## Task Reference\n- **Template Version**: $version\n\n"
         . "## Status\n**Status**: $status\n";
}

# One task of $type holding $files (default: the type's v2.1 set), all Backlog.
sub make_task {
    my (%arg) = @_;
    my $root = tempdir(CLEANUP => 1);
    my $dir  = "$root/implementation-guide/1-$arg{type}-$SLUG";
    make_path($dir);
    my $files = $arg{files} // CWF::WorkflowFiles::V21::get_workflow_files($arg{type});
    write_file("$dir/$_", phase_file('Backlog', $arg{version})) for @$files;
    system('git', 'init', '-q', $root) == 0 or die "git init failed";
    # Tracked, as a real task's files are (the deleted-record check asks).
    system('git', '-C', $root, 'add', '--', $dir) == 0 or die "git add failed";
    return ($root, $dir);
}

sub control {
    my ($root, $step) = @_;
    # The fixture's own repository is found; nothing above it is.
    local $ENV{GIT_CEILING_DIRECTORIES} = File::Basename::dirname($root);
    my ($rc, $out) = run_cmd({ chdir => $root }, $CONTROL, "--current-phase=$step", '--task-num=1');
    return ($rc, split /\n/, $out);
}

sub stem { CWF::WorkflowFiles::phase_stem_of($_[0]) }

subtest 'TC-4.1/4.3: every type, every phase names its own successor' => sub {
    for my $type (qw(feature bugfix chore hotfix discovery)) {
        my $files = CWF::WorkflowFiles::V21::get_workflow_files($type);
        my ($root, $dir) = make_task(type => $type);
        for my $i (0 .. $#$files) {
            (my $step = $files->[$i]) =~ s/\.md\z//;
            write_file("$dir/$files->[$i]", phase_file('Finished'));
            my ($rc, @out) = control($root, $step);
            is($rc, 0, "$type $step: exit 0");
            is($out[0], 'ask-user', "$type $step: action");
            my $want = $i == $#$files
                ? 'Task complete: no further workflow phase'
                : 'Next phase: /cwf-' . stem($files->[$i + 1]);
            is($out[1], $want, "$type $step: $want");
        }
    }
};

subtest 'TC-4.2: spot checks from AC4' => sub {
    my ($root, $dir) = make_task(type => 'bugfix');
    write_file("$dir/g-testing-exec.md", phase_file('Finished'));
    is((control($root, 'g-testing-exec'))[2], 'Next phase: /cwf-retrospective',
       'bugfix after testing-exec goes to the retrospective');

    ($root, $dir) = make_task(type => 'chore');
    write_file("$dir/b-requirements-plan.md", phase_file('Finished'));
    is((control($root, 'b-requirements-plan'))[2],
       'Next phase: /cwf-implementation-plan',
       'chore after requirements skips design');
};

subtest 'TC-4.4: a leftover phase the type lacks' => sub {
    my ($root, $dir) = make_task(type => 'chore');
    write_file("$dir/c-design-plan.md", phase_file('Finished'));
    is((control($root, 'c-design-plan'))[2],
       "Current phase is not a phase of this task's type; cannot name the next phase");
};

# Task 308: a v2.0 task is refused (exit 66) and names no skill.
subtest 'TC-4.5: a v2.0 layout is refused and names no skill' => sub {
    my ($root, $dir) = make_task(type => 'feature', version => '2.0',
                                 files => ['a-plan.md', 'b-requirements.md', 'c-design.md']);
    write_file("$dir/a-plan.md", phase_file('Finished', '2.0'));
    local $ENV{GIT_CEILING_DIRECTORIES} = File::Basename::dirname($root);
    my ($rc, $out, $err) = run_cmd({ chdir => $root }, $CONTROL, '--current-phase=a-plan', '--task-num=1');
    is($rc, 66, 'exit 66');
    like($err, qr/uses the old v2\.0 phase-file names/, 'the refusal');
    unlike($out, qr{/cwf-}, 'no /cwf- name for a v2.0 stem');
};

subtest 'TC-4.6: no caller text is echoed' => sub {
    my ($root, $dir) = make_task(type => 'chore');
    write_file("$dir/c-design-plan.md", phase_file('Finished'));
    write_file("$dir/a-task-plan.md", phase_file('Finished'));
    for my $step (qw(c-design-plan a-task-plan)) {
        my (undef, @out) = control($root, $step);
        my $all = join "\n", @out;
        unlike($all, qr/$SLUG/, "$step: slug absent");
        unlike($all, qr/\Q$step\E/, "$step: --current-phase value absent");
    }
};

subtest 'TC-4.7: a non-Finished step is unchanged' => sub {
    my ($root, $dir) = make_task(type => 'bugfix');
    my ($rc, @out) = control($root, 'a-task-plan');
    is($rc, 0, 'exit 0');
    is($out[0], 'continue', 'continue');
};

subtest 'TC-4.8: phase skills defer to control' => sub {
    my @skills = qw(task-plan requirements-plan design-plan implementation-plan
                    testing-plan implementation-exec testing-exec rollout maintenance);
    for my $s (@skills) {
        my $path = "$ROOT/.claude/skills/cwf-$s/SKILL.md";
        my @lines = split /^/, CWFTest::Fixtures::must_read_text($path);
        my @primary = grep { /\*\*Primary\*\*/ } @lines;
        is(scalar @primary, 1, "cwf-$s: one Primary line");
        unlike($primary[0] // '', qr{/cwf-[a-z]}, "cwf-$s: Primary names no fixed skill");
        like($primary[0] // '', qr/workflow-manager control/, "cwf-$s: Primary defers to control");
        like($_, qr/if this task type has a design phase/, "cwf-$s: design Alt qualified")
            for grep { m{\*\*Alt\*\*.*/cwf-design-plan} } @lines;
    }
};

# --- Task 302.4 (TC-4.23, TC-L7): the d-/g- owner question ------------------

# EVERY combination of owner_question's inputs, each with its row. A
# combination without a row fails, so a new input value needs a decision here.
# D-J: none, round-not-terminal, finding-unresolved by route, or a die;
# third-round: pass, needs the owner, a failed count, or a die.
require CWF::TaskState;
subtest 'TC-L7: control routing, exhaustively' => sub {
    my %dj = (
        none          => [[], undef],
        'not-terminal'=> [['round-not-terminal', {}], undef],
        flag          => [['finding-unresolved', {route => 'flag'}], undef],
        owner         => [['finding-unresolved', {route => 'owner'}], undef],
        fix           => [['finding-unresolved', {route => 'fix'}], undef],
        die           => [[], "resolutions cannot be trusted (digest-unverified)\n"],
    );
    my %third = (
        pass     => sub { () },
        needs    => sub { ('third-round-needs-owner', {rounds => 2}) },
        failed   => sub { ('count-failed', {cause => 'enumeration-failed'}) },
        dies     => sub { die "owner record does not verify\n" },
    );
    my $ASK_FIX = ['ask-user', 'owner-choice: waive or re-review (third-round count failed)'];
    my %row;
    for my $t (keys %third) {
        $row{"none/$t"}         = undef;
        $row{"not-terminal/$t"} = ['ask-user', 'owner-choice: waive or re-review (round-not-terminal)'];
        $row{"flag/$t"}  = ['continue', 'record a flag for each finding (cwf-record-finding-resolution)'];
        $row{"owner/$t"} = ['ask-user', 'owner-choice: waive or re-review (finding-unresolved)'];
        $row{"die/$t"}   = ['ask-user', 'owner-choice: a review record cannot be read: '
                                       . 'resolutions cannot be trusted (digest-unverified)'];
    }
    $row{'fix/pass'}   = ['continue', 'fix round: re-run Step 8'];
    $row{'fix/needs'}  = ['ask-user', 'owner-choice: waive or re-review (third-round-needs-owner)'];
    $row{'fix/failed'} = $ASK_FIX;
    $row{'fix/dies'}   = $ASK_FIX;

    for my $d (sort keys %dj) {
        for my $t (sort keys %third) {
            my $k = "$d/$t";
            ok(exists $row{$k}, "$k has a row") or next;
            my $got = CWF::TaskState::owner_question(@{ $dj{$d} }, $third{$t});
            is_deeply($got, $row{$k}, $k);
            is(scalar(@$got), 2, "$k: exactly two lines") if $got;
            unlike($got->[1], qr/\n/, "$k: line 2 is one line") if $got;
        }
    }
};

# The rows above, from real records: a g- round in task 1.
sub g_round {
    my ($dir, $epoch, @lenses) = @_;
    my $key = ('c' x 12) . "-$epoch";
    my $run = "$dir/changeset-reviews/testing-exec/$key";
    make_path($run);
    my ($octets) = CWF::TaskState::compose_round(
        family => 'changeset', task => '1', letter => 'g', start => 'a' x 40, end => 'b' x 40,
        lenses => \@lenses);
    write_file("$run/round", $octets);
    return ($key, $run, ($octets =~ /^digest ([0-9a-f]{12})$/m)[0]);
}
sub flags_in {
    my ($run, $key, @flags) = @_;
    my ($octets) = CWF::TaskState::compose_resolutions(
        task => '1', letter => 'g', key => $key,
        flags => [map { [security => CWF::TaskState::finding_key($_->[0]), $_->[1]] } @flags]);
    write_file("$run/resolutions", $octets);
}

subtest 'TC-4.23: control answers from the records' => sub {
    my ($root, $dir) = make_task(type => 'chore');
    my $g = "$dir/g-testing-exec.md";
    write_file($g, phase_file('In Progress'));
    my ($k1, $r1) = g_round($dir, 100, [security => 'findings']);
    my @out = control($root, 'g-testing-exec');
    is_deeply([@out[1, 2]], ['continue', 'record a flag for each finding (cwf-record-finding-resolution)'],
              'findings with no flag: record the flags');
    flags_in($r1, $k1, ['f1', 'applied'], ['f2', 'raised']);
    @out = control($root, 'g-testing-exec');
    is_deeply([@out[1, 2]], ['ask-user', 'owner-choice: waive or re-review (finding-unresolved)'],
              'applied + raised: the owner');
    flags_in($r1, $k1, ['f1', 'applied']);
    @out = control($root, 'g-testing-exec');
    is_deeply([@out[1, 2]], ['continue', 'fix round: re-run Step 8'], 'all applied, one round: fix round');

    my ($k2, $r2, $d2) = g_round($dir, 200, [security => 'findings']);
    flags_in($r2, $k2, ['f1', 'applied']);
    @out = control($root, 'g-testing-exec');
    is_deeply([@out[1, 2]], ['ask-user', 'owner-choice: waive or re-review (third-round-needs-owner)'],
              'all applied at two rounds: the owner');

    CWF::TaskState::code_review_disposition_set($g, kind => 'waived', round => $k2, round_digest => $d2,
                                                reason => 'accepted');
    @out = control($root, 'g-testing-exec');
    is($out[1], 'continue', 'the owner waived the round: no owner question, today\'s output');
    like($out[2], qr/\AIf the phase is complete/, '...exactly');

    my ($k3, $r3) = g_round($dir, 300, [security => 'no findings'], [robustness => 'capture-absent']);
    @out = control($root, 'g-testing-exec');
    is_deeply([@out[1, 2]], ['ask-user', 'owner-choice: waive or re-review (round-not-terminal)'],
              'a launched lens not terminal: the owner');

    my ($k4, $r4) = g_round($dir, 400, [security => 'findings']);
    write_file("$r4/resolutions", "tampered\n");
    @out = control($root, 'g-testing-exec');
    is($out[1], 'ask-user', 'a resolutions record that does not verify asks');
    like($out[2], qr/\Aowner-choice: a review record cannot be read: /, '...never "record the flags"');

    g_round($dir, 500, [security => 'no findings']);
    @out = control($root, 'g-testing-exec');
    is($out[1], 'continue', 'a clean latest round asks nothing');
    is(scalar(@out), 3, 'and prints two lines');
};

done_testing;
