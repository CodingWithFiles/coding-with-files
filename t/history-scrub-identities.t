#!/usr/bin/env perl
#
# cwf-history-scrub: --identities, what verify scans, and names and headers read
# as written (Tasks 331 and 332), on fixture repositories only.
#
use strict;
use warnings;
use utf8;
use Test::More;
use FindBin;
use File::Temp qw(tempdir);
use lib "$FindBin::Bin/lib";
use lib "$FindBin::Bin/../.cwf/lib";
use CWFTest::Fixtures qw(write_file must_read_text git_must git_output isolate_git commit_all);
use CWFTest::ScrubFixtures qw($TERM origin plain_origin snapshot scrub refs_of rev run_text
                              stops rewrites verify_fails);
use CWF::Common ();
CWFTest::Fixtures::tap_utf8();

my $STAMP = '1700000000 +0000';

isolate_git(tempdir(CLEANUP => 1));

# A commit of everything, by this author and committer.
sub commit_by {
    my ($repo, $msg, $epoch, %id) = @_;
    local $ENV{GIT_AUTHOR_NAME}     = $id{an} // 'CWFTest';
    local $ENV{GIT_AUTHOR_EMAIL}    = $id{ae} // 'test@example.com';
    local $ENV{GIT_COMMITTER_NAME}  = $id{cn} // 'CWFTest';
    local $ENV{GIT_COMMITTER_EMAIL} = $id{ce} // 'test@example.com';
    return commit_all($repo, $msg, $epoch);
}

# An object written as given (git would clean or refuse what these hold).
sub raw_object {
    my ($repo, $type, $body) = @_;
    my ($id, $c) = CWF::Common::capture_git({ chdir => $repo, stdin => $body, stderr => 'discard' },
                                            'hash-object', '-w', '--literally', '-t', $type, '--stdin');
    die "hash-object failed in $repo\n" if $c;
    return $id =~ s/\n\z//r;
}

# A commit on top of HEAD with these raw identity values, made HEAD's tip.
sub raw_commit {
    my ($repo, $author, $committer) = @_;
    my $body = 'tree ' . rev($repo, 'HEAD^{tree}') . "\nparent " . rev($repo, 'HEAD') . "\n"
             . "author $author\ncommitter $committer\n\nraw\n";
    my $id = raw_object($repo, 'commit', $body);
    git_must($repo, 'update-ref', 'HEAD', $id);
    return $id;
}

subtest 'TC-4: --identities redacts author, committer and tagger, keeping the time and zone' => sub {
    my ($tmp, $repo, $cfg) = origin(terms => "$TERM\tHOSTA\nzzq-unnamed\n");
    write_file("$repo/a.md", "a\n");
    my $c1 = commit_by($repo, 'one', 1_700_000_100, an => "Ann $TERM", ae => "ann\@$TERM", cn => $TERM,
                       ce => 'c@example.org');
    write_file("$repo/b.md", "b\n");
    my $c2 = commit_by($repo, 'two', 1_700_000_200, an => "Ann $TERM", ae => "ann\@$TERM");
    write_file("$repo/c.md", "c\n");
    my $c3 = commit_by($repo, 'three', 1_700_000_300, an => 'zzq-unnamed', ae => 'u@example.org');
    {
        local $ENV{GIT_COMMITTER_NAME} = "Tom $TERM";
        local $ENV{GIT_COMMITTER_EMAIL} = 't@example.org';
        git_must($repo, 'tag', '-a', '-m', 'release', 'v1');
    }
    my $tag = rev($repo, 'refs/tags/v1');
    my $dest = "$tmp/dest";
    rewrites('identities', $repo, $cfg, $dest, '--identities');
    my ($n1, $n2, $n3) = map { git_output($dest, 'cat-file', 'commit', $_) } map { rev($dest, $_) } qw(HEAD~2 HEAD~1 HEAD);
    like($n1, qr/^author Ann HOSTA <ann\@HOSTA> 1700000100 \+0000$/m, 'the author is redacted, time and zone kept');
    like($n1, qr/^committer HOSTA <c\@example\.org> 1700000100 \+0000$/m, 'and the committer');
    is(($n1 =~ /^(author .*)$/m)[0] =~ s/ 1700000100/ 1700000200/r, ($n2 =~ /^(author .*)$/m)[0],
       'an equal identity gives an equal result');
    like($n3, qr/^author private <u\@example\.org> 1700000300 \+0000$/m, 'an unnamed term loses its brackets');
    like(git_output($dest, 'cat-file', 'tag', 'v1'), qr/^tagger Tom HOSTA <t\@example\.org> \d+ [+-]\d{4}$/m,
         'and the tagger');
    my $report = must_read_text("$dest/.git/cwf-history-scrub/report");
    like($report, qr/^identity\t$_$/m, "the change to $_ is listed") for $c1, $c2, $c3, $tag;
    like($report, qr/^option\tidentities$/m, 'and the option recorded');
    unlike(git_output($dest, 'log', '--all', '--format=%an %ae %cn %ce')
         . git_output($dest, 'for-each-ref', '--format=%(taggername) %(taggeremail)'), qr/\Q$TERM\E|zzq-unnamed/,
           'no identity in DEST holds a term');
};

subtest 'TC-5: an unchanged identity holding a bracket stays as it was' => sub {
    my ($tmp, $repo, $cfg) = origin();
    raw_commit($repo, "x $TERM <a\@example.org> $STAMP", "a>b <b\@example.org> $STAMP");
    # git fsck refuses such a name, so no run on it verifies; that is the only
    # failure, with the option or without.
    for my $args ([], ['--identities']) {
        my $name = @$args ? 'with --identities' : 'plain';
        my $dest = "$tmp/dest" . @$args;
        my $before = snapshot($repo);
        my ($rc, $out, $err) = scrub($cfg, 'rewrite', @$args, $repo, $dest);
        is($rc, 1, "$name: exit 1");
        like($err, qr/\A\S+ verify failed:\n  git fsck failed: [^\n]*badName[^\n]*\n\z/, "$name: at git fsck only")
            or diag $err;
        my $new = git_output($dest, 'cat-file', 'commit', 'HEAD');
        like($new, qr/^committer a>b <b\@example\.org> \Q$STAMP\E$/m, "$name: the committer is byte for byte");
        like($new, qr/^author x HOSTA <a\@example\.org> /m, "$name: beside a changed author") if @$args;
        unlike(run_text($dest, $out, $err), qr/\Q$TERM\E/, "$name: no output holds the term");
        is(snapshot($repo), $before, "$name: the origin is unchanged");
    }
};

subtest 'TC-6: a commit changed only by its identity is remapped where it is quoted' => sub {
    my ($tmp, $repo, $cfg) = origin();
    write_file("$repo/a.md", "a\n");
    my $c = commit_by($repo, 'one', 1_700_000_100, an => $TERM);
    write_file("$repo/q.md", "full $c short " . substr($c, 0, 9) . "\n");
    commit_all($repo, 'quote', 1_700_000_200);
    my $dest = "$tmp/dest";
    rewrites('an identity-only change', $repo, $cfg, $dest, '--identities');
    my $new = rev($dest, 'HEAD~1');
    isnt($new, $c, 'the commit has a new id');
    like(git_output($dest, 'show', 'HEAD:q.md'), qr/\Afull \Q$new\E short \Q${\ substr($new, 0, 9)}\E/,
         'both quotes name it');
};

subtest 'TC-8: an identity the tool cannot redact stops the run' => sub {
    my $n = 0;
    my $case = sub {
        my ($name, $make, $why) = @_;
        my ($tmp, $repo, $cfg) = origin();
        $make->($repo);
        stops($name, $repo, $cfg, "$tmp/dest", ['--identities'], 1, $why);
    };
    $case->('no <address>', sub { raw_commit($_[0], "$TERM $STAMP", "c <c\@example.org> $STAMP") },
            qr/identity in object [0-9a-f]{40} is malformed and holds text the scrub would change/);
    $case->('not UTF-8', sub { raw_commit($_[0], "\xff$TERM <a\@example.org> $STAMP", "c <c\@example.org> $STAMP") },
            qr/identity in object [0-9a-f]{40} is not UTF-8 text.*convert that history's encoding first/);
    $case->('a tagger on two lines', sub {
        my ($repo) = @_;
        my $t = raw_object($repo, 'tag', 'object ' . rev($repo, 'HEAD') . "\ntype commit\ntag v9\n"
                                       . "tagger t <t\@example.org> $STAMP\n more\n\nmsg\n");
        git_must($repo, 'update-ref', 'refs/tags/v9', $t);
    }, qr/identity in object [0-9a-f]{40} spans lines/);

    my ($tmp, $repo, $cfg) = origin(terms => "$TERM\tH<O>ST\n");
    write_file("$repo/a.md", "a\n");
    commit_by($repo, 'one', 1_700_000_100, an => "Ann $TERM");
    rewrites('a label holding brackets', $repo, $cfg, "$tmp/dest", '--identities');
    like(git_output("$tmp/dest", 'cat-file', 'commit', 'HEAD'), qr/^author Ann HOST <test\@example\.com> /m,
         'its brackets are removed in the identity');
};

# A DEST from an --identities run, with a committer for commits made in it.
sub identities_dest {
    my ($tmp, $repo, $cfg) = plain_origin();
    my $dest = "$tmp/dest";
    my ($rc, $out, $err) = scrub($cfg, 'rewrite', '--identities', $repo, $dest);
    die "identities_dest: $out$err" if $rc;
    git_must($dest, 'config', 'user.name', 'Test');
    git_must($dest, 'config', 'user.email', 'test@example.invalid');
    return ($tmp, $repo, $cfg, $dest);
}

subtest 'TC-9: verify scans identities after an --identities run' => sub {
    my ($tmp, $repo, $cfg, $dest) = identities_dest();
    my $c = raw_commit($dest, "$TERM <a\@example.org> $STAMP", "c <c\@example.org> $STAMP");
    verify_fails('a term in an author', $cfg, $dest, qr/identity in object \Q$c\E holds a finding: \S+ \[id [0-9a-f]{16}\]/);

    ($tmp, $repo, $cfg, $dest) = identities_dest();
    my $inner = raw_object($dest, 'tag', 'object ' . rev($dest, 'HEAD') . "\ntype commit\ntag in\n"
                                       . "tagger $TERM <t\@example.org> $STAMP\n\nin\n");
    my $outer = raw_object($dest, 'tag', "object $inner\ntype tag\ntag out\ntagger t <t\@example.org> $STAMP\n\nout\n");
    git_must($dest, 'update-ref', 'refs/tags/out', $outer);
    verify_fails('a nested tag\'s tagger', $cfg, $dest, qr/identity in object \Q$inner\E holds a finding/);

    ($tmp, $repo, $cfg, $dest) = identities_dest();
    raw_commit($dest, '# ' . ('-' x 24) . ' >8 ' . ('-' x 24), "c <c\@example.org> $STAMP");
    $c = raw_commit($dest, "# $TERM <a\@example.org> $STAMP", "c <c\@example.org> $STAMP");
    verify_fails('a comment or scissors identity', $cfg, $dest, qr/identity in object \Q$c\E holds a finding/);

    ($tmp, $repo, $cfg, $dest) = identities_dest();
    write_file("$dest/.privgrep-allow", "0123456789abcdef\t:message\tall\n");
    git_must($dest, 'add', '.privgrep-allow');
    verify_fails('a staged, unvouched acceptance record', $cfg, $dest, qr/\.privgrep-allow in the index is not the one at HEAD/);

    verify_fails('a broken scanner', "$tmp/no-such-config", $dest, qr/privacy scanner is broken/);

    # Inside rewrite: a term inside a token is left by the redaction, and only
    # verify reads identities.
    my ($t2, $r2, $cfg2) = origin();
    write_file("$r2/a.md", "a\n");
    commit_by($r2, 'one', 1_700_000_100, an => "x${TERM}x", ae => 'a@example.org');
    my ($rc, $out, $err) = scrub($cfg2, 'rewrite', '--identities', $r2, "$t2/dest");
    is($rc, 1, 'an in-token term: rewrite exits 1 at its verify');
    like($err, qr/verify failed:\n.*identity in object [0-9a-f]{40} holds a finding/s, 'naming the object');
    unlike("$out$err", qr/verified:|\Q$TERM\E/, 'no success, no term');
};

subtest 'TC-10: verify fails on a lost or malformed report or map' => sub {
    my ($tmp, $repo, $cfg, $dest) = identities_dest();
    my $dir = "$dest/.git/cwf-history-scrub";
    my $report = must_read_text("$dir/report");
    my $map = must_read_text("$dir/map");
    unlink "$dir/report";
    verify_fails('no report', $cfg, $dest, qr/the report cannot be read/);
    SKIP: {
        skip 'root reads a mode-0000 file', 3 if $> == 0;
        write_file("$dir/report", $report, 0000);
        verify_fails('an unreadable report', $cfg, $dest, qr/the report cannot be read/);
    }
    write_file("$dir/report", "${report}bogus\n", 0600);
    verify_fails('a bogus line', $cfg, $dest, qr/the report is malformed at line \d+/);
    write_file("$dir/report", "${report}option\tunknown\n", 0600);
    verify_fails('an unknown option', $cfg, $dest, qr/the report is malformed at line \d+/);
    write_file("$dir/report", $report, 0600);
    unlink "$dir/map";
    verify_fails('no map', $cfg, $dest, qr/the map cannot be read/);
    write_file("$dir/map", "${map}x y\n", 0600);
    verify_fails('a malformed map', $cfg, $dest, qr/the map is malformed at line \d+/);

    # A plain run: an empty report is valid, and identities are not read.
    my ($t2, $r2, $cfg2) = origin();
    write_file("$r2/a.md", "a $TERM\n");
    commit_by($r2, 'one', 1_700_000_100, an => $TERM);
    my ($rc, $out, $err) = scrub($cfg2, 'rewrite', $r2, "$t2/dest");
    is($rc, 0, 'a plain run with a term in an author: exit 0, identities are not read') or diag "$out\n$err";
    write_file("$t2/dest/.git/cwf-history-scrub/report", '', 0600);
    ($rc, undef, $err) = scrub($cfg2, 'verify', "$t2/dest");
    is($rc, 0, 'an empty plain report passes') or diag $err;
    unlink "$t2/dest/.git/cwf-history-scrub/report";
    verify_fails('a plain run with no report', $cfg2, "$t2/dest", qr/the report cannot be read/);
};

# f- round 2, security-1: redaction leaves a term inside a longer word, so verify
# scans every ref name, HEAD's unborn branch included, and (round 3,
# robustness-1) every object header, a tag's own name among them.
subtest 'a name or header holding a term inside a longer word fails verify' => sub {
    my $renamed = sub {
        my ($repo) = @_;
        git_must($repo, 'tag', '-a', '-m', 'clean', "x${TERM}x");
        git_must($repo, 'update-ref', 'refs/tags/clean', "refs/tags/x${TERM}x");
        git_must($repo, 'tag', '-d', "x${TERM}x");
    };
    my $odd = sub {
        my ($repo, $header) = @_;
        my $id = raw_object($repo, 'commit', 'tree ' . rev($repo, 'HEAD^{tree}') . "\nauthor a <a\@example.org> $STAMP\n"
                                           . "committer a <a\@example.org> $STAMP\n$header\n\nraw\n");
        git_must($repo, 'update-ref', 'refs/heads/odd', $id);
    };
    for my $case (['a renamed annotated tag', $renamed, qr/a header in object [0-9a-f]{40}/],
                  ['an unusual commit header', sub { $odd->($_[0], "note a\n x${TERM}x") },
                   qr/a header in object [0-9a-f]{40}/],
                  ['a commit header named type', sub { $odd->($_[0], "type x${TERM}x") },
                   qr/a header in object [0-9a-f]{40}/],
                  ['a branch', sub { git_must($_[0], 'branch', "x${TERM}x") }, qr/the name of a ref to object [0-9a-f]{40}/],
                  ['a tag', sub { git_must($_[0], 'tag', "x${TERM}x") }, qr/the name of a ref to object [0-9a-f]{40}/],
                  ['an unborn HEAD', sub { git_must($_[0], 'symbolic-ref', 'HEAD', "refs/heads/x${TERM}x") },
                   qr/the name of the branch HEAD names/]) {
        my ($name, $make, $what) = @$case;
        my ($tmp, $repo, $cfg) = plain_origin();
        $make->($repo);
        my $before = snapshot($repo);
        my ($rc, $out, $err) = scrub($cfg, 'rewrite', $repo, "$tmp/dest");
        is($rc, 1, "$name: exit 1");
        like($err, qr/\A\S+ verify failed:\n  $what holds a finding: [^\n]+\n\z/, "$name: the only failure");
        unlike("$out$err", qr/\Q$TERM\E|verified:/, "$name: no term, no success");
        is(snapshot($repo), $before, "$name: the origin is unchanged");
    }
};

# Task 332 (e- TC-6): the scan judged content once, under the first path that
# held it, so the second path's name was never read.
subtest '332: a file name is found though a clean path has its content' => sub {
    my ($tmp, $repo, $cfg) = plain_origin();
    my $dest = "$tmp/dest";
    my ($rc, $out, $err) = scrub($cfg, 'rewrite', $repo, $dest);
    is($rc, 0, 'a rewrite without it: exit 0') or diag "$out\n$err";
    git_must($dest, 'config', 'user.name', 'Test');
    git_must($dest, 'config', 'user.email', 'test@example.invalid');
    for my $dir ($dest, $repo) {
        write_file("$dir/$_", "same\n") for 'a-clean.md', "x${TERM}x.md";
        commit_all($dir, 'two files', 1_700_000_300);
    }
    ($rc, $out, $err) = scrub($cfg, 'verify', $dest);
    is($rc, 1, 'verify: exit 1');
    like($err, qr/verify failed:\n.*xHOSTAx\.md \([0-9a-f]+\) \(file name\)/s, 'verify names it');
    unlike("$out$err", qr/\Q$TERM\E|verified:/, 'verify: no term, no success');

    my $before = snapshot($repo);
    ($rc, $out, $err) = scrub($cfg, 'rewrite', $repo, "$tmp/dest2");
    is($rc, 1, 'rewrite: exit 1');
    like($err, qr/xHOSTAx\.md \([0-9a-f]+\) \(file name\).*nothing was rewritten/s,
         'rewrite stops before it changes anything');
    unlike("$out$err", qr/\Q$TERM\E|verified:/, 'rewrite: no term, no success');
    is(snapshot($repo), $before, 'the origin is unchanged');
};

# A history whose object ids do not depend on the run: fixed dates, names and
# branch, and no temporary path in any content.
sub fixed_origin {
    my ($tmp, $repo, $cfg) = origin(unborn => 1);
    git_must($repo, 'checkout', '-q', '-b', 'main');
    write_file("$repo/notes.md", "host $TERM\n");
    my $c1 = commit_all($repo, "notes for $TERM", 1_700_000_000);
    write_file("$repo/later.md", 'see ' . substr($c1, 0, 10) . "\n");
    commit_all($repo, 'later', 1_700_000_100);
    {
        local $ENV{GIT_COMMITTER_DATE} = '@1700000200 +0000';
        git_must($repo, 'tag', '-a', '-m', "release $TERM", 'v1');
    }
    return ($tmp, $repo, $cfg);
}

# Recorded from the code before Task 331 (its Baseline Commit), never run here.
subtest 'TC-7: a run with neither option gives the output it gave before' => sub {
    my ($tmp, $repo, $cfg) = fixed_origin();
    is(refs_of($repo),
       "99df737a3528ec38ab6b9d44d5aae33c0411c136 refs/heads/main\n"
     . "e30acb43d92ee0ac4189b67419cc3fb5e615b611 refs/tags/v1\n", 'the fixture is the recorded one');
    my $dest = "$tmp/dest";
    my ($rc, $out, $err) = scrub($cfg, 'rewrite', $repo, $dest);
    is($rc, 0, 'exit 0') or diag "$out\n$err";
    is(refs_of($dest),
       "202f39b154c9a3b08bb0851747dbb284417c8e3d refs/heads/main\n"
     . "3af4cfc1d38198c2cc653356a0ee44a8e6017cc6 refs/tags/v1\n", 'the refs');
    is(must_read_text("$dest/.git/cwf-history-scrub/report"), "remapped\t75bc79d874\n", 'the report');
    is(must_read_text("$dest/.git/cwf-history-scrub/map"), join('', map { "$_\n" }
        '5a396a3994246cbb6b23316191965c46c5cc0744 cbdb5030911794faeb6a57d7678b6beb29c808ff tree',
        '6ff3ea6ecf47debfb4c76ff7b9c3b3d4a5a7a182 87c918b7a204f7c9502e228ba6ec9f449f03778c blob',
        '95fee799f5f26abfa2e4639f8f46e7d5a8528f99 9e4f07aebea3a61f351c3e374281ec731feb3a4d tree',
        '99df737a3528ec38ab6b9d44d5aae33c0411c136 202f39b154c9a3b08bb0851747dbb284417c8e3d commit',
        'da8c2fe9af0b1f2d3c02f409864e76b9fccadd73 5d25ab0bd9e64247589b5010438ce6148a4094ae blob',
        'e30acb43d92ee0ac4189b67419cc3fb5e615b611 3af4cfc1d38198c2cc653356a0ee44a8e6017cc6 tag',
        'e6c450b07da363421d8d550d30612262525fa534 75bc79d874a715c6b1d6a7c85ecd52629a05c861 commit'),
       'the map');
};

done_testing();
