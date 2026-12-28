#!/usr/bin/env perl
#
# retrospective-round.t — Task 325: j- signed off by one privacy round, and
# closure at the round limit (b- FR1-FR8; e- TC-1 to TC-7).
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
use CWFTest::Fixtures qw(write_file write_file_bytes must_read_text run_cmd commit_all git_fails_once);
use CWFTest::PrivacyFixtures qw(trust_ledger);
use CWF::Privacy ();
use CWF::TaskState ();
use CWF::Common ();
use CWF::Seal ();
use CWF::Versioning ();

CWFTest::Fixtures::tap_utf8();

my $HELPERS = "$FindBin::Bin/../.cwf/scripts/command-helpers";
my %STEP = (f => 'implementation-exec', g => 'testing-exec', j => 'retrospective');
my $CFG = 'implementation-guide/cwf-project.json';

sub in_repo { my ($root, @cmd) = @_; return run_cmd({ chdir => $root }, @cmd) }
sub git { my ($rc, $out, $err) = run_cmd({}, 'git', @_); die "git @_: $rc $err" if $rc; chomp $out; $out }

# A committed v2.2 task, as t/limit-decision-agreement.t builds it.
sub repo {
    my $root = tempdir(CLEANUP => 1) . '/repo';
    my $dir  = "$root/implementation-guide/1-feature-rounds";
    for my $f (qw(a-task-plan.md b-requirements-plan.md c-design-plan.md d-implementation-plan.md
                  e-testing-plan.md f-implementation-exec.md g-testing-exec.md j-retrospective.md)) {
        write_file("$dir/$f", "# T\n**Task**: 1 (feature)\n\n## Task Reference\n"
            . "- **Template Version**: 2.2\n\n## Goal\nx\n\n## Lessons Learned\nnone\n\n"
            . "## Status\n**Status**: In Progress\n");
    }
    write_file("$root/BACKLOG.md", "# Backlog\n");
    write_file("$root/CHANGELOG.md", "# Changelog\n");
    write_file("$root/$CFG", qq({"versioning":{"last_released":"v1.0.1"},"x":1}\n));
    write_file("$root/tools/x.sh", "#!/bin/sh\necho x\n");
    write_file("$root/.cwf/security/script-hashes.json",
               '{"scripts":{"x":{"path":"tools/x.sh","sha256":"' . ('0' x 64) . '"}}}');
    system('git', 'init', '-q', '--initial-branch=main', $root) == 0 or die 'git init';
    system('git', '-C', $root, 'config', 'user.email', 't@example.com') == 0 or die;
    system('git', '-C', $root, 'config', 'user.name', 'T') == 0 or die;
    my $plan = must_read_text("$dir/a-task-plan.md");
    $plan =~ s/^(- \*\*Template Version\*\*: 2\.2\n)/$1 . CWFTest::Fixtures::baseline_line($root)/me;
    write_file("$dir/a-task-plan.md", $plan);
    commit_all($root, 'baseline');
    my ($parent) = CWF::Common::scratch_parent($root);
    make_path("$parent/task-1", { mode => 0700 });
    return ($root, $dir, "$parent/task-1", $parent);
}

sub report {
    my ($n) = @_;
    return "# Report\n\nNothing.\n\n```cwf-review\nstate: no findings\nsummary: s\n```\n" unless $n;
    my $list = join '', map { "$_. **finding $_**\nWhy.\n\n" } 1 .. $n;
    return "# Report\n\nProse.\n\n## Findings\n\n$list```cwf-review\nstate: findings\n"
         . "findings: $n\nsummary: s\n```\n";
}

# One round over $reports (lens => octets): the producer, the capture,
# preserve (which seals it). Returns (key, producer stderr, changeset file).
sub round {
    my ($root, $scratch, $parent, $letter, $reports) = @_;
    sleep 1;    # run keys order by epoch second: two rounds in one second tie

    my $step = $STEP{$letter};
    my ($prc, $pout, $perr) = in_repo($root, "$HELPERS/security-review-changeset",
                                      "--phase-stem=$step", '--task-num=1');
    die "producer exited $prc: $perr" if $prc;
    my ($cs) = $pout =~ /wrote \d+ lines to (\S+)/;
    my $marker = must_read_text("$parent/$CWF::Common::RUN_MARKER{changeset}{basename}");
    my ($run)   = $marker =~ /^run=(\S+)$/m;
    my ($epoch) = $run =~ /\A(\d+)-/;
    my $record = '';
    for my $lens (sort keys %$reports) {
        my $report = CWF::Common::review_report_path($scratch, $lens, $step);
        write_file_bytes($report, $reports->{$lens});
        utime($epoch + 1, $epoch + 1, $report);
        my ($line, $why) = CWF::Common::capture_record_line($run, $step, $lens, $reports->{$lens});
        die "capture_record_line: $why" unless defined $line;
        $record .= $line;
    }
    write_file("$parent/$CWF::Common::RUN_MARKER{changeset}{record}", $record);
    my ($rc, $out, $err) = in_repo($root, "$HELPERS/review-report-preserve", '--family=changeset',
                                   '--task-num=1', '--expect=' . join(',', sort keys %$reports));
    die "preserve exited $rc: $out$err" if $rc;
    my ($key) = $out =~ m{^round: recorded \S+/([^/]+)/round$}m or die "no round key: $out";
    return wantarray ? ($key, $cs) : $key;
}

sub flag {
    my ($root, $letter, $key, $finding, @rest) = @_;
    my ($lens) = $finding =~ /\A(.+)-\d+\z/;
    return in_repo($root, "$HELPERS/cwf-record-finding-resolution", '--task-num=1',
                   "--phase=$letter", "--run-key=$key", "--lens=$lens", "--finding=$finding", @rest);
}

sub edit { my ($root, $path, $text) = @_; write_file("$root/$path", $text) }
sub commit { my ($root, $msg) = @_; commit_all($root, $msg) }

my ($root, $dir, $scratch, $parent) = repo();
chdir $root or die "chdir $root: $!";
END { chdir "/" }
my $T = 'implementation-guide/1-feature-rounds';
my $task = { full_path => $dir, num => '1' };
my $close = sub { [CWF::Seal::closure($task, $_[0], @_[1 .. $#_])] };

subtest 'TC-1: j is a one-lens round-keeping phase' => sub {
    is(CWF::TaskState::round_family('j', $dir), 'changeset', 'family from the task directory');
    is(CWF::TaskState::round_family('j', "$dir/j-retrospective.md"), 'changeset', 'and from the wf file');
    is_deeply(CWF::TaskState::expected_lenses('j', 40), ['Privacy'], 'Privacy below the privacy cutover');
    is_deeply(CWF::TaskState::expected_lenses('j', 400), ['Privacy'], 'and above it');
    is(CWF::Seal::chain_of('j'), 'exec', 'j is on the exec chain');
};

# f, g: one clean round each, so the exec chain has a tip.
edit($root, 'tools/x.sh', "#!/bin/sh\necho y\n");
commit($root, 'code');
my @F = map { lc } @{ CWF::TaskState::expected_lenses('f', 1) };
round($root, $scratch, $parent, 'f', { map { $_ => report(0) } @F });
my $g_tip = git('rev-parse', 'HEAD');

subtest 'TC-3: the range a j seal may sign off' => sub {
    my $ctx = CWF::Seal::task_context($task);
    my $off = sub {
        my ($name, $want, $setup) = @_;
        my $from = git('rev-parse', 'HEAD');
        $setup->();
        commit($root, $name);
        my @o = CWF::Seal::bookkeeping_offenders($ctx, $from, git('rev-parse', 'HEAD'));
        is_deeply(\@o, $want, $name) or diag explain \@o;
        git('reset', '-q', '--hard', $from);
    };
    my $cfg = sub { my $t = $_[0]; sub { edit($root, $CFG, $t) } };
    $off->('a code path', ['tools/x.sh'], sub { edit($root, 'tools/x.sh', "z\n") });
    $off->('a rename into the glob', ['tools/x.sh'],
           sub { git('mv', 'tools/x.sh', "$T/h-x.md") });
    $off->('a non-version config key', [$CFG], $cfg->(qq({"versioning":{"last_released":"v1.0.1"},"x":2}\n)));
    $off->('a version-plus-key edit', [$CFG], $cfg->(qq({"versioning":{"last_released":"v1.0.2"},"x":2}\n)));
    $off->('invalid JSON', [$CFG], $cfg->("{\n"));
    $off->('invalid UTF-8', [$CFG], $cfg->("{\"x\":\"\xff\"}\n"));
    $off->('a version-only bump', [], $cfg->(qq({"versioning":{"last_released":"v1.0.2"},"x":1}\n)));
    $off->('the same bump, reformatted', [], $cfg->(qq({ "x" : 1, "versioning" : { "last_released" : "v1.0.2" } }\n)));
    $off->('bookkeeping only', [], sub {
        edit($root, 'CHANGELOG.md', "# Changelog\n\n- one\n");
        edit($root, 'BACKLOG.md', "# Backlog\n\n- two\n");
        edit($root, "$T/j-retrospective.md", "# J\nprose\n");
    });
    my $plan = must_read_text("$dir/a-task-plan.md");
    # The Baseline Commit line is informational since Task 326: moving it is bookkeeping.
    $off->('a moved baseline', [], sub {
        edit($root, "$T/a-task-plan.md", $plan =~ s/(Baseline Commit\*\*: )[0-9a-f]{40}/$1 . ('1' x 40)/er) });
    $off->('CHANGELOG turned into a symlink', ['CHANGELOG.md'], sub {
        unlink "$root/CHANGELOG.md"; symlink('BACKLOG.md', "$root/CHANGELOG.md") or die });
    $off->('a new phase-file symlink', ["$T/h-x.md"], sub { symlink('../../BACKLOG.md', "$dir/h-x.md") or die });
    $off->('a phase file made executable', ["$T/j-retrospective.md"], sub { chmod 0755, "$dir/j-retrospective.md" });
    $off->('CHANGELOG.md turned into a directory', ['CHANGELOG.md/x.pm'], sub {
        git('rm', '-q', 'CHANGELOG.md'); edit($root, 'CHANGELOG.md/x.pm', "1;\n") });
    $off->('a new phase file', [], sub { edit($root, "$T/h-rollout.md", "# H\n") });
    {
        my $from = git('rev-parse', 'HEAD');
        symlink('../../BACKLOG.md', "$dir/i-link.md") or die;
        commit($root, 'a symlink committed before the j range');
        my $mid = git('rev-parse', 'HEAD');
        unlink "$dir/i-link.md"; symlink('../../CHANGELOG.md', "$dir/i-link.md") or die;
        commit($root, 'retargeted');
        is_deeply([CWF::Seal::bookkeeping_offenders($ctx, $mid, git('rev-parse', 'HEAD'))], ["$T/i-link.md"],
                  'a pre-existing symlink retargeted in the range');
        git('reset', '-q', '--hard', $from);
    }
    ok(!eval { CWF::Seal::work_specs($T, 'a'); 1 }, 'work_specs refuses a phase with no chain');
    like($@, qr/phase a has no review chain/, '...naming it');
    $off->('a- missing', [], sub { git('rm', '-q', "$T/a-task-plan.md") });
    $off->('a- unparseable', [], sub {
        edit($root, "$T/a-task-plan.md", $plan =~ s/Baseline Commit\*\*: [0-9a-f]{40}/Baseline Commit**: x/r) });

    ok(!eval { CWF::Seal::bookkeeping_offenders($ctx, 'f' x 40, 'HEAD'); 1 }, 'an unreadable range dies');
    my @s = CWF::Seal::chain_specs($T, 'non-bookkeeping');
    ok((grep { /exclude.*CHANGELOG/ } @s) && (grep { /exclude.*cwf-project/ } @s), 'the complement excludes the bookkeeping');
};

subtest 'differs_beyond_version' => sub {
    my $d = \&CWF::Versioning::differs_beyond_version;
    ok(!$d->(undef, qq({"versioning":{"last_released":"v1"}})), 'created with a version only: clean');
    ok($d->(undef, qq({"versioning":{"last_released":"v1"},"x":1})), 'created with another key: differs');
    ok(!$d->(qq({"x":1}), qq({"x":1,"versioning":{"last_released":"v1"}})), 'a first-ever bump: clean');
    ok(!$d->(qq({"x":1,"x":2}), qq({"x":2})), 'duplicate keys: the last wins, as every reader sees it');
    ok($d->(qq({"x":1}), undef), 'removed: differs');
    ok(!$d->(undef, undef), 'absent both ends: clean');
};

# A j round: phase-file prose, CHANGELOG and a version bump, committed by
# cwf-seal work at j, as Step 9a does.
sub j_work {
    edit($root, "$T/j-retrospective.md", "# J\n\n## Task Reference\n- **Template Version**: 2.2\n\n"
         . "## Lessons Learned\nsome\n\n## Status\n**Status**: In Progress\n");
    edit($root, "$T/f-implementation-exec.md", "# F\nactual results\n");
    edit($root, 'CHANGELOG.md', "# Changelog\n\n- task 1\n");
    edit($root, $CFG, qq({"versioning":{"last_released":"v1.0.2"},"x":1}\n));
    my ($rc, $o, $e) = in_repo($root, "$HELPERS/cwf-seal", 'work', '1', 'j',
                               '--co-developed-by=Claude Opus 5.5 claude-opus-5-5');
    is($rc, 0, 'cwf-seal work at j commits') or diag "$o$e";
    is(git('status', '--porcelain', '--', $T, 'CHANGELOG.md', $CFG), '', '...the prose, CHANGELOG and config');
}

subtest 'TC-5: no j seal refuses, naming the privacy round first (old skill)' => sub {
    j_work();
    for my $sq (0, 1) {
        my $r = $close->('j', $sq ? (squash => 1) : ());
        like($r->[0] // '', qr/work changed/, ($sq ? 'the squash' : 'closure(j)') . ' refuses unread bookkeeping');
        like($r->[1] // '', qr/\Arun the privacy round \(\.cwf\/docs\/skills\/retrospective-extras\.md § "Privacy round \(Step 9a\)"\), or the owner runs: ! \S+cwf-seal waive 1 j /,
             '...the round first, the waiver second');
    }
    my $doc = must_read_text("$FindBin::Bin/../.cwf/docs/skills/retrospective-extras.md");
    like($doc, qr/^## Privacy round \(Step 9a\)$/m, 'the section the refusal names exists');
};

my $jkey;
subtest 'TC-2, TC-6: the j window, and j findings go to the owner' => sub {
    my $cs;
    ($jkey, $cs) = round($root, $scratch, $parent, 'j', { privacy => report(1) });
    my $text = must_read_text($cs);
    like($text, qr{\+\+\+ b/CHANGELOG\.md}, 'the window holds CHANGELOG');
    like($text, qr{\+\+\+ b/\Q$T\E/j-retrospective\.md}, 'and the phase file');
    like($text, qr{\+\+\+ b/\Q$CFG\E}, 'and the config');
    unlike($text, qr{\+\+\+ b/tools/}, 'and no code');
    like($close->('j')->[0] // '', qr/route owner/, 'an unflagged j finding is the owner\'s');
    like($close->('j', squash => 1)->[0] // '', qr/unresolved findings/, 'and it holds the squash');
    my ($rc, $o, $e) = flag($root, 'j', $jkey, 'privacy-1', '--resolution=applied');
    isnt($rc, 0, 'the agent cannot flag a j finding at all');
    like($close->('j')->[0] // '', qr/route owner/, 'so it stays the owner\'s');
};

subtest 'TC-5: after a clean j seal' => sub {
    edit($root, "$T/j-retrospective.md", "# J\n\n## Task Reference\n- **Template Version**: 2.2\n\n"
         . "## Lessons Learned\nfixed\n\n## Status\n**Status**: In Progress\n");
    commit($root, 'fix');
    round($root, $scratch, $parent, 'j', { privacy => report(0) });
    is_deeply($close->('j'), [], 'a clean j round closes');
    is_deeply($close->('j', squash => 1), [], 'and the squash passes');
    my $jf = "$dir/j-retrospective.md";
    my $kept = must_read_text($jf);
    edit($root, "$T/j-retrospective.md", $kept =~ s/In Progress/Finished/r);
    is_deeply($close->('j', squash => 1), [], 'the masked Status line passes');
    edit($root, "$T/j-retrospective.md", $kept =~ s/fixed/staged prose/r);
    git('add', '--', "$T/j-retrospective.md");
    edit($root, "$T/j-retrospective.md", $kept);
    like($close->('j', squash => 1)->[0] // '', qr/work changed/, 'prose staged but not in the tree refuses');
    git('reset', '-q', '--', "$T/j-retrospective.md");
    for my $c (['Lessons Learned', "$T/j-retrospective.md", $kept =~ s/fixed/more/r],
               ['Status with trailing text', "$T/j-retrospective.md", $kept =~ s/In Progress/Finished, see x/r],
               ['CHANGELOG', 'CHANGELOG.md', "# Changelog\n\n- later\n"]) {
        my ($name, $path, $text) = @$c;
        my $before = must_read_text("$root/$path");
        edit($root, $path, $text);
        like($close->('j')->[0] // '', qr/work changed/, "$name refuses at closure(j)");
        like($close->('j', squash => 1)->[0] // '', qr/work changed/, '...and at the squash');
        edit($root, $path, $before);
    }
    edit($root, "$T/extra/new.txt", "x\n");
    like($close->('j', squash => 1)->[0] // '', qr/untracked/, 'an untracked file refuses');
    unlink "$dir/extra/new.txt";
    git('checkout', '--', "$T/j-retrospective.md");
};

subtest 'a seal git could not read does not pass, and is asked again (Task 334)' => sub {
    for my $c ([qr/cat-file blob \S+\/round\z/, qr/round file cannot be read/],
               [qr/diff --name-only/, qr/j range cannot be read/]) {
        my ($re, $why) = @$c;
        my $ctx = CWF::Seal::task_context($task, start => 0);
        my $recs = git_fails_once($re, ['', 128], sub { CWF::Seal::records($ctx, 'exec', 'default') });
        like($recs->[0]{problem} // '', $why, 'the seal does not pass, saying why');
        ok(CWF::Seal::records($ctx, 'exec', 'default')->[0]{pass}, 'the next read passes it');
    }
};

subtest 'TC-3: a j seal over code fails, and only itself' => sub {
    my $saved = git('rev-parse', 'HEAD');
    edit($root, 'tools/x.sh', "#!/bin/sh\necho j\n");
    edit($root, "$T/j-retrospective.md", "# J\nmore\n");
    commit($root, 'code at j');
    round($root, $scratch, $parent, 'j', { privacy => report(0) });
    my $ctx = CWF::Seal::task_context($task);
    my $recs = CWF::Seal::records($ctx, 'exec', 'default');
    like($recs->[0]{problem} // '', qr/cannot sign off .*: 1 paths: tools\/x\.sh/, 'the seal fails, naming the path');
    edit($root, 'tools/x.sh', "#!/bin/sh\necho uncommitted\n");
    like((CWF::Seal::closure($task, 'j'))[1] // '', qr/\Awork outside the bookkeeping cannot be signed off at j-: revert it/,
         'uncommitted code at j- is sent to revert, not to a round');
    git('checkout', '--', 'tools/x.sh');
    git('rm', '-q', 'CHANGELOG.md');
    edit($root, 'CHANGELOG.md/x.pm', "1;\n");
    git('add', '--', 'CHANGELOG.md/x.pm');
    like((CWF::Seal::closure($task, 'j'))[1] // '', qr/\Awork outside the bookkeeping cannot be signed off at j-: revert it/,
         'so is a file under a CHANGELOG.md directory');
    git('reset', '-q', '--hard');
    ok((grep { $_->{pass} } @$recs[1 .. $#$recs]), 'the older seals still pass');
    my $r = $close->('j', squash => 1);
    like($r->[0] // '', qr/tools\/x\.sh.*the newest j seal does not pass/, 'the squash refuses and says why');
    git('reset', '-q', '--hard', $saved);
};

subtest 'TC-1: a j seal recording another lens fails' => sub {
    my $saved = git('rev-parse', 'HEAD');
    edit($root, "$T/j-retrospective.md", "# J\nlens\n");
    commit($root, 'j edit');
    round($root, $scratch, $parent, 'j', { privacy => report(0), security => report(0) });
    my $recs = CWF::Seal::records(CWF::Seal::task_context($task), 'exec', 'default');
    like($recs->[0]{problem} // '', qr/lens security is not in the phase's set/, 'the seal fails');
    my ($f) = grep { $_->{phase} eq 'f' } @$recs;
    ok($f && $f->{pass}, 'the f seal still passes');
    git('reset', '-q', '--hard', $saved);
};

subtest '347 TC-19: acceptances around the j seal' => sub {
    my $saved = git('rev-parse', 'HEAD');
    my $home  = tempdir(CLEANUP => 1);
    local $CWF::ReportPreserve::HOME_OF = sub { $home };
    trust_ledger($root);
    my $id = '0123456789abcdef';
    my $accept = sub { my ($ok, $why) = CWF::Privacy::record_acceptance($root, [@_]); die $why unless $ok };
    $accept->("$id\ta.md\tgeneric");
    git('commit', '-qm', 'accepted before the j seal');
    edit($root, "$T/j-retrospective.md", "# J\nafter\n");
    commit($root, 'j edit');
    my ($key) = round($root, $scratch, $parent, 'j', { privacy => report(0) });
    my $recs = CWF::Seal::records(CWF::Seal::task_context($task), 'exec', 'default');
    ok($recs->[0]{phase} eq 'j' && $recs->[0]{pass}, 'a j seal over an added acceptance passes') or diag $recs->[0]{problem};
    is_deeply($close->('j', $_ ? (squash => 1) : ()), [], 'and so does ' . ($_ ? 'the squash' : 'closure(j)')) for 0, 1;
    $accept->("$id\t:message:0123456789abcdef\tgeneric");
    is_deeply($close->('j', squash => 1), [], 'one after the seal too');
    git('reset', '-q', '--hard');

    # Committed with the hooks off, under the seal or after it.
    CWF::Privacy::revoke_acceptance($root, $id);
    like($close->('j')->[0] // '', qr/not in the owner's acceptance ledger \(id $id\)/,
         'an entry under the j seal that the ledger lacks: refused, by its id');
    is_deeply($close->('j', past => 1), [], 'but not for a closure made earlier');
    $accept->("$id\ta.md\tgeneric");
    write_file("$root/.privgrep-allow", must_read_text("$root/.privgrep-allow") . "$id\t**\tforged\n");
    commit($root, 'forged');
    like($close->('j', squash => 1)->[0] // '', qr/not in the owner's acceptance ledger \(id $id\)/, 'one after it: refused');
    write_file("$root/.privgrep-allow", "$id\ta.md\tgeneric\nnot an entry\n");
    ok(!eval { CWF::Seal::_unheld_accepts($root, $saved, ['disk']); 1 }, 'a record that does not parse: refused');
    like($@, qr/cannot be read: line 2 is not/, 'naming the line');
    git('reset', '-q', '--hard', $saved);
    unlink "$root/.claude/settings.json";
};

subtest 'TC-5: after a j waiver' => sub {
    my $saved = git('rev-parse', 'HEAD');
    edit($root, "$T/j-retrospective.md", "# J\n\n## Lessons Learned\nwaived\n\n## Status\n**Status**: In Progress\n");
    commit($root, 'unreviewed');
    my $r = $close->('j', squash => 1);
    like($r->[1] // '', qr/cwf-seal waive 1 j --end=/, 'the refused squash prints the j waiver line');
    my (undef, $range) = CWF::Seal::seal_waiver($task, 'j', git('rev-parse', 'HEAD'));
    like($range, qr/\Q$T\E\/j-retrospective\.md/, 'the waiver lists j-retrospective.md');
    is_deeply($close->('j', squash => 1), [], 'and the waiver clears the squash');
    my $kept = must_read_text("$dir/j-retrospective.md");
    edit($root, "$T/j-retrospective.md", $kept =~ s/In Progress/Finished/r);
    is_deeply($close->('j', squash => 1), [], 'a Status-only edit passes');
    edit($root, "$T/j-retrospective.md", $kept =~ s/waived/edited/r);
    like($close->('j', squash => 1)->[0] // '', qr/work changed/, 'a Lessons Learned edit refuses');
    edit($root, "$T/j-retrospective.md", $kept);
    edit($root, 'BACKLOG.md', "# Backlog\n\n- after\n");
    like($close->('j')->[0] // '', qr/work changed/, 'a BACKLOG edit refuses');
    git('reset', '-q', '--hard', $saved);
};

# A fresh task at its round limit: three f rounds, each with one robustness
# finding flagged applied (the third left unflagged). The author weighs the first
# two as important, or an early round would close the phase (Task 338). With
# $fail_last the third round leaves its other lenses out, so its seal fails and
# the tip is round two.
sub limit_rounds {
    my ($fail_last, $letter) = @_;
    $letter //= 'f';
    # g- has no robustness lens: its finding is best-practice's.
    my $lens = $letter eq 'g' ? 'best-practice' : 'robustness';
    my @set = map { lc } @{ CWF::TaskState::expected_lenses($letter, 1) };
    my ($r2, $d2, $s2, $p2) = repo();
    chdir $r2 or die;
    my $t2 = { full_path => $d2, num => '1' };
    my $key;
    for my $i (1 .. 3) {
        edit($r2, 'tools/x.sh', "#!/bin/sh\necho $i\n");
        commit($r2, "code $i");
        # privacy too: a task below the privacy cutover may record it (the lens-set rule).
        my %rep = ($fail_last && $i == 3) ? () : (map { $_ => report(0) } @set, 'privacy');
        $key = round($r2, $s2, $p2, $letter, { %rep, $lens => report(1) });
        my $kept = "$d2/changeset-reviews/$STEP{$letter}/$key/$lens.md";
        my $text = must_read_text($kept);
        my $weight = $i < 3 ? "- $lens-1: applied \x{2014} important; it loses data\n" : '';
        $text =~ s/(# Author Response\n)/$1\n- step-back: no \x{2014} same approach; reversal: none\n$weight/
            or die "no Author Response block in $kept";
        write_file($kept, $text);
        if ($i < 3) {
            my ($frc, $fo, $fe) = flag($r2, $letter, $key, "$lens-1", '--resolution=applied');
            is($frc, 0, "round $i: flagged") or diag "$fo$fe";
            my ($cause, $route) = CWF::Seal::closure($t2, $letter);
            like($cause // '', qr/route fix/, "round $i: below the limit, fix");
            like($route // '', qr/\Aapply the fixes/, "round $i: ...and says so in $letter-");
        }
    }
    my ($rc, $o, $e) = flag($r2, $letter, $key, "$lens-1", '--resolution=applied');
    is($rc, 0, 'flagged at the limit') or diag "$o$e";
    return ($r2, $d2, $t2, "$d2/$letter-$STEP{$letter}.md", $key);
}

subtest 'Task 327 security-2: a hand-made checkpoint subject does not hide an open finding' => sub {
    my ($r2, $d2, $s2, $p2) = repo();
    chdir $r2 or die;
    edit($r2, 'tools/x.sh', "#!/bin/sh\necho 1\n");
    commit($r2, 'code');
    my $set = [map { lc } @{ CWF::TaskState::expected_lenses('f', 1) }];
    round($r2, $s2, $p2, 'f', { (map { $_ => report(0) } @$set, 'privacy'), robustness => report(1) });
    my $wf = "$d2/f-implementation-exec.md";
    write_file($wf, must_read_text($wf) =~ s/\*\*Status\*\*: In Progress/**Status**: Finished/r);
    commit($r2, 'Task 1: Complete implementation exec phase');
    my ($rc, $out) = in_repo($r2, "$HELPERS/workflow-manager.d/control",
                             '--current-phase=f-implementation-exec', '--task-num=1');
    like($out, qr/record a flag for each finding/, 'control names the open finding') or diag $out;
    unlike($out, qr/Next phase/, '...and names no next phase');
    chdir $root or die;
};

subtest 'Task 327 D1: g- at the limit, an applied fix goes to the owner' => sub {
    my ($r2, $d2, $t2, $wf, $key) = limit_rounds(0, 'g');
    my @ld = CWF::TaskState::limit_decision($d2, 'changeset', 'g', $wf);
    is($ld[0], 'owner', 'a non-security applied flag: owner');
    is($ld[1]{condition}, 'flags', '...condition flags');
    like($ld[1]{detail}, qr/best-practice-1 is flagged applied in g-; no later phase reviews the fix/, '...named');
    like((CWF::Seal::closure($t2, 'g'))[1] // '', qr/cwf-seal waive 1 g/, 'closure refuses with the waive route');
    is((CWF::TaskState::limit_decision($d2, 'changeset', 'g', $wf, closed_under_old_rule => 1))[0],
       'agent-close', 'closed under the old rule: agent close');
    my $kept = "$d2/changeset-reviews/testing-exec/$key/best-practice.md";
    my $text = must_read_text($kept) =~ s/(# Author Response\n)/$1- best-practice-1: declined \x{2014} withdrawn: it costs more than it saves (Simple)\n/r;
    write_file($kept, $text);
    my ($rc, $o, $e) = flag($r2, 'g', $key, 'best-practice-1', '--resolution=declined');
    is((CWF::TaskState::limit_decision($d2, 'changeset', 'g', $wf))[0], 'agent-close',
       'withdrawn and declined: agent close') or diag "$o$e";
    chdir $root or die;
};

subtest 'TC-7: closure at the round limit agrees with control (FR8)' => sub {
    my ($r2, $d2, $t2, $wf, $key) = limit_rounds(0);
    is((CWF::TaskState::limit_decision($d2, 'changeset', 'f', $wf))[0], 'agent-close', 'control: agent close');
    is_deeply([CWF::Seal::closure($t2, 'f')], [], 'closure: closes');
    my ($rc, $o, $e) = flag($r2, 'f', $key, 'robustness-1', '--resolution=raised');
    my @ld = CWF::TaskState::limit_decision($d2, 'changeset', 'f', $wf);
    is($ld[0], 'owner', 'raised: control asks the owner');
    my $q = CWF::TaskState::owner_question(undef, undef, undef, \@ld);
    my @r = CWF::Seal::closure($t2, 'f');
    like($r[0], qr/\Q$q->[1]\E/, 'closure gives the same text');
    like($r[1], qr/cwf-seal waive 1 f/, '...and the waiver line');
    chdir $root or die;
};

subtest 'TC-7: a newer failing round does not close the tip (security-1)' => sub {
    my ($r2, $d2, $t2, $wf) = limit_rounds(1);
    is((CWF::TaskState::limit_decision($d2, 'changeset', 'f', $wf))[0], 'agent-close',
       'the decision reads the failing third round');
    like((CWF::Seal::closure($t2, 'f'))[0] // '', qr/route fix/, 'closure judges the tip round instead');
    chdir $root or die;
};

done_testing;
