#!/usr/bin/env perl
#
# cwf-history-scrub: which refs a rewrite takes, a detached or renamed HEAD, an
# inherited GIT_DIR, and usage (Tasks 331 and 332), on fixture repositories only.
#
use strict;
use warnings;
use utf8;
use Test::More;
use FindBin;
use File::Temp qw(tempdir);
use lib "$FindBin::Bin/lib";
use lib "$FindBin::Bin/../.cwf/lib";
use CWFTest::Fixtures qw(run_cmd write_file must_read_text git_must git_output isolate_git commit_all);
use CWFTest::ScrubFixtures qw($SCRUB $TERM origin plain_origin seed snapshot scrub refs_of rev run_text
                              stops rewrites verify_fails);
use CWF::Common ();
CWFTest::Fixtures::tap_utf8();

my $OTHER = 'zzq-other-term';

isolate_git(tempdir(CLEANUP => 1));

sub gone {
    my ($repo, $id) = @_;
    my (undef, $c) = CWF::Common::capture_git({ chdir => $repo, stderr => 'discard' }, 'cat-file', '-e', $id);
    return $c != 0;
}

subtest 'TC-1: --refs-from keeps the listed refs and drops what only the others reached' => sub {
    my ($tmp, $repo, $cfg) = origin(terms => "$TERM\tHOSTA\n$OTHER\tOTHERA\n");
    seed($repo);
    my $main = git_output($repo, 'symbolic-ref', 'HEAD') =~ s/\n\z//r;
    git_must($repo, 'checkout', '-q', '-b', 'private-side');
    write_file("$repo/side.md", "about $OTHER\n");
    my $side = commit_all($repo, "side for $OTHER", 1_700_000_500);
    my @side = ($side, rev($repo, "$side^{tree}"), rev($repo, "$side:side.md"));
    git_must($repo, 'checkout', '-q', $main =~ s{\Arefs/heads/}{}r);
    write_file("$repo/quote.md", "side was $side\n");
    commit_all($repo, 'quote', 1_700_000_600);
    write_file("$tmp/refs", join '', map { "$_\n" } grep { $_ ne 'refs/heads/private-side' }
                                     split /\n/, git_output($repo, 'for-each-ref', '--format=%(refname)'));
    my $before = snapshot($repo);
    my $dest = "$tmp/dest";
    my ($rc, $out, $err) = scrub($cfg, 'rewrite', "--refs-from=$tmp/refs", $repo, $dest);
    is($rc, 0, 'exit 0') or diag "$out\n$err";
    like($out, qr/verified:/, 'and it verified');
    unlike(refs_of($dest), qr/private-side/, 'the unlisted branch is not in DEST');
    ok((grep { gone($dest, $_) } @side) == 3, 'nor its commit, tree or blob: the prune reached the pack');
    is(git_output($dest, 'show', 'HEAD:quote.md'), "side was $side\n", 'its name in a file is left');
    like(must_read_text("$dest/.git/cwf-history-scrub/report"), qr/^unresolved\t$side$/m, 'and listed unknown');
    unlike(run_text($dest, $out, $err), qr/\Q$TERM\E|\Q$OTHER\E/, 'no output holds either term');
    is(snapshot($repo), $before, 'the origin is unchanged');
};

subtest 'TC-2: each selection stop' => sub {
    my ($tmp, $repo, $cfg) = plain_origin();
    my $all = git_output($repo, 'for-each-ref', '--format=%(refname)');
    my $n = 0;
    my $case = sub {
        my ($name, $lines, $rc, $why, $mode) = @_;
        my $f = "$tmp/refs" . ++$n;
        write_file($f, $lines, $mode);
        stops($name, $repo, $cfg, "$tmp/dest$n", ["--refs-from=$f"], $rc, $why);
    };
    SKIP: {
        skip 'root reads a mode-0000 file', 5 if $> == 0;
        $case->('an unreadable FILE', $all, 2, qr/--refs-from cannot be read/, 0000);
    }
    $case->('an empty FILE', '', 2, qr/--refs-from names no ref/);
    $case->('blank lines only', "\n  \n", 2, qr/--refs-from names no ref/);
    my $next = 1 + ($all =~ tr/\n//);
    $case->('a name without refs/', "${all}heads/main\n", 2, qr/line $next is not a full ref name/);
    $case->('a name git refuses', "refs/heads/a..b\n", 2, qr/line 1 is not a full ref name/);
    $case->('a ref ORIGIN lacks', "${all}refs/heads/$TERM-missing\n", 1,
            qr/line $next names a ref ORIGIN does not have/);

    git_must($repo, 'checkout', '-q', '-b', "$TERM-branch");
    $case->('HEAD on an unlisted branch', $all, 1, qr/HEAD names a branch --refs-from does not list/);
    git_must($repo, 'checkout', '-q', '--detach');
    write_file("$repo/side.md", "side\n");
    my $at = commit_all($repo, 'side', 1_700_000_300);
    commit_all($repo, 'side tip', 1_700_000_400);
    git_must($repo, 'branch', 'side');
    my $unreached = qr/HEAD is detached at a commit no listed ref reaches/;
    $case->('a detached HEAD at an unlisted branch\'s tip', $all, 1, $unreached);
    git_must($repo, 'checkout', '-q', '--detach', $at);
    $case->('a detached HEAD only an unlisted ref reaches', $all, 1, $unreached);
};

subtest 'TC-3: the selection cases that do not stop' => sub {
    my $ok = sub {
        my ($name, $setup, $check, $extra) = @_;
        my ($tmp, $repo, $cfg) = plain_origin();
        $setup->($repo);
        write_file("$tmp/refs", ($extra // '') . git_output($repo, 'for-each-ref', '--format=%(refname)'));
        rewrites($name, $repo, $cfg, "$tmp/dest", "--refs-from=$tmp/refs");
        $check->("$tmp/dest", $repo) if $check;
    };
    $ok->('a symbolic ref listed', sub { git_must($_[0], 'symbolic-ref', 'refs/heads/alias', git_output($_[0], 'symbolic-ref', 'HEAD') =~ s/\n\z//r) },
          sub {
              my ($dest) = @_;
              is(rev($dest, 'refs/heads/alias'), rev($dest, 'HEAD'), 'the alias is at the rewritten tip');
              my (undef, $c) = CWF::Common::capture_git({ chdir => $dest, stderr => 'discard' },
                                                        'symbolic-ref', '-q', 'refs/heads/alias');
              isnt($c, 0, 'as a plain ref');
          });
    $ok->('a detached HEAD a listed ref reaches', sub { git_must($_[0], 'checkout', '-q', '--detach', 'HEAD~1') },
          sub {
              my ($dest) = @_;
              my $main = git_output($dest, 'for-each-ref', '--format=%(refname)', 'refs/heads') =~ s/\n.*//sr;
              is(rev($dest, 'HEAD'), rev($dest, "$main~1"), 'HEAD is the rewritten commit');
          });
    $ok->('an unborn HEAD', sub { git_must($_[0], 'symbolic-ref', 'HEAD', 'refs/heads/none') });
    $ok->('blank lines and a name twice', sub { }, undef, "\nrefs/tags/v1\n\n");
};

subtest 'TC-11: a detached HEAD is rewritten, and no old commit or tag may stay reachable' => sub {
    my $detached = sub {
        my ($name, $dest, $repo, $old) = @_;
        my (undef, $c) = CWF::Common::capture_git({ chdir => $dest, stderr => 'discard' }, 'symbolic-ref', '-q', 'HEAD');
        isnt($c, 0, "$name: HEAD is still detached");
        ok(gone($dest, $old), "$name: the old commit is not in DEST");
        like(git_output($dest, 'show', 'HEAD:notes.md'), qr/HOSTA/, "$name: HEAD is the rewritten commit");
    };
    for my $args ([], ['--refs-from']) {
        my ($tmp, $repo, $cfg, $c1) = plain_origin();
        git_must($repo, 'checkout', '-q', '--detach', $c1);
        my @a = @$args;
        if (@a) {
            write_file("$tmp/refs", git_output($repo, 'for-each-ref', '--format=%(refname)'));
            @a = ("--refs-from=$tmp/refs");
        }
        my $name = @a ? 'with --refs-from' : 'plain';
        rewrites($name, $repo, $cfg, "$tmp/dest", @a);
        $detached->($name, "$tmp/dest", $repo, $c1);
        my $main = git_output("$tmp/dest", 'for-each-ref', '--format=%(refname)', 'refs/heads') =~ s/\n.*//sr;
        is(rev("$tmp/dest", "$main~1"), rev("$tmp/dest", 'HEAD'), "$name: the branch is not moved to HEAD");
    }
    my ($tmp, $repo, $cfg) = plain_origin();
    git_must($repo, 'checkout', '-q', '--detach');
    write_file("$repo/notes.md", "again $TERM\n");
    my $loose = commit_all($repo, 'on no branch', 1_700_000_300);
    rewrites('a HEAD no ref reaches', $repo, $cfg, "$tmp/dest");
    $detached->('no ref', "$tmp/dest", $repo, $loose);

    my ($t1, $r1, $cfg1, undef, $tip) = plain_origin();
    git_must($r1, 'checkout', '-q', '--detach');
    rewrites('at a branch\'s tip', $r1, $cfg1, "$t1/dest");
    $detached->('at a branch\'s tip', "$t1/dest", $r1, $tip);

    for my $case (['HEAD', 'refs/heads/main', sub { ('--no-deref', 'HEAD') }],
                  ['a branch', 'refs/heads/main', sub { ($_[0]) }],
                  ['a tag', 'refs/tags/v1', sub { ($_[0]) }]) {
        my ($name, $src, $target) = @$case;
        my ($t, $r, $cf) = plain_origin();
        git_must($r, 'branch', '-q', '-M', 'main');
        my $dest = "$t/dest";
        rewrites($name, $r, $cf, $dest);
        my $old = rev($r, $src);
        git_must($dest, 'fetch', '-q', $r, "$src:refs/old/x");
        git_must($dest, 'update-ref', $target->($src), $old);
        git_must($dest, 'update-ref', '-d', 'refs/old/x');
        verify_fails("$name set back", $cf, $dest, qr/an old commit or tag is still reachable: \Q$old\E/);
    }
};

# f- round 1, security-1: HEAD follows its branch's new name.
subtest 'a symbolic HEAD whose branch name holds a term is renamed, born or not' => sub {
    for my $born (1, 0) {
        for my $select (0, 1) {
            my $name = ($born ? 'born' : 'unborn') . ($select ? ', --refs-from' : '');
            my ($tmp, $repo, $cfg) = plain_origin();
            git_must($repo, 'branch', '-M', "$TERM-main") if $born;
            git_must($repo, 'symbolic-ref', 'HEAD', "refs/heads/$TERM-none") unless $born;
            write_file("$tmp/refs", git_output($repo, 'for-each-ref', '--format=%(refname)'));
            my $dest = "$tmp/dest";
            rewrites($name, $repo, $cfg, $dest, ($select ? "--refs-from=$tmp/refs" : ()));
            is(git_output($dest, 'symbolic-ref', 'HEAD'), 'refs/heads/HOSTA-' . ($born ? 'main' : 'none') . "\n",
               "$name: HEAD names the new branch");
            ok(-e "$dest/notes.md", "$name: and its files are checked out") if $born;
            git_must($dest, 'symbolic-ref', 'HEAD', "refs/heads/$TERM-back");
            verify_fails("$name: set back", $cfg, $dest, qr/the name of the branch HEAD names holds a finding/);
        }
    }
};

# f- round 3, best-practice-1 and -2: the part a redaction leaves is never shown.
subtest 'a ref name git would refuse stops the run, naming its object' => sub {
    my ($tmp, $repo, $cfg) = plain_origin(terms => "$TERM\tHO:ST\n");
    git_must($repo, 'branch', "$TERM/x${TERM}x");
    my $id = rev($repo, 'HEAD');
    stops('a refused name', $repo, $cfg, "$tmp/dest", [], 1,
          qr/the name of a ref to object \Q$id\E would be rewritten to one git refuses/);
};

# f- round 2, security-2.
subtest 'an inherited GIT_DIR does not send the tool to another repository' => sub {
    my ($tmp, $repo, $cfg) = plain_origin();
    write_file("$tmp/refs", git_output($repo, 'for-each-ref', '--format=%(refname)', 'refs/heads'));
    git_must($repo, 'remote', 'add', 'origin', 'elsewhere');
    my $config = must_read_text("$repo/.git/config");
    {
        local $ENV{GIT_DIR} = "$repo/.git";
        rewrites('GIT_DIR naming the origin', $repo, $cfg, "$tmp/dest", "--refs-from=$tmp/refs");
    }
    is(must_read_text("$repo/.git/config"), $config, 'the origin\'s config is unchanged');
    unlike(refs_of("$tmp/dest"), qr{refs/tags/}, 'DEST is the one pruned');
};

subtest 'TC-12: usage' => sub {
    my ($tmp, $repo, $cfg) = origin();
    write_file("$tmp/refs", "refs/heads/main\n");
    for my $case (['two --refs-from', 'rewrite', "--refs-from=$tmp/refs", "--refs-from=$tmp/refs", $repo, "$tmp/d"],
                  ['--refs-from on verify', 'verify', "--refs-from=$tmp/refs", $repo],
                  ['--identities on verify', 'verify', '--identities', $repo]) {
        my ($name, @args) = @$case;
        my ($rc, undef, $err) = scrub($cfg, @args);
        is($rc, 2, "$name: exit 2");
        like($err, qr/--refs-from=FILE\] \[--identities\]/, "$name: the usage names both options");
    }
    ok(!-e "$tmp/d", 'nothing is written');
};

subtest 'usage' => sub {
    my ($rc, undef, $err) = run_cmd({}, $SCRUB, 'rewrite', 'only-one');
    is($rc, 2, 'a missing argument: exit 2');
    like($err, qr/usage:/, 'with the usage');
};

done_testing();
