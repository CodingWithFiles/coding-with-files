#!/usr/bin/env perl
# CWF::Seal (Task 324): the pure tip rule, then the git layer on throwaway repos.
use strict;
use warnings;
use utf8;
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib", "$FindBin::Bin/lib";
use Test::More;
use File::Temp qw(tempdir);
use Cwd ();
use CWFTest::Fixtures qw(write_file run_cmd isolate_git);
use CWF::Seal qw(parse tip_of);
CWFTest::Fixtures::tap_utf8();

my $B = 'b' x 40;
my $sha = do { my $n = 0; sub { sprintf '%040x', ++$n } };
my $T = 'implementation-guide/7-bugfix-x';

sub msg { my (%t) = @_; join "\n", 'subject', '', map { "CwF-$_: $t{$_}" } sort keys %t }
sub rec {
    my (%o) = @_;
    my $end = $o{end} // $sha->();
    return { sha => $o{sha} // $sha->(), parents => [$o{parent} // $end],
             message => $o{message} // msg(Seal => $o{kind} // 'waiver', Phase => $o{phase} // 'b',
                                           Start => $o{start}, End => $end),
             paths => $o{paths} // [] };
}
sub sealed { my $s = parse(rec(@_), $T); $s->{pass} = !defined $s->{problem}; $s }

subtest 'TC-1 chain' => sub {
    my $r1 = sealed(start => $B, kind => 'review', phase => 'b',
                    paths => [['A', "$T/plan-reviews/requirements/0123456789ab-1/round"]]);
    my $r2 = sealed(start => $r1->{sha}, kind => 'review', phase => 'c',
                    paths => [['A', "$T/plan-reviews/design/0123456789ab-2/round"]]);
    my $w  = sealed(start => $r2->{sha}, phase => 'c');
    ok($_->{pass}, "seal passes") for $r1, $r2, $w;
    my ($tip, $walk) = tip_of([$w, $r2, $r1], $B);
    is($tip, $w->{sha}, 'tip is the waiver');
    is_deeply([map { $_->{phase} } @$walk], [qw(b c c)], 'ranges in order');
};

subtest 'TC-2 superseded' => sub {
    my $a = sealed(start => $B);
    my $b = sealed(start => $B);
    my ($tip) = tip_of([$b, $a], $B);
    is($tip, $b->{sha}, 'the later governs');
};

subtest 'TC-3 broken middle' => sub {
    my $a = sealed(start => $B);
    my $m = sealed(start => $a->{sha}, message => "x\n\nCwF-Seal: waiver\nCwF-Bogus: 1");
    my $c = sealed(start => $m->{sha});
    ok(!$m->{pass}, 'middle fails');
    my ($tip) = tip_of([$c, $m, $a], $B);
    is($tip, $a->{sha}, 'tip stops before the gap');
};

subtest 'TC-4 nothing passes' => sub {
    my $x = sealed(start => $B, parent => $sha->());
    ok(!$x->{pass}, 'parent not End fails');
    is((tip_of([$x], $B))[0], $B, 'tip is the baseline');
};

subtest 'TC-5 trailers' => sub {
    my $end = $sha->();
    my $base = "s\n\nCwF-Seal: waiver\nCwF-Phase: b\nCwF-Start: $B\nCwF-End: $end";
    like(parse(rec(end => $end, message => "$base\nCwF-Extra: 1"), $T)->{problem}, qr/unknown/, 'unknown');
    like(parse(rec(end => $end, message => "$base\nCwF-Phase: c"), $T)->{problem}, qr/repeated/, 'repeated');
    ok(!defined parse(rec(end => $end, message => "$base\nSigned-off-by: x"), $T)->{problem}, 'foreign ignored');
    like(parse(rec(end => $end, message => "s\n\nCwF-Seal: waiver\nCwF-Phase: b\nCwF-Start: zz\nCwF-End: $end"), $T)->{problem},
         qr/bad CwF-Start/, 'corrupted value (TC-34)');
};

subtest 'TC-6 round dirs' => sub {
    like(parse(rec(start => $B, kind => 'review'), $T)->{problem}, qr/0 round/, 'none');
    like(parse(rec(start => $B, kind => 'review', paths => [
        ['A', "$T/plan-reviews/design/0123456789ab-1/round"],
        ['A', "$T/plan-reviews/design/0123456789ab-2/round"]]), $T)->{problem}, qr/2 round/, 'two');
    like(parse(rec(start => $B, kind => 'review', paths => [['M', 'lib/x.pm']]), $T)->{problem},
         qr/outside/, 'code in a review seal (TC-21)');
};

# ---- git ---------------------------------------------------------------------
my $home = tempdir(CLEANUP => 1);
my $repo = Cwd::abs_path(tempdir(CLEANUP => !$ENV{SEAL_KEEP}));
diag("repo $repo") if $ENV{SEAL_KEEP};
local %ENV = %ENV;
isolate_git($home);
$CWF::Seal::HOME = $home;
my $orig = Cwd::getcwd();
chdir $repo or die;
sub git { my ($rc, $out) = run_cmd({}, 'git', @_); die "git @_: $rc" if $rc; chomp $out; $out }
git('init', '-q', '-b', 'main');
git('config', 'user.email', 't@example.com');
git('config', 'user.name', 'T');
git('config', 'commit.gpgSign', 'false');
write_file("$repo/lib/x.pm", "1\n");
git('add', '-A');
git('commit', '-qm', 'base');
CWFTest::Fixtures::baseline_line($repo);    # the previous task's squash: the start (Task 326)
my $base = git('rev-parse', 'HEAD');
my $tdir = "$repo/$T";
write_file("$tdir/a-task-plan.md", "# P\n\n## Task Reference\n- **Template Version**: 2.2\n"
                                  . "- **Baseline Commit**: $base\n\n## Status\n**Status**: Finished\n");
write_file("$tdir/f-implementation-exec.md", "# F\n\n## Status\n**Status**: In Progress\n");
git('add', '-A');
git('commit', '-qm', 'task');
my $task = { full_path => $tdir, num => '7' };
my $seal = "$FindBin::Bin/../.cwf/scripts/command-helpers/cwf-seal";

subtest 'closure and waive (TC-12, TC-14, TC-27, TC-28)' => sub {
    my ($cause, $route) = CWF::Seal::closure($task, 'f');
    like($cause, qr/work changed since the last review or waiver/, 'unsealed range refuses');
    like($route, qr/cwf-seal waive 7 f --end=[0-9a-f]{40}/, 'route names waive');
    my $head = git('rev-parse', 'HEAD');
    write_file("$repo/lib/x.pm", "2\n");
    git('commit', '-qam', 'later');
    ok(!eval { CWF::Seal::seal_waiver($task, 'f', $head); 1 }, 'stale --end refuses');
    is(git('rev-parse', 'HEAD^'), $head, 'HEAD unchanged');
    my $end = git('rev-parse', 'HEAD');
    my ($rc, $out, $err) = run_cmd({}, $seal, 'waive', $tdir, 'f', "--end=$end");
    is($rc, 0, 'cwf-seal waive succeeds') or diag $err;
    like($out, qr/start $base\nbaseline $base Task 900: fixture\nend $end\ncommits 2\nchanged paths:\n  $T\/a-task-plan.md\n  lib\/x.pm\n/,
         'prints the range');
    is_deeply([CWF::Seal::closure($task, 'f')], [], 'closes after one waiver');
    write_file("$repo/new-untracked", "x\n");
    is_deeply([CWF::Seal::closure($task, 'f')], [], 'untracked top-level file does not refuse');
    write_file("$repo/lib/empty.pm", '');
    is_deeply([CWF::Seal::closure($task, 'f')], [], 'an empty untracked file does not refuse');
    write_file("$repo/lib/new.pm", "1;\n");
    my ($ucause, $uroute) = CWF::Seal::closure($task, 'f');
    like($ucause, qr{untracked files under review .*lib/new\.pm}, 'untracked work below the top refuses');
    like($uroute, qr/--add=<path>.*remove or ignore it/, 'its route can clear it');
    unlike($uroute, qr/waive/, 'and offers no waiver, which could not');
    unlink "$repo/lib/new.pm";
    symlink 'x.pm', "$repo/lib/link.pm" or die "symlink: $!";
    like((CWF::Seal::closure($task, 'f'))[0], qr{lib/link\.pm}, 'an untracked symlink refuses');
    unlink "$repo/new-untracked", "$repo/lib/empty.pm", "$repo/lib/link.pm";
    write_file("$repo/lib/x.pm", "3\n");
    ok(scalar CWF::Seal::closure($task, 'f'), 'uncommitted code edit refuses');
    git('checkout', '--', 'lib/x.pm');
    write_file("$tdir/f-implementation-exec.md", "# F\n\n## Status\n**Status**: Finished\n");
    git('commit', '-qam', 'status');
    is_deeply([CWF::Seal::closure($task, 'f')], [], 'phase-file status write is not exec work (TC-23)');
    write_file("$repo/BACKLOG.md", "# B\n");
    git('add', 'BACKLOG.md');
    git('commit', '-qm', 'backlog');
    is_deeply([CWF::Seal::closure($task, 'f')], [], 'BACKLOG.md is not exec work (TC-26)');
    write_file("$tdir/notes.txt", "x\n");
    git('add', '-A');
    git('commit', '-qm', 'notes');
    ok(scalar CWF::Seal::closure($task, 'f'), 'new non-phase task file refuses (TC-24)');
};

subtest 'waive touches nothing (TC-13)' => sub {
    write_file("$repo/.git/hooks/reference-transaction", "#!/bin/sh\ntouch $repo/../rt-marker\n", 0755);
    git('config', 'filter.mark.clean', "touch $repo/../clean-marker; cat");
    write_file("$repo/.gitattributes", "* filter=mark\n");
    my $end = git('rev-parse', 'HEAD');
    unlink "$repo/../rt-marker", "$repo/../clean-marker";
    CWF::Seal::seal_waiver($task, 'f', $end);
    ok(!-e "$repo/../rt-marker", 'reference-transaction hook not run');
    ok(!-e "$repo/../clean-marker", 'clean filter not run');
    is(git('rev-parse', 'HEAD^{tree}'), git('rev-parse', "$end^{tree}"), 'tree equals End');
    unlink "$repo/.gitattributes", "$repo/.git/hooks/reference-transaction";
    git('config', '--unset', 'filter.mark.clean');
};

subtest 'replace ref ignored (TC-7)' => sub {
    my $w = git('rev-parse', 'HEAD');
    my $fake = git('commit-tree', '-p', $base, '-m', 'fake', "$w^{tree}");
    git('replace', $w, $fake);
    my $recs = CWF::Seal::records(CWF::Seal::task_context($task), 'exec', 'default');
    is($recs->[0]{sha}, $w, 'real seal read');
    ok($recs->[0]{pass}, 'its real parent is End');
    git('replace', '-d', $w);
};

subtest 'level (TC-8, TC-9, TC-10)' => sub {
    git('config', '--unset', 'commit.gpgSign');
    git('config', '--global', 'commit.gpgSign', 'false');
    git('config', 'cwf.reviewSigning', 'required');
    {
        local $ENV{GIT_CONFIG_PARAMETERS} = "'cwf.reviewsigning=required'";
        is(CWF::Seal::level($repo), 'default', 'repo-local and environment ignored');
    }
    git('config', '--unset', 'cwf.reviewSigning');
    {
        # The owner's XDG global config (git reads it for --global when there is
        # no ~/.gitconfig); a moved XDG_CONFIG_HOME must not hide it.
        rename "$home/.gitconfig", "$home/.gitconfig.aside" or die "aside: $!";
        write_file("$home/.config/git/config", "[cwf]\n\treviewSigning = required\n");
        local $ENV{XDG_CONFIG_HOME} = tempdir(CLEANUP => 1);
        ok(!eval { CWF::Seal::level($repo); 1 }, 'XDG_CONFIG_HOME cannot drop the required level');
        unlink "$home/.config/git/config";
        rename "$home/.gitconfig.aside", "$home/.gitconfig" or die "restore: $!";
    }
    {
        # security-2 (round 2): the key kept only under a moved XDG_CONFIG_HOME
        # refuses rather than reading as unsigned.
        my $xdg = tempdir(CLEANUP => 1);
        write_file("$xdg/git/config", "[cwf]\n\treviewSigning = required\n");
        local $ENV{XDG_CONFIG_HOME} = $xdg;
        ok(!eval { CWF::Seal::level($repo); 1 }, 'required under a moved XDG_CONFIG_HOME refuses');
        like($@, qr/move it to ~\/\.gitconfig/, 'and says where it belongs');
    }
    git('config', '--global', 'cwf.reviewSigning', 'required');
    ok(!eval { CWF::Seal::level($repo); 1 }, 'missing global key refuses');
    like($@, qr/user\.signingKey/, 'names the key');
    git('config', '--global', 'user.signingKey', 'k');
    for my $k (qw(gpg.format user.signingkey commit.gpgsign include.path)) {
        git('config', $k, 'x');
        ok(!eval { CWF::Seal::level($repo); 1 }, "repo-local $k refuses");
        like($@, qr/\Q$k\E/i, "names $k");
        git('config', '--unset', $k);
    }
    is(CWF::Seal::level($repo), 'required', 'clean repo: required');
    git('config', '--global', '--unset', 'cwf.reviewSigning');
    git('config', '--global', '--unset', 'user.signingKey');
};

subtest 'signing (TC-11)' => sub {
    my ($kr) = run_cmd({}, 'sh', '-c', 'command -v ssh-keygen');
    plan skip_all => 'ssh-keygen not available' if $kr;
    my $key = "$home/k";
    run_cmd({}, 'ssh-keygen', '-q', '-t', 'ed25519', '-N', '', '-f', $key);
    my $pub = do { local (@ARGV, $/) = ("$key.pub"); <> };
    write_file("$home/allowed", "t\@example.com $pub");
    git('config', '--global', 'gpg.format', 'ssh');
    git('config', '--global', 'user.signingKey', $key);
    git('config', '--global', 'gpg.ssh.allowedSignersFile', "$home/allowed");
    git('config', '--global', 'cwf.reviewSigning', 'required');
    git('config', '--global', '--unset', 'commit.gpgSign');
    # Unsigned seals and an unsigned prior closure fail once required (Task 326
    # D3): the evidence for the start has gone, so the owner confirms it.
    my $e = eval { CWF::Seal::task_context($task); 1 } ? undef : $@;
    is(CWF::Seal::is_refusal($e) && $e->kind, 'start', 'unsigned seals no longer set the start');
    my $end = git('rev-parse', 'HEAD');
    CWF::Seal::seal_waiver($task, 'start', $end, start => $base);
    my ($tip) = CWF::Seal::tip(CWF::Seal::task_context($task), 'exec');
    is($tip, git('rev-parse', 'HEAD'), 'the signed start seal is the tip');
    CWF::Seal::seal_waiver($task, 'f', $tip);
    is_deeply([CWF::Seal::closure($task, 'f')], [], 'one signed waiver closes');
    git('config', '--global', '--unset', 'cwf.reviewSigning');
    is_deeply([CWF::Seal::closure($task, 'f')], [], 'still closes with signing off');
};

subtest 'no signature program runs from repo config (security-1)' => sub {
    my $mark = "$repo/../sig-marker";
    write_file("$home/sig.sh", "#!/bin/sh\ntouch '$mark'\nexit 1\n", 0755);
    git('config', 'log.showSignature', 'true');
    git('config', 'gpg.program', "$home/sig.sh");
    my $head = git('rev-parse', 'HEAD');
    my $tree = git('rev-parse', "$head^{tree}");
    my $obj = "tree $tree\nparent $head\nauthor T <t\@example.com> 1 +0000\ncommitter T <t\@example.com> 1 +0000\n"
            . "gpgsig -----BEGIN PGP SIGNATURE-----\n x\n -----END PGP SIGNATURE-----\n\n"
            . "s\n\nCwF-Seal: waiver\nCwF-Phase: f\nCwF-Start: $base\nCwF-End: $head\n";
    write_file("$home/obj", $obj);
    my $signed = git('hash-object', '-t', 'commit', '-w', "$home/obj");
    git('update-ref', 'HEAD', $signed);
    unlink $mark;
    CWF::Seal::records(CWF::Seal::task_context($task), 'exec', 'default');
    ok(!-e $mark, 'reading the chain runs no gpg.program');
    git('update-ref', 'HEAD', $head);
    git('config', '--unset', 'log.showSignature');
    git('config', '--unset', 'gpg.program');
};

subtest 'cwf-seal arguments and work (security-2, best-practice-5)' => sub {
    my $end = git('rev-parse', 'HEAD');
    my ($rc, $out, $err) = run_cmd({}, $seal, "--end=$end", 'waive', $tdir, 'f');
    isnt($rc, 0, 'an option before the subcommand refuses');
    is(git('rev-parse', 'HEAD'), $end, 'and nothing is written');
    ($rc, undef, $err) = run_cmd({}, $seal, 'work', $tdir, 'f', '--co-developed-by=nobody');
    is($rc, 1, 'a malformed attribution refuses');
    ($rc, $out) = run_cmd({}, $seal, 'work', $tdir, 'f', '--co-developed-by=Claude Opus 5.5 claude-opus-5-5');
    is($rc, 0, 'nothing to commit exits 0');
    like($out, qr/nothing to commit/, 'and says so');
    write_file("$repo/lib/added.pm", "1;\n");
    ($rc, $out, $err) = run_cmd({}, $seal, 'work', $tdir, 'f', '--co-developed-by=Claude Opus 5.5 claude-opus-5-5',
                                '--add=lib/added.pm');
    is($rc, 0, 'work commits') or diag $err;
    is(git('ls-files', 'lib/added.pm'), 'lib/added.pm', '--add stages a new file');
    like(git('log', '-1', '--format=%B'), qr/^Co-developed-by: Claude Opus 5\.5 claude-opus-5-5$/m,
         'the commit carries the attribution');
};

subtest 'task paths the seal refuses (security-6, robustness-2)' => sub {
    my $odd = "$repo/implementation-guide/8-bugfix-a[b]";
    write_file("$odd/a-task-plan.md", "# P\n\n## Task Reference\n- **Template Version**: 2.2\n"
                                     . "- **Baseline Commit**: $base\n");
    ok(!eval { CWF::Seal::task_context({ full_path => $odd, num => '8' }); 1 }, 'a glob character refuses');
    like($@, qr/glob character/, 'and says why');
    my $old = "$repo/implementation-guide/9-bugfix-old";
    write_file("$old/a-task-plan.md", "# P\n\n## Task Reference\n- **Template Version**: 2.1\n"
                                     . "- **Baseline Commit**: $base\n");
    write_file("$old/f-implementation-exec.md", "# F\n\n## Status\n**Status**: In Progress\n");
    ok(!eval { CWF::Seal::closure({ full_path => $old, num => '9' }, 'f'); 1 }, 'a v2.1 task refuses');
    like($@, qr/v2\.2 tasks only: migrate/, 'naming the migration');
    run_cmd({}, 'rm', '-rf', $odd, $old);
};

chdir $orig;
done_testing;
