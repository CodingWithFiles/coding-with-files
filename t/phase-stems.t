#!/usr/bin/env perl
#
# phase-stems.t - Task 306 (e-testing-plan.md TC-1 .. TC-4, TC-6 .. TC-8)
#
# The one definition of phase stems and phase groups (CWF::TaskLayout), the
# renamed-flag helper (CWF::Common::resolve_renamed_flag), and the renamed
# helper flags: the new name and the old alias give the same outcome, the old
# name warns, and a refused value is never echoed.
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Basename ();
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(run_cmd);
use CWF::Common ();
use CWF::TaskLayout ();
use CWF::TaskState ();
use CWF::WorkflowFiles ();
require CWF::WorkflowFiles::V21;

CWFTest::Fixtures::tap_utf8();

my $ROOT    = "$FindBin::Bin/..";
my $HELPERS = "$ROOT/.cwf/scripts/command-helpers";
my @TEN = sort qw(task-plan requirements-plan design-plan implementation-plan testing-plan
                  implementation-exec testing-exec rollout maintenance retrospective);

# A feature task (every letter a-j) in a throwaway repository.
sub make_task {
    my (%arg) = @_;
    my $root = tempdir(CLEANUP => 1);
    my $type = $arg{type} // 'feature';
    local $CWFTest::Fixtures::CHAIN_VERSION = '2.2';
    my ($dir) = CWFTest::Fixtures::create_task_chain("$root/implementation-guide",
                                                     ["1-$type-zqxstem", 'Backlog']);
    system('git', 'init', '-q', $root) == 0 or die "git init failed";
    system('git', '-C', $root, 'add', '--', $dir) == 0 or die "git add failed";
    return ($root, $dir);
}

subtest 'TC-1: derived stems, fail closed' => sub {
    my ($stems, $why) = CWF::TaskLayout::known_phase_stems();
    is_deeply($stems, \@TEN, 'the ten v2.1+ stems, as an arrayref');

    no warnings 'redefine';
    my $real = \&CWF::WorkflowFiles::V21::phase_set;
    local *CWF::WorkflowFiles::V21::phase_set = sub {
        return $_[0] eq 'chore' ? { determined => 0 } : $real->(@_);
    };
    my @r = CWF::TaskLayout::known_phase_stems();
    is($r[0], undef, 'an undetermined type set: no list');
    like($r[1], qr/chore/, 'and the reason names the type');
    my ($g, $gwhy) = CWF::TaskLayout::resolve_phase_selector('d*-plan', undef);
    is($g, undef, 'the selector refuses');
    like($gwhy, qr/cannot list the phases/, 'carrying the reason');
    my ($g2) = CWF::TaskLayout::resolve_phase_selector($r[1], undef);
    is($g2, undef, 'the reason text is not accepted as a stem');
};

subtest 'TC-2: pure pairing' => sub {
    my $table = CWF::WorkflowFiles::round_table();
    for my $letter (qw(b c d)) {
        my $type = CWF::WorkflowFiles::plan_type_of_letter($letter);
        is($table->{plan}{$type}, $letter, "$letter pairs with $type both ways");
        is(CWF::TaskLayout::review_token_of("$type-plan"), $type, "$type-plan token");
        is(CWF::TaskLayout::phase_group_of("$type-plan"), 'plan', "$type-plan group");
        is(CWF::TaskState::round_stem_of($letter), "$type-plan", "round_stem_of($letter)");
    }
    for my $stem (qw(implementation-exec testing-exec retrospective)) {
        is(CWF::TaskLayout::review_token_of($stem), $stem, "$stem token");
        is(CWF::TaskLayout::phase_group_of($stem), $stem, "$stem group");
        is(CWF::TaskState::round_stem_of($table->{changeset}{$stem}), $stem, "round_stem_of $stem");
    }
    for my $stem (qw(task-plan testing-plan rollout maintenance nope)) {
        is(CWF::TaskLayout::review_token_of($stem), undef, "$stem: no token");
        is(CWF::TaskLayout::phase_group_of($stem), undef, "$stem: no group");
    }
    is(CWF::WorkflowFiles::plan_type_of_letter('f'), undef, 'f is not a plan letter');

    my %marker_tokens = map { %{ $_->{phases} } } values %CWF::Common::RUN_MARKER;
    my %token_image = map { my $t = CWF::TaskLayout::review_token_of($_); defined $t ? ($t => 1) : () } @TEN;
    is_deeply([sort keys %token_image], [sort keys %marker_tokens],
              "review_token_of's image is %RUN_MARKER's phase tokens");

    my %known = map { $_ => 1 } @TEN;
    my @limit = grep { $_ ne 'review' } CWF::TaskState::_round_limit_stems();
    is(scalar(grep { !$known{$_} } @limit), 0, 'round-limit stems are known stems');
    is(scalar @limit, 6, 'one per round-keeping phase');

    $table->{plan}{design} = 'x';
    is(CWF::WorkflowFiles::round_table()->{plan}{design}, 'c', 'round_table returns a copy');
};

subtest 'TC-3: resolve_phase_selector' => sub {
    my (undef, $dir) = make_task();
    my %ok = (
        'plan' => 'plan', 'implementation-exec' => 'implementation-exec',
        'testing-exec' => 'testing-exec', 'design-plan' => 'plan', 'c' => 'plan',
        'd' => 'plan', 'f' => 'implementation-exec', 'g' => 'testing-exec', 'j' => 'retrospective',
        'implementation-ex*' => 'implementation-exec', 'd*-plan' => 'plan',
        '?esign-plan' => 'plan', 'r*-plan' => 'plan',
    );
    for my $v (sort keys %ok) {
        my ($g, $why) = CWF::TaskLayout::resolve_phase_selector($v, $dir);
        is($g, $ok{$v}, "'$v' -> $ok{$v}") or diag($why);
    }
    for my $v ('*-exec', '*-plan', '*', 'task-plan', 'testing-plan', 'a', 'e', 'h', 'i',
               'nope', '.*', '[a-z]*', '(plan)', 'plan|x', '../x', 'plan/../../x', '') {
        my ($g, $why) = CWF::TaskLayout::resolve_phase_selector($v, $dir);
        is($g, undef, "'$v' refused");
        unlike($why // '', qr/\Q$v\E/, "'$v' not echoed") if length $v > 2;
    }
    my ($g) = CWF::TaskLayout::resolve_phase_selector('d', undef);
    is($g, undef, 'a letter with no task layout is refused');
    my (undef, $chore) = make_task(type => 'chore');
    ($g) = CWF::TaskLayout::resolve_phase_selector('c', $chore);
    is($g, undef, 'a letter the task does not have is refused');
};

subtest 'TC-4: resolve_renamed_flag' => sub {
    my %n = (prog => 'p', new => '--new', old => '--old');
    my $run = sub {
        my (%v) = @_;
        my $err = '';
        local $SIG{__WARN__} = sub { $err .= $_[0] };
        my @r = CWF::Common::resolve_renamed_flag(%n, %v);
        return ($err, @r);
    };
    my ($e, $v, $name) = $run->(new_value => 'x');
    is_deeply([$e, $v, $name], ['', 'x', '--new'], 'new only: value, no warning');
    ($e, $v, $name) = $run->(old_value => 'secret');
    is_deeply([$v, $name], ['secret', '--old'], 'old only: value, old name');
    like($e, qr/--old is renamed --new/, 'one warning naming both flags');
    unlike($e, qr/secret/, 'and not the value');
    ($e, $v) = $run->(new_value => 'x', old_value => 'x');
    is($v, 'x', 'both, same value: accepted');
    ($e, $v, $name) = $run->();
    is_deeply([$v, $name], [undef, undef], 'neither: undef');

    my ($rc, $out, $err) = run_cmd({}, "$HELPERS/security-review-changeset",
                                   '--wf-step=testing-exec', '--phase-stem=implementation-exec');
    is($rc, 1, 'both, different: usage error');
    like($err, qr/--wf-step and --phase-stem were given different values/, 'naming both');
};

subtest 'TC-5 (refusals): security-review-changeset' => sub {
    for my $flag ('--phase-stem', '--wf-step') {
        for my $v ('../x', 'zqxbogus', "implementation-exec\n") {
            my ($rc, $out, $err) = run_cmd({}, "$HELPERS/security-review-changeset", "$flag=$v");
            is($rc, 1, "$flag refuses a bad value");
            unlike($err, qr/zqxbogus|\.\.\/x/, 'not echoed');
        }
    }
    # An accepted value under either name: the same outcome, a warning only on the old.
    my ($root, $dir) = make_task();
    local $ENV{GIT_CEILING_DIRECTORIES} = File::Basename::dirname($root);
    # The producer reads seals, which needs a Baseline Commit (Task 324).
    system('git', '-C', $root, 'config', 'user.name', 't') == 0 or die "git config failed";
    system('git', '-C', $root, 'config', 'user.email', 't@t') == 0 or die "git config failed";
    CWFTest::Fixtures::write_file("$dir/a-task-plan.md", "## Task Reference\n"
        . "- **Template Version**: 2.2\n" . CWFTest::Fixtures::baseline_line($root)
        . "\n## Status\n**Status**: Backlog\n");
    system('git', '-C', $root, 'add', '--', $dir) == 0 or die "git add failed";
    system('git', '-C', $root, '-c', 'user.name=t', '-c', 'user.email=t@t', 'commit', '-q',
           '-m', 'task') == 0 or die "git commit failed";
    system('git', '-C', $root, 'branch', '-q', '-M', 'main') == 0 or die "git branch failed";
    my ($rc_o, $out_o, $err_o) = run_cmd({ chdir => $root }, "$HELPERS/security-review-changeset",
                                         '--wf-step=design-plan', '--task-num=1');
    my ($rc_n, $out_n, $err_n) = run_cmd({ chdir => $root }, "$HELPERS/security-review-changeset",
                                         '--phase-stem=design-plan', '--task-num=1');
    is($rc_n, 0, '--phase-stem=design-plan runs') or diag($err_n);
    is_deeply([$rc_o, $out_o], [$rc_n, $out_n], '--wf-step and --phase-stem agree on rc and stdout');
    like($err_o, qr/--wf-step is renamed --phase-stem/, 'the old name warns');
    unlike($err_n // '', qr/renamed/, 'the new one does not');

    my ($rc, $out) = run_cmd({}, "$HELPERS/security-review-changeset", '--help');
    like($out, qr/--phase-stem=STEM REQUIRED/, '--help names --phase-stem');
    like($out, qr/--wf-step=STEM   Old name/, 'and the old name as an alias');
};

subtest 'TC-6: alignment-resolve, best-practice-resolve' => sub {
    my ($root, $dir) = make_task();
    local $ENV{GIT_CEILING_DIRECTORIES} = File::Basename::dirname($root);
    for my $h (qw(alignment-resolve best-practice-resolve)) {
        my $base = $h eq 'alignment-resolve' ? 'alignment-set' : 'best-practice-context';
        for my $g (qw(plan implementation-exec testing-exec)) {
            my ($rc_o, $out_o, $err_o) = run_cmd({ chdir => $root }, "$HELPERS/$h", '--task-num=1', "--phase=$g");
            my ($rc_n, $out_n, $err_n) = run_cmd({ chdir => $root }, "$HELPERS/$h", '--task-num=1', "--phase-glob=$g");
            is($rc_o, 0, "$h --phase=$g exits 0");
            is($out_o, $out_n, "$h: old and new give the same line");
            like($out_n, qr/\Q$base\E-\Q$g\E\.out\n\z/, "output named by the group");
            like($err_o, qr/--phase is renamed --phase-glob/, 'the old name warns');
            unlike($err_n // '', qr/renamed/, 'the new one does not');
        }
        my ($rc, $out) = run_cmd({ chdir => $root }, "$HELPERS/$h", '--task-num=1', '--phase-stem=design-plan');
        like($out, qr/\Q$base\E-plan\.out\n\z/, "$h --phase-stem=design-plan -> plan");
        ($rc, $out) = run_cmd({ chdir => $root }, "$HELPERS/$h", '--task-num=1', '--phase-glob=d');
        like($out, qr/\Q$base\E-plan\.out\n\z/, "$h --phase-glob=d -> plan");
        for my $bad (['--phase-stem=task-plan'], ['--phase-stem=plan'], ['--phase-glob=../x'],
                     ['--phase=../x'], ['--phase-stem=../x'],
                     ['--phase-stem=design-plan', '--phase-glob=plan']) {
            my ($brc, $bout, $berr) = run_cmd({ chdir => $root }, "$HELPERS/$h", '--task-num=1', @$bad);
            is($brc, 1, "$h @$bad refused");
            unlike($berr, qr/\.\.\/x/, 'not echoed');
        }
    }
};

subtest 'TC-7: security-review-classify' => sub {
    my $C = "$HELPERS/security-review-classify";
    my $d = tempdir(CLEANUP => 1);
    for my $bad (['--phase-stem=requirements'], ['--phase=requirements-plan'],
                 ['--phase-stem', '../x'], ['--phase', '../x'], ['--phase-stem=rollout']) {
        my ($rc, $out, $err) = run_cmd({}, $C, '--dir', $d, @$bad, '--expect', 'security');
        is($rc, 1, "@$bad refused");
        unlike($err, qr/\.\.\/x/, 'not echoed');
        unlike($err, qr/given together/, 'refused as a value, not as unpaired');
    }
    # Each accepted form reaches the run-dating step: the same refusal for all.
    my @res;
    for my $form (['--phase', 'requirements'], ['--phase=requirements'],
                  ['--phase-stem', 'requirements-plan'], ['--phase-stem=requirements-plan']) {
        my ($rc, $out, $err) = run_cmd({}, $C, '--dir', $d, @$form, '--expect', 'security');
        unlike($err, qr/given together|invalid --phase/, "@$form accepted and paired with --dir");
        (my $e = $err) =~ s/^.*renamed.*\n//m;
        push @res, [$rc, $out // '', $e];
    }
    is_deeply($_, $res[0], 'same rc, stdout and stderr as the first form') for @res[1 .. $#res];
    is($res[0][0], 1, 'which is the no-run-epoch refusal (exit 1)');
    like($res[0][2], qr/cannot date the reports against this review run/,
         'refused for the run dating, not the flag');
    my ($rc, $out) = run_cmd({}, $C, '--help');
    like($out, qr/--phase-stem <STEM>/, '--help names --phase-stem');
};

subtest 'TC-8: workflow-manager control' => sub {
    my ($root, $dir) = make_task();
    local $ENV{GIT_CEILING_DIRECTORIES} = File::Basename::dirname($root);
    my $W = "$HELPERS/workflow-manager.d/control";
    for my $f (@{ CWF::WorkflowFiles::V21::get_workflow_files('feature') }) {
        (my $p = $f) =~ s/\.md\z//;
        my ($rc_o, $out_o, $err_o) = run_cmd({ chdir => $root }, $W, "--current-step=$p", '--task-num=1');
        my ($rc_n, $out_n) = run_cmd({ chdir => $root }, $W, "--current-phase=$p", '--task-num=1');
        is_deeply([$rc_o, $out_o], [$rc_n, $out_n], "$p: old and new agree");
        like($err_o, qr/--current-step is renamed --current-phase/, "$p: the old name warns");
    }
    for my $bad ('../../x', 'b-requirements-plan/../../x', 'zqxbogus') {
        my ($rc, $out, $err) = run_cmd({ chdir => $root }, $W, "--current-phase=$bad", '--task-num=1');
        is($rc, 1, "'$bad' refused, exit 1");
        unlike($err, qr/\.\.\/x|zqxbogus/, 'not echoed');
    }
    my (undef, $chore) = make_task(type => 'chore');
    my $croot = File::Basename::dirname(File::Basename::dirname($chore));
    {
        local $ENV{GIT_CEILING_DIRECTORIES} = File::Basename::dirname($croot);
        my ($rc) = run_cmd({ chdir => $croot }, $W, '--current-phase=c-design-plan', '--task-num=1');
        is($rc, 3, 'a valid name the task does not have: exit 3');
    }
    unlink "$dir/e-testing-plan.md";
    my ($rc) = run_cmd({ chdir => $root }, $W, '--current-phase=e-testing-plan', '--task-num=1');
    is($rc, 3, 'a valid name with no file: exit 3');

    # Every value the shipped skills pass is accepted.
    my %allowed = map { (my $n = $_) =~ s/\.md\z//; ($n => 1) } @{ CWF::TaskLayout::phase_names_union() };
    my @vals;
    for my $skill (glob("$ROOT/.claude/skills/cwf-*/SKILL.md")) {
        my $t = CWFTest::Fixtures::must_read_text($skill);
        push @vals, $t =~ /--current-phase=([a-z][a-z-]*)/g;
    }
    ok(scalar @vals >= 10, 'the skills pass --current-phase');
    is(scalar(grep { !$allowed{$_} } @vals), 0, 'and every value is allowed');
};

done_testing();
