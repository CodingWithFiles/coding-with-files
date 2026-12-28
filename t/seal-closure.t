#!/usr/bin/env perl
# Seals end to end (Task 324): seal_review, closure and the round count on a
# throwaway repo; b- FR2-FR5, FR8, FR9a and c- D8 (e- TC-16, 18-22, 25, 27, 29-35).
use strict;
use warnings;
use utf8;
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib", "$FindBin::Bin/lib";
use Test::More;
use File::Temp qw(tempdir);
use Cwd ();
use CWFTest::Fixtures qw(write_file run_cmd isolate_git);
use CWFTest::PrivacyFixtures qw(trust_ledger);
use CWF::Privacy ();
use CWF::Seal ();
CWFTest::Fixtures::tap_utf8();
use CWF::TaskState ();
use CWF::Common ();

my $home = tempdir(CLEANUP => 1);
my $repo = Cwd::abs_path(tempdir(CLEANUP => 1));
local %ENV = %ENV;
isolate_git($home);
$CWF::Seal::HOME = $home;
my $orig = Cwd::getcwd();
chdir $repo or die;
sub git { my ($rc, $out) = run_cmd({}, 'git', @_); die "git @_: $rc" if $rc; chomp $out; $out }
git('init', '-q', '-b', 'main');
git('config', '--global', 'user.email', 't@example.com');
git('config', '--global', 'user.name', 'T');
git('config', '--global', 'commit.gpgSign', 'false');
write_file("$repo/lib/x.pm", "1\n");
git('add', '-A');
git('commit', '-qm', 'base');
CWFTest::Fixtures::baseline_line($repo);    # the previous task's squash: the start (Task 326)
my $base = git('rev-parse', 'HEAD');
my $T = 'implementation-guide/7-bugfix-x';
my $tdir = "$repo/$T";
write_file("$tdir/a-task-plan.md", "# P\n\n## Task Reference\n- **Template Version**: 2.2\n"
                                  . "- **Baseline Commit**: $base\n\n## Status\n**Status**: Finished\n");
write_file("$tdir/b-requirements-plan.md", "# B\nFR1\n\n## Status\n**Status**: In Progress\n");
git('add', '-A');
git('commit', '-qm', 'plan');
my $task = { full_path => $tdir, num => '7' };

# A privacy check stub: exit 0, or 1 when $repo/privacy-finding exists.
my $bin = tempdir(CLEANUP => 1);
write_file("$bin/cwf-privacy-check", "#!/bin/sh\n[ -e '$repo/privacy-finding' ] && exit 1\nexit 0\n", 0755);

my @LENSES = map { lc } @{ CWF::TaskState::expected_lenses('b', 7) };
my $n = 0;
# A round directory for phase b with the given lens states, staged; returns its rel path.
sub round {
    my (%state) = @_;
    my $key = sprintf '0123456789ab-%d', 1797000000 + ++$n;
    my $dir = "$T/plan-reviews/requirements/$key";
    my ($octets, $why) = CWF::TaskState::compose_round(family => 'plan', task => 7, letter => 'b',
        version => '2.2', limit => 3,
        lenses => [map { [$_, $state{$_} // 'no findings'] } grep { ($state{$_} // '') ne 'missing' } @LENSES]);
    die "compose_round: $why" unless defined $octets;
    write_file("$repo/$dir/round", $octets);
    write_file("$repo/$dir/$_.md", "# report\n") for grep { ($state{$_} // '') eq 'findings' } @LENSES;
    return $dir;
}
sub seal { my ($dir) = @_; return CWF::Seal::seal_review($task, 'b', $dir, git('rev-parse', 'HEAD'), $bin) }
sub closes { my @r = CWF::Seal::closure($task, 'b'); return !@r }
sub waive {
    my $head = git('rev-parse', 'HEAD');
    CWF::Seal::seal_waiver($task, $_[0] // 'b', $head);
}

subtest 'FR8: old work, one waiver closes (TC-31)' => sub {
    ok(!closes(), 'unsealed plan range refuses');
    waive();
    ok(closes(), 'closes after one waiver');
};

subtest 'FR3(c), FR3(a) (TC-22, TC-20)' => sub {
    write_file("$tdir/b-requirements-plan.md", "# B\nFR1 FR2\n\n## Status\n**Status**: In Progress\n");
    git('commit', '-qam', 'more plan');
    ok(!closes(), 'plan edit after the tip refuses');
    my $dir = round();
    my $end = git('rev-parse', 'HEAD');
    my ($sha, $why) = seal($dir);
    ok($sha, 'seal_review commits') or diag($why);
    is((CWF::Seal::seal_review($task, 'b', $dir, $end, $bin))[0], $sha,
       'a re-run after the seal landed returns that seal (robustness-6)');
    ok(closes(), 'recording a round leaves its range empty');
    is(git('rev-parse', 'HEAD^'), git('log', '-1', '--format=%(trailers:key=CwF-End,valueonly)') =~ s/\s+\z//r,
       'parent is End');
    write_file("$tdir/b-requirements-plan.md", "# B\nFR1 FR2 FR3\n\n## Status\n**Status**: In Progress\n");
    ok(!closes(), 'uncommitted plan edit refuses (TC-27)');
    git('commit', '-qam', 'edit');
    my @r = CWF::Seal::closure($task, 'b');
    like($r[0], qr/work changed/, 'committed plan edit refuses with its cause');
    like($r[1], qr/review round, or the owner runs: ! .*cwf-seal waive 7 b --end=/, 'and both routes');
};

subtest 'FR2: incomplete rounds do not cover (TC-29)' => sub {
    my ($sha) = seal(round($LENSES[1] => 'missing'));
    ok($sha, 'sealed');
    ok(!closes(), 'a missing lens does not cover');
    write_file("$tdir/b-requirements-plan.md", "# B\nv2\n\n## Status\n**Status**: In Progress\n");
    git('commit', '-qam', 'edit');
    seal(round($LENSES[0] => 'error'));
    ok(!closes(), 'an error lens does not cover');
    write_file("$tdir/b-requirements-plan.md", "# B\nv3\n\n## Status\n**Status**: In Progress\n");
    git('commit', '-qam', 'edit');
    my $dir = round($LENSES[0] => 'findings');
    unlink "$repo/$dir/$LENSES[0].md";
    seal($dir);
    ok(!closes(), 'a findings lens with no report does not cover');
};

subtest 'round limit counts every review seal since the newest waiver (TC-19)' => sub {
    my ($class) = CWF::TaskState::third_round_refusal($tdir, 'plan', 'b', "$tdir/b-requirements-plan.md");
    is($class, CWF::TaskState::REFUSAL_ROUND_LIMIT_REACHED(), 'three seals, failing ones included, reach the limit');
    like(CWF::TaskState::round_limit_text($class, { rounds => 3, limit => 3 }, '! x'), qr/owner waives/,
         'names the waiver route');
    # A waiver-kind commit that fails (parent is not its End) lifts no limit.
    my $head = git('rev-parse', 'HEAD');
    my $bad = git('commit-tree', '-p', $head, '-m',
                  "x\n\nCwF-Seal: waiver\nCwF-Phase: b\nCwF-Start: $base\nCwF-End: $base", "$head^{tree}");
    git('update-ref', 'HEAD', $bad);
    ($class) = CWF::TaskState::third_round_refusal($tdir, 'plan', 'b', "$tdir/b-requirements-plan.md");
    is($class, CWF::TaskState::REFUSAL_ROUND_LIMIT_REACHED(), 'a failing waiver lifts no limit (robustness-5)');
    git('update-ref', 'HEAD', $head);
    waive();
    is_deeply([CWF::TaskState::third_round_refusal($tdir, 'plan', 'b', "$tdir/b-requirements-plan.md")], [],
              'the count restarts after a waiver');
};

subtest 'resolutions (TC-30)' => sub {
    write_file("$tdir/b-requirements-plan.md", "# B\nv4\n\n## Status\n**Status**: In Progress\n");
    git('commit', '-qam', 'edit');
    my $dir = round($LENSES[0] => 'findings');
    seal($dir);
    my @r = CWF::Seal::closure($task, 'b');
    like($r[0], qr/unresolved findings.*route flag/, 'an unflagged finding on the tip refuses');
    write_file("$repo/$dir/round", "tampered\n");
    @r = CWF::Seal::closure($task, 'b');
    like($r[0], qr/unresolved findings/, 'a post-seal edit to the round file changes nothing');
    git('checkout', '--', $dir);
};

subtest 'privacy at seal (TC-16)' => sub {
    write_file("$repo/privacy-finding", "x\n");
    my ($sha, $why) = seal(round());
    ok(!$sha, 'refused');
    like($why, qr/cwf-review-round-discard/, 'the route is discard-and-redo');
    unlink "$repo/privacy-finding";
    git('reset', '-q');
};

subtest 'amend rewrites a seal away (TC-32)' => sub {
    waive();
    ok(closes(), 'closed');
    git('commit', '-q', '--amend', '--allow-empty', '-m', 'rewritten');
    ok(!closes(), 'an amended seal no longer covers');
    waive();
    ok(closes(), 'one waiver closes');
};

subtest 'skipped lenses (TC-35)' => sub {
    ok((CWF::Common::parse_skipped('best-practice:no-applicable'))[0], 'best-practice skip accepted');
    is((CWF::Common::parse_skipped('security:no-applicable'))[1], 'unskippable', 'security refused');
};

subtest "g- is not held by f-'s findings (robustness-1)" => sub {
    write_file("$tdir/f-implementation-exec.md", "# F\n\n## Status\n**Status**: In Progress\n");
    write_file("$tdir/g-testing-exec.md", "# G\n\n## Status\n**Status**: In Progress\n");
    git('add', '-A');
    git('commit', '-qm', 'exec');
    my @f = map { lc } @{ CWF::TaskState::expected_lenses('f', 7) };
    my $key = sprintf '0123456789ab-%d', 1797000000 + ++$n;
    my $dir = "$T/changeset-reviews/implementation-exec/$key";
    my ($octets, $why) = CWF::TaskState::compose_round(family => 'changeset', task => 7, letter => 'f',
        version => '2.2', limit => 3, lenses => [map { [$_, $_ eq $f[0] ? 'findings' : 'no findings'] } @f]);
    die "compose_round: $why" unless defined $octets;
    write_file("$repo/$dir/round", $octets);
    write_file("$repo/$dir/$f[0].md", "# report\n");
    my ($sha, $swhy) = CWF::Seal::seal_review($task, 'f', $dir, git('rev-parse', 'HEAD'), $bin);
    ok($sha, 'f sealed with a finding') or diag $swhy;
    like((CWF::Seal::closure($task, 'f'))[0], qr/unresolved findings/, 'f refuses on its own finding');
    is_deeply([CWF::Seal::closure($task, 'g')], [], "g closes on f's tip");
};

subtest 'exec range (TC-33, TC-25, TC-27 squash, TC-18)' => sub {
    my $saved = git('rev-parse', 'HEAD');
    my $claim = "$T/changeset-reviews/testing-exec/0123456789ab-1/security.md";
    write_file("$repo/$claim", "CwF-Seal: waiver\nCwF-Phase: g\nCwF-Start: $base\nCwF-End: $base\n");
    git('add', '--', $claim);
    git('commit', '-qm', 'a report claiming a range');
    is_deeply([CWF::Seal::closure($task, 'g')], [], 'a report claiming a range changes nothing (TC-33)');
    write_file("$repo/lib/y.pm", "1;\n");
    write_file("$repo/.gitignore", "lib/y.pm\n");
    git('add', '-f', 'lib/y.pm', '.gitignore');
    git('commit', '-qm', 'code and an exclusion that covers it');
    my @r = CWF::Seal::closure($task, 'g');
    like($r[0], qr/work changed.*lib\/y\.pm/, 'code under a wider exclusion refuses, naming it (TC-25)');
    @r = CWF::Seal::closure($task, 'g', squash => 1);
    like($r[0], qr/work changed.*lib\/y\.pm/, 'and the squash refuses, naming it (TC-27)');
    waive('g');
    is_deeply([CWF::Seal::closure($task, 'g', squash => 1)], [], 'one waiver clears both');
    my $head = git('rev-parse', 'HEAD');
    my $plan = "# P\n\n## Task Reference\n- **Template Version**: 2.2\n"
             . "- **Baseline Commit**: %s\n\n## Status\n**Status**: Finished\n";
    write_file("$tdir/a-task-plan.md", sprintf($plan, $base));
    is(git('status', '--porcelain', '--', "$T/a-task-plan.md"), '', 'the fixture is a-, line for line');
    write_file("$tdir/a-task-plan.md", sprintf($plan, $head));
    git('commit', '-qam', 'move the baseline');
    @r = CWF::Seal::closure($task, 'g');
    like($r[0], qr/work changed/, 'a moved Baseline Commit line refuses (TC-18)');
    git('reset', '-q', '--hard', $saved);
};

subtest 'the Baseline Commit line does not set the start (TC-34, Task 326)' => sub {
    my $bad = { full_path => $tdir, num => '7' };
    write_file("$tdir/a-task-plan.md", "# P\n\n## Task Reference\n- **Template Version**: 2.2\n"
                                      . "- **Baseline Commit**: " . ('f' x 40) . "\n");
    is(CWF::Seal::task_context($bad)->{baseline}, $base, 'an unreadable line leaves the derived start');
    like((CWF::Seal::closure($bad, 'b'))[0], qr/work changed/, 'and the edit is plan work under review');
    git('checkout', '--', "$T/a-task-plan.md");
};

subtest 'the judgement at a commit (Task 333)' => sub {
    ok(!eval { CWF::Seal::closure($task, 'b', findings => 1); 1 } && $@ =~ /findings without end/, 'findings needs end');
    write_file("$tdir/b-requirements-plan.md", "# B\nv4 again\n\n## Status\n**Status**: In Progress\n");
    git('commit', '-qam', 'edit');
    seal(round($LENSES[0] => 'findings'));
    my $at = sub {
        my ($sha, %o) = @_;
        my $ctx = CWF::Seal::task_context($task);
        return CWF::Seal::closure($task, 'b', end => $sha, %o,
                                  ctx => CWF::Seal::task_context_at($repo, $T, $sha, $ctx->{baseline}));
    };
    my $head = git('rev-parse', 'HEAD');
    is_deeply([$at->($head)], [], 'the work alone is covered');
    like(($at->($head, findings => 1))[0], qr/unresolved findings/, 'the unflagged finding refuses there');
    waive();
    is_deeply([$at->(git('rev-parse', 'HEAD'), findings => 1)], [], 'and not once waived');

    # The closing phase's own Status line is not work; anything else is.
    my $b = "$tdir/b-requirements-plan.md";
    my $text = CWFTest::Fixtures::must_read_text($b);
    write_file($b, $text =~ s/In Progress/Finished/r);
    ok(closes(), 'own Status line, on disk');
    git('commit', '-qam', 'finished');
    is_deeply([$at->(git('rev-parse', 'HEAD'))], [], 'own Status line, at a commit');
    write_file($b, $text =~ s/v4/v5/r);
    ok(!closes(), 'another line of it, on disk');
    git('commit', '-qam', 'edit');
    like(($at->(git('rev-parse', 'HEAD')))[0], qr/work changed/, 'another line of it, at a commit');
    write_file($b, $text =~ s/In Progress/Finished/r);
    my $a = "$tdir/a-task-plan.md";
    my $plan = CWFTest::Fixtures::must_read_text($a);
    write_file($a, $plan =~ s/\*\*Status\*\*: Finished/**Status**: Testing/r);
    ok(!closes(), "another plan phase's Status line");
    write_file($a, $plan);
    write_file($b, $text);
    git('commit', '-qam', 'as it was');
};

subtest '347 TC-19: an acceptance the owner adds is not work to review' => sub {
    local $CWF::ReportPreserve::HOME_OF = sub { $home };
    trust_ledger($repo);
    waive('g');
    my $file = "$repo/.privgrep-allow";
    my $id = '0123456789abcdef';
    my @l = map { "$id\t$_.md\tgeneric" } 'a' .. 'e';
    my $accept = sub { my ($ok, $why) = CWF::Privacy::record_acceptance($repo, [@_]); die $why unless $ok };
    my $close  = sub { return CWF::Seal::closure($task, 'g', @_) };
    my $both   = sub { write_file($file, $_[0]); git('add', '-f', '.privgrep-allow') };
    $accept->($l[0]);
    is_deeply([$close->()], [], 'the first a repository has: closes');
    git('commit', '-qm', 'accepted');
    is_deeply([$close->()], [], 'and once committed');
    waive('g');
    write_file($file, $l[0]);
    git('commit', '-qam', 'no last line break');
    waive('g');
    $accept->(@l[0 .. 2]);
    is_deeply([$close->()], [], 'after a record with no last line break: closes');
    my $good = "$l[0]\n$l[1]\n$l[2]\n";
    is(CWFTest::Fixtures::must_read_text($file), $good, 'the record is as expected');

    my $refused = sub {
        my ($name) = @_;
        like(($close->())[0], qr/work changed.*\.privgrep-allow/, "$name: refused");
    };
    for my $c (['an entry the ledger lacks', "$good$l[3]\n"], ['another reason', "$l[0]\n$id\tb.md\tedited\n"],
               ['a line twice', "$good$l[2]\n"], ['a comment', "$good# why\n"], ['a blank line', "$good\n"],
               ['a removed line', "$l[1]\n$l[2]\n"], ['a changed line', "$id\ta.md\tother\n$l[1]\n"],
               ['a longer last line', "$l[0] and more\n"], ['no last line break', "$l[0]\n$l[1]"]) {
        $both->($c->[1]);
        $refused->($c->[0]);
    }
    $both->($good);
    chmod 0755, $file;
    git('add', '-f', '.privgrep-allow');
    $refused->('an executable file');
    chmod 0644, $file;
    $both->($good);
    write_file($file, "$good$l[3]\n");
    $refused->('a good staged copy with another on disk');
    write_file($file, $good);
    is_deeply([$close->()], [], 'and as it was: closes');
    rename $file, "$home/allow" or die;
    symlink "$home/allow", $file or die;
    git('add', '-f', '.privgrep-allow');
    $refused->('a link');
    unlink $file;
    $both->($good);

    write_file("$repo/lib/x.pm", "347\n");
    like(($close->())[0], qr/work changed.*lib\/x\.pm/, 'other work beside it: refused');
    git('checkout', '--', 'lib/x.pm');
    git('commit', '-qm', 'accepted more');
    unlink "$repo/.claude/settings.json";
    $refused->('an untrusted ledger');
    is_deeply([$close->(past => 1)], [], 'a closure made earlier needs no ledger');
    trust_ledger($repo);
    git('rm', '-q', '--cached', '.privgrep-allow');
    unlink $file;
    git('commit', '-qm', 'gone');
    $refused->('the whole record removed');
};

chdir $orig;
done_testing;
