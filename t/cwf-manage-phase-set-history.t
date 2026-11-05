#!/usr/bin/env perl
#
# cwf-manage-phase-set-history.t - `cwf-manage validate [--verbose]` and
# `approve-phase-set` end to end (Task 286, e- TC-27 to TC-33).
#
# The t/cwf-manage-fix-security.t fixture pattern: .cwf/ copied into a temp git
# repository, cwf-manage run there as a subprocess. Its own runner keeps stdout
# and stderr apart (run_cmd), because several cases assert which stream a line
# is on. Stub modules are written only into the fixture's copy. No case runs the
# CLI against this repository's own tree.
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path remove_tree);
use Cwd qw(getcwd);
use JSON::PP ();
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(isolate_git commit_all run_cmd write_file read_file repo_root
                         provision_manifest_paths mode_guard permissions_enforced
                         must_read_json tap_utf8);
use CWF::WorkflowFiles::V21 ();
tap_utf8();

my $REPO = repo_root();

# Perl for a child that loads cwf-manage (main() does not run under do) and
# exits with a testable body's status, the body writing to STDOUT. @ARGV is the
# script, the body's name, then its arguments.
my $BODY = 'my ($cm, $sub, @args) = @ARGV; my $r = do $cm; '
         . 'die "cannot load $cm: " . ($@ || $!) . "\n" if $@ || !defined $r; '
         . 'CWF::IO::init_script(); exit main->can($sub)->(@args, \*STDOUT);';

local %ENV = %ENV;
isolate_git(tempdir(CLEANUP => 1));

sub set_of { @{ CWF::WorkflowFiles::V21::get_workflow_files($_[0]) } }
my @BUG  = set_of('bugfix');
my @FEAT = set_of('feature');
my @NO_C = grep { $_ ne 'c-design-plan.md' } @BUG;
my @BUG_H = ((grep { $_ ne 'j-retrospective.md' } @BUG), 'h-rollout.md', 'j-retrospective.md');

# A fixture repository: .cwf/ and the project config, committed; then no tasks.
# commit => 0 leaves it with no commits at all.
sub fixture {
    my (%o) = @_;
    my $tmp = tempdir(CLEANUP => 1);
    system('cp', '-rp', "$REPO/.cwf", "$tmp/.cwf") == 0 or die 'cp .cwf';
    provision_manifest_paths($tmp);
    make_path("$tmp/implementation-guide");
    system('cp', '-p', "$REPO/implementation-guide/cwf-project.json",
           "$tmp/implementation-guide/cwf-project.json") == 0 or die 'cp config';
    # The shipped-default cutover, set explicitly: these low-numbered tasks would
    # otherwise draw validate's "gate is OFF" note (Task 293) above the blocks
    # phase_set_violations splits on.
    {
        my $p = "$tmp/implementation-guide/cwf-project.json";
        my $c = must_read_json($p);
        require CWF::TaskState;
        $c->{workflow}{closure}{'preserve-cutover-task'} = CWF::TaskState::REVIEW_PRESERVE_CUTOVER();
        write_file($p, JSON::PP->new->canonical->pretty->encode($c));
    }
    system('git', '-C', $tmp, 'init', '-q') == 0 or die 'git init';
    system('git', '-C', $tmp, 'config', 'user.email', 't@example.com') == 0 or die;
    system('git', '-C', $tmp, 'config', 'user.name', 'T') == 0 or die;
    commit_all($tmp, 'fixture base') unless defined $o{commit} && !$o{commit};
    return $tmp;
}

sub task {
    my ($repo, $path, %o) = @_;
    my ($leaf) = (split m{/}, $path)[-1];
    my ($num, $type) = $leaf =~ /\A([0-9.]+)-([a-z]+)-/ or die "bad task path $path";
    my $header = exists $o{header} ? $o{header} : "**Task**: $num ($type)";
    my $dir = "$repo/implementation-guide/$path";
    my @record = @{ $o{record} // \@BUG };
    for my $f (exists $o{record} && !defined $o{record} ? ('a-task-plan.md') : @record) {
        next if $f ne 'a-task-plan.md' && -e "$dir/$f";
        my $text = "# Task $num\n" . (defined $header ? "$header\n" : '') . "\n## Task Reference\n"
                 . "- **Tracker ID**: internal-$num\n- **Template Version**: 2.1\n"
                 . ($f eq 'a-task-plan.md' && !(exists $o{record} && !defined $o{record})
                    ? '- **Phase Set**: ' . join(', ', @record) . "\n" : '')
                 . "\n## Status\n**Status**: In Progress\n";
        write_file("$dir/$f", $text);
    }
    return $dir;
}

sub manage {
    my ($repo, @args) = @_;
    my $cm = "$repo/.cwf/scripts/cwf-manage";
    chmod((stat $cm)[2] & 07777 | 0100, $cm) unless -x $cm;
    return run_cmd({ chdir => $repo }, $cm, @args);
}

sub phase_set_violations {
    my ($out) = @_;
    # validate's reported lines (`[CWF] validate: …`) are not violation blocks,
    # and one may sit directly above the first.
    $out =~ s/^\[CWF\] validate: [^\n]*\n//mg;
    my @blocks = split /\n\n/, $out;
    return grep { /\A\[WORKFLOW\] / && /Field:\s+\*\*Phase Set\*\*/ } @blocks;
}

# --- validate -------------------------------------------------------------

my $repo = fixture();
task($repo, '1-bugfix-agree');
commit_all($repo, 'an agreeing task');
my ($E0, $OUT0, $ERR0) = manage($repo, 'validate');
diag "fixture baseline validate exit $E0" if $E0;

subtest 'TC-28: narrowed and type-changed are violations; widened is not' => sub {
    is(scalar phase_set_violations($OUT0), 0, 'baseline: no phase-set violation');

    task($repo, '2-bugfix-widen', record => \@BUG_H);
    commit_all($repo, 'widened');
    my ($x, $out) = manage($repo, 'validate');
    is($x, $E0, 'widened: the exit status is unchanged');
    is(scalar phase_set_violations($out), 0, 'widened: no violation');

    task($repo, '3-bugfix-narrow', record => \@NO_C);
    commit_all($repo, 'narrowed');
    ($x, $out) = manage($repo, 'validate');
    is($x, 1, 'narrowed: exit 1');
    my ($v) = phase_set_violations($out);
    like($v, qr/\A\[WORKFLOW\] 3-bugfix-narrow\n/, 'names the task');
    like($v, qr/approve-phase-set 3-bugfix-narrow/, 'the fix names the owner\'s approval');
    like($v, qr/Restore the record/, 'and restoring the record');
    remove_tree("$repo/implementation-guide/3-bugfix-narrow");
    commit_all($repo, 'drop narrowed');

    task($repo, '4-bugfix-retyped');
    commit_all($repo, 'task 4');
    task($repo, '4-bugfix-retyped', header => '**Task**: 4 (feature)', record => \@FEAT);
    commit_all($repo, 'retyped');
    ($x, $out) = manage($repo, 'validate');
    is($x, 1, 'type-changed: exit 1');
    like(join('', phase_set_violations($out)), qr/Actual:\s+feature\n\s+Expected: bugfix/,
         'type-changed: the types are shown');
    remove_tree("$repo/implementation-guide/4-bugfix-retyped");
    commit_all($repo, 'drop retyped');
};

subtest 'TC-29: --verbose adds lines, never changes the exit status' => sub {
    task($repo, '5-bugfix-unrecorded', record => undef);   # a Task-285 line
    task($repo, '6-bugfix-fresh');                         # never committed
    my ($x1, $out1) = manage($repo, 'validate');
    my ($x2, $out2) = manage($repo, 'validate', '--verbose');
    is($x2, $x1, 'the same exit status either way');
    my $widened = qr/task 2-bugfix-widen records phase\(s\) its type did not have .* h-rollout\.md/;
    unlike($out1, $widened, 'the widened line is absent by default');
    like($out2, $widened, 'and present with --verbose');
    unlike($out1, qr/phase-set history: \d+ agrees/, 'the counts line is absent by default');
    # 5-bugfix-unrecorded has no phase set, so it is type-checked but not classed.
    like($out2, qr/phase-set history: 1 agrees, 0 approved, 1 differs, 1 unverifiable, 0 failed/,
         'and present with --verbose');
    my $i285 = index($out1, 'have no recorded phase set');
    my $inew = index($out1, 'cannot be checked against history (not-committed): 6');
    ok($i285 >= 0 && $inew > $i285, 'the new lines come after the Task-285 lines');
    remove_tree("$repo/implementation-guide/$_") for qw(5-bugfix-unrecorded 6-bugfix-fresh);
};

subtest 'TC-28: no-commits is reported, not a violation' => sub {
    my $empty = fixture(commit => 0);
    task($empty, '1-bugfix-x');
    my ($x, $out) = manage($empty, 'validate');
    like($out, qr/phase-set history not checked \(no-commits\) \(reported, not a violation\)/,
         'the reported line');
    is(scalar phase_set_violations($out), 0, 'no phase-set violation');
};

subtest 'TC-31: a subtask\'s full task-path appears in its violation' => sub {
    task($repo, '7-feature-parent', record => \@FEAT);
    task($repo, '7-feature-parent/7.1-bugfix-child', record => \@NO_C);
    commit_all($repo, 'subtask');
    my ($x, $out) = manage($repo, 'validate');
    like(join('', phase_set_violations($out)), qr/\A\[WORKFLOW\] 7-feature-parent\/7\.1-bugfix-child\n/,
         'the whole task-path');
    remove_tree("$repo/implementation-guide/7-feature-parent");
    commit_all($repo, 'drop subtask');
};

subtest 'TC-32: an unknown validate argument' => sub {
    my ($x, $out, $err) = manage($repo, 'validate', '--verbsoe');
    is($x, 1, 'exit 1');
    like($err, qr/\A\[CWF\] ERROR: validate: unknown argument '--verbsoe'/, 'through die_msg');
};

subtest 'TC-30: a failing history module cannot cost the security report' => sub {
    my $f = fixture();
    task($f, '1-bugfix-x');
    task($f, '2-bugfix-y');
    task($f, '3-bugfix-z');
    commit_all($f, 'tasks');
    my $mod = "$f/.cwf/lib/CWF/PhaseSetHistory.pm";
    chmod 0600, $mod;
    write_file($mod, "package CWF::PhaseSetHistory;\nuse strict;\n"
                   . "sub check { die \"stub boom\\nsecond\\n\" }\nsub violations { () }\n1;\n");
    my ($x, $out, $err) = manage($f, 'validate');
    is($x, 1, 'internal-error: exit 1');
    like($out, qr/\[WORKFLOW\] implementation-guide\/\n\s+Field:\s+\*\*Phase Set\*\*\n\s+Actual:\s+internal-error: stub boom$/m,
         'an internal-error violation carrying the first line of the detail');
    unlike($out, qr/second/, 'and only its first line');
    like($out, qr/\[SECURITY\] \S*PhaseSetHistory\.pm/, 'the security report still prints');

    write_file($mod, "package CWF::PhaseSetHistory;\nuse strict;\n"
                   . "sub check { return { repo_wide => [], approvals => {}, counts => {},\n"
                   . "  tasks => [ { task => '1-bugfix-x', num => 1, class => 'unverifiable',\n"
                   . "               token => 'no-templates', history_only => [], record_only => [] } ] } }\n"
                   . "sub violations { die \"malformed result\\n\" }\n1;\n");
    ($x, $out, $err) = manage($f, 'validate');
    is($x, 1, 'a violations die: exit 1');
    like($out, qr/Actual:\s+internal-error/, 'as internal-error');
    unlike($out, qr/cannot be checked against history/, 'and no reported line is printed');
};

subtest 'TC-S1 (Task 288): an unsearchable task root is a violation, and validate completes' => sub {
    my $f = fixture();
    task($f, '1-bugfix-x');
    commit_all($f, 'tasks');
    my $ig = "$f/implementation-guide";
    plan skip_all => 'chmod 0000 is not enforced here' unless permissions_enforced($ig);
    # A tampered hashed file, so there is another validator's output to lose.
    my $mod = "$f/.cwf/lib/CWF/PhaseSetHistory.pm";
    chmod 0600, $mod or die "chmod $mod: $!";
    write_file($mod, read_file($mod) . "# tampered\n");

    my $guard = mode_guard($ig);
    chmod 0400, $ig or die "chmod: $!";          # listable, not searchable
    my ($x, $out) = manage($f, 'validate');
    undef $guard;
    is($x, 1, 'exit 1');
    like($out, qr/\[WORKFLOW\] implementation-guide\/\n\s+Field:\s+\*\*Readable\*\*/,
         'a WORKFLOW line names implementation-guide');
    like($out, qr/\[SECURITY\] \S*PhaseSetHistory\.pm/, 'the security report still prints');
    done_testing();
};

# --- approve-phase-set ----------------------------------------------------

subtest 'TC-33: approve-phase-set refuses without a terminal' => sub {
    my $f = fixture();
    task($f, '1-bugfix-n', record => \@NO_C);
    commit_all($f, 'narrowed');
    my ($x, $out, $err) = manage($f, 'approve-phase-set', '1-bugfix-n');
    is($x, 1, 'exit 1');
    like($err, qr/must be run by a person, in a terminal/, 'the terminal message');
    ok(!-e "$f/implementation-guide/phase-set-approvals.json", 'nothing written');
    ($x) = manage($f, 'approve-phase-set');
    is($x, 2, 'no task-path: a usage error');
};

subtest 'TC-27: _approve_phase_set' => sub {
    my $f = fixture();
    task($f, '1-bugfix-ok');
    task($f, '2-bugfix-n', record => \@NO_C);
    task($f, '3-bugfix-t');
    task($f, '4-feature-p', record => \@FEAT);
    task($f, '4-feature-p/4.1-bugfix-c', record => \@NO_C);
    commit_all($f, 'tasks');
    task($f, '3-bugfix-t', header => '**Task**: 3 (feature)', record => \@FEAT);
    commit_all($f, 'retype');
    my $store = "$f/implementation-guide/phase-set-approvals.json";

    my $cm = "$REPO/.cwf/scripts/cwf-manage";
    my $cwd = getcwd();
    chdir $f or die $!;
    # In a child: the command itself refuses to run without a terminal.
    my $run = sub {
        my ($task) = @_;
        return run_cmd({ chdir => $f }, $^X, "-I$REPO/.cwf/lib", '-e', $BODY,
                       $cm, '_approve_phase_set', $f, $task);
    };

    my ($x, $out, $err) = $run->('1-bugfix-ok');
    is($x, 1, 'not differs: refused');
    like($err, qr/does not differ from history/, 'with the reason');
    ($x, $out, $err) = $run->('9-bugfix-none');
    is($x, 1, 'an unresolvable task: refused');
    unlike($err, qr/9-bugfix-none/, 'and the argument is not echoed');

    ($x, $out) = $run->('2-bugfix-n');
    is($x, 0, 'differs: written');
    like($out, qr/^History only:  c-design-plan\.md$/m, 'the display lists the history-only names');
    like($out, qr/It applies only once committed/, 'and says it applies once committed');
    my $data = JSON::PP->new->decode(read_file($store));
    is_deeply($data->{approvals}, [ { task => '2-bugfix-n', phase_set => \@NO_C } ], 'the entry');

    ($x, $out) = $run->('3-bugfix-t');
    is($x, 0, 'type-changed: written');
    like($out, qr/^Type:\s+created as bugfix, now feature$/m, 'both types shown');
    $data = JSON::PP->new->decode(read_file($store));
    is($data->{approvals}[1]{from_type}, 'bugfix', 'from_type written');

    ($x, $out) = $run->('4-feature-p/4.1-bugfix-c');
    is($x, 0, 'a subtask: written');
    like($out, qr/^Task:\s+4-feature-p\/4\.1-bugfix-c$/m, 'its full task-path shown');

    write_file($store, '{ broken');
    ($x, $out, $err) = $run->('2-bugfix-n');
    is($x, 1, 'an unparseable working store: refused');
    like($err, qr/phase-set-approvals\.json does not parse/, 'naming the file');
    chdir $cwd or die $!;
};

done_testing();
