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
    my $repo = create_git_repo($tmp) or die "no git repository\n";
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
    my $st = CWF::TaskState::code_review_disposition_get("$dest/$TASK/f-implementation-exec.md");
    ok($st && $st->{verified}, 'the disposition, its reason relabelled, verifies');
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

subtest 'g-: a disposition written before records were sealed is rewritten and listed' => sub {
    my ($tmp, $repo, $cfg) = origin();
    seed($repo);
    my $wf = "$TASK/g-testing-exec.md";
    write_file("$repo/$wf", "# Testing\n\n## Review: Owner Choice (Deferred)\n\n"
                           . "Deferred while waiting on $TERM.\n");
    my $id = CWF::ArtefactHelpers::record_identity('9', 'g');
    my $before = CWF::TaskState::disposition_seal_verifies([split /^/, must_read_text("$repo/$wf")], $id);
    is($before && $before->{why}, '<no digest>', 'the fixture is an unsealed record');
    commit_all($repo, 'an old owner choice', 1_700_000_200);
    my $dest = "$tmp/dest";
    my ($rc, $out, $err) = scrub($cfg, 'rewrite', $repo, $dest);
    is($rc, 0, 'exit 0') or diag "$out\n$err";
    my $report = must_read_text("$dest/.git/cwf-history-scrub/report");
    like($report, qr{^unsealed-record\t\Q$wf\E$}m, 'it is listed as unsealed');
    my $text = git_output($dest, 'show', "HEAD:$wf");
    unlike($text, qr/\Q$TERM\E/, 'its text is rewritten');
    my $after = CWF::TaskState::disposition_seal_verifies([split /^/, $text], $id);
    is($after && $after->{why}, '<no digest>', 'and no seal is added: it is as unverified as before');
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

subtest 'g-: --reseal-broken reseals the seals the owner names, with a note' => sub {
    my ($tmp, $repo, $cfg) = origin();
    seed($repo);
    my $rel = "$TASK/f-implementation-exec.md";
    my $wf  = "$repo/$rel";
    CWF::TaskState::off_record_evidence_set($wf, 'fixture evidence');
    # Both seals broken, as a migration that edited the file without resealing would leave them.
    write_file($wf, (must_read_text($wf) =~ s/^digest [0-9a-f]{12}$/digest 000000000000/mr)
                    . "A later edit about $TERM.\n");
    my @before = split /^/, must_read_text($wf);
    is(CWF::TaskState::off_record_evidence_verify(\@before), 0, 'the fixture marker is broken');
    commit_all($repo, 'a migration slip', 1_700_000_200);

    my $dest = "$tmp/dest";
    my ($rc, $out, $err) = scrub($cfg, 'rewrite', "--reseal-broken=$rel", $repo, $dest);
    is($rc, 0, 'named: exit 0') or diag "$out\n$err";
    like(must_read_text("$dest/.git/cwf-history-scrub/report"), qr{^resealed-broken\t\Q$rel\E$}m,
         'it is listed as resealed');
    my $text = git_output($dest, 'show', "HEAD:$rel");
    unlike($text, qr/\Q$TERM\E/, 'its text is rewritten');
    is(() = $text =~ /Resealed by the history rewrite at the owner's request/g, 2,
       'each resealed record carries the note');
    my @l = split /^/, $text;
    is(CWF::TaskState::off_record_evidence_verify(\@l), 1, 'the marker verifies');
    my $st = CWF::TaskState::code_review_disposition_get("$dest/$rel");
    ok($st && $st->{verified}, 'the disposition verifies, note included') or diag explain $st;

    my ($t2, $clean, $cfg2) = origin();
    seed($clean);
    ($rc, $out, $err) = scrub($cfg2, 'rewrite', '--reseal-broken=nope/a-task-plan.md', $clean, "$t2/dest");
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
    # A sealed disposition whose digest is wrong: unlike an unsealed one, it stops.
    my $tamper_disposition = sub {
        my ($repo) = @_;
        my $p = "$repo/$TASK/f-implementation-exec.md";
        write_file($p, must_read_text($p) =~ s/^digest [0-9a-f]{12}$/digest 000000000000/mr);
    };
    for my $case (['a tampered preserved report', $tamper_report, qr/body bound does not verify/, qr/\Q$RUN\E/],
                  ['a tampered disposition', $tamper_disposition, qr/disposition does not verify/,
                   qr{\Q$TASK\E/f-implementation-exec\.md}],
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

subtest 'usage' => sub {
    my ($rc, undef, $err) = run_cmd({}, $SCRUB, 'rewrite', 'only-one');
    is($rc, 2, 'a missing argument: exit 2');
    like($err, qr/usage:/, 'with the usage');
};

done_testing();
