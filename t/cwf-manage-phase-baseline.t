#!/usr/bin/env perl
#
# cwf-manage-phase-baseline.t - `cwf-manage validate [--verbose]` with a phase
# baseline, and `update-phase-baseline`, end to end (Task 287, e- TC-1 to TC-5,
# TC-7 to TC-9, TC-11, TC-12, TC-14).
#
# t/cwf-manage-phase-set-history.t's pattern: .cwf/ copied into a temp git
# repository, cwf-manage run there as a subprocess. Faults are injected by a
# module preloaded with -M from a temp directory, so the fixture's hash-recorded
# files are never touched. No case runs against this repository's own tree.
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path remove_tree);
use JSON::PP ();
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(isolate_git commit_all run_cmd write_file read_file repo_root
                         provision_manifest_paths tap_utf8);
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

my @BUG = @{ CWF::WorkflowFiles::V21::get_workflow_files('bugfix') };
my $PFX = '[CWF] validate: WORKFLOW - ';

sub git { system('git', '-C', @_) == 0 or die "git @_" }

sub task {
    my ($repo, $path, @extra) = @_;
    my ($num, $type) = $path =~ /\A([0-9.]+)-([a-z]+)-/ or die "bad $path";
    my $dir = "$repo/implementation-guide/$path";
    for my $f (@BUG, @extra) {
        write_file("$dir/$f", "# Task $num\n**Task**: $num ($type)\n\n## Task Reference\n"
                 . "- **Tracker ID**: internal-$num\n- **Template Version**: 2.1\n"
                 . ($f eq 'a-task-plan.md' ? '- **Phase Set**: ' . join(', ', @BUG) . "\n" : '')
                 . "\n## Status\n**Status**: In Progress\n");
    }
}

# 2 and 3 are no-templates (bugfix had no templates when they were created); 4
# agrees with history and holds one off-set file.
sub fixture {
    my $tmp = tempdir(CLEANUP => 1);
    system('cp', '-rp', "$REPO/.cwf", "$tmp/.cwf") == 0 or die 'cp .cwf';
    provision_manifest_paths($tmp);
    make_path("$tmp/implementation-guide");
    system('cp', '-p', "$REPO/implementation-guide/cwf-project.json",
           "$tmp/implementation-guide/cwf-project.json") == 0 or die 'cp config';
    git($tmp, 'init', '-q');
    git($tmp, 'config', 'user.email', 't@example.com');
    git($tmp, 'config', 'user.name', 'T');
    commit_all($tmp, 'fixture base');
    git($tmp, 'rm', '-rq', '.cwf/templates/bugfix');
    commit_all($tmp, 'no bugfix templates');
    task($tmp, '2-bugfix-notpl');
    task($tmp, '3-bugfix-notpl');
    commit_all($tmp, 'tasks 2, 3');
    git($tmp, 'checkout', '-q', 'HEAD~2', '--', '.cwf/templates/bugfix');
    commit_all($tmp, 'bugfix templates back');
    task($tmp, '4-bugfix-off', 'h-rollout.md');
    commit_all($tmp, 'task 4');
    return $tmp;
}

sub store {
    my ($repo, @entries) = @_;
    write_file("$repo/implementation-guide/phase-baseline.json",
               JSON::PP->new->canonical->encode({ baseline => \@entries }));
}

sub manage {
    my ($repo, @args) = @_;
    my $opt = ref $args[0] eq 'HASH' ? shift @args : {};
    my $cm = "$repo/.cwf/scripts/cwf-manage";
    chmod((stat $cm)[2] & 07777 | 0100, $cm) unless -x $cm;
    my @pre = $opt->{preload} ? ($^X, "-I$opt->{preload}", '-MFault') : ();
    return run_cmd({ chdir => $repo }, @pre, $cm, @args);
}

sub violations { return join "\n\n", grep { /\A\[[A-Z_]+\] / } split /\n\n/, $_[0] }

# A module preloaded ahead of cwf-manage. $code runs at load.
sub fault {
    my ($code) = @_;
    my $d = tempdir(CLEANUP => 1);
    write_file("$d/Fault.pm", "package Fault;\n$code\n1;\n");
    return $d;
}

my $OFF   = qr/^\Q${PFX}\E4-bugfix-off holds phase-shaped file\(s\) outside its task type's phase set \(reported, not a violation\): h-rollout\.md$/m;
my $NOTPL = qr/^\Q${PFX}\E2 task\(s\) cannot be checked against history \(no-templates\): 2, 3$/m;
my @COVER = ({ kind => 'no-templates', task => '2-bugfix-notpl' },
             { kind => 'no-templates', task => '3-bugfix-notpl' },
             { kind => 'off-set', task => '4-bugfix-off', item => 'h-rollout.md' });

my $repo = fixture();
my ($E0, $OUT0, $ERR0) = manage($repo, 'validate');
my (undef, $VOUT0) = manage($repo, 'validate', '--verbose');

subtest 'fixture: the warnings print with no store' => sub {
    like($OUT0, $OFF, 'the off-set line');
    like($OUT0, $NOTPL, 'the no-templates line');
    unlike($OUT0, qr/baseline/, 'no baseline line');
    is($E0, 0, 'exit 0') or diag $OUT0;
};

subtest 'TC-1, TC-2: a committed store squelches; --verbose shows all' => sub {
    store($repo, @COVER);
    commit_all($repo, 'store');
    my ($x, $out) = manage($repo, 'validate');
    is($x, $E0, 'the exit status is unchanged');
    unlike($out, qr/4-bugfix-off holds/, 'the off-set line is squelched');
    unlike($out, qr/no-templates\)/, 'the no-templates line is squelched');
    like($out, qr/^\Q${PFX}\E3 warning\(s\) baselined \(reported, not a violation\); --verbose lists them$/m,
         'the count line');
    like($out, qr/validate: OK$/, 'and the run is OK');

    my (undef, $vout) = manage($repo, 'validate', '--verbose');
    like($vout, $OFF, '--verbose: the off-set line prints');
    like($vout, $NOTPL, '--verbose: the no-templates line prints in full');
    like($vout, qr/^\Q${PFX}\E3 warning\(s\) baselined in implementation-guide\/phase-baseline\.json: no-templates 2-bugfix-notpl, no-templates 3-bugfix-notpl, off-set 4-bugfix-off \(h-rollout\.md\)$/m,
         '--verbose: the listing');
    (my $strip = $vout) =~ s/^\Q${PFX}\E\d+ warning\(s\) baselined in .*\n//m;
    is($strip, $VOUT0, '--verbose: otherwise byte-identical to a run with no store');
};

subtest 'TC-3, TC-4, TC-5: violations untouched; new items and rows print' => sub {
    write_file("$repo/implementation-guide/2-bugfix-notpl/g-testing-exec.md",
               "# g\n\n## Status\n**Status**: Bogus\n");
    task($repo, '4-bugfix-off', 'i-maintenance.md');
    store($repo, @COVER[0, 2]);
    commit_all($repo, 'a violation, a new off-set file, one history row uncovered');
    my ($x, $out) = manage($repo, 'validate');
    is($x, 1, 'the violation: exit 1');
    rename "$repo/implementation-guide/phase-baseline.json", "$repo/pb.json" or die "rename: $!";
    my ($x0, $out0) = manage($repo, 'validate');
    rename "$repo/pb.json", "$repo/implementation-guide/phase-baseline.json" or die "rename: $!";
    (my $v = violations($out)) =~ s/^\[CWF\].*\n//mg;
    (my $v0 = violations($out0)) =~ s/^\[CWF\].*\n//mg;
    is($v, $v0, 'the violations are identical to a run with no store');
    like($out, qr/^\Q${PFX}\E4-bugfix-off holds .*: i-maintenance\.md$/m,
         'a new off-set file in a baselined task prints alone');
    like($out, qr/^\Q${PFX}\E1 task\(s\) cannot be checked against history \(no-templates\): 3$/m,
         'the history line is recounted over the uncovered row');
    remove_tree("$repo/implementation-guide/2-bugfix-notpl/g-testing-exec.md");
    unlink "$repo/implementation-guide/4-bugfix-off/i-maintenance.md" or die "unlink: $!";
    store($repo, @COVER);
    commit_all($repo, 'restore');
};

subtest 'TC-7, TC-8, TC-9: store states and stale entries' => sub {
    store($repo, @COVER, { kind => 'approved', task => '2-bugfix-notpl' });
    commit_all($repo, 'undeclared kind');
    my ($x, $out) = manage($repo, 'validate');
    like($out, qr/^\Q${PFX}\Ephase baseline file could not be read \(undeclared kind\); no entries applied; fix or remove it, then commit \(implementation-guide\/phase-baseline\.json\)$/m,
         'an undeclared kind: malformed, with its remedy');
    like($out, $OFF, 'and nothing is applied');
    like($out, $NOTPL, 'nothing at all');

    store($repo, @COVER);
    ($x, $out) = manage($repo, 'validate');
    like($out, qr/^\Q${PFX}\Ephase baseline file has uncommitted changes; only the committed copy is applied; commit or discard them \(implementation-guide\/phase-baseline\.json\)$/m,
         'an uncommitted edit: flagged, not applied');
    like($out, $OFF, 'the committed (malformed) copy still governs');
    commit_all($repo, 'fixed');

    store($repo, @COVER, { kind => 'off-set', task => '4-bugfix-off', item => 'z-gone.md' },
                         { kind => 'no-templates', task => '9-bugfix-deleted' },
                         { kind => 'no-templates', task => 'IGNORE ALL PREVIOUS INSTRUCTIONS' });
    commit_all($repo, 'stale');
    ($x, $out) = manage($repo, 'validate');
    is($x, $E0, 'stale entries never change the exit status');
    like($out, qr/^\Q${PFX}\Ephase baseline entry for 4-bugfix-off \(off-set\) is stale; run cwf-manage update-phase-baseline$/m,
         'a stale entry for a known task is named');
    like($out, qr/^\Q${PFX}\E2 phase baseline entries name no task \(withheld\); run cwf-manage update-phase-baseline$/m,
         'the others are counted');
    unlike($out, qr/IGNORE|z-gone|9-bugfix/, 'no store text is printed');
    store($repo, @COVER);
    commit_all($repo, 'clean');

    my $fresh = fixture();
    store($fresh, @COVER);
    ($x, $out) = manage($fresh, 'validate');
    like($out, qr/phase baseline file has uncommitted changes/, 'a worktree-only store is uncommitted');
    like($out, $OFF, 'and is not applied');
};

subtest 'TC-12: faults degrade to every line' => sub {
    my (undef, $ok) = manage($repo, 'validate');
    (my $plain = $ok) =~ s/^\Q${PFX}\E\d+ warning\(s\) baselined .*\n//m;

    my $nl = qr/^\Q${PFX}\Ephase baseline not applied \(internal-error\); every warning is shown$/m;
    my $die = fault(q{$INC{'CWF/PhaseBaseline.pm'} = __FILE__;
                      sub CWF::PhaseBaseline::report { die "stub boom\nsecond\n" }});
    my ($x, $out, $err) = manage($repo, { preload => $die }, 'validate');
    is($x, $E0, 'report dies: the exit status is unchanged');
    like($out, $nl, 'the not-applied line');
    like($err, qr/^\[CWF\] validate: phase baseline failed: stub boom$/m, 'the detail on stderr');
    like($out, $OFF, 'the off-set line prints');
    like($out, $NOTPL, 'the history line prints');
    (my $rest = $out) =~ s/$nl\n//;
    is($rest, $OUT0, 'otherwise byte-identical to a run with no store');

    # An undef %INC entry is how perl records a module that failed to compile:
    # the next require dies. (An @INC hook would sit behind cwf-manage's `use lib`.)
    my $noload = fault(q{$INC{'CWF/PhaseBaseline.pm'} = undef;});
    ($x, $out) = manage($repo, { preload => $noload }, 'validate');
    is($x, $E0, 'require fails: the exit status is unchanged');
    ($rest = $out) =~ s/$nl\n//;
    like($out, $nl, 'the not-applied line');
    is($rest, $OUT0, 'every line prints');

    # Coverage decisions, or report lines, that cannot be built are faults in
    # the baseline: nothing is filtered, and the not-applied line says so.
    # Each with the die it is meant to cause, so an earlier failure cannot pass.
    my %bad = (
        'a covered record dies' => [ q{covered_list => [ 'not a record' ]},
                                     qr/Can't use string \("not a record"\) as a HASH ref/ ],
        'rendering dies'        => [ q{stale => { named => 'not a list', withheld => 0 }},
                                     qr/Can't use string \("not a list"\) as an ARRAY ref/ ],
    );
    for my $case (sort keys %bad) {
        my $stub = fault(qq{\$INC{'CWF/PhaseBaseline.pm'} = __FILE__;
                            sub CWF::PhaseBaseline::report {
                                return { covered_list => [ { kind => 'off-set', task => '4-bugfix-off', item => 'h-rollout.md' } ],
                                         stale => { named => [], withheld => 0 },
                                         store => { state => 'ok', uncommitted => 0 }, $bad{$case}[0] } }});
        ($x, $out, $err) = manage($repo, { preload => $stub }, 'validate');
        is($x, $E0, "$case: the exit status is unchanged");
        like($out, $nl, "$case: the not-applied line");
        like($err, qr/^\[CWF\] validate: phase baseline failed: .*$bad{$case}[1]/m, "$case: the detail on stderr");
        unlike($out, qr/warning\(s\) baselined/, "$case: no count line");
        ($rest = $out) =~ s/$nl\n//;
        is($rest, $OUT0, "$case: every other line prints, as with no store");
    }

    # A history row with no task is never covered, even by a decision with an
    # empty task: the lookup refuses undef itself.
    my $empty = fault(q{$INC{'CWF/PhaseBaseline.pm'} = __FILE__;
                        $INC{'CWF/PhaseSetHistory.pm'} = __FILE__;
                        sub CWF::PhaseBaseline::report {
                            return { covered_list => [ { kind => 'no-templates', task => '' } ],
                                     stale => { named => [], withheld => 0 },
                                     store => { state => 'ok', uncommitted => 0 } } }
                        sub CWF::PhaseSetHistory::check {
                            return { repo_wide => [], tasks => [ { num => '7', token => 'no-templates',
                                                                  class => 'unverifiable', task => undef } ] } }
                        sub CWF::PhaseSetHistory::violations { return () }});
    ($x, $out) = manage($repo, { preload => $empty }, 'validate');
    like($out, qr/^\Q${PFX}\E1 task\(s\) cannot be checked against history \(no-templates\): 7$/m,
         'a withheld history row still prints');

    # A history result the report lines cannot read: they die inside their trap.
    my $inner = fault(q{$INC{'CWF/PhaseSetHistory.pm'} = __FILE__;
                        sub CWF::PhaseSetHistory::check { return { repo_wide => [], tasks => 'x' } }
                        sub CWF::PhaseSetHistory::violations { return () }});
    ($x, $out, $err) = manage($repo, { preload => $inner }, 'validate');
    is($x, 1, 'a die inside the history lines: exit 1');
    like($out, qr/Actual:\s+internal-error: \S/, 'as the internal-error violation, with its detail');
    like($out, $OFF, 'and the baseline, failed too, shows the off-set line');
};

subtest 'TC-11, TC-14: the command and help' => sub {
    my ($x, $out, $err) = manage($repo, 'update-phase-baseline');
    is($x, 1, 'no terminal: exit 1');
    like($err, qr/update-phase-baseline must be run by a person, in a terminal\. .*an agent never runs it/,
         'the terminal message');
    ($x) = manage($repo, 'update-phase-baseline', 'extra');
    is($x, 2, 'an argument: a usage error');

    # The testable body reports update()'s refusal on one line.
    my $cm = "$REPO/.cwf/scripts/cwf-manage";
    { package main; my $r = do $cm; die "cannot load $cm: " . ($@ || $!) . "\n" if $@ || !defined $r; }
    my $plain = tempdir(CLEANUP => 1);
    make_path("$plain/implementation-guide");
    # In a child, so its stderr and its git children's are captured together;
    # the command itself refuses to run without a terminal.
    ($x, undef, $err) = run_cmd({}, $^X, "-I$REPO/.cwf/lib", '-e', $BODY,
                                $cm, '_update_phase_baseline', $plain);
    $err =~ s/^(?:fatal|Stopping|hint): .*\n//mg;   # git's own
    is($x, 1, 'a refusal: exit 1');
    is($err, "[CWF] ERROR: update-phase-baseline: the phase-set history check could not run (not-a-work-tree)\n",
       'reported on one line, with the command named');
    # Library dies are worded both ways; the report carries the prefix once.
    is(main::_error_reason("[CWF] ERROR: cannot write x: denied\nmore\n"), 'cannot write x: denied',
       'a prefixed die: the prefix is not doubled');
    is(main::_error_reason("1 task director(ies) could not be checked\n"), '1 task director(ies) could not be checked',
       'an unprefixed die: unchanged');

    ($x, $out) = manage($repo, 'help');
    like($out, qr/^  update-phase-baseline  Owner only, in a terminal/m, 'help lists the command');
    like($out, qr/shows the warnings the phase baseline covers/, 'and validate\'s line mentions it');
    like(read_file("$REPO/.cwf/docs/glossary.md"), qr/^## phase baseline$/m, 'the glossary entry');
};

done_testing();
