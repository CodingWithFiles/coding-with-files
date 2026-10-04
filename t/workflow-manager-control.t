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
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(run_cmd write_file);
use CWF::WorkflowFiles ();

require CWF::WorkflowFiles::V21;

my $ROOT    = "$FindBin::Bin/..";
my $CONTROL = "$ROOT/.cwf/scripts/command-helpers/workflow-manager.d/control";
my $SLUG    = 'zqxslugmarker';

sub phase_file {
    my ($status) = @_;
    return "# t\n\n## Task Reference\n- **Template Version**: 2.1\n\n"
         . "## Status\n**Status**: $status\n";
}

# One task of $type holding $files (default: the type's v2.1 set), all Backlog.
sub make_task {
    my (%arg) = @_;
    my $root = tempdir(CLEANUP => 1);
    my $dir  = "$root/implementation-guide/1-$arg{type}-$SLUG";
    make_path($dir);
    my $files = $arg{files} // CWF::WorkflowFiles::V21::get_workflow_files($arg{type});
    write_file("$dir/$_", phase_file('Backlog')) for @$files;
    system('git', 'init', '-q', $root) == 0 or die "git init failed";
    return ($root, $dir);
}

sub control {
    my ($root, $step) = @_;
    local $ENV{GIT_CEILING_DIRECTORIES} = $root;
    my ($rc, $out) = run_cmd({ cwd => $root }, $CONTROL, "--current-step=$step", '--task-num=1');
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
                : 'Next workflow step: /cwf-' . stem($files->[$i + 1]);
            is($out[1], $want, "$type $step: $want");
        }
    }
};

subtest 'TC-4.2: spot checks from AC4' => sub {
    my ($root, $dir) = make_task(type => 'bugfix');
    write_file("$dir/g-testing-exec.md", phase_file('Finished'));
    is((control($root, 'g-testing-exec'))[2], 'Next workflow step: /cwf-retrospective',
       'bugfix after testing-exec goes to the retrospective');

    ($root, $dir) = make_task(type => 'chore');
    write_file("$dir/b-requirements-plan.md", phase_file('Finished'));
    is((control($root, 'b-requirements-plan'))[2],
       'Next workflow step: /cwf-implementation-plan',
       'chore after requirements skips design');
};

subtest 'TC-4.4: a leftover phase the type lacks' => sub {
    my ($root, $dir) = make_task(type => 'chore');
    write_file("$dir/c-design-plan.md", phase_file('Finished'));
    is((control($root, 'c-design-plan'))[2],
       "Current step is not a phase of this task's type; cannot name the next step");
};

subtest 'TC-4.5: a v2.0 layout names no skill' => sub {
    my ($root, $dir) = make_task(type => 'feature',
                                 files => ['a-plan.md', 'b-requirements.md', 'c-design.md']);
    write_file("$dir/a-plan.md", phase_file('Finished'));
    my (undef, @out) = control($root, 'a-plan');
    is($out[1], 'Phase set could not be determined; cannot name the next step');
    unlike(join("\n", @out), qr{/cwf-}, 'no /cwf- name for a v2.0 stem');
};

subtest 'TC-4.6: no caller text is echoed' => sub {
    my ($root, $dir) = make_task(type => 'chore');
    write_file("$dir/c-design-plan.md", phase_file('Finished'));
    write_file("$dir/a-task-plan.md", phase_file('Finished'));
    for my $step (qw(c-design-plan a-task-plan)) {
        my (undef, @out) = control($root, $step);
        my $all = join "\n", @out;
        unlike($all, qr/$SLUG/, "$step: slug absent");
        unlike($all, qr/\Q$step\E/, "$step: --current-step value absent");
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
        open my $fh, '<:encoding(UTF-8)', $path or die "cannot read $path: $!";
        my @lines = <$fh>;
        close $fh;
        my @primary = grep { /\*\*Primary\*\*/ } @lines;
        is(scalar @primary, 1, "cwf-$s: one Primary line");
        unlike($primary[0] // '', qr{/cwf-[a-z]}, "cwf-$s: Primary names no fixed skill");
        like($primary[0] // '', qr/workflow-manager control/, "cwf-$s: Primary defers to control");
        like($_, qr/if this task type has a design phase/, "cwf-$s: design Alt qualified")
            for grep { m{\*\*Alt\*\*.*/cwf-design-plan} } @lines;
    }
};

done_testing;
