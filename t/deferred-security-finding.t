#!/usr/bin/env perl
# A security finding deferred to the backlog (Task 340, c- D3 and D4; e- TC-7 to
# TC-11): when its phase closes, when its task finishes, and that what was closed
# before the rule stays closed. The recorder's early refusals (TC-12) are in
# t/cwf-record-finding-resolution.t and t/limit-decision-agreement.t.
use strict;
use warnings;
use utf8;
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib", "$FindBin::Bin/lib";
use Test::More;
use File::Temp qw(tempdir);
use Cwd ();
use CWFTest::Fixtures qw(write_file must_read_text run_cmd isolate_git);
use CWF::Seal ();
use CWF::TaskState ();
CWFTest::Fixtures::tap_utf8();
plan skip_all => 'git not available' unless CWFTest::Fixtures::have_git();

my $HELPERS = Cwd::realpath("$FindBin::Bin/../.cwf/scripts/command-helpers");
my $home = tempdir(CLEANUP => 1);
local %ENV = %ENV;
isolate_git($home);
$CWF::Seal::HOME = $home;
my $orig = Cwd::getcwd();
END { chdir $orig if defined $orig }
my $stub = tempdir(CLEANUP => 1);
write_file("$stub/cwf-privacy-check", "#!/bin/sh\nexit 0\n", 0755);

my $T   = 'implementation-guide/7-feature-x';
my $SUB = "$T/7.1-chore-y";
my $BCP = 'Task 7: Complete requirements plan phase';
my ($U, $U2) = ('A' x 22, 'B' x 22);
my %F = (a => 'a-task-plan.md', b => 'b-requirements-plan.md', f => 'f-implementation-exec.md', j => 'j-retrospective.md');
my $repo;
sub git { my ($rc, $out, $err) = run_cmd({}, 'git', @_); die "git @_: $rc $err" if $rc; chomp $out; $out }
sub head { git('rev-parse', 'HEAD') }
sub task { return { full_path => "$repo/$T", num => '7' } }
sub phase { my ($status, $body) = @_;
    return "# X\n" . ($body // '') . "\n## Task Reference\n- **Template Version**: 2.2\n\n## Status\n**Status**: $status\n" }
sub commit_it { git('add', '-A'); git('commit', '-q', '--allow-empty', '-m', $_[0] // 'work') }

sub entry { my ($uid, $impact) = @_;
    return "\n## Task: Entry $uid\n\n### UID: $uid\n" . ($impact ? "### Security-Impact: $impact\n" : '')
         . "### Task-Type: chore\n### Priority: Low\n\nText.\n" }
sub backlog { write_file("$repo/BACKLOG.md", "# Backlog\n" . join '', @_); git('add', 'BACKLOG.md') }

sub repo {
    $repo = Cwd::abs_path(tempdir(CLEANUP => 1));
    chdir $repo or die;
    git('init', '-q', '-b', 'main');
    git('config', 'user.email', 't@example.com');
    git('config', 'user.name', 'T');
    git('config', 'commit.gpgSign', 'false');
    write_file("$repo/lib/x.pm", "1\n");
    commit_it('base');
    CWFTest::Fixtures::baseline_line($repo);
    git('checkout', '-q', '-b', 'feature/7-x');
    write_file("$repo/$T/$F{$_}", phase('Finished')) for keys %F;
    commit_it('task 7');
}

my @LENSES = map { lc } @{ CWF::TaskState::expected_lenses('b', 7) };
my $n = 0;
# The b- round files of task $o{num}, %{$o{state}} giving a lens its finding count
# (undef: findings that cannot be counted). Returns the directory.
sub round_files {
    my (%o) = @_;
    my $num = $o{num} // 7;
    my $dir = ($o{at} // $T) . '/plan-reviews/requirements/' . sprintf('0123456789ab-%d', 1797000000 + ++$n);
    my ($octets, $why) = CWF::TaskState::compose_round(family => 'plan', task => $num, letter => 'b',
        version => '2.2', limit => 3,
        lenses => [map { !exists $o{state}{$_} ? [$_, 'no findings']
                       : defined $o{state}{$_} ? [$_, 'findings', { count => $o{state}{$_}, security => [] }]
                       : [$_, 'findings'] } @LENSES]);
    die "compose_round: $why" unless defined $octets;
    write_file("$repo/$dir/round", $octets);
    write_file("$repo/$dir/$_.md", "# report\n") for keys %{ $o{state} };
    return $dir;
}
sub round {
    my (%state) = @_;
    my $dir = round_files(state => \%state);
    my ($sha, $why) = CWF::Seal::seal_review(task(), 'b', $dir, head(), $stub);
    die "seal_review: $why" unless $sha;
    return $dir;
}
# Flags: ["security-1", resolution, uid], and [..., 'security'] to designate one.
sub flag {
    my ($dir, @flags) = @_;
    my $key = sub { my ($lens, $label) = ($_[0] =~ s/-\d+\z//r, $_[0]); return ($lens, CWF::TaskState::finding_key($label)) };
    my ($o, $why) = CWF::TaskState::compose_resolutions(task => $dir =~ m{/7\.1-} ? '7.1' : 7, letter => 'b',
        key => $dir =~ s{.*/}{}r, flags => [map { [$key->($_->[0]), $_->[1], $_->[2]] } @flags],
        security => [map { [$key->($_->[0])] } grep { $_->[3] } @flags]);
    die "compose_resolutions: $why" unless defined $o;
    write_file("$repo/$dir/resolutions", $o);
    git('add', '--', $dir);
}
# What the commit hook says of the checkpoint, and what control says.
sub closes { return CWF::Seal::commit_refusal($repo, "$BCP\n") }
sub control {
    my (undef, $out) = run_cmd({}, "$HELPERS/workflow-manager", 'control', '--current-phase=b-requirements-plan', '--task-num=7');
    return $out;
}
my $RATE = qr/backlog-manager modify --uid=$U --security-impact=LEVEL/;

subtest 'TC-7: closing a phase' => sub {
    repo();
    backlog(entry($U));
    commit_it();
    my $dir = round(security => 1);
    flag($dir, ['security-1', 'backlog', $U]);
    my @r = closes();
    like($r[1] // '', qr/deferred to a backlog entry with no security impact/, 'an entry with no impact: the phase stays open');
    like($r[2] // '', $RATE, '...and the route is the command');
    like(control(), qr/\Acontinue\n.*$RATE/, '...which control gives too');
    backlog(entry($U, 'High'));
    is_deeply([closes()], [], 'the entry rated: it closes');

    repo();
    backlog(entry($U));
    commit_it();
    $dir = round(robustness => 1);
    flag($dir, ['robustness-1', 'backlog', $U]);
    is_deeply([closes()], [], 'a finding that is not a security one needs no impact');
    flag($dir, ['robustness-1', 'backlog', $U, 'security']);
    like((closes())[2] // '', $RATE, 'the author says it is one, after the flag: it does');
    backlog(entry($U, 'Low'));
    is_deeply([closes()], [], '...and closes once rated');

    repo();
    backlog(entry($U, 'High'));
    commit_it();
    $dir = round(security => 2);
    flag($dir, ['security-1', 'backlog', $U]);
    like((closes())[1] // '', qr/unresolved findings.*route flag/, 'one deferred, one unanswered: open');
    flag($dir, ['security-1', 'backlog', $U], ['security-2', 'backlog', $U]);
    is_deeply([closes()], [], '...both answered: it closes');

    repo();
    backlog(entry($U, 'High'));
    commit_it();
    flag(round(security => undef), ['security-1', 'backlog', $U]);
    like((closes())[1] // '', qr/unresolved findings.*route owner/, 'a report that cannot be counted: open');
};

subtest 'TC-8: owner, flag, rate, fix' => sub {
    my %rec = (lenses => { security => 'findings' }, lens_detail => { security => { count => 2, security => [] } });
    my $f = sub { { lens => 'security', finding => CWF::TaskState::finding_key("security-$_[0]"), resolution => $_[1], uid => $_[2] } };
    my $uids = { $U => { impact => undef }, $U2 => { impact => 'Low' } };
    my $route = sub { my ($past, @f) = @_; return (CWF::TaskState::_per_finding_route(\%rec, { security => {} }, \@f, $uids, $past))[0] };
    my $unrated = $f->(1, 'backlog', $U);
    is($route->(0, $f->(1, 'raised')), 'owner', 'owner before flag');
    is($route->(0, $unrated, $f->(2, 'raised')), 'owner', 'owner before rate');
    is($route->(0, $f->(1, 'applied'), $f->(2, 'raised')), 'owner', 'owner before fix');
    is($route->(0, $unrated), 'flag', 'flag before rate');
    is($route->(0, $f->(1, 'applied')), 'flag', 'flag before fix');
    is($route->(0, $unrated, $f->(2, 'applied')), 'rate', 'rate before fix');
    is($route->(0, $f->(1, 'backlog', $U2), $f->(2, 'applied')), 'fix', 'fix');
    is($route->(0, map { $f->($_, 'backlog', $U2) } 1, 2), undef, 'nothing left');
    is($route->(1, $unrated, $f->(2, 'backlog', $U2)), undef, 'a phase closed earlier is never sent to rate');
};

# A task whose b- round 1 deferred security-1 to $U and whose round 2 is clean, and
# whose subtask deferred one to $U2; the exec chain waived.
sub finishing {
    repo();
    backlog(entry($U, 'High'), entry($U2, 'Medium'));
    commit_it();
    my $dir = round(security => 1);
    flag($dir, ['security-1', 'backlog', $U]);
    write_file("$repo/$T/$F{b}", phase('Finished', "v2\n"));
    commit_it();
    round();
    write_file("$repo/$SUB/$F{$_}", phase('Finished')) for qw(a j);
    my $sub = round_files(at => $SUB, num => '7.1', state => { security => 1 });
    flag($sub, ['security-1', 'backlog', $U2]);
    commit_it();
    CWF::Seal::seal_waiver(task(), 'j', head());
    return ($dir, $sub);
}
sub retired { my ($uid, $outcome) = @_;
    return "# Changelog\n\n## Task 7: X\n\n### Status: Complete\n### Impact: x\n\n### Retired Backlog Items\n\n"
         . "#### Entry $uid\n<!-- UID: $uid -->\n" . ($outcome ? "<!-- Security-Impact: High; $outcome -->\n" : '') . "\nText.\n" }

subtest 'TC-9: finishing a task' => sub {
    my ($dir, $sub) = finishing();
    my $start = head();
    my $judge = sub {
        my ($name, $re, $change) = @_;
        $change->();
        # After a j seal every change needs a new one; a refusal here needs none.
        CWF::Seal::seal_waiver(task(), 'j', head()) unless $re;
        for my $squash (0, 1) {
            my @r = CWF::Seal::closure(task(), 'j', squash => $squash);
            my $what = "$name, " . ($squash ? 'the squash' : 'j-');
            $re ? like($r[0] // '', $re, "$what: refused") : (is_deeply(\@r, [], "$what: passes") or diag explain \@r);
        }
        if ($re) {
            CWF::Seal::seal_waiver(task(), 'j', head());
            like((CWF::Seal::closure(task(), 'j'))[0] // '', $re, '...a waiver of j- changes nothing');
        }
        git('reset', '-q', '--hard', $start);
    };
    $judge->('both entries there', undef, sub { });
    my $gone = sub { my ($uid, $at) = @_; return qr/no security issue in the backlog.*security-1 of \Q$at\E, UID $uid/ };
    $judge->('an entry deleted', $gone->($U, $dir), sub { backlog(entry($U2, 'Medium')); commit_it() });
    $judge->("the subtask's deleted", $gone->($U2, $sub), sub { backlog(entry($U, 'High')); commit_it() });
    $judge->('an impact taken off', $gone->($U, $dir), sub { backlog(entry($U), entry($U2, 'Medium')); commit_it() });
    $judge->('an impact lowered', undef, sub { backlog(entry($U, 'Low'), entry($U2, 'Medium')); commit_it() });
    for my $r (['fixed', undef], ['not fixed', undef], [undef, $gone->($U, $dir)]) {
        $judge->('retired as ' . ($r->[0] // 'no issue'), $r->[1], sub {
            backlog(entry($U2, 'Medium'));
            write_file("$repo/CHANGELOG.md", retired($U, $r->[0]));
            commit_it();
        });
    }
    backlog(entry($U2, 'Medium'));
    write_file("$repo/CHANGELOG.md", retired($U));
    commit_it();
    like((CWF::Seal::closure(task(), 'j'))[1] // '', qr/<!-- Security-Impact: LEVEL; fixed -->.* below its UID line/,
         '...and the route gives the line to add by hand');
    git('reset', '-q', '--hard', $start);
    (my $renamed = $SUB) =~ s/[^-]+\z/renamed/;
    (my $moved = $sub) =~ s/\A\Q$SUB\E/$renamed/;
    $judge->('the subtask renamed', undef, sub { git('mv', $SUB, $renamed); commit_it() });
    $judge->('the subtask renamed, its entry deleted', $gone->($U2, $moved), sub {
        git('mv', $SUB, $renamed); backlog(entry($U, 'High')); commit_it() });
    $judge->('the subtask renamed, then its flags deleted', qr/cannot be used: resolutions is absent/, sub {
        git('mv', $SUB, $renamed); commit_it(); git('rm', '-q', "$moved/resolutions"); commit_it() });
    $judge->('a backlog that cannot be read', qr/BACKLOG\.md records a security impact and cannot be read/, sub {
        backlog(entry($U, 'High'), entry($U2, 'Medium'), "\n### Security-Impact: Low\n"); commit_it() });
    my $broken = sub { return qr/record of a review round's flags $_[0] \(\Q$_[1]\E/ };
    for my $d ($dir, $sub) {
        $judge->('the flags deleted', $broken->('cannot be used: resolutions is absent', $d),
                 sub { git('rm', '-q', "$d/resolutions"); commit_it() });
        $judge->('the round deleted', $broken->('cannot be used: resolutions is absent', $d),
                 sub { git('rm', '-rq', $d); commit_it() });
    }
    $judge->('the round file deleted', $broken->('cannot be used: round is absent', $dir),
             sub { git('rm', '-q', "$dir/round"); commit_it() });
    $judge->('the flags altered', $broken->('does not verify \(digest-unverified\)', $dir), sub {
        my $f = "$repo/$dir/resolutions";
        write_file($f, must_read_text($f) =~ s/ backlog \S+/ applied/r); commit_it() });
    $judge->('the round altered', $broken->('has a round file that does not verify \(digest-unverified\)', $dir), sub {
        my $f = "$repo/$dir/round";
        write_file($f, must_read_text($f) =~ s/^(\S)/x$1/r); commit_it() });

    # Not committed yet: the files on disk are judged.
    backlog(entry($U2, 'Medium'));
    like((CWF::Seal::closure(task(), 'j'))[0] // '', $gone->($U, $dir), 'deleted on disk only: refused');
};

subtest 'TC-10: records a merge brought in, and an odd path' => sub {
    finishing();
    my $start = head();
    git('checkout', '-q', '-b', 'side', 'HEAD~1');
    my $dir = round_files(state => { security => 1 });
    flag($dir, ['security-1', 'backlog', $U]);
    git('commit', '-qm', 'side');
    git('checkout', '-q', 'feature/7-x');
    git('merge', '-q', '--no-ff', '-m', 'merge', 'side');
    git('rm', '-rq', $dir);
    commit_it();
    like((CWF::Seal::closure(task(), 'j'))[0] // '', qr/resolutions is absent \(\Q$dir\E/, 'from a side branch');

    git('checkout', '-q', '-B', 'side', "$start~1");
    commit_it('side');
    git('checkout', '-q', 'feature/7-x');
    git('reset', '-q', '--hard', $start);
    git('merge', '-q', '--no-ff', '--no-commit', 'side');
    my $evil = round_files(state => { security => 1 });
    flag($evil, ['security-1', 'backlog', $U]);
    git('commit', '-qm', 'merge');
    git('rm', '-rq', $evil);
    commit_it();
    like((CWF::Seal::closure(task(), 'j'))[0] // '', qr/resolutions is absent \(\Q$evil\E/, 'made in the merge itself');

    git('reset', '-q', '--hard', $start);
    my $odd = round_files(at => "$T/caf\x{e9}", state => { security => 1 });
    flag($odd, ['security-1', 'backlog', $U]);
    commit_it();
    like((CWF::Seal::closure(task(), 'j'))[0] // '', qr/names no task or phase/, 'under a name git quotes: found, and refused');
};

subtest 'TC-11: what was closed stays closed' => sub {
    repo();
    backlog(entry($U));
    commit_it();
    flag(round(security => 2), ['security-1', 'backlog', $U]);
    ok(scalar(closes()), 'the commit hook refuses the phase now');
    commit_it($BCP);
    is_deeply([CWF::Seal::phase_close_state(task(), $F{b})], [head(), undef], 'one committed before the rule reads as closed');
    my $said = control();
    unlike($said, qr/--security-impact|record a flag/, '...and control moves on') or diag $said;

    CWF::Seal::seal_waiver(task(), 'j', head());
    like((CWF::Seal::closure(task(), 'j', squash => 1))[0] // '', qr/no security issue in the backlog/, 'the squash is refused now');
    git('branch', 'feature/7-x-checkpoints');
    git('reset', '-q', '--soft', 'main');
    like((CWF::Seal::commit_refusal($repo, "Task 7: X\n"))[1] // '', qr/no security issue in the backlog/, '...by the hook too');
    git('commit', '-qm', 'Task 7: X');
    my $squash = head();
    is(CWF::Seal::verify_squash($repo, $squash, undef, past => 1), undef, 'one made before the rule verifies');
    ok(defined CWF::Seal::verify_squash($repo, $squash, undef), '...only when read as past');
    my $verify = sub { return run_cmd({}, "$HELPERS/checkpoints-branch-manager", 'verify', @_) };
    isnt(($verify->())[0], 0, "the task's own verify stays strict");
    git('checkout', '-q', '-b', 'feature/8-y');
    write_file("$repo/implementation-guide/8-feature-y/$F{a}", phase('In Progress'));
    commit_it('task 8');
    is(CWF::Seal::task_context({ full_path => "$repo/implementation-guide/8-feature-y", num => '8' })->{baseline}, $squash,
       'the next task finds its start');
    my ($rc, $out, $err) = $verify->('7');
    is($rc, 0, "...and another task's verify passes") or diag $out . $err;
};

chdir $orig;
done_testing;
