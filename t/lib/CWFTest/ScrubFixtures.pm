package CWFTest::ScrubFixtures;
#
# What the cwf-history-scrub tests share (Task 334, split from Task 317's one
# file): the fixture origins, a run of the tool, and the checks of a run that
# stops, one that verifies and a verify that fails. The caller isolates git.
#
use strict;
use warnings;
use utf8;
use Exporter 'import';
use Test::More;
use FindBin;
use Cwd ();
use Digest::SHA ();
use File::Temp qw(tempdir);
use JSON::PP ();
use CWFTest::Fixtures qw(run_cmd write_file must_read_text create_git_repo git_must git_output
                         commit_all sealed_disposition);
use CWFTest::PrivacyFixtures qw(link_scanner preserved_report);

our @EXPORT_OK = qw($SCRUB $TERM $TASK $KEY $MANIFEST origin plain_origin seed end_tree_ref snapshot
                    scrub refs_of rev run_text stops rewrites verify_fails);

our $SCRUB    = Cwd::realpath("$FindBin::Bin/..") . '/.cwf/scripts/command-helpers/cwf-history-scrub';
our $TERM     = 'zzq-private-host';
our $TASK     = 'implementation-guide/9-feature-x';
our $KEY      = 'abcdefabcdef-1700000000';
our $MANIFEST = '.cwf/security/script-hashes.json';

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

sub refs_of {
    my ($repo) = @_;
    return git_output($repo, 'for-each-ref', '--format=%(objectname) %(refname)');
}

sub rev {
    my ($repo, $what) = @_;
    return git_output($repo, 'rev-parse', $what) =~ s/\n\z//r;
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

1;
