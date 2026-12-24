#!/usr/bin/env perl
# cwf-release-check and its pre-push part (Task 340, c- D5 to D7; e- TC-13 to
# TC-18), on a clone with a laid-down install and a local bare remote. Every
# refusal matches its cause: the check also refuses on its own failure.
use strict;
use warnings;
use utf8;
use Test::More;
use Cwd ();
use Digest::SHA ();
use File::Find qw(find);
use File::Path qw(remove_tree);
use File::Spec;
use File::Temp qw(tempdir);
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib", "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(run_cmd write_file read_file must_read_text isolate_git);
use CWFTest::GitHooks qw(install_dispatcher write_hashes copy_tree);
CWFTest::Fixtures::tap_utf8();
plan skip_all => 'git not available' unless CWFTest::Fixtures::have_git();

my $ROOT = Cwd::realpath("$FindBin::Bin/..");
my $H    = '.cwf/scripts/command-helpers';
my $TPL  = '.cwf/templates/install/githooks';
my $home = tempdir(CLEANUP => 1);
local %ENV = %ENV;
isolate_git($home);
my $orig = Cwd::getcwd();
END { chdir $orig if defined $orig }

# ---- the install: the check, the dispatcher and the pre-push part alone
my $R = Cwd::abs_path(tempdir(CLEANUP => 1)) . '/clone';
write_file("$R/$H/$_", must_read_text("$ROOT/$H/$_"), 0700) for qw(cwf-release-check cwf-privgrep);
install_dispatcher($R);
copy_tree("$ROOT/.cwf/privgrep/rules", "$R/.cwf/privgrep/rules");
copy_tree("$ROOT/$TPL", "$R/$TPL");
write_file("$R/.githooks/pre-push", must_read_text("$ROOT/$TPL/hook-stub"), 0700);
write_file("$R/.githooks/pre-push.d/17-cwf-release", must_read_text("$ROOT/$TPL/pre-push.d/17-cwf-release"), 0700);
{
    my %sha;
    find({ no_chdir => 1, wanted => sub {
        $sha{ File::Spec->abs2rel($_, $R) } = Digest::SHA->new(256)->addfile($_, 'b')->hexdigest if -f $_;
    } }, map { "$R/$_" } '.cwf/lib', '.cwf/privgrep/rules', $H);
    write_hashes($R, %sha);
}
chdir $R or die;

# ---- repositories
sub git { my ($rc, $out, $err) = run_cmd({}, 'git', @_); die "git @_: $rc $err" if $rc; chomp $out; $out }
my $REMOTE;
sub repo {
    remove_tree("$R/.git");
    unlink "$R/$_" for qw(BACKLOG.md CHANGELOG.md log);
    $REMOTE = Cwd::abs_path(tempdir(CLEANUP => 1)) . '/remote.git';
    git('init', '-q', '--bare', $REMOTE);
    git('init', '-q', '-b', 'main');
    git('config', 'user.email', 't@example.com');
    git('config', 'user.name', 'T');
    git('config', 'commit.gpgSign', 'false');
    git('config', 'tag.gpgSign', 'false');
    git('config', 'core.hooksPath', "$R/.githooks");
    git('remote', 'add', 'origin', $REMOTE);
}
# A commit of these files; undef deletes one.
sub commit_files {
    my (%f) = @_;
    for my $p (sort keys %f) {
        if (defined $f{$p}) { write_file("$R/$p", $f{$p}); git('add', '-f', '--', $p) }
        else { git('rm', '-q', '-f', '--', $p) }
    }
    git('commit', '-q', '--allow-empty', '-m', 'x');
    return git('rev-parse', 'HEAD');
}
# A release already on the remote.
sub released {
    my ($tag, %f) = @_;
    commit_files(%f);
    git('tag', $tag);
    git('push', '-q', '--no-verify', 'origin', $tag);
}

my ($U, $V) = ('A' x 22, 'B' x 22);
sub entry { my ($uid, $impact, $title) = @_;
    return "\n## Task: " . ($title // "Issue $uid") . "\n\n### UID: $uid\n"
         . (defined $impact ? "### Security-Impact: $impact\n" : '') . "### Task-Type: chore\n### Priority: Low\n\nText.\n" }
sub bl { return "# Backlog\n" . join '', @_ }
sub cl { return "# Changelog\n\n## Task 5: Five\n\n### Status: Complete\n### Impact: x\n\n### Retired Backlog Items\n\n"
              . join "\n", @_ }
sub gone { my ($uid, $impact, $outcome, $note) = @_;
    return "#### Issue $uid\n<!-- UID: $uid -->\n<!-- Security-Impact: $impact; $outcome -->\n\nText.\n"
         . ($note ? "\n<!-- Note: $note -->\n" : '') }

# Run with no controlling terminal, whatever the test itself has.
my $alone = "$home/alone";
write_file($alone, "use POSIX ();\nmy \$p = fork // die;\n"
                 . "if (!\$p) { POSIX::setsid(); exec \@ARGV; POSIX::_exit(127) }\n"
                 . "waitpid \$p, 0;\nexit(\$? >> 8);\n");
sub check { return run_cmd({}, $^X, $alone, "$R/$H/cwf-release-check", @_) }
sub pushes { return run_cmd({}, $^X, $alone, 'git', 'push', 'origin', @_) }
# At a terminal that answers $_[0]: ($exit, what the terminal showed).
my $HAVE_TTY = (run_cmd({ stdin => "y\n" }, 'script', '-c', 'read x && test "$x" = y', '-qe', '/dev/null'))[0] == 0;
sub answered {
    my ($answer, $line) = @_;
    local $ENV{CWF_T_RUN} = write_file("$home/run", "#!/bin/sh\n$line\n", 0700);
    my ($rc, $out) = run_cmd({ stdin => "$answer\n", stderr => 'merge' }, 'script', '-c', '"$CWF_T_RUN"', '-qe', '/dev/null');
    return ($rc, $out =~ s/\r\n/\n/gr);
}

sub refuses { my ($name, $re, @args) = @_;
    my ($rc, $out, $err) = check(@args ? @args : '--release=HEAD');
    is($rc, 1, "$name: refused") or diag "$out$err";
    like($err, $re, '...with its cause');
    return $err }
sub passes { my ($name, @args) = @_;
    my ($rc, $out, $err) = check(@args ? @args : '--release=HEAD');
    is($rc, 0, "$name: passes") or diag "$out$err";
    return $out }
my $ASK = qr/the owner has to confirm this list, and there is no controlling terminal/;

subtest 'TC-13: the released backlog' => sub {
    repo();
    released('v1.0.0', 'BACKLOG.md' => bl());
    for my $r (['medium', 'Medium', qr/Medium security impact, not fixed: Issue $U \(UID $U\)/],
               ['high', 'High', qr/High security impact, not fixed: Issue $U/],
               ['an unknown value', 'severe', qr/High security impact, not fixed: Issue $U/]) {
        commit_files('BACKLOG.md' => bl(entry($U, $r->[1]), entry($V, 'Low')));
        my $err = refuses($r->[0], $r->[2]);
        unlike($err, qr/Issue $V|To confirm/, '...and asks nothing');
    }
    commit_files('BACKLOG.md' => bl(entry($U, 'High'), entry($V, 'Medium')));
    like(refuses('two', qr/Issue $U/), qr/Issue $U.*\n.*Issue $V/, '...each named');
    my $c = commit_files('BACKLOG.md' => bl(entry($U), "\n### Security-Impact: Low\n"));
    refuses('one that cannot be read', qr/its BACKLOG\.md cannot be read: \[/);

    repo();
    released('v1.0.0', 'BACKLOG.md' => bl(entry($U)));
    commit_files('BACKLOG.md' => bl(entry($U), entry($V)));
    is(passes('no impact'), '', '...and says nothing');
    my $id = git('rev-parse', 'HEAD:BACKLOG.md');
    my $file = "$R/.git/objects/" . substr($id, 0, 2) . '/' . substr($id, 2);
    rename $file, "$file.away" or die "rename: $!";
    refuses('a backlog git cannot give', qr/its BACKLOG\.md cannot be read: git cannot give its content/);
    rename "$file.away", $file or die;
    commit_files('BACKLOG.md' => "TODO\n====\n* \x{e9}\n");
    is(passes('another format'), '', '...and says nothing');
    commit_files('BACKLOG.md' => undef);
    is(passes('no backlog'), '', '...and says nothing');
    symlink 'elsewhere', "$R/BACKLOG.md" or die;
    git('add', '-f', 'BACKLOG.md');
    git('commit', '-qm', 'link');
    refuses('a link', qr/its BACKLOG\.md cannot be read: it is not a plain file/);
};

subtest 'TC-14: what is listed' => sub {
    # Each: name, files of the last release, commits since, what the list says.
    my $was = bl(entry($U, 'High'));
    my @seen = ("High at commit [0-9a-f]{12}", "highest impact High, UID $U");
    my @cases = (
        ['lowered', $was, [{ 'BACKLOG.md' => bl(entry($U, 'Low')) }], qr/Issue $U \($seen[1]\): $seen[0], Low in this release\n/],
        ['taken off', $was, [{ 'BACKLOG.md' => bl(entry($U)) }], qr/Issue $U \($seen[1]\): $seen[0], gone from this release\n/],
        ['deleted', $was, [{ 'BACKLOG.md' => bl() }], qr/$seen[0], gone from this release\n/],
        ['retired as not fixed', $was, [{ 'BACKLOG.md' => bl(), 'CHANGELOG.md' => cl(gone($U, 'High', 'not fixed', 'a duplicate')) }],
         qr/Issue $U \($seen[1]\): $seen[0], gone from this release; retired as not fixed by task 5: a duplicate\n/],
        ['the whole backlog lost', $was, [{ 'BACKLOG.md' => undef }], qr/$seen[0], gone from this release\n/],
        ['recorded and removed since', bl(), [{ 'BACKLOG.md' => $was }, { 'BACKLOG.md' => bl() }], qr/$seen[0], gone from this release\n/],
        ['retired as not fixed in one commit', bl(), [{ 'CHANGELOG.md' => cl(gone($U, 'Medium', 'not fixed', 'no issue')) }],
         qr/Issue $U \(highest impact Medium, UID $U\): retired as not fixed by task 5: no issue\n/],
        ['an older version that cannot be read', bl(entry($V, 'Low')),
         [{ 'BACKLOG.md' => bl(entry($U), "\n### Security-Impact: High\n") }, { 'BACKLOG.md' => bl(entry($V, 'Low')) }],
         qr/BACKLOG\.md at commit [0-9a-f]{12} cannot be read: \[/],
        ['a changelog that cannot be read', $was,
         [{ 'BACKLOG.md' => bl(), 'CHANGELOG.md' => cl(gone($U, 'High', 'fixed')) =~ s/Text\.\n/Text.\r\n/r }],
         qr/$seen[0], gone from this release\n.*CHANGELOG\.md at commit [0-9a-f]{12} cannot be read/s],
    );
    for my $c (@cases) {
        my ($name, $last, $since, $re) = @$c;
        repo();
        released('v1.0.0', 'BACKLOG.md' => $last);
        commit_files(%$_) for @$since;
        my $err = refuses($name, $ASK);
        like($err, $re, '...and it is listed');
        is(scalar(() = $err =~ /UID $U/g) <= 1, 1, '...on one line');
    }

    repo();
    released('v1.0.0', 'BACKLOG.md' => bl());
    git('checkout', '-q', '-b', 'side');
    commit_files('BACKLOG.md' => $was);
    commit_files('BACKLOG.md' => bl());
    git('checkout', '-q', 'main');
    commit_files('other.md' => "x\n");
    git('merge', '-q', '--no-ff', '-m', 'm', 'side');
    like(refuses('recorded and removed on a side branch', $ASK), qr/$seen[0], gone/, '...and it is listed');

    for my $r (['only in the current backlog', bl(), bl(entry($U, 'High')), qr/Issue $U .*: High in the current backlog, not in this release\n/],
               ['rated differently there', bl(entry($U, 'Low')), bl(entry($U, 'Medium')),
                qr/Issue $U \(highest impact Medium.*: Medium in the current backlog, Low in this release\n/],
               ['a current one that cannot be read', bl(), bl(entry($U), "\n### Security-Impact: High\n"),
                qr/the current BACKLOG\.md cannot be read/]) {
        repo();
        released('v1.0.0', 'BACKLOG.md' => $r->[1]);
        commit_files('BACKLOG.md' => $r->[2]);
        like(refuses($r->[0], $ASK, '--release=HEAD~1'), $r->[3], '...and it is listed');
    }

    for my $r (['recorded before', $was], ['recorded and retired in one commit', bl()]) {
        repo();
        released('v1.0.0', 'BACKLOG.md' => $r->[1]);
        commit_files('BACKLOG.md' => bl(), 'CHANGELOG.md' => cl(gone($U, 'High', 'fixed')));
        like(passes("retired as fixed, $r->[0]"), qr/fixed since the last release:\n  - Issue $U \(High, task 5\)\n/, '...and printed');
    }
    git('tag', 'v1.0.1');
    git('push', '-q', '--no-verify', 'origin', 'v1.0.1');
    commit_files('BACKLOG.md' => bl(entry($V)));
    is(passes('...and in the release after that'), '', '...it is not printed again');
};

subtest 'TC-15: which release was the last' => sub {
    repo();
    commit_files('BACKLOG.md' => bl(entry($U, 'High')));
    commit_files('BACKLOG.md' => bl());
    like(passes('none on the remote'), qr/no release on the remote, so there is nothing to compare\. If releases have another form/,
         '...and says so');
    git('tag', 'v0.9.0', 'HEAD~1');
    passes('one refused earlier, its tag only in the clone');
    released('v1.0.0');
    commit_files('BACKLOG.md' => bl(entry($U, 'High')));
    git('tag', 'v1.1.0');    # refused, never pushed
    commit_files('BACKLOG.md' => bl());
    like(refuses('after a refused release', $ASK), qr/High at commit/, '...the change before its tag is still listed');

    like(refuses('by --last', $ASK, '--release=HEAD', '--last=HEAD~1'), qr/High at commit/, '...the same comparison');
    refuses('a --last that is no ancestor', qr/does not descend from the commit --last names/, '--release=HEAD~2', '--last=HEAD');
    refuses('a --release that is no commit', qr/not a commit of this clone/, '--release=nothing');

    # v1.10.0 is after v1.9.0: only the change before it is old news.
    git('push', '-q', '--no-verify', 'origin', 'HEAD~1:refs/tags/v1.9.0', 'HEAD:refs/tags/v1.10.0', 'HEAD:refs/tags/v2.0');
    passes('v1.10.0 above v1.9.0');
    git('push', '-q', '--no-verify', '--delete', 'origin', 'v1.10.0');
    like(refuses('its twin without v1.10.0', $ASK), qr/High at commit/, '...is asked about');

    repo();
    released('v1.0.0', 'BACKLOG.md' => bl());
    git('checkout', '-q', '--orphan', 'new');
    commit_files('BACKLOG.md' => bl(), 'new.md' => "x\n");
    like(refuses('none an ancestor', $ASK), qr/nothing could be compared/, '...and it is listed');

    repo();
    released('v1.0.0', 'BACKLOG.md' => bl(entry($U, 'High')));
    commit_files('BACKLOG.md' => bl());
    git('tag', '-f', 'v1.0.0');
    like((pushes('-f', 'v1.0.0'))[2], qr/High at commit .*, gone/, 'a moved tag is compared with where it was');

    git('config', 'remote.origin.url', "$REMOTE.gone");
    refuses('a remote out of reach', qr/git ls-remote failed/);
    git('config', 'remote.origin.url', $REMOTE);
    my $grafts = git('rev-parse', 'HEAD');
    write_file("$R/.git/shallow", "$grafts\n");
    refuses('a shallow clone', qr/this clone is shallow/);
};

subtest 'TC-16: the answer' => sub {
    repo();
    released('v1.0.0', 'BACKLOG.md' => bl());
    commit_files('BACKLOG.md' => bl(entry($U, 'Low')));
    my $low = qr/of low impact, for the release notes:\n  - Issue $U\n/;
    like(refuses('no terminal', $ASK), $low, '...and the text is on stderr');
    SKIP: {
        skip 'no util-linux script(1), so no terminal to answer at', 10 unless $HAVE_TTY;
        my $cmd = "'$R/$H/cwf-release-check' --release=HEAD";
        my ($rc, $out) = answered('yes', $cmd);
        is($rc, 0, 'yes passes') or diag $out;
        like($out, $low, '...having shown the text');
        for my $no ('no', '', 'y', 'YES') {
            is((answered($no, $cmd))[0], 1, "'$no' refuses");
        }
        ($rc, $out) = answered('yes', "$cmd > '$home/out' 2>&1");
        is($rc, 0, 'output sent to a file: still asked');
        like($out, $low, '...and still shown');
        git('tag', 'v1.0.1');
        git('tag', 'v1.0.2');
        ($rc, $out) = answered('yes', 'git push origin v1.0.1 v1.0.2');
        is($rc, 0, 'two releases in one push: pass on one answer') or diag $out;
        is(scalar(() = $out =~ /Type yes/g), 1, '...asked once');
    }
};

subtest 'TC-17: what is shown is only shown' => sub {
    repo();
    released('v1.0.0', 'BACKLOG.md' => bl());
    my $title = "A\e[2Kb\x{200b}c\x{202e}d \$(touch pwned) `touch pwned`";
    commit_files('BACKLOG.md' => bl(entry($U, 'Low', $title =~ s/\e\[2K//r)));
    my $err = refuses('a title with marks', $ASK);
    like($err, qr/Ab\\x\{200b\}c\\x\{202e\}d \$\(touch pwned\)/, '...each shown as one');
    commit_files('BACKLOG.md' => bl(entry($U, 'Low', $title)));
    ($err) = (check('--release=HEAD'))[2];
    unlike($err, qr/\e/, 'an escape sequence is never printed');
    my $odd = "x\x{200b}\$(touch\${IFS}pwned)";
    commit_files('BACKLOG.md' => bl(entry($U, 'Low')));
    git('tag', $odd);
    ($err) = (check("--release=$odd"))[2];
    like($err, qr/Release x\\x\{200b\}\$\(touch\$\{IFS\}pwned\)\n/, 'a tag name too');
    ok(!-e "$R/pwned", 'nothing in them ran');

    my $url = 'https://user:s3cret@localhost:1/x.git';
    git('tag', 'v1.0.1');
    for my $r (['by hand', sub { git('config', 'remote.origin.url', $url); check('--release=HEAD') }],
               ['as --remote', sub { check('--release=HEAD', "--remote=$url") }],
               ['by a push to the URL', sub { run_cmd({ stdin => 'x ' . git('rev-parse', 'HEAD') . " refs/tags/v1.0.1 " . ('0' x 40) . "\n" },
                                                      "$R/$H/cwf-release-check", '--pre-push', '--', $url, $url) }]) {
        my ($rc, $out, $e) = $r->[1]->();
        isnt($rc, 0, "a remote out of reach $r->[0]: refused");
        unlike($out . $e, qr/s3cret/, '...and its password is not shown');
    }
};

subtest 'TC-18: through git push' => sub {
    repo();
    released('v1.0.0', 'BACKLOG.md' => bl());
    commit_files('BACKLOG.md' => bl(entry($U, 'High')));
    git('tag', 'v1.1.0');
    git('tag', 'v1.1.0-rc1');
    git('tag', 'nightly');
    my $on_remote = sub { return (run_cmd({}, 'git', '--git-dir', $REMOTE, 'rev-parse', '-q', '--verify', $_[0]))[0] == 0 };
    my $goes = sub { my ($name, @args) = @_; my ($rc, undef, $err) = pushes(@args); is($rc, 0, "$name: goes through") or diag $err };
    # The hook asked about these never reaches the remote: git's own push is the only connection.
    $goes->('a branch', 'main');
    $goes->('other tags', 'nightly', 'v1.1.0-rc1');
    $goes->('the deletion of a release tag', '--delete', 'v1.0.0');
    {
        my $lines = "(delete) @{['0' x 40]} refs/tags/v1.0.0 @{['1' x 40]}\nx @{['1' x 40]} refs/heads/v1.0.0 @{['0' x 40]}\n";
        my ($rc, $out, $err) = run_cmd({ stdin => $lines }, "$R/$H/cwf-release-check", '--pre-push', '--', 'x', "$REMOTE.gone");
        is("$rc$out$err", '0', '...and none of them looks at the remote');
    }
    git('push', '-q', '--no-verify', 'origin', 'v1.0.0');

    write_file("$R/.githooks/pre-push.d/50-mine", "#!/bin/sh\necho ran >> '$R/log'\n", 0700);
    git('branch', 'other');
    my ($rc, undef, $err) = pushes('other', 'v1.1.0');
    isnt($rc, 0, 'a refused release with a branch: refused');
    like($err, qr/High security impact, not fixed: Issue $U/, '...naming the issue');
    ok(!$on_remote->('refs/heads/other') && !$on_remote->('refs/tags/v1.1.0'), '...and neither got there');
    is(read_file("$R/log"), "ran\n", "...and the project's own part ran");
    unlink "$R/.githooks/pre-push.d/50-mine";
    is((pushes('HEAD:refs/tags/v7.0.0'))[0] == 0, '', 'a release named only on the remote side is checked');
    my $by_hand = refuses('by hand', qr/High security impact, not fixed: Issue $U/, '--release=v1.1.0', '--remote=origin');
    like($err, qr/\Q$by_hand\E/, '...the same answer');

    commit_files('BACKLOG.md' => bl(entry($U, 'Low')));
    git('tag', 'v1.2.0');
    (undef, undef, $err) = pushes('v1.1.0', 'v1.2.0');
    like($err, qr/release v1\.1\.0\n/, 'two releases, one refused: refused');
    commit_files('BACKLOG.md' => undef);
    git('checkout', '-q', '--orphan', 'clean');
    commit_files('x.md' => "x\n");
    git('push', '-q', '--no-verify', '--delete', 'origin', 'v1.0.0');
    git('tag', 'v3.0.0');
    git('tag', '-a', '-m', 'x', 'v3.0.1');
    $goes->('a first release, and an annotated one', 'v3.0.0', 'v3.0.1');

    git('remote', 'add', 'second', $REMOTE);
    for my $r (['no option'], ['two remotes and no --remote', '--release=HEAD'], ['an unknown option', '--release=HEAD', '--force'],
               ['a value that starts with -', '--release=-x'], ['...of --last', '--release=HEAD', '--last=--all'],
               ['an empty value', '--release='], ['an unknown remote', '--release=HEAD', '--remote=nowhere'],
               ['--pre-push with another option', '--pre-push', '--release=HEAD', '--', 'a', 'b'],
               ['--pre-push with one argument', '--pre-push', '--', 'a']) {
        my ($name, @args) = @$r;
        is((check(@args))[0], 2, "$name: usage");
    }
    passes('a named remote', '--release=HEAD', '--remote=second');
    ($rc, undef, $err) = run_cmd({ stdin => "nonsense\n" }, "$R/$H/cwf-release-check", '--pre-push', '--', 'x', $REMOTE);
    is($rc, 1, 'lines that are not git\'s: refused');

    my $lib = "$R/.cwf/lib/CWF/Backlog.pm";
    my $was = must_read_text($lib);
    write_file($lib, $was =~ s/\n/\n# edited\n/r);
    refuses('a module that differs from its hash', qr/does not match its recorded hashes/, '--release=HEAD', '--remote=second');
    write_file($lib, $was);
    passes('...and once restored', '--release=HEAD', '--remote=second');
};

chdir $orig;
done_testing;
