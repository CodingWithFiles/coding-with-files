#!/usr/bin/env perl
#
# cwf-history-scrub (Task 317, C8): TC-4.1 to TC-4.4 (AC6, AC6b), on fixture
# repositories only, and the f- round-4 fixes (the acceptance ledger check, the
# rehashed list, tree refs, the pruned old history).
#
use strict;
use warnings;
use utf8;
use Test::More;
use FindBin;
use Cwd ();
use File::Path qw(make_path);
use File::Temp qw(tempdir);
use Digest::SHA ();
use JSON::PP ();
use lib "$FindBin::Bin/lib";
use lib "$FindBin::Bin/../.cwf/lib";
use CWFTest::Fixtures qw(run_cmd write_file must_read_text create_git_repo git_must git_output
                         isolate_git commit_all sealed_disposition);
use CWFTest::PrivacyFixtures qw(link_scanner preserved_report);
use CWF::Common ();
use CWF::Privacy ();
use CWF::TaskState ();
CWFTest::Fixtures::tap_utf8();

my $REPO     = Cwd::realpath("$FindBin::Bin/..");
my $SCRUB    = "$REPO/.cwf/scripts/command-helpers/cwf-history-scrub";
my $PRIVGREP = "$REPO/.cwf/scripts/command-helpers/cwf-privgrep";
my $TERM     = 'zzq-private-host';
my $TASK     = 'implementation-guide/9-feature-x';
my $KEY      = 'abcdefabcdef-1700000000';
my $RUN      = "$TASK/changeset-reviews/implementation-exec/$KEY";
my $MANIFEST = '.cwf/security/script-hashes.json';

isolate_git(tempdir(CLEANUP => 1));

# An origin with a term list; the scanner's links and the Claude Code settings
# are kept out of its history.
sub origin {
    my (%o) = @_;
    my $tmp  = tempdir(CLEANUP => 1);
    my $repo = create_git_repo($tmp, unborn => $o{unborn}) or die "no git repository\n";
    $repo = Cwd::realpath($repo);
    my $cfg = link_scanner($repo, "$tmp/cfg", (exists $o{terms} ? (defined $o{terms} ? (terms => $o{terms}) : ())
                                                                : (terms => "$TERM\tHOSTA\n")));
    write_file("$repo/.git/info/exclude", ".cwf/\n.claude/\n");
    return ($tmp, $repo, $cfg);
}

# Everything an origin has: its refs and its objects.
sub snapshot {
    my ($repo) = @_;
    return git_output($repo, 'for-each-ref', '--format=%(objectname) %(refname)')
         . git_output($repo, 'cat-file', '--batch-check', '--batch-all-objects');
}

sub scrub {
    my ($cfg, @args) = @_;
    my $cmd = shift @args;
    return run_cmd({}, $SCRUB, $cmd, '--config', $cfg, @args);
}

# The whole reachable history as text: every commit, tag, path and blob, and
# every file of a tree a ref names.
sub history_text {
    my ($repo) = @_;
    my $t = git_output($repo, 'log', '--all', '-p', '--format=%H%n%B', '--name-only');
    $t .= git_output($repo, 'for-each-ref', '--format=%(refname) %(contents)');
    for my $ref (split /\n/, git_output($repo, 'for-each-ref', '--format=%(objecttype) %(refname)')) {
        my ($type, $name) = split / /, $ref, 2;
        next unless $type eq 'tree';
        for my $p (split /\0/, git_output($repo, 'ls-tree', '-r', '-z', '--name-only', $name)) {
            $t .= "$p\n" . git_output($repo, 'show', "$name:$p");
        }
    }
    return $t;
}

# A review round's kept end tree, as keep_end_alive writes it: the whole index,
# an uncommitted file included, in no commit.
sub end_tree_ref {
    my ($repo, $name, $text) = @_;
    write_file("$repo/uncommitted.md", $text);
    git_must($repo, 'add', 'uncommitted.md');
    my $tree = git_output($repo, 'write-tree');
    chomp $tree;
    git_must($repo, 'rm', '-q', '--cached', 'uncommitted.md');
    unlink "$repo/uncommitted.md";
    git_must($repo, 'update-ref', $name, $tree);
    return $tree;
}

# The common history: a term and a location in a file and a message, a
# preserved report and its round, a sealed disposition, an anchor naming the
# first commit, a script-hashes.json (one entry current for a file holding the
# term, one already stale), an annotated tag and a review end tree under
# refs/cwf.
sub seed {
    my ($repo) = @_;
    write_file("$repo/notes.md", "host $TERM at $repo/build\n");
    write_file("$repo/tools/run.sh", "ssh $TERM\n");
    write_file("$repo/tools/same.sh", "true\n");
    my $sha = sub { Digest::SHA::sha256_hex(must_read_text("$repo/$_[0]")) };
    write_file("$repo/$MANIFEST", JSON::PP->new->canonical->pretty->encode({ scripts => {
        run  => { path => 'tools/run.sh',  sha256 => $sha->('tools/run.sh') },
        same => { path => 'tools/same.sh', sha256 => '0' x 64 } } }));
    git_must($repo, 'add', '-f', $MANIFEST);
    my $c1 = commit_all($repo, "add notes for $TERM");
    preserved_report($repo, key => $KEY, body => "the reviewer saw $TERM\n");
    my $wf = "$repo/$TASK/f-implementation-exec.md";
    write_file($wf, must_read_text($wf) . "\n- **Review Anchor**: `$c1`\n"
                  . 'See commit ' . substr($c1, 0, 7) . ".\n");
    sealed_disposition($wf, 'deferred', reason => "fixture: waiting on $TERM");
    my $c2 = commit_all($repo, 'review of ' . substr($c1, 0, 10), 1_700_000_100);
    git_must($repo, 'tag', '-a', '-m', "release for $TERM", 'v1');
    end_tree_ref($repo, "refs/cwf/9/$KEY", "uncommitted, about $TERM\n");
    return ($c1, $c2);
}

subtest 'TC-4.3: a rewrite verifies, and the origin and the output hold no term' => sub {
    my ($tmp, $repo, $cfg) = origin();
    my ($c1) = seed($repo);
    my $before = snapshot($repo);
    my $dest = "$tmp/dest";
    my ($rc, $out, $err) = scrub($cfg, 'rewrite', $repo, $dest);
    is($rc, 0, 'rewrite: exit 0') or diag "$out\n$err";
    like($out, qr/verified:/, 'and it verified');
    is(snapshot($repo), $before, "the origin's refs and objects are unchanged");

    my $hist = history_text($dest);
    unlike($hist, qr/\Q$TERM\E/, 'no reachable commit, tag, path, blob or end tree holds the term');
    unlike($hist, qr/\Q$repo\E/, 'nor the origin location');
    like($hist, qr/HOSTA/, 'the term is replaced by its label');
    my $scratch = must_read_text("$dest/.git/cwf-history-scrub/report")
                . must_read_text("$dest/.git/cwf-history-scrub/map");
    unlike("$out$err$scratch", qr/\Q$TERM\E/, 'no stdout, stderr or scratch file holds the term');

    my $new_c1 = git_output($dest, 'rev-parse', 'HEAD~1');
    chomp $new_c1;
    isnt($new_c1, $c1, 'the first commit was rewritten');
    my $wf = git_output($dest, 'show', "HEAD:$TASK/f-implementation-exec.md");
    like($wf, qr/Review Anchor\*\*: `\Q$new_c1\E`/, 'the anchor names the new commit');
    like($wf, qr/See commit \Q${\ substr($new_c1, 0, 7)}\E/, 'an abbreviation is remapped');
    like(git_output($dest, 'log', '-1', '--format=%s', 'HEAD'), qr/review of \Q${\ substr($new_c1, 0, 10)}\E/,
         'in a message too');
    my ($rec, $why) = CWF::TaskState::round_record_read("$dest/$TASK", family => 'changeset',
                                                        letter => 'f', key => $KEY);
    ok($rec, 'the round record verifies') or diag $why;

    my %ref = map { (split / /)[1, 0] } split /\n/, git_output($dest, 'for-each-ref', '--format=%(objectname) %(refname)');
    my %old = map { (split / /)[1, 0] } split /\n/, git_output($repo, 'for-each-ref', '--format=%(objectname) %(refname)');
    isnt($ref{"refs/cwf/9/$KEY"}, $old{"refs/cwf/9/$KEY"}, 'the refs/cwf end tree moved');
    is(git_output($dest, 'cat-file', '-t', "refs/cwf/9/$KEY"), "tree\n", 'and is still a tree');
    is(git_output($dest, 'rev-parse', "refs/cwf/9/$KEY:$RUN"), git_output($dest, 'rev-parse', "HEAD:$RUN"),
       'its run directory is the one HEAD holds, resealed the same way');
    like(git_output($dest, 'show', "refs/cwf/9/$KEY:uncommitted.md"), qr/about HOSTA/,
         'and its uncommitted file is fixed');
    isnt($ref{'refs/tags/v1'}, $old{'refs/tags/v1'}, 'the tag moved');

    # security-3, robustness-4: the manifest follows its files, and says so.
    my $m = JSON::PP->new->decode(git_output($dest, 'show', "HEAD:$MANIFEST"));
    is($m->{scripts}{run}{sha256}, Digest::SHA::sha256_hex(git_output($dest, 'show', 'HEAD:tools/run.sh')),
       'a changed file\'s entry is re-recorded');
    my $report = must_read_text("$dest/.git/cwf-history-scrub/report");
    like($report, qr{^rehashed\ttools/run\.sh$}m, 'and listed as rehashed');
    like($out, qr/listed rehashed: 1/, 'with its count on stdout');
    like($report, qr{^binding-failed-before\t\Q$MANIFEST\E: tools/same\.sh$}m,
         'an entry stale before the rewrite is listed');

    # robustness-2: the old history is gone from DEST.
    my (undef, $gone) = CWF::Common::capture_git({ chdir => $dest, stderr => 'discard' }, 'cat-file', '-e', $c1);
    isnt($gone, 0, 'the old first commit is not in DEST');
    is(git_output($dest, 'reflog', 'show', '--all'), '', 'no reflog names an old commit');

    ($rc, $out, $err) = scrub($cfg, 'verify', $dest);
    is($rc, 0, 'verify on its own: exit 0') or diag "$out\n$err";
};

subtest 'verify: a binding broken after the rewrite, and old history left behind, fail' => sub {
    my ($tmp, $repo, $cfg) = origin();
    seed($repo);
    my $dest = "$tmp/dest";
    my ($rc, $out, $err) = scrub($cfg, 'rewrite', $repo, $dest);
    is($rc, 0, 'rewrite: exit 0') or diag "$out\n$err";

    # A stale manifest entry the rewrite did not list.
    my $m = JSON::PP->new->decode(git_output($dest, 'show', "HEAD:$MANIFEST"));
    $m->{scripts}{run}{sha256} = '1' x 64;
    write_file("$dest/$MANIFEST", JSON::PP->new->canonical->pretty->encode($m));
    git_must($dest, 'config', 'user.name', 'Test');
    git_must($dest, 'config', 'user.email', 'test@example.invalid');
    commit_all($dest, 'stale entry', 1_700_000_400);
    ($rc, undef, $err) = scrub($cfg, 'verify', $dest);
    is($rc, 1, 'a manifest entry that does not match: exit 1');
    like($err, qr{binding does not verify: \Q$MANIFEST\E: tools/run\.sh}, 'naming the entry');

    # An old commit kept by a ref outside the rewrite: it is reachable, so the
    # scan finds its term.
    my ($tmp2, $repo2, $cfg2) = origin();
    seed($repo2);
    my $dest2 = "$tmp2/dest";
    ($rc) = scrub($cfg2, 'rewrite', $repo2, $dest2);
    is($rc, 0, 'a second rewrite: exit 0');
    git_must($dest2, 'fetch', '-q', $repo2, 'HEAD:refs/heads/leftover');
    ($rc, undef, $err) = scrub($cfg2, 'verify', $dest2);
    is($rc, 1, 'old history fetched back: exit 1');
    like($err, qr/finding: /, 'the scan names its findings');
    unlike($err, qr/\Q$TERM\E/, 'without the term');
};

subtest 'security-2: acceptance lines at HEAD are checked against the owner\'s ledger' => sub {
    my $trusted = sub {
        my ($repo) = @_;
        write_file("$repo/.claude/settings.json", JSON::PP->new->encode({
            sandbox => { enabled => JSON::PP::true },
            permissions => { deny => [@CWF::Privacy::ACCEPTANCE_LEDGER_DENIES] } }));
    };
    my $vouched = "0123456789abcdef\tnotes.md\tgeneric in the notes";
    my $unvouched = "fedcba9876543210\t**\tsilence everything";

    my ($tmp, $repo, $cfg) = origin();
    seed($repo);
    $trusted->($repo);
    my ($ok, $why) = CWF::Privacy::record_acceptance($repo, [$vouched], record => 1);
    ok($ok, 'the owner accepts a line') or diag $why;
    commit_all($repo, 'accept', 1_700_000_200);
    my ($rc, $out, $err) = scrub($cfg, 'rewrite', $repo, "$tmp/dest");
    is($rc, 0, 'a vouched line: exit 0') or diag "$out\n$err";
    like($out, qr/honours these acceptance lines:\n  id 0123456789abcdef for notes\.md\n/,
         'the honoured line is listed by id and glob');
    unlike($out, qr/generic in the notes/, 'never with its reason');
    like(must_read_text("$tmp/dest/.git/cwf-history-scrub/report"),
         qr/^accepted\t0123456789abcdef$/m, 'and by id in the report, the form verify reads');

    write_file("$repo/.privgrep-allow", must_read_text("$repo/.privgrep-allow") . "$unvouched\n");
    commit_all($repo, 'a line committed without the check', 1_700_000_300);
    my $before = snapshot($repo);
    ($rc, $out, $err) = scrub($cfg, 'rewrite', $repo, "$tmp/dest2");
    is($rc, 1, 'a line the ledger does not hold: exit 1');
    like($err, qr/  id fedcba9876543210\n/, 'it is listed by id');
    unlike("$out$err", qr/silence everything|\Q**\E/, 'never by its glob or reason');
    like($err, qr/not vouched for; nothing was rewritten/, 'and nothing was rewritten');
    unlike($out, qr/rewrote|verified/, 'no success is reported');
    is(snapshot($repo), $before, 'the origin is unchanged');

    unlink "$repo/.claude/settings.json";
    ($rc, undef, $err) = scrub($cfg, 'rewrite', $repo, "$tmp/dest3");
    is($rc, 1, 'a ledger a session could have written: exit 1');
    like($err, qr/cannot be believed/, 'it says why');

    # security-1 (f- round 5): a vouched glob holding a term no rule fixes is
    # never printed: the pre-scan stops on it first.
    my ($tmp4, $repo4, $cfg4) = origin();
    seed($repo4);
    $trusted->($repo4);
    ($ok, $why) = CWF::Privacy::record_acceptance($repo4, ["0123456789abcdef\tdocs/x${TERM}y.md\tgeneric"],
                                                  record => 1);
    ok($ok, 'the owner accepts a line whose glob holds the term inside a token') or diag $why;
    commit_all($repo4, 'accept', 1_700_000_200);
    ($rc, $out, $err) = scrub($cfg4, 'rewrite', $repo4, "$tmp4/dest");
    is($rc, 1, 'the pre-scan stops it: exit 1');
    unlike($out, qr/honours these acceptance lines/, 'before any honoured line is listed');
    unlike("$out$err", qr/\Q$TERM\E/, 'and no output holds the term');
};

subtest 'robustness-1: the history scan reads tag messages and end trees' => sub {
    my ($tmp, $repo, $cfg) = origin();
    write_file("$repo/notes.md", "nothing\n");
    commit_all($repo, 'clean');
    git_must($repo, 'tag', '-a', '-m', "about $TERM", 'v1');
    end_tree_ref($repo, 'refs/cwf/9/abcdefabcdef-1', "kept for $TERM\n");
    my ($rc, $out) = run_cmd({ chdir => $repo }, $PRIVGREP, '--config', $cfg, 'history');
    is($rc, 1, 'findings');
    like($out, qr/^tag [0-9a-f]{40} message:1: /m, 'in the tag message');
    like($out, qr{^refs/cwf/9/abcdefabcdef-1:uncommitted\.md \([0-9a-f]{40}\):1: }m, 'in the end tree');
    unlike($out, qr/\Q$TERM\E/, 'without the term');
};

subtest 'TC-4.1: unfixable findings are all listed and nothing is rewritten' => sub {
    my ($tmp, $repo, $cfg) = origin();
    seed($repo);
    write_file("$repo/a.md", "x${TERM}x\n");
    write_file("$repo/b.md", "y${TERM}y\n");
    commit_all($repo, 'two in-token terms', 1_700_000_200);
    unlink "$repo/a.md", "$repo/b.md";
    commit_all($repo, 'gone from the tree', 1_700_000_300);
    my $dest = "$tmp/dest";
    my ($rc, $out, $err) = scrub($cfg, 'rewrite', $repo, $dest);
    is($rc, 1, 'exit 1');
    is(scalar(() = $err =~ /^  .*\[id [0-9a-f]{16}\]/mg), 2, 'both history-only findings are listed')
        or diag $err;
    like($err, qr/nothing was rewritten/, 'and it says nothing was rewritten');
    unlike("$out$err", qr/\Q$TERM\E/, 'no output holds the term');
    is(git_output($dest, 'for-each-ref', '--format=%(objectname) %(refname)'),
       git_output($repo, 'for-each-ref', '--format=%(objectname) %(refname)'), 'no ref in DEST moved');
};

# Task 317 g-: a location shape is clear only when it is the user's own; ORIGIN's
# path in history is fixed by the rewrite, another home is the owner's to judge.
subtest 'g-: another home in history is listed; ORIGIN\'s own path is fixed' => sub {
    my ($tmp, $repo, $cfg) = origin();
    seed($repo);    # notes.md holds ORIGIN's own path
    write_file("$repo/c.md", 'see ' . join('/', '', 'home', 'zzqother', 'x') . "\n");
    commit_all($repo, 'another home', 1_700_000_200);
    my ($rc, $out, $err) = scrub($cfg, 'rewrite', $repo, "$tmp/dest");
    is($rc, 1, 'exit 1');
    my @listed = $err =~ /^  (.*\[id [0-9a-f]{16}\].*)$/mg;
    is(scalar @listed, 1, 'one finding is listed') or diag $err;
    like($listed[0] // '', qr{\Ac\.md .*core/home-path}, 'it is the other home, not ORIGIN\'s path');
};

# Two blobs whose names share a 7-hex prefix, found by hashing small contents.
sub colliding_pair {
    my %seen;
    for my $n (0 .. 400_000) {
        my $id = Digest::SHA::sha1_hex('blob ' . length("$n\n") . "\0$n\n");
        my $p = substr($id, 0, 7);
        # The scrub lists only a run with a letter and a digit (see its remap_hex).
        next unless $p =~ /[a-f]/ && $p =~ /[0-9]/;
        return ($seen{$p}, $n, $p) if defined $seen{$p};
        $seen{$p} = $n;
    }
    die "no 7-hex collision found\n";
}

subtest 'TC-4.1: a failing binding, an ambiguous and an unknown name are listed' => sub {
    my ($tmp, $repo, $cfg) = origin();
    seed($repo);
    my ($m, $n, $prefix) = colliding_pair();
    write_file("$repo/c1.txt", "$m\n");
    write_file("$repo/c2.txt", "$n\n");
    write_file("$repo/names.md", "ambiguous $prefix, unknown 0dead0beef1cafe\n");
    my $broken = "$TASK/changeset-reviews/implementation-exec/bbbbbbbbbbbb-1700000001";
    my ($record) = CWF::TaskState::compose_round(
        family => 'changeset', task => '9', letter => 'f', version => '2.2',
        start => 'a' x 40, end => 'b' x 40, lenses => [['security', 'no findings', { count => 0 }]]);
    write_file("$repo/$broken/round", $record =~ s/^digest [0-9a-f]{12}$/digest 000000000000/mr);
    # A resolutions record sealed but outside the grammar (a duplicate finding):
    # the library's parser refuses it, so it fails before the rewrite (f- round 5).
    my $id = CWF::ArtefactHelpers::record_identity('9', 'f');
    my @rl = ("$id run $KEY", ('finding security 0123456789ab applied') x 2);
    write_file("$repo/$RUN/resolutions", join('', map { "$_\n" } @rl)
                                         . 'digest ' . CWF::ArtefactHelpers::record_digest($id, \@rl) . "\n");
    commit_all($repo, 'names', 1_700_000_200);
    my $dest = "$tmp/dest";
    my ($rc, $out, $err) = scrub($cfg, 'rewrite', $repo, $dest);
    is($rc, 0, 'exit 0') or diag "$out\n$err";
    my $report = must_read_text("$dest/.git/cwf-history-scrub/report");
    like($report, qr{^binding-failed-before\t\Q$broken\E/round$}m, 'the failing binding is listed');
    like($report, qr{^binding-failed-before\t\Q$RUN\E/resolutions$}m,
         'a sealed resolutions record outside the grammar is listed as failing');
    like($report, qr/^ambiguous\t$prefix$/m, 'the ambiguous abbreviation is listed');
    like($report, qr/^unresolved\t0dead0beef1cafe$/m, 'the unknown name is listed');
    like(git_output($dest, 'show', 'HEAD:names.md'), qr/ambiguous $prefix, unknown 0dead0beef1cafe/,
         'and both are left as they were');
    is(git_output($dest, 'show', "HEAD:$broken/round"), git_output($repo, 'show', "HEAD:$broken/round"),
       'the failing record is unchanged');
};

# g- security-1: the agent deny matches the `--` spelling, so it is the only one.
subtest 'g-: an option takes only the -- prefix' => sub {
    my ($tmp, $repo, $cfg) = origin();
    for my $flag ('-reseal-broken=a/f-x.md', '+reseal-broken=a/f-x.md') {
        my ($rc, undef, $err) = scrub($cfg, 'rewrite', $flag, $repo, "$tmp/dest");
        is($rc, 2, "$flag: a usage error") or diag $err;
        ok(!-e "$tmp/dest", '...and nothing is written');
    }
};

subtest 'g-: a ref, a path and a Branch line named with a term agree, spaces joined with -' => sub {
    my ($tmp, $repo, $cfg) = origin(terms => "$TERM\tHOST A\n");
    seed($repo);
    write_file("$repo/7-via-$TERM-mem/a.md", "- **Branch**: topic/via-$TERM\nvia $TERM here\n");
    git_must($repo, 'add', '-A');
    git_must($repo, 'commit', '-q', '-m', 'a task');
    git_must($repo, 'branch', "topic/via-$TERM");
    git_must($repo, 'tag', '-a', '-m', 'a release', "rel-$TERM");
    my $dest = "$tmp/dest";
    my ($rc, $out, $err) = scrub($cfg, 'rewrite', $repo, $dest);
    is($rc, 0, 'exit 0') or diag "$out\n$err";
    my $refs = git_output($dest, 'for-each-ref', '--format=%(refname)');
    like($refs, qr{^refs/heads/topic/via-HOST-A$}m, 'the branch is renamed');
    like($refs, qr{^refs/tags/rel-HOST-A$}m, 'the tag is renamed');
    unlike($refs, qr/\Q$TERM\E/, 'no ref holds the term');
    like(git_output($dest, 'cat-file', 'tag', 'rel-HOST-A'), qr/^tag rel-HOST-A$/m,
         'the tag object carries the new name');
    is(git_output($dest, 'show', 'HEAD:7-via-HOST-A-mem/a.md'),
       "- **Branch**: topic/via-HOST-A\nvia HOST A here\n",
       'the directory and the Branch line match the branch; prose keeps the label');
};

subtest 'g-: a report with an Author Response keeps a bound that verifies' => sub {
    my ($tmp, $repo, $cfg) = origin();
    seed($repo);
    my $p = "$repo/$RUN/security.md";
    my $t = must_read_text($p);
    $t =~ s/^# Author Response\n/# Author Response\n\n- security-1: applied, see $TERM\n/m
        or die "no Author Response stub in the fixture\n";
    write_file($p, $t);
    commit_all($repo, 'author response', 1_700_000_200);
    my $dest = "$tmp/dest";
    my ($rc, $out, $err) = scrub($cfg, 'rewrite', $repo, $dest);
    is($rc, 0, 'exit 0: the bound is read past the inserted lines, and verify accepts the new one')
        or diag "$out\n$err";
    my $text = git_output($dest, 'show', "HEAD:$RUN/security.md");
    unlike($text, qr/\Q$TERM\E/, 'both the response and the body are rewritten');
    like($text, qr/^- security-1: applied, see /m, 'and the response is kept');
    unlike(must_read_text("$dest/.git/cwf-history-scrub/report"), qr/binding-failed-before\t\Q$RUN\E/,
           'nothing in the run is listed as failing');
};

subtest 'g-: --reseal-broken naming no broken seal stops the run' => sub {
    my ($t2, $clean, $cfg2) = origin();
    seed($clean);
    my ($rc, $out, $err) = scrub($cfg2, 'rewrite', '--reseal-broken=nope/a-task-plan.md', $clean, "$t2/dest");
    is($rc, 1, 'a name that matches no broken seal: exit 1');
    like($err, qr{names no file with a broken seal: nope/a-task-plan\.md}, 'and it is named');
};

subtest 'TC-4.2: each of these stops the run' => sub {
    my $tamper_report = sub {
        my ($repo) = @_;
        my $p = "$repo/$RUN/security.md";
        write_file($p, must_read_text($p) . "an added line\n");
    };
    my $tamper_round = sub {
        my ($repo) = @_;
        my $p = "$repo/$RUN/round";
        write_file($p, must_read_text($p) =~ s/^digest [0-9a-f]{12}$/digest 000000000000/mr);
    };
    # A stale manifest entry for a file the rewrite changes (FR5c).
    my $stale_entry = sub {
        my ($repo) = @_;
        my $p = "$repo/$MANIFEST";
        write_file($p, must_read_text($p) =~ s/("path" : "tools\/run\.sh",\s*"sha256" : ")[0-9a-f]+/${1}${\('0' x 64)}/r);
    };
    for my $case (['a tampered preserved report', $tamper_report, qr/body bound does not verify/, qr/\Q$RUN\E/],
                  ['a tampered round record', $tamper_round, qr/round record does not verify/, qr/\Q$RUN\E/],
                  ['a stale entry for a changed file', $stale_entry, qr/did not verify before the rewrite/,
                   qr{tools/run\.sh}]) {
        my ($name, $tamper, $why, $file) = @$case;
        my ($tmp, $repo, $cfg) = origin();
        seed($repo);
        $tamper->($repo);
        commit_all($repo, 'tampered', 1_700_000_200);
        my $before = snapshot($repo);
        my ($rc, $out, $err) = scrub($cfg, 'rewrite', $repo, "$tmp/dest");
        is($rc, 1, "$name: exit 1");
        like($err, $why, "$name: it says why");
        like($err, $file, "$name: it names the file");
        unlike("$out$err", qr/verified|\Q$TERM\E/, "$name: no success, no term");
        is(snapshot($repo), $before, "$name: the origin is unchanged");
    }
    for my $case (['a missing term list', undef], ['an empty term list', '']) {
        my ($name, $terms) = @$case;
        my ($tmp, $repo, $cfg) = origin(terms => $terms);
        unlink "$cfg/terms" unless defined $terms;
        write_file("$repo/notes.md", "nothing\n");
        commit_all($repo, 'notes');
        my ($rc, $out, $err) = scrub($cfg, 'rewrite', $repo, "$tmp/dest");
        is($rc, 1, "$name: exit 1");
        like($err, qr/privacy scanner is broken/, "$name: the scanner check stops it");
    }
};

subtest 'TC-4.4: a part-way failure reports no success; a used DEST is refused' => sub {
    my ($tmp, $repo, $cfg) = origin();
    seed($repo);
    write_file("$repo/later.md", "later $TERM\n");
    commit_all($repo, 'later', 1_700_000_200);
    my $p = "$repo/$RUN/security.md";
    write_file($p, must_read_text($p) . "an added line\n");
    commit_all($repo, 'tampered last', 1_700_000_300);
    my $before = snapshot($repo);
    my $dest = "$tmp/dest";
    my ($rc, $out, $err) = scrub($cfg, 'rewrite', $repo, $dest);
    is($rc, 1, 'exit 1');
    unlike($out, qr/rewrote|verified/, 'no success is reported');
    like($err, qr/discard .* and run again into a fresh DEST/, 'it says to discard DEST');
    ok(-d "$dest/.git/objects", 'objects had been written before the stop');
    is(snapshot($repo), $before, 'the origin is unchanged');
    ($rc, undef, $err) = scrub($cfg, 'rewrite', $repo, $dest);
    is($rc, 2, 'a second run into the same DEST: exit 2');
    like($err, qr/DEST already exists/, 'refused');
};

# ---- Task 331: --refs-from, --identities, a detached HEAD, strict reads ----

my $OTHER = 'zzq-other-term';

sub refs_of {
    my ($repo) = @_;
    return git_output($repo, 'for-each-ref', '--format=%(objectname) %(refname)');
}

sub rev {
    my ($repo, $what) = @_;
    return git_output($repo, 'rev-parse', $what) =~ s/\n\z//r;
}

sub gone {
    my ($repo, $id) = @_;
    my (undef, $c) = CWF::Common::capture_git({ chdir => $repo, stderr => 'discard' }, 'cat-file', '-e', $id);
    return $c != 0;
}

# Everything a run printed or wrote, for the no-term check.
sub run_text {
    my ($dest, @out) = @_;
    my $t = join '', map { $_ // '' } @out;
    for my $f (qw(report map)) {
        my $p = "$dest/.git/cwf-history-scrub/$f";
        $t .= must_read_text($p) if -r $p;
    }
    return $t;
}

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

my $STAMP = '1700000000 +0000';

# A plain origin: a term in a file, two commits and an annotated tag holding it.
sub plain_origin {
    my (%o) = @_;
    my ($tmp, $repo, $cfg) = origin(%o);
    write_file("$repo/notes.md", "host $TERM\n");
    my $c1 = commit_all($repo, 'notes', 1_700_000_100);
    write_file("$repo/more.md", "more\n");
    my $c2 = commit_all($repo, 'more', 1_700_000_200);
    git_must($repo, 'tag', '-a', '-m', "release $TERM", 'v1');
    return ($tmp, $repo, $cfg, $c1, $c2);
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

# A run that stops: its exit, its cause, no term or ref name shown, ORIGIN as it
# was, and DEST's refs untouched (or no DEST, for a stop before the clone).
sub stops {
    my ($name, $repo, $cfg, $dest, $args, $rc_want, $why) = @_;
    my $before = snapshot($repo);
    my ($rc, $out, $err) = scrub($cfg, 'rewrite', @$args, $repo, $dest);
    is($rc, $rc_want, "$name: exit $rc_want") or diag "$out\n$err";
    like($err, $why, "$name: it says why");
    unlike("$out$err", qr/\Q$TERM\E|refs\/|rewrote|verified/, "$name: no term, ref name or success");
    is(snapshot($repo), $before, "$name: the origin is unchanged");
    if ($rc_want == 2) {
        ok(!-e $dest, "$name: no DEST is made");
    } else {
        is(refs_of($dest), refs_of($repo), "$name: no ref in DEST moved");
    }
    return;
}

# A run that succeeds and verifies: no term shown or written, ORIGIN as it was.
sub rewrites {
    my ($name, $repo, $cfg, $dest, @args) = @_;
    my $before = snapshot($repo);
    my ($rc, $out, $err) = scrub($cfg, 'rewrite', @args, $repo, $dest);
    is($rc, 0, "$name: exit 0") or diag "$out\n$err";
    like($out, qr/verified:/, "$name: verified");
    unlike(run_text($dest, $out, $err), qr/\Q$TERM\E/, "$name: no output holds the term");
    is(snapshot($repo), $before, "$name: the origin is unchanged");
    return;
}

# verify exits 1, says why, and shows no term.
sub verify_fails {
    my ($name, $cfg, $dest, $why) = @_;
    my ($rc, $out, $err) = scrub($cfg, 'verify', $dest);
    is($rc, 1, "$name: exit 1");
    like($err, $why, "$name: it says why");
    unlike("$out$err", qr/\Q$TERM\E/, "$name: without the term");
    return;
}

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

subtest 'usage' => sub {
    my ($rc, undef, $err) = run_cmd({}, $SCRUB, 'rewrite', 'only-one');
    is($rc, 2, 'a missing argument: exit 2');
    like($err, qr/usage:/, 'with the usage');
};

done_testing();
