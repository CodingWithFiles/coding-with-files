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
use CWFTest::Fixtures qw(run_cmd write_file baseline_line);
use CWF::WorkflowFiles ();
use CWF::Seal ();
use CWF::TaskLayout ();

CWFTest::Fixtures::tap_utf8();

require CWF::WorkflowFiles::V21;

my $ROOT    = "$FindBin::Bin/..";
my $CONTROL = "$ROOT/.cwf/scripts/command-helpers/workflow-manager.d/control";
my $SLUG    = 'zqxslugmarker';

# The latest make_task's Baseline Commit line; every phase file carries it, so
# a rewritten a-task-plan.md keeps it.
my $BASELINE = '';

sub phase_file {
    my ($status, $version) = @_;
    $version //= '2.2';    # seals review v2.2 tasks only (Task 324)
    return "# t\n\n## Task Reference\n- **Template Version**: $version\n$BASELINE\n"
         . "## Status\n**Status**: $status\n";
}

# One task of $type holding $files (default: the type's v2.1 set), all Backlog.
sub make_task {
    my (%arg) = @_;
    my $root = tempdir(CLEANUP => 1);
    my $dir  = "$root/implementation-guide/1-$arg{type}-$SLUG";
    make_path($dir);
    system('git', 'init', '-q', $root) == 0 or die "git init failed";
    system('git', '-C', $root, 'config', 'user.email', 't@example.com') == 0 or die "git config failed";
    system('git', '-C', $root, 'config', 'user.name', 'T') == 0 or die "git config failed";
    $BASELINE = baseline_line($root);
    my $files = $arg{files} // CWF::WorkflowFiles::V21::get_workflow_files($arg{type});
    write_file("$dir/$_", phase_file('Backlog', $arg{version})) for @$files;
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

# Close $file's phase as cwf-checkpoint-commit would leave it: the task committed,
# a reviewed phase's own seal (a waiver), then its checkpoint commit (Task 327).
sub close_phase {
    my ($root, $dir, $file) = @_;
    my $git = sub { system('git', '-C', $root, @_) == 0 or die "git @_ failed" };
    $git->('add', '-A', '--', $dir);
    $git->('commit', '-qm', 'work') if system('git', '-C', $root, 'diff', '--cached', '--quiet') != 0;
    my ($letter) = $file =~ /\A([a-j])-/;
    CWFTest::Fixtures::waive_seed($root, $dir, $letter) if CWF::Seal::chain_of($letter);
    $git->('commit', '-q', '--allow-empty', '-m', CWF::TaskLayout::checkpoint_subject('1', stem($file)));
}

subtest 'Task 327 D4: a Finished phase is committed before control names its successor' => sub {
    my ($root, $dir) = make_task(type => 'bugfix');
    write_file("$dir/f-implementation-exec.md", phase_file('Finished'));
    my ($rc, @out) = control($root, 'f-implementation-exec');
    is_deeply(\@out, ['continue', 'The phase is Finished but not yet committed: commit the phase (cwf-checkpoint-commit)'],
              'uncommitted: commit the phase');
    system('git', '-C', $root, 'add', '-A') == 0 or die;
    system('git', '-C', $root, 'commit', '-qm', 'task') == 0 or die;
    system('git', '-C', $root, 'commit', '-q', '--allow-empty', '-m', 'Task 1: Complete implementation exec phase') == 0 or die;
    like((control($root, 'f-implementation-exec'))[2],
         qr/\A\Q$out[1]\E \(its last checkpoint commit does not close it: work changed .*\)\z/,
         'a subject over unreviewed work: still commit the phase, and why');
    close_phase($root, $dir, 'f-implementation-exec.md');
    is_deeply([(control($root, 'f-implementation-exec'))[1, 2]], ['continue', 'Next phase: /cwf-testing-exec'],
              'closed: continue to the next phase');
    # Nothing to review in g-, so no seal of its own (Task 333).
    write_file("$dir/g-testing-exec.md", phase_file('Finished'));
    system('git', '-C', $root, 'commit', '-qam', 'Task 1: Complete testing exec phase') == 0 or die;
    is_deeply([(control($root, 'g-testing-exec'))[1, 2]], ['continue', 'Next phase: /cwf-retrospective'],
              'an empty range: closed by its checkpoint alone');
};

subtest 'Task 327: a closed-phase check that cannot run stops, never continues' => sub {
    my ($root, $dir) = make_task(type => 'bugfix');
    write_file("$dir/f-implementation-exec.md", phase_file('Finished'));
    close_phase($root, $dir, 'f-implementation-exec.md');
    # Signing required where seals refuse to read it: the seal level dies.
    my $xdg = tempdir(CLEANUP => 1);
    write_file("$xdg/git/config", "[cwf]\n\treviewSigning = required\n");
    local $ENV{XDG_CONFIG_HOME} = $xdg;
    my ($rc, @out) = control($root, 'f-implementation-exec');
    is($out[0], 'ask-user', 'control asks the owner');
    like($out[1] // '', qr/closed-phase check could not run: .*XDG_CONFIG_HOME/, '...naming the cause');
    local $ENV{GIT_CEILING_DIRECTORIES} = File::Basename::dirname($root);
    my ($crc, undef, $err) = run_cmd({ chdir => $root }, "$ROOT/.cwf/scripts/command-helpers/cwf-checkpoint-commit",
                                     '1', 'f', 'why', '--co-developed-by=Test Model test-model');
    is($crc, 4, 'cwf-checkpoint-commit: exit 4');
    like($err, qr/the closed-phase check could not run/, '...naming why');
};

subtest 'TC-4.1/4.3: every type, every phase names its own successor' => sub {
    for my $type (qw(feature bugfix chore hotfix discovery)) {
        my $files = CWF::WorkflowFiles::V21::get_workflow_files($type);
        my ($root, $dir) = make_task(type => $type);
        for my $i (0 .. $#$files) {
            (my $step = $files->[$i]) =~ s/\.md\z//;
            write_file("$dir/$files->[$i]", phase_file('Finished'));
            close_phase($root, $dir, $files->[$i]);
            my ($rc, @out) = control($root, $step);
            is($rc, 0, "$type $step: exit 0");
            is($out[0], $i == $#$files ? 'ask-user' : 'continue', "$type $step: action");
            my $want = $i == $#$files
                ? 'Task complete: no further workflow phase'
                : 'Next phase: /cwf-' . stem($files->[$i + 1]);
            is($out[1], $want, "$type $step: $want");
        }
    }
};

subtest 'Task 326 TC-13: a start or format refusal asks the owner with its route' => sub {
    my ($root, $dir) = make_task(type => 'bugfix');
    write_file("$dir/b-requirements-plan.md", phase_file('Finished'));
    system('git', '-C', $root, 'add', '-A') == 0 or die;
    system('git', '-C', $root, 'commit', '-qm', 'task') == 0 or die;
    system('git', '-C', $root, 'branch', '-q', '-D', 'chore/900-fixture-checkpoints') == 0 or die;
    my ($rc, @out) = control($root, 'b-requirements-plan');
    is($out[0], 'ask-user', 'start: asks the owner');
    like($out[1], qr/start cannot be confirmed: .*no local checkpoints branch.*; route: ! \.cwf\/scripts\/command-helpers\/cwf-seal waive \S+ start --start=[0-9a-f]{40} --end=[0-9a-f]{40}$/,
         '...naming the cause and the whole route');

    opendir my $dh, $dir or die;
    write_file("$dir/$_", phase_file('Finished', '2.1')) for grep { /\A[a-j]-.*\.md\z/ } readdir $dh;
    # Every phase, not only those keeping rounds at 2.1 (d, g).
    for my $p (qw(b-requirements-plan d-implementation-plan)) {
        ($rc, @out) = control($root, $p);
        is($out[0], 'ask-user', "format at $p: asks the owner");
        like($out[1], qr/restore the 2\.2 headers/, '...with its route');
    }
};

subtest 'TC-4.2: spot checks from AC4' => sub {
    my ($root, $dir) = make_task(type => 'bugfix');
    write_file("$dir/g-testing-exec.md", phase_file('Finished'));
    close_phase($root, $dir, 'g-testing-exec.md');
    is((control($root, 'g-testing-exec'))[2], 'Next phase: /cwf-retrospective',
       'bugfix after testing-exec goes to the retrospective');

    ($root, $dir) = make_task(type => 'chore');
    write_file("$dir/b-requirements-plan.md", phase_file('Finished'));
    close_phase($root, $dir, 'b-requirements-plan.md');
    is((control($root, 'b-requirements-plan'))[2],
       'Next phase: /cwf-implementation-plan',
       'chore after requirements skips design');
};

subtest 'TC-4.4: a leftover phase the type lacks' => sub {
    my ($root, $dir) = make_task(type => 'chore');
    write_file("$dir/c-design-plan.md", phase_file('Finished'));
    close_phase($root, $dir, 'c-design-plan.md');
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
        like($primary[0] // '', qr/workflow-manager control.*`Next phase: ….*`Next subtask: …/,
             "cwf-$s: Primary defers to control, for a phase and for a subtask");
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
    my $ASK_FIX = ['ask-user', 'owner-choice: the owner waives the range (third-round count failed)'];
    my %row;
    for my $t (keys %third) {
        $row{"none/$t"}         = undef;
        $row{"not-terminal/$t"} = ['ask-user', 'owner-choice: the owner waives the range (round-not-terminal)'];
        $row{"flag/$t"}  = ['continue', 'record a flag for each finding (cwf-record-finding-resolution)'];
        $row{"owner/$t"} = ['ask-user', 'owner-choice: the owner waives the range (finding-unresolved)'];
        $row{"die/$t"}   = ['ask-user', 'owner-choice: a review record cannot be read: '
                                       . 'resolutions cannot be trusted (digest-unverified)'];
    }
    $row{'fix/pass'}   = ['continue', 'apply the fixes, then re-run Step 8 (fix round)'];
    $row{'fix/needs'}  = ['ask-user', 'owner-choice: the owner waives the range (third-round-needs-owner)'];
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

done_testing;
