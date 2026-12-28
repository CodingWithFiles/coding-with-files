#!/usr/bin/env perl
# The closure check on a commit (Task 333): CWF::Seal::commit_refusal through
# real `git commit` calls, CwF's commit-msg part 16 and cwf-commit-closure-check.
#
# One fixture install, outside the test repositories, is reached through an
# absolute core.hooksPath. Every refusal has an accepted twin that differs only
# in the fault, and matches its cause: the check also refuses on its own failure,
# so a refusal alone proves nothing.
use strict;
use warnings;
use utf8;
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib", "$FindBin::Bin/lib";
use Test::More;
use File::Temp qw(tempdir);
use File::Find qw(find);
use File::Spec;
use Cwd ();
use Digest::SHA ();
use CWFTest::Fixtures qw(write_file must_read_text run_cmd isolate_git);
use CWFTest::GitHooks qw(install_dispatcher write_hashes copy_tree);
use CWFTest::PrivacyFixtures qw(trust_ledger);
use CWF::Privacy ();
use CWF::ReportPreserve ();
use CWF::Seal ();
use CWF::TaskState ();
CWFTest::Fixtures::tap_utf8();
plan skip_all => 'git not available' unless CWFTest::Fixtures::have_git();

my $ROOT    = Cwd::realpath("$FindBin::Bin/..");
my $HELPERS = '.cwf/scripts/command-helpers';
my $CHECK   = 'cwf-commit-closure-check';
my $home = tempdir(CLEANUP => 1);
local %ENV = %ENV;
isolate_git($home);
$CWF::Seal::HOME = $home;
$ENV{PERL5LIB} = "$ROOT/t/lib";
$ENV{PERL5OPT} = '-MCWFTest::PrivacyHome';
$ENV{CWFTEST_PRIVACY_HOME} = $home;
my $orig = Cwd::getcwd();
END { chdir $orig if defined $orig }

# ---- the install: dispatcher, part 16 alone, every helper, module and template --
my $INSTALL = Cwd::abs_path(tempdir(CLEANUP => 1));
copy_tree("$ROOT/$HELPERS", "$INSTALL/$HELPERS");
unlink "$INSTALL/$HELPERS/cwf-git-hook-dispatch";
install_dispatcher($INSTALL);
copy_tree("$ROOT/.cwf/$_", "$INSTALL/.cwf/$_") for qw(templates privgrep/rules);
find({ no_chdir => 1, wanted => sub { chmod 0700, $_ if -f $_ } }, "$INSTALL/$HELPERS");
my $TPL = '.cwf/templates/install/githooks';
# As a hook manager calls it: the stub would look for the dispatcher in the test repository.
write_file("$INSTALL/.githooks/commit-msg",
           "#!/bin/sh\nexec '$INSTALL/$HELPERS/cwf-git-hook-dispatch' commit-msg \"\$@\"\n", 0700);
write_file("$INSTALL/.githooks/commit-msg.d/16-cwf-closure",
           must_read_text("$ROOT/$TPL/commit-msg.d/16-cwf-closure"), 0700);
sub record_hashes {
    my %extra;
    find({ no_chdir => 1, wanted => sub {
        $extra{ File::Spec->abs2rel($_, $INSTALL) } = Digest::SHA->new(256)->addfile($_, 'b')->hexdigest if -f $_;
    } }, map { "$INSTALL/$_" } '.cwf/lib', '.cwf/privgrep/rules', $HELPERS);
    write_hashes($INSTALL, %extra);
}
record_hashes();

# ---- repositories --------------------------------------------------------------
my $T  = 'implementation-guide/7-feature-x';
my $CP = 'Task 7: Complete implementation exec phase';
my $repo;
sub git { my ($rc, $out, $err) = run_cmd({}, 'git', @_); die "git @_: $rc $err" if $rc; chomp $out; $out }
sub head { git('rev-parse', 'HEAD') }
sub task { return { full_path => "$repo/$T", num => '7' } }
sub phase { my ($status, $version, $body) = @_;
    return "# X\n" . ($body // '') . "\n## Task Reference\n"
         . (defined $version ? "- **Template Version**: $version\n" : '') . "\n## Status\n**Status**: $status\n" }
my %F = (a => 'a-task-plan.md', b => 'b-requirements-plan.md', c => 'c-design-plan.md',
         e => 'e-testing-plan.md', f => 'f-implementation-exec.md', g => 'g-testing-exec.md',
         j => 'j-retrospective.md');

# A repository on branch feature/7-x above a previous task's squash, with task 7
# committed at $version. $j: the retrospective's status.
sub repo {
    my ($version, $j) = @_;
    $version //= '2.2';
    $repo = Cwd::abs_path(tempdir(CLEANUP => 1));
    chdir $repo or die;
    git('init', '-q', '-b', 'main');
    git('config', 'user.email', 't@example.com');
    git('config', 'user.name', 'T');
    git('config', 'commit.gpgSign', 'false');
    write_file("$repo/lib/x.pm", "1\n");
    git('add', '-A');
    git('commit', '-qm', 'base');
    CWFTest::Fixtures::baseline_line($repo);
    git('checkout', '-q', '-b', 'feature/7-x');
    write_file("$repo/$T/$F{$_}", phase($_ eq 'j' ? $j // 'In Progress' : 'Finished', $version)) for keys %F;
    git('add', '-A');
    git('commit', '-qm', 'task 7');
    git('config', 'core.hooksPath', "$INSTALL/.githooks");
    return $repo;
}
sub waive { return CWF::Seal::seal_waiver(task(), $_[0] // 'f', head()) }
sub change { write_file("$repo/lib/x.pm", $_[0] // "2\n"); git('add', 'lib/x.pm') }

sub commit { return run_cmd({}, 'git', 'commit', '-q', '--allow-empty', @_) }
sub refused {
    my ($cause, $name, @args) = @_;
    my ($h, $i) = (head(), git('ls-files', '-s'));
    my ($rc, undef, $err) = commit(@args);
    ok($rc != 0, "$name: refused");
    like($err, $cause, "$name: names the cause");
    is(scalar(() = $err =~ /^  route: /mg), 1, "$name: one route");
    is(head(), $h, "$name: HEAD did not move");
    is(git('ls-files', '-s'), $i, "$name: the index is unchanged");
    return $err;
}
sub accepted {
    my ($name, @args) = @_;
    my $h = head();
    my ($rc, undef, $err) = commit(@args);
    ok($rc == 0 && head() ne $h, "$name: accepted") or diag $err;
    return;
}
sub reads_closed {
    my ($letter, $name) = @_;
    is_deeply([CWF::Seal::phase_close_state(task(), $F{$letter})], [head(), undef], "$name: reads as closed there");
}
my $UNREVIEWED = qr/refusing to close 'f' \x{2014} work changed since the last review or waiver \(.*lib\/x\.pm/;

subtest 'TC-9: the reproducing case' => sub {
    repo();
    waive();
    change();
    refused($UNREVIEWED, 'a checkpoint subject over unreviewed work', '-m', $CP);
    accepted('the same change as a work commit', '-m', 'Task 7: f work');
    waive();
    accepted('the same checkpoint once waived', '-m', $CP);
    reads_closed('f', 'TC-17');
};

my @LENSES = map { lc } @{ CWF::TaskState::expected_lenses('b', 7) };
my $n = 0;
my $stub = tempdir(CLEANUP => 1);
write_file("$stub/cwf-privacy-check", "#!/bin/sh\nexit 0\n", 0755);
# A sealed b- round; %state names the lenses that are not clean, a weight giving
# one finding of that grade in a real report. Returns its directory.
sub round {
    my (%state) = @_;
    my $key = sprintf '0123456789ab-%d', 1797000000 + ++$n;
    my $dir = "$T/plan-reviews/requirements/$key";
    my %report = map { $_ => "# report\n" } grep { ($state{$_} // '') =~ /\A(?:findings|counted)\z/ } @LENSES;
    my %bound;
    for my $l (grep { ($state{$_} // '') =~ /\A(?:minor|important)\z/ } @LENSES) {
        $report{$l} = CWF::ReportPreserve::compose_header({ family => 'plan', phase => 'requirements', task_num => 7,
            rev => 'a' x 40, key => $key, over_cap => 'no', version => '2.2' }, $l, 'findings')
            . "\n# R\n\n## Findings\n\n1. **finding**\nWhy.\n\nGrade: Correct, $state{$l}\n\n"
            . "```cwf-review\nstate: findings\nfindings: 1\nsummary: s\n```\n";
        $bound{$l} = { body => CWF::ReportPreserve::body_bound($report{$l}) };
    }
    my ($octets, $why) = CWF::TaskState::compose_round(family => 'plan', task => 7, letter => 'b',
        version => '2.2', limit => 3,
        lenses => [map { ($state{$_} // '') =~ /\A(?:counted|minor|important)\z/
                             ? [$_, 'findings', { count => 1, security => [], %{ $bound{$_} // {} } }]
                             : [$_, $state{$_} // 'no findings'] } @LENSES]);
    die "compose_round: $why" unless defined $octets;
    write_file("$repo/$dir/round", $octets);
    write_file("$repo/$dir/$_.md", $report{$_}) for sort keys %report;
    my ($sha, $swhy) = CWF::Seal::seal_review(task(), 'b', $dir, head(), $stub);
    die "seal_review: $swhy" unless $sha;
    return $dir;
}
my $BCP = 'Task 7: Complete requirements plan phase';
# Flag finding robustness-1 of the b- round in $dir.
sub flag {
    my ($dir, $res, $uid) = @_;
    my ($o, $why) = CWF::TaskState::compose_resolutions(task => 7, letter => 'b', key => $dir =~ s{.*/}{}r,
        flags => [['robustness', CWF::TaskState::finding_key('robustness-1'), $res, $uid]]);
    die "compose_resolutions: $why" unless defined $o;
    write_file("$repo/$dir/resolutions", $o);
    git('add', "$dir/resolutions");
}

subtest 'TC-10: the other causes' => sub {
    repo();
    waive();
    write_file("$repo/lib/new.pm", "1\n");
    refused(qr/untracked files under review \(1 paths: lib\/new\.pm/, 'untracked work', '-m', $CP);
    unlink "$repo/lib/new.pm";
    accepted('untracked work removed', '-m', $CP);
    round($LENSES[0] => 'findings');
    refused(qr/close 'b' \x{2014} the last round has unresolved findings/, 'an unflagged finding', '-m', $BCP);
    for my $i (1, 2) {
        write_file("$repo/$T/$F{b}", phase('Finished', '2.2', "v$i\n"));
        git('add', "$T/$F{b}");
        accepted("work $i", '-m', "Task 7: b work $i");
        round($LENSES[0] => 'findings');
    }
    refused(qr/the round limit is reached/, 'an owner condition at the limit', '-m', $BCP);
    waive('b');
    accepted('after the owner waives', '-m', $BCP);
    reads_closed('b', 'TC-17');
};

subtest 'findings at the round limit are flagged first' => sub {
    repo();
    round(robustness => 'counted');
    for my $i (1, 2) {
        write_file("$repo/$T/$F{b}", phase('Finished', '2.2', "v$i\n"));
        git('add', "$T/$F{b}");
        accepted("work $i", '-m', "Task 7: b work $i");
        round(robustness => 'counted');
    }
    refused(qr/close 'b' \x{2014} the last round has unflagged findings at the round limit/, 'an unflagged one',
            '-m', $BCP);
};

# Through the hook, which loads only the modules its check names.
subtest 'a first round of minor fixes closes its phase (Task 338)' => sub {
    repo();
    flag(round(robustness => 'important'), 'applied');
    my $err = refused(qr/unresolved findings \(finding-unresolved, route fix: robustness-1 is important\)/,
                      'an important fix', '-m', $BCP);
    like($err, qr/route: .*apply the fixes, .*run a review round/, '...and the route is to fix it');
    repo();
    flag(round(robustness => 'minor'), 'applied');
    write_file("$repo/$T/$F{b}", phase('Finished', '2.2', "early\n"));
    git('add', "$T/$F{b}");
    $err = refused(qr/work changed since the last review/, 'a fix made too early', '-m', $BCP);
    like($err, qr/route: .*run a review round/, '...and it is sent to another round');
    write_file("$repo/$T/$F{b}", phase('Finished', '2.2'));
    git('add', "$T/$F{b}");
    accepted('a minor fix', '-m', $BCP);
    reads_closed('b', 'below the limit');
};

subtest 'closed by the flags of its own round' => sub {
    repo();
    my $dir;
    for my $i (1 .. 3) {
        write_file("$repo/$T/$F{b}", phase('Finished', '2.2', "v$i\n"));
        git('add', "$T/$F{b}");
        accepted("work $i", '-m', "Task 7: b work $i");
        $dir = round(robustness => 'counted');
    }
    flag($dir, 'applied');
    accepted('an agent close at the round limit', '-m', $BCP);
    reads_closed('b', 'an agent close');
    my $closed = head();
    waive('c');
    is_deeply([CWF::Seal::phase_close_state(task(), $F{b})], [$closed, undef],
              "a later phase's waiver leaves it closed");

    repo();
    my $uid = 'AAAAAAAAAAAAAAAAAAAAAA';
    my $entry = "# Backlog\n\n## Task: Later\n\n### UID: $uid\n### Task-Type: chore\n### Priority: Low\n"
              . "### Status: Identified\n\nText.\n";
    write_file("$repo/BACKLOG.md", $entry);
    flag(round(robustness => 'counted'), 'backlog', $uid);
    my $err = refused(qr/unresolved findings/, 'a backlog entry on disk only', '-m', $BCP);
    like($err, qr/route: .*BACKLOG\.md/, '...and the route names BACKLOG.md');
    git('add', 'BACKLOG.md');
    accepted('the entry committed too', '-m', $BCP);
    reads_closed('b', 'a backlog flag');
    $closed = head();
    write_file("$repo/BACKLOG.md", "# Backlog\n");
    accepted('the entry retired', '-a', '-m', 'retire');
    is_deeply([CWF::Seal::phase_close_state(task(), $F{b})], [$closed, undef], '...leaves it closed');
};

# git commit -v through an editor that types $_[0] over the first, empty line.
sub typed {
    my ($subject) = @_;
    write_file("$home/editor", "#!/bin/sh\n{ printf '%s\\n' '$subject'; tail -n +2 \"\$1\"; } > \"\$1.n\" && mv \"\$1.n\" \"\$1\"\n",
               0700);
    $ENV{GIT_EDITOR} = "$home/editor";
    return '-v';
}

subtest 'ways past the check (f- round 1)' => sub {
    repo();
    waive();
    change();
    refused($UNREVIEWED, 'a subject typed into git commit -v', typed($CP));
    write_file("$repo/$T/h-implementation-exec.md", phase('Finished', '2.2'));
    git('add', $T);
    my $one = qr/close 'f' \x{2014} the commit must hold f-implementation-exec\.md alone for this step; it holds /;
    refused(qr/$one.*f-imp.*, .*h-imp/, 'a second phase file with the same name', '-m', $CP);
    git('rm', '-qf', "$T/h-implementation-exec.md");
    my $decoy = 'implementation-guide/7-bugfix-a/h-implementation-exec.md';    # sorts before the real one
    write_file("$repo/$decoy", phase('Finished', '2.2'));
    git('add', $decoy);
    refused(qr/holds 2 directories for task 7/, 'one in a second directory', '-m', $CP);
    git('rm', '-qf', $decoy);
    git('mv', "$T/$F{f}", "$T/h-implementation-exec.md");
    refused(qr/$one.*h-imp/, 'the phase file under another letter', '-m', $CP);
    git('mv', "$T/h-implementation-exec.md", "$T/$F{f}");
    for my $to ("$T/f-implementation-exec2.md", "$T/old/$F{f}") {
        mkdir "$repo/$T/old";
        git('mv', "$T/$F{f}", $to);
        refused(qr/${one}none/, "the phase file moved to $to", '-m', $CP);
        git('mv', $to, "$T/$F{f}");
    }
    git('rm', '-q', '--cached', "$T/$F{f}");
    refused(qr/${one}none/, 'the phase file removed', '-m', $CP);
    git('add', "$T/$F{f}");
    accepted('the work itself', '-m', 'work');
    waive();
    accepted('git commit -v once waived', typed($CP));
    is(git('log', '-1', '--format=%s'), $CP, '...with exactly that subject');
    reads_closed('f', 'git commit -v');

    change("3\n");
    my $away = Cwd::abs_path(tempdir(CLEANUP => 1));
    for my $to ("$away/guide", "$repo/elsewhere") {
        rename "$repo/implementation-guide", $to or die "rename: $!";
        symlink $to, "$repo/implementation-guide" or die "symlink: $!";
        refused(qr/implementation-guide on disk is a link/, "the task directory linked to $to", '-m', $CP);
        unlink "$repo/implementation-guide";
        rename $to, "$repo/implementation-guide" or die "rename: $!";
    }
    accepted('the directory put back', '-m', 'work');

    ready();
    accepted('a good squash through git commit -v', typed('Task 7: X'));
    delete $ENV{GIT_EDITOR};
};

subtest 'TC-11: every form of commit' => sub {
    repo();
    waive();
    write_file("$repo/lib/x.pm", "2\n");
    refused($UNREVIEWED, '-a', '-a', '-m', $CP);
    git('checkout', '--', 'lib/x.pm');
    accepted('-a, clean', '-a', '-m', $CP);
    my $ok = head();
    change();
    refused($UNREVIEWED, '--amend', '--amend', '-m', $CP);
    accepted('unreviewed work in HEAD', '-m', 'work');
    git('checkout', $ok, '--', 'lib/x.pm');    # the index and the disk now look reviewed
    write_file("$repo/$T/$F{f}", phase('Finished', '2.2', "more\n"));
    refused($UNREVIEWED, 'a pathspec hiding work in HEAD', '-m', $CP, '--', "$T/$F{f}");
    accepted('the reviewed index itself', '-a', '-m', $CP);

    git('checkout', '-q', '-b', 'side');
    write_file("$repo/lib/side.pm", "1\n");
    git('add', 'lib/side.pm');
    accepted('side work', '-m', 'side');
    git('checkout', '-q', 'feature/7-x');
    my $h = head();
    my ($rc, undef, $err) = run_cmd({}, 'git', 'merge', '-q', '--no-ff', '-m', $CP, 'side');
    ok($rc != 0 && head() eq $h, 'a merge commit with the subject: refused');
    like($err, qr/work changed since .*lib\/side\.pm/, '...with its cause');
    git('merge', '--abort');
    git('merge', '-q', '--no-ff', '-m', 'a plain merge', 'side');
    isnt(head(), $h, 'a plain merge: accepted');
};

subtest 'TC-12, TC-13: records and files the commit does not hold' => sub {
    my $differ = qr/close 'b' \x{2014} the phase file or its review records differ/;
    repo();
    my $dir = round();
    my $round = must_read_text("$repo/$dir/round");
    write_file("$repo/$dir/round", $round . "x\n");
    refused($differ, 'an unstaged record change', '-m', $BCP);
    for my $flag (qw(assume-unchanged skip-worktree)) {
        git('update-index', "--$flag", "$dir/round");
        refused($differ, "the same under $flag", '-m', $BCP);
        git('update-index', "--no-$flag", "$dir/round");
    }
    write_file("$repo/$dir/round", $round);
    write_file("$repo/$dir/resolutions", "x\n");
    refused($differ, 'an untracked record', '-m', $BCP);
    write_file("$repo/.git/info/exclude", "resolutions\n");
    refused($differ, 'an ignored, untracked record', '-m', $BCP);
    unlink "$repo/.git/info/exclude";
    my @ita = (undef, qw(assume-unchanged skip-worktree));
    for my $flag (@ita) {
        git('add', '-N', "$dir/resolutions");
        git('update-index', "--$flag", "$dir/resolutions") if $flag;
        refused($differ, 'a record added with -N' . ($flag ? " under $flag" : ''), '-m', $BCP);
        git('update-index', '--force-remove', "$dir/resolutions");
    }
    unlink "$repo/$dir/resolutions";
    accepted('records as committed', '-m', $BCP);
    reads_closed('b', 'TC-17');

    waive();
    write_file("$repo/lib/new.pm", "1\n");
    for my $flag (@ita) {
        git('add', '-N', 'lib/new.pm');
        git('update-index', "--$flag", 'lib/new.pm') if $flag;
        refused(qr/untracked files under review .*lib\/new\.pm/,
                'a file under review added with -N' . ($flag ? " under $flag" : ''), '-m', $CP);
        git('update-index', '--force-remove', 'lib/new.pm');
    }
    unlink "$repo/lib/new.pm";
    rename "$repo/lib/x.pm", "$repo/lib/moved.pm" or die;
    git('add', '-N', 'lib/moved.pm');
    refused(qr/untracked files under review .*lib\/moved\.pm/, 'a file moved, then added with -N', '-m', $CP);
    git('update-index', '--force-remove', 'lib/moved.pm');
    rename "$repo/lib/moved.pm", "$repo/lib/x.pm" or die;
    accepted('the file moved back', '-m', $CP);
};

subtest 'TC-14 to TC-16: which task, which subject, which header' => sub {
    repo();
    my $other = 'implementation-guide/7-bugfix-y';
    write_file("$repo/$other/$F{f}", phase('Finished', '2.2'));
    git('add', $other);
    accepted('a second directory for the number', '-m', 'work');
    waive();
    refused(qr/holds 2 directories for task 7/, 'a checkpoint with two directories', '-m', $CP);
    git('rm', '-rq', $other);
    accepted('one directory again', '-m', 'work');
    waive();
    accepted('...and its checkpoint', '-m', $CP);

    change();
    my $quotes = qr/^  route: if the message only quotes that subject, reword the line; otherwise /m;
    my @words = split / /, $CP;
    for my $i (1 .. $#words) {
        my $err = refused($UNREVIEWED, "a subject folded after '$words[$i - 1]'",
                          '-m', "@words[0 .. $i - 1]\n@words[$i .. $#words]");
        unlike($err, $quotes, '...with the plain route');
    }
    like(refused($UNREVIEWED, 'a subject quoted in the body', '-m', "work\n\n$CP"), $quotes, '...and how to reword it');
    accepted('the quote reworded', '-m', "work\n\nThis is not '$CP'");
    git('reset', '-q', '--soft', 'HEAD~1');
    write_file("$home/msg", "# a note\n$CP\n");
    refused($UNREVIEWED, 'a subject behind a comment', '--cleanup=strip', '-F', "$home/msg");
    my $scissors = '# ' . '-' x 24 . ' >8 ' . '-' x 24;
    write_file("$home/msg", "$scissors\n$CP\n");
    refused($UNREVIEWED, 'a subject below a scissors line', '--cleanup=strip', '-F', "$home/msg");
    write_file("$home/msg", "Task 7: Complete implementation\n$scissors\nexec phase\n");
    refused($UNREVIEWED, 'a folded subject around one', '--cleanup=strip', '-F', "$home/msg");
    write_file("$home/msg", "; a note\n$CP\n");
    {
        my ($h, $rc, undef, $err) = (head(), run_cmd({}, 'git', '-c', 'core.commentChar=;', 'commit', '-q',
                                                      '--allow-empty', '--cleanup=strip', '-F', "$home/msg"));
        ok($rc != 0 && head() eq $h, 'a subject behind another comment character: refused');
        like($err, $UNREVIEWED, '...with its cause');
    }
    accepted('the work itself', '-m', 'work');
    waive();
    accepted('the folded subject once waived', '-m', "Task 7: Complete implementation\nexec phase");
    reads_closed('f', 'TC-17');

    repo('2.1');
    accepted("a v2.1 task's checkpoint", '-m', $CP);
    git('rm', '-q', '--cached', "$T/$F{f}");
    accepted('...and with no phase file', '-m', $CP);
    git('add', "$T/$F{f}");
    write_file("$repo/$T/$F{a}", phase('Finished', '2.2'));
    git('add', "$T/$F{a}");
    write_file("$repo/$T/$F{a}", phase('Finished', '2.1'));
    refused(qr/close 'f' \x{2014} .*a-task-plan\.md reads 2\.2 in this commit/, 'a 2.2 header staged, 2.1 on disk', '-m', $CP);
};

# Task 7 closed on its checkpoints branch, then soft-reset to its base: ready to squash.
sub ready {
    my ($version) = @_;
    repo($version, 'Finished');
    waive('j') if ($version // '2.2') eq '2.2';
    git('branch', 'feature/7-x-checkpoints');
    git('reset', '-q', '--soft', 'main');
    return;
}

subtest 'TC-18 to TC-21: the squash' => sub {
    ready();
    my $squash = qr/refusing to squash task 7 \x{2014} /;
    refused(qr/${squash}it looks like a squash commit but is not one \(its subject/, 'a wrong subject', '-m', 'all done');
    refused(qr/${squash}.*CwF-Seal trailer/, 'a seal trailer', '-m', "Task 7: X\n\nCwF-Seal: waiver");
    change();
    refused(qr/${squash}its tree differs from its checkpoints branch/, 'another tree', '-m', 'Task 7: X');
    change("1\n");
    my $plan = must_read_text("$repo/$T/$F{a}");
    write_file("$repo/$T/$F{a}", phase('Finished', '2.1'));
    git('add', "$T/$F{a}");
    refused(qr/${squash}its tree differs/, 'downgraded headers', '-m', 'Task 7: X');
    write_file("$repo/$T/$F{a}", $plan);
    git('add', "$T/$F{a}");

    my $tip = git('rev-parse', 'feature/7-x-checkpoints');
    git('branch', '-q', '-D', 'feature/7-x-checkpoints');
    my $none = qr/${squash}task 7 has no local checkpoints branch/;
    my $err = refused($none, 'no checkpoints branch', '-m', 'Task 7: X');
    like($err, qr/last checkpoint commit \(`git reflog` shows it\).*Step 10/, '...and a route');
    git('branch', 'feature/7-x-checkpoints', 'main');
    refused(qr/${squash}its tree differs/, 'a checkpoints branch at HEAD', '-m', 'Task 7: X');
    my $bare = git('commit-tree', '-m', 'unrelated', git('write-tree'));
    git('branch', '-q', '-f', 'feature/7-x-checkpoints', $bare);
    refused(qr/${squash}/, 'an unrelated commit with the same tree', '-m', 'Task 7: X');

    # The route, step by step: back to the last checkpoint commit, then Step 10 again.
    git('branch', '-q', '-D', 'feature/7-x-checkpoints');
    git('reset', '-q', '--soft', $tip);
    git('branch', 'feature/7-x-checkpoints');
    git('reset', '-q', '--soft', 'main');
    accepted('the route followed', '-m', 'Task 7: X');
    reads_closed($_, 'TC-17, squashed') for qw(b f);

    # No a-task-plan.md anywhere: nothing shows a task before v2.2.
    ready('2.1');
    git('rm', '-q', '--cached', "$T/$F{a}");
    git('branch', '-q', '-f', 'feature/7-x-checkpoints',
        git('commit-tree', '-p', 'main', '-m', 'no plan', git('write-tree')));
    refused($squash, 'a history with no a-task-plan.md', '-m', 'Task 7: X');

    ready();
    git('branch', '-q', '-D', 'feature/7-x-checkpoints');
    my $all = git('write-tree');
    git('read-tree', 'main');
    write_file("$repo/docs/7-chore-x/note.md", "x\n");
    git('add', 'docs');
    accepted('a planted directory elsewhere', '-m', 'docs');
    git('add', $T);
    refused($none, 'a planted directory does not switch the check off', '-m', 'Task 7: X');
};

subtest '347 TC-19, TC-20: a squash or checkpoint that carries an added acceptance' => sub {
    local $CWF::ReportPreserve::HOME_OF = sub { $home };
    my $line = "0123456789abcdef\t:message:0123456789abcdef\tgeneric";
    for my $version ('2.2', '2.1') {
        ready($version);
        trust_ledger($repo);
        write_file("$repo/.privgrep-allow", "$line forged\n");
        git('add', '.privgrep-allow');
        refused(qr/refusing to squash task 7/, "$version: an entry the ledger lacks", '-m', 'Task 7: X');
        unlink "$repo/.privgrep-allow";
        git('rm', '-q', '--cached', '.privgrep-allow');
        my ($ok, $why) = CWF::Privacy::record_acceptance($repo, [$line]);
        ok($ok, "$version: the owner accepts the message") or diag $why;
        accepted("$version: the squash with it", '-m', 'Task 7: X');
        next unless $version eq '2.2';
        my $later = sub { CWF::Seal::verify_squash($repo, head(), undef, past => 1) };
        is($later->(), undef, 'and it verifies later');
        # As with the hooks off: no check at the commit, so the next start is the last to see it.
        write_file("$repo/.privgrep-allow", "$line\nfedcba9876543210\t**\tforged\n");
        git('add', '.privgrep-allow');
        git('-c', 'core.hooksPath=/dev/null', 'commit', '-q', '--amend', '--no-edit');
        like($later->(), qr/an acceptance that the owner's ledger does not hold/, 'a forged entry in it does not');
        git('reset', '-q', '--hard', 'HEAD@{1}');
        is($later->(), undef, 'the same squash without it does');
    }
    repo();
    trust_ledger($repo);
    waive('f');
    CWF::Privacy::record_acceptance($repo, [$line]);
    accepted('a checkpoint with it', '-m', $CP);
    reads_closed('f', 'the checkpoint');
};

subtest 'TC-22: squashes and merges left alone' => sub {
    ready('2.1');
    accepted("a v2.1 task's squash", '-m', 'Task 7: X');
    ready('2.1');
    git('symbolic-ref', 'HEAD', 'refs/heads/fresh');
    my ($rc, undef, $err) = commit('-m', 'Task 7: X');
    is($rc, 0, '...and on an unborn branch') or diag $err;

    ready();
    accepted('a good squash', '-m', 'Task 7: X');
    git('checkout', '-q', '-b', 'other', 'main');
    write_file("$repo/other.md", "x\n");
    git('add', 'other.md');
    accepted('other work', '-m', 'other');
    git('merge', '-q', '--no-ff', '-m', 'bring in task 7', 'feature/7-x');
    ok(-e "$repo/$T/$F{j}", 'a --no-ff merge bringing in a squash: accepted');
    git('checkout', '-q', '-b', 'third', 'main');
    write_file("$repo/third.md", "x\n");
    git('add', 'third.md');
    accepted('third work', '-m', 'third');
    git('checkout', '-q', '-b', 'octopus', 'main');
    write_file("$repo/four.md", "x\n");
    git('add', 'four.md');
    accepted('fourth work', '-m', 'four');
    git('merge', '-q', '-m', 'octopus', 'third', 'feature/7-x');
    is(scalar(split ' ', git('log', '-1', '--format=%P')), 3, 'an octopus merge: accepted');

    repo();
    my $sub = "$T/7.1-chore-y";
    write_file("$repo/$sub/$F{$_}", phase('Finished', '2.2')) for qw(a j);
    git('add', $sub);
    accepted("a subtask's squash", '-m', 'Task 7.1: Y');
};

subtest 'TC-23 to TC-25: format changes' => sub {
    my $f = "$T/$F{f}";
    for my $case (['removed', undef, qr/none/], ['set to 2.1', '2.1', qr/2\.1/], ['set to an unknown one', '9.9', qr/9\.9/]) {
        my ($name, $v, $shown) = @$case;
        repo();
        write_file("$repo/$f", phase('Finished', $v));
        refused(qr/refusing the format change of task 7 \x{2014} .*f-implementation-exec\.md.*$shown/, "a version $name",
                '-a', '-m', 'work');
        write_file("$repo/$f", phase('Testing', '2.2'));
        accepted("$name: the header left alone", '-a', '-m', 'work');
    }
    repo();
    unlink "$repo/$f";
    symlink 'g-testing-exec.md', "$repo/$f" or die;
    refused(qr/format change of task 7 .*not a regular file/, 'a symlink', '-a', '-m', 'work');

    repo();
    write_file("$repo/$f", phase('Finished', '2.3'));
    git('add', $f);
    ok((CWF::Seal::commit_refusal($repo, "work\n"))[0], 'an unknown 2.3: refused');
    {
        no warnings 'redefine';
        my $was = \&CWF::TaskState::keeps_rounds;
        local *CWF::TaskState::keeps_rounds = sub { $was->($_[0] eq '2.3' ? '2.2' : $_[0], $_[1]) };
        is_deeply([CWF::Seal::commit_refusal($repo, "work\n")], [], 'a newer format that keeps rounds: accepted');
    }

    repo();
    git('mv', "$T/$F{a}", 'plan.md');
    accepted('the plan moved away', '-m', 'work');
    write_file("$repo/$T/$F{$_}", phase('Finished', '2.1')) for qw(b c e f g j);
    my $format = qr/format v2\.2 but its headers read v2\.1/;
    refused(qr/close 'f' \x{2014} .*$format/, 'then a downgraded checkpoint', '-a', '-m', $CP);
    git('commit', '-q', '--no-verify', '-a', '-m', $CP);
    ok(!eval { CWF::Seal::phase_close_state(task(), $F{f}); 1 } && $@ =~ $format, 'made past the hook: not read as closed');
};

subtest 'TC-26: the helpers through the hook' => sub {
    repo();
    waive('b');
    write_file("$repo/$T/$F{b}", phase('Finished', '2.2', "FR1\n"));
    my @by = '--co-developed-by=Test Model test-model';
    my $run = sub {
        my ($name, @cmd) = @_;
        my ($rc, $out, $err) = run_cmd({}, "$ROOT/$HELPERS/$cmd[0]", @cmd[1 .. $#cmd]);
        is($rc, 0, $name) or diag $out, $err;
    };
    $run->('cwf-seal work, Status Finished', 'cwf-seal', 'work', '7', 'b', @by);
    ok(round(), 'the round seals');
    $run->('cwf-checkpoint-commit b', 'cwf-checkpoint-commit', '7', 'b', 'why', @by);
    reads_closed('b', 'b-');
    waive();
    $run->('cwf-checkpoint-commit f', 'cwf-checkpoint-commit', '7', 'f', 'why', @by);
    reads_closed('f', 'f-');
    # Its Status line alone may change in the commit that closes a plan phase.
    write_file("$repo/$T/$F{c}", phase('In Progress', '2.2'));
    git('add', $T);
    accepted('c- in progress', '-m', 'work');
    waive('c');
    write_file("$repo/$T/$F{c}", phase('Finished', '2.2'));
    accepted('c- closed with its Status line', '-a', '-m', 'Task 7: Complete design plan phase');
    reads_closed('c', 'c-');
};

subtest 'TC-27, TC-32: commits left alone' => sub {
    repo();
    accepted('a task with no directory', '-m', 'Task 9999: Complete implementation exec phase');
    accepted("$_- has no gate", '-m', "Task 7: Complete $_") for 'task plan phase', 'testing plan phase';
    git('symbolic-ref', 'HEAD', 'refs/heads/fresh');
    git('rm', '-q', '--cached', "$T/$F{j}");
    my ($rc, undef, $err) = commit('-m', 'first');
    is($rc, 0, 'a first commit that adds phase files') or diag $err;

    SKIP: {
        skip 'root reads every file', 7 if $> == 0;
        repo();
        waive();
        chmod 0, "$repo/$T/$F{c}";
        change();
        accepted('a work commit with an unreadable phase file', '-m', 'Task 7: work');
        waive();
        chmod 0600, "$repo/$T/$F{c}";
        chmod 0, "$repo/$T/$F{f}";
        refused(qr/close 'f' \x{2014} the check could not run: git hash-object/, 'a checkpoint whose own file is unreadable',
                '-m', $CP);
        chmod 0600, "$repo/$T/$F{f}";
    }
    repo();
    waive();
    write_file("$repo/$T/$F{c}", phase('Finished', '9.9'));
    refused(qr/close 'f' \x{2014} the check could not run: .*format version/, 'TC-31: a checkpoint when format detection fails',
            '-m', $CP);
    write_file("$repo/$T/$F{c}", phase('Finished', '2.2'));
    accepted('...and once the header is known', '-m', $CP);

    repo();
    waive();
    git('config', '--unset', 'user.name');
    git('config', '--unset', 'user.email');
    git('config', 'user.useConfigOnly', 'true');
    my ($rc2, undef, $err2) = run_cmd({}, 'git', '-c', 'user.name=T', '-c', 'user.email=t@example.com',
                                      'commit', '-q', '--allow-empty', '-m', $CP);
    is($rc2, 0, 'an identity given with -c only') or diag $err2;
};

subtest 'TC-31, TC-34, TC-36: failures and odd names' => sub {
    repo();
    waive();
    {
        no warnings 'redefine';
        local *CWF::Seal::commit_closed_refusal = sub { die "boom\n" };
        my @r = CWF::Seal::commit_refusal($repo, "$CP\n");
        like($r[1] // '', qr/the check could not run: boom/, 'a die in the judgement refuses');
        is_deeply([CWF::Seal::commit_refusal($repo, "work\n")], [], '...a checkpoint only');
    }
    write_file("$repo/.git/index.lock", '');
    my @r = CWF::Seal::commit_refusal($repo, "$CP\n");
    like($r[1] // '', qr/index\.lock/, "a held index lock: git's own message");
    my $pid = fork // die;
    if (!$pid) { select undef, undef, undef, 0.4; unlink "$repo/.git/index.lock"; require POSIX; POSIX::_exit(0) }
    is_deeply([CWF::Seal::commit_refusal($repo, "$CP\n")], [], 'a lock released in time: accepted');
    waitpid $pid, 0;

    my $odd = "lib/a b'\"\$(touch pwned)\e.pm";
    write_file("$repo/$odd", "1\n");
    git('add', 'lib');
    accepted('an odd name as work', '-m', 'work');
    my $err = refused(qr/work changed .*lib\/a b/, 'an odd name under review', '-m', $CP);
    unlike($err, qr/\e/, '...printed without its escape byte');
    ok(!-e "$repo/pwned", '...and nothing in it ran');
};

subtest 'TC-28, TC-33: the helper' => sub {
    repo();
    waive();
    write_file("$home/msg", "$CP\n");
    my $check = sub { return run_cmd({}, "$INSTALL/$HELPERS/$CHECK", @_) };
    is(($check->("--message=$home/msg"))[0], 0, 'exit 0: accepted');
    change();
    my ($rc, undef, $err) = $check->("--message=$home/msg");
    is($rc, 1, 'exit 1: refused');
    like($err, qr/\A$CHECK: refusing to close 'f' \x{2014} .*\n  route: .*\n\z/, 'the cause and the route');
    is(($check->("--message=$home/none"))[0], 2, 'exit 2: no message file');
    is(($check->())[0], 2, 'exit 2: no option');
    is(($check->("--message=$home/msg", '--force'))[0], 2, 'exit 2: any other option');
    change("1\n");
    for my $file ("$HELPERS/$CHECK", '.cwf/lib/CWF/Backlog.pm') {
        my $was = must_read_text("$INSTALL/$file");
        write_file("$INSTALL/$file", $was =~ s/\n/\n# edited\n/r, 0700);
        is(($check->("--message=$home/msg"))[0], 2, "exit 2: $file modified");
        my ($crc) = commit('-m', $CP);
        isnt($crc, 0, '...and the commit is refused');
        write_file("$INSTALL/$file", $was, 0700);
    }
    accepted('both restored', '-m', $CP);
};

chdir $orig;
done_testing;
