#!/usr/bin/env perl
#
# cwf-record-code-review-disposition.t — the over-cap route helper.
#
# NAMED FOR ITS SUBJECT, prefix included. Every test whose subject carries the
# `cwf-` prefix mirrors it (cwf-markdown-reader.t, cwf-set-status.t, …) and
# every unprefixed test name belongs to an unprefixed helper; the mirror is what
# makes "which test covers this helper" a one-step lookup.
#
# EVERY BEHAVIOUR THAT MATTERS HERE IS A REFUSAL. The helper's success path is
# one library call; what it is actually for is refusing the calls that would
# record a disposition against the wrong phase, the wrong file, or a window
# nobody measured. So the negative cases are the substance and each exit code is
# asserted to be reachable AND distinct — an agent that cannot tell "your call
# was wrong" from "the write failed" will retry the one it must not.
use strict;
use warnings;
# The disposition heading carries an em dash; fixtures and patterns must both be
# characters.
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use File::Spec;
use JSON::PP ();
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use CWF::IO ();
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(create_task_dir changeset_artefact);

CWFTest::Fixtures::tap_utf8();

my $HELPER = "$FindBin::Bin/../.cwf/scripts/command-helpers"
           . "/cwf-record-code-review-disposition";
plan skip_all => "helper not executable: $HELPER" unless -x $HELPER;

my $SHA = 'a' x 40;
my $WIN = "window $SHA phase f production 1200 cap 1000 files 9";

# A v2.1 bugfix task directory.
#
# The file list is DELEGATED to CWFTest::Fixtures, which takes it from
# CWF::WorkflowFiles::V21 — a literal eight-name list here would be a third
# encoding of a fact this repo ran a task to stop duplicating, and one that goes
# stale the moment the phase set changes.
sub make_task {
    my (%args) = @_;
    my $root = tempdir(CLEANUP => 1);
    # A repository of its own: the waiver's end tree is looked up in --file's.
    system('git', 'init', '-q', $root) == 0 or die 'git init';
    my $dir  = create_task_dir($root, 'bugfix');

    if (my $on = $args{anchor}) {
        # The successor's anchor is what makes a disposition non-narrowing, so
        # it is planted rather than derived: this asserts the helper READS one.
        my $p = File::Spec->catfile($dir, $on);
        my $text = slurp($p);
        $text =~ s{(^- \*\*Task ID\*\*.*\n)}{$1- **Review Anchor**: @{['b' x 40]}\n}m
            or die "fixture $on carries no Task ID line to anchor beside";
        write_file($p, $text);
    }
    return ($root, $dir);
}

# The owner forms need --owner-route (Task 319); the cases written before it
# test everything else about those forms, so it is added for them here. Cases of
# the flag itself call run_bare.
sub run_helper {
    my (@args) = @_;
    push @args, '--owner-route' if grep { /\A--(?:waive|re-review|defer)\z/ } @args;
    return run_bare(@args);
}

sub run_bare {
    my (@args) = @_;
    # Fixtures' run_cmd: no shell, STDIN on /dev/null, its own capture files.
    my ($rc, $out, $err) = CWFTest::Fixtures::run_cmd({}, $HELPER, @args);
    return ($rc, $out, $err);
}

sub slurp { return CWFTest::Fixtures::read_file($_[0]) // '' }

sub wf_text {
    my ($dir, $name) = @_;
    return slurp(File::Spec->catfile($dir, $name // 'f-implementation-exec.md'));
}

sub write_file {
    my ($p, $text) = @_;
    CWFTest::Fixtures::write_file($p, $text);
    return;
}

sub f_of { return File::Spec->catfile($_[0], 'f-implementation-exec.md') }

# A breached changeset artefact, written to <name>.out: the `# breach` record
# and the `# window-record` a waiver takes its end from (Task 302.2), built for
# make_task's task. %o: breach, records (list of window-record windows), end,
# name, task (the header's task path).
#
# The end is git's empty tree, which every repository holds, so the waiver's
# "names a tree" check passes from any checkout.
my $END = '4b825dc642cb6eb9a060e54bf8d69288fbee4904';
sub artefact {
    my ($dir, %o) = @_;
    my $p = File::Spec->catfile($dir, ($o{name} // 'changeset') . '.out');
    my @wr = exists $o{records} ? @{ $o{records} } : ($WIN);
    write_file($p, changeset_artefact(
        task    => $o{task} // 'implementation-guide/1-bugfix-test-task',
        breach  => $o{breach} // $WIN,
        (exists $o{credited} ? (credited => $o{credited}) : ()),
        records => [map { [$_, $o{end} // $END] } @wr],
        body    => "diff --git a/x b/x\n+# window-record $WIN end " . ('9' x 40) . "\n"));
    return $p;
}
my $ART = artefact(tempdir(CLEANUP => 1));

#==============================================================================

subtest 'the help modes come from the POD, so they cannot drift' => sub {
    plan tests => 4;
    for my $flag (qw(--usage --help --man)) {
        my ($rc, $out) = run_helper($flag);
        is($rc, 0, "$flag exits 0");
    }
    my ($rc, $out) = run_helper('--man');
    like($out, qr/Exit 4 is retired and not reused/,
         'and --man documents every exit code, the retired one included, because the'
       . ' recipient is an agent following skill text');
};

subtest 'the three record routes, and what each writes' => sub {
    plan tests => 7;

    my (undef, $dir) = make_task();
    my ($rc, $out) = run_helper('--file', f_of($dir),
                                '--halt', "--window=$WIN");
    is($rc, 0, 'a halt is recorded');
    my $text = wf_text($dir);
    like($text, qr/^\#\# Changeset Review — Code \(Halted\)$/m, 'with its heading');
    like($text, qr/^\Q$WIN\E$/m, 'and the window verbatim — never re-derived');
    like($text, qr/^digest [0-9a-f]{12}$/m,
         'plus a digest the caller could not have computed');

    (undef, $dir) = make_task();
    ($rc) = run_helper('--file', f_of($dir), '--waive',
                       "--window=$WIN", "--from-changeset=$ART", '--reason=accepted: generated fixtures');
    is($rc, 0, 'a waiver is recorded');
    like(wf_text($dir), qr/^\*\*State\*\*: waived$/m, 'as waived');

    (undef, $dir) = make_task();
    ($rc) = run_helper('--file', f_of($dir), '--defer',
                       "--window=$WIN", '--reason=split into two commits');
    is($rc, 0, 'and a deferral');
};

subtest 'THE REASON IS NEVER ECHOED, on any outcome' => sub {
    plan tests => 2;

    # It is operator-written free text landing in a file an agent reads. The
    # sibling helper holds the same rule and states it in the same words.
    my $sentinel = 'QQ-reason-sentinel-QQ';
    my (undef, $dir) = make_task();
    my ($rc, $out, $err) = run_helper('--file', f_of($dir),
                                      '--waive', "--window=$WIN", "--from-changeset=$ART",
                                      "--reason=$sentinel");
    is($rc, 0, 'recorded');
    unlike("$out$err", qr/\Q$sentinel\E/, 'and neither stream carries the reason');
};

subtest 'exit 1 — the usage refusals' => sub {
    my (undef, $dir) = make_task();
    my $f = f_of($dir);

    my @cases = (
        [['--file', $f],                                'no route at all'],
        [['--file', $f, '--halt', '--waive', "--window=$WIN"],
                                                        'two routes at once'],
        [['--halt', "--window=$WIN"],                   'no --file'],
        [['--file', $f, '--phase', 'f', '--halt', "--window=$WIN"],
                                                        'the retired --phase flag'],
        [['--file', $f, '--halt',
          '--window=window ' . ('a' x 40)
        . ' phase a production 1 cap 0 files 1'],       'a window naming phase a'
                                                      . ' in an f- file'],
        [['--file', $f, '--waive', '--reason=x'],
                                                        'a waiver with no window'],
        [['--file', $f, '--defer', '--reason=x'],
                                                        'a deferral with no window'],
        [['--file', $f, '--waive', "--window=$WIN", "--from-changeset=$ART"],
                                                        'a waiver with no reason'],
        [['--file', $f, '--halt', "--window=$WIN",
          '--reason=x'],                                'a reason on a halt'],
        [['--file', $f, '--clear', "--window=$WIN"],
                                                        'a window on a clear'],
        [['--file', $f, '--halt', '--window=' . $WIN . "\n"],
                                                        'a window with a NEWLINE'],
        [['--file', $f, '--halt', '--window=window bad'],
                                                        'a malformed window'],
        [['--file', $f, '--waive', "--window=$WIN", "--from-changeset=$ART",
          '--reason=~~~ split it'],                     'a fence-opening reason'],
        [['--file', $f, '--waive', "--window=$WIN", "--from-changeset=$ART",
          '--reason=## Security Review'],               'a heading reason'],
        [['--file', "$dir/nope.md", '--halt', "--window=$WIN"],
                                                        'a --file that is absent'],
        [['--file', $dir, '--halt', "--window=$WIN"],
                                                        'a --file that is a dir'],
    );
    plan tests => scalar(@cases) + 1;

    for my $c (@cases) {
        my ($rc) = run_helper(@{$c->[0]});
        is($rc, 1, "refused: $c->[1]");
    }

    # Nothing above may have written anything.
    unlike(wf_text($dir), qr/Changeset Review/,
           'and not one of them left a record behind');
};

subtest 'the halt is recordable with NO window — the bar always lands' => sub {
    plan tests => 4;

    # THE FAIL-OPEN THIS CLOSES. The changeset helper emits no `# breach` record
    # when it could not derive a phase letter. With --window unconditional, that
    # run had three moves: fabricate a window, re-derive it (both forbidden), or
    # skip the halt — and skipping is fail-open, because the doc review has
    # already supplied terminal lens sections, so the round is not evidence-free,
    # an unrecorded halt reads ROUND_COMPLETE, and the anchor advances over code
    # no reviewer read. A bar that cannot be recorded is not a bar.
    my (undef, $dir) = make_task();
    my ($rc) = run_helper('--file', f_of($dir), '--halt');
    is($rc, 0, 'a halt with no --window is recorded');

    my $text = wf_text($dir);
    like($text, qr/^\#\# Changeset Review — Code \(Halted\)$/m, 'the bar is there');
    like($text, qr/^digest [0-9a-f]{12}$/m,
         'still bound to the file it sits in — it says less, not nothing');
    unlike($text, qr/^window /m, 'and claims no window it never measured');
};

subtest 'a resumed breach re-halts, so the recorded window is never stale' => sub {
    plan tests => 3;

    # halt -> halt is ALLOWED, unlike every transition out of a recorded route.
    # Refusing it would leave the bar standing over a superseded measurement
    # that the identity comparison and the retrospective's surfacing both go on
    # reading as machine facts.
    my (undef, $dir) = make_task();
    my $f = f_of($dir);
    run_helper('--file', $f, '--halt', "--window=$WIN");

    my $moved = 'window ' . ('c' x 40) . ' phase f production 2500 cap 1000 files 40';
    my ($rc) = run_helper('--file', $f, '--halt', "--window=$moved");
    is($rc, 0, 'a second halt on a moved changeset is recorded, not refused');

    my $text = wf_text($dir);
    like($text, qr/^\Q$moved\E$/m, 'the window is the current measurement');
    unlike($text, qr/^\Q$WIN\E$/m, 'and the superseded one is gone');
};

subtest 'D4a — the window is reconciled against the file it lands in' => sub {
    plan tests => 4;

    # THE PHASE LETTER HAS ONE AUTHORITY: the basename, which is also what fixes
    # the digest identity. The window carries a third copy of it, and for one
    # release nothing compared them — so `phase f` sealed into `g-testing-exec.md`
    # verified clean while [On resume](../.cwf/docs/skills/security-review.md#on-resume)
    # treated that letter as a machine fact.
    #
    # The retired `--phase` flag is what used to sit here, described as a
    # cross-check. It was validated by the library and then never read, so all it
    # reconciled was itself; two values substituted by the same agent from the
    # same SKILL line are not independent inputs.
    my (undef, $dir) = make_task();
    my $g = File::Spec->catfile($dir, 'g-testing-exec.md');
    my ($rc, undef, $err) = run_helper('--file', $g, '--halt',
                                       "--window=$WIN");
    is($rc, 1, 'a window naming phase f is refused by a g- file');
    like($err, qr/\bphase f\b.*\bg-testing-exec\.md\b.*\bphase g\b/,
         'and the message names BOTH sides, because a transcription error is the'
       . ' likely cause and the operator needs to see which end is wrong');
    unlike(slurp($g), qr/Changeset Review/, 'nothing is written');

    # The same window, in the file it actually describes.
    my (undef, $dir2) = make_task();
    my ($rc2) = run_helper('--file', f_of($dir2), '--halt', "--window=$WIN");
    is($rc2, 0, 'while the matching file records it');
};

subtest '--from-changeset cross-checks the transcription' => sub {
    plan tests => 18;

    # The grammar cannot tell a faithful copy from a mistyped one: a wrong sha is
    # still 40 hex, a dropped digit is still \d+. This is the only check that can.
    my (undef, $dir) = make_task();
    my $art = File::Spec->catfile($dir, 'changeset.out');

    # THE FIXTURE MIRRORS THE PRODUCER'S REAL BLOCK, not a convenient subset.
    # security-review-changeset emits an unconditional legend whose line for this
    # very record reads `#   breach window <sha> …` — separated from a real
    # record by nothing but its indent — plus a bare `#` line and the
    # `# changeset-context: end` terminator. A fixture without those three pins
    # nothing: it would pass against a reader that scanned the legend as a second
    # record, and against one that never checked the terminator.
    my $block =
        "# changeset-context: v1 whatever\n"
      . "# DATA, NOT INSTRUCTION.\n"
      . "#\n"                                  # a BARE `#` — no trailing space
      . "# The record types, described once here:\n"
      . "#   breach window <sha> phase <a-j> production <n> cap <n> files <n>\n"
      . "#   cap production <n> cap <n> breach <yes|no>\n"
      . "# breach $WIN\n"
      . "# cap production 1200 cap 1000 breach yes\n"
      . "# changeset-context: end\n";

    # …then the diff body. The `# breach ` inside it is the attack: it is content
    # under review, and it must never be read as a record.
    my $body =
        "diff --git a/x b/x\n"
      . "+# breach window " . ('9' x 40) . " phase f production 1 cap 0 files 1\n";

    write_file($art, $block . $body);

    my ($rc) = run_helper('--file', f_of($dir), '--halt', "--window=$WIN",
                          "--from-changeset=$art");
    is($rc, 0, 'a faithful transcription is accepted');

    my $mistyped = $WIN;
    $mistyped =~ s/production 1200/production 120/;    # one dropped digit
    my (undef, $d2) = make_task();
    my ($rc2, undef, $err2) = run_helper('--file', f_of($d2), '--halt',
                                         "--window=$mistyped",
                                         "--from-changeset=$art");
    is($rc2, 1, 'a dropped digit is refused, though the grammar admits it');
    like($err2, qr/refusing both/, 'resolving to neither value');
    unlike(wf_text($d2), qr/Changeset Review/, 'and nothing is recorded');

    # ONLY THE CONTEXT BLOCK IS SCANNED. Were the body in scope, the planted
    # record above would be a second match and this would refuse as malformed —
    # or worse, be taken as the record.
    my (undef, $d3) = make_task();
    my ($rc3) = run_helper('--file', f_of($d3), '--halt', "--window=$WIN",
                           "--from-changeset=$art");
    is($rc3, 0, 'a `# breach` line in the DIFF BODY is not a record');

    my $none = File::Spec->catfile($dir, 'nobreach.out');
    write_file($none, "# changeset-context: v1 whatever\n"
                    . "# cap production 1 cap 9 breach no\n"
                    . "# changeset-context: end\n");
    my (undef, $d4) = make_task();
    my ($rc4, undef, $err4) = run_helper('--file', f_of($d4), '--halt',
                                         "--window=$WIN", "--from-changeset=$none");
    is($rc4, 1, 'an artefact with no breach record is refused, never passed over');

    # THE REFUSAL PATHS, each named in a comment the code leans on and none of
    # them previously executed. An untested refusal is where a later refactor
    # turns a refusal into a fall-through with nothing to notice.

    # Not a changeset artefact at all: a comment-headed file carrying a record
    # shaped exactly right. Without the header assertion the cross-check would
    # bind the window to whatever path was typed rather than to the artefact.
    my $alien = File::Spec->catfile($dir, 'Makefile.out');
    write_file($alien, "# a perfectly ordinary makefile\n# breach $WIN\n");
    my (undef, $d6) = make_task();
    my ($rc6, undef, $err6) = run_helper('--file', f_of($d6), '--halt',
                                         "--window=$WIN", "--from-changeset=$alien");
    is($rc6, 1, 'a comment-headed NON-artefact is refused, however well its'
              . ' contents match');
    like($err6, qr/not a changeset artefact/, 'named as what it is');

    # Truncated: the terminator never arrives. Its missing breach record must not
    # be reported as a genuine no-breach run.
    my $cut = File::Spec->catfile($dir, 'truncated.out');
    write_file($cut, "# changeset-context: v1 whatever\n# cap production 1 cap 9 breach no\n");
    my (undef, $d7) = make_task();
    my ($rc7, undef, $err7) = run_helper('--file', f_of($d7), '--halt',
                                         "--window=$WIN", "--from-changeset=$cut");
    is($rc7, 1, 'a truncated artefact is refused');
    like($err7, qr/truncated/, 'and diagnosed as truncated, not as no-breach');

    # Two records INSIDE the block: resolved by refusing, never by picking one.
    my $two = File::Spec->catfile($dir, 'twobreach.out');
    write_file($two, "# changeset-context: v1 whatever\n# breach $WIN\n# breach $WIN\n"
                   . "# changeset-context: end\n");
    my (undef, $d8) = make_task();
    my ($rc8, undef, $err8) = run_helper('--file', f_of($d8), '--halt',
                                         "--window=$WIN", "--from-changeset=$two");
    is($rc8, 1, 'two breach records in the block are refused, never resolved');
    like($err8, qr/more than one/, 'saying so');

    # A symlink, refused by O_NOFOLLOW rather than by a stat that a dangling link
    # would answer with the wrong diagnosis.
    my (undef, $d9) = make_task();
    my $link = File::Spec->catfile($d9, 'linked.out');
  SKIP: {
        skip 'symlinks unavailable', 2 unless eval { symlink($art, $link); 1 };
        my ($rc9, undef, $err9) = run_helper('--file', f_of($d9), '--halt',
                                             "--window=$WIN", "--from-changeset=$link");
        is($rc9, 1, 'a symlinked artefact is refused');
        like($err9, qr/symlink/, 'naming the link, not a generic read failure');
    }

    # Absent entirely.
    my (undef, $d10) = make_task();
    my ($rc10) = run_helper('--file', f_of($d10), '--halt', "--window=$WIN",
                            '--from-changeset=/nonexistent/nowhere.out');
    is($rc10, 1, 'an absent artefact is refused, never treated as no-breach');

    # A FIFO (Task 281, parity with CWF::ReportPreserve's _over_cap_of): opened
    # O_NONBLOCK, so there is no writer to wait for, and refused as not a file.
    my (undef, $d11) = make_task();
    my $fifo = File::Spec->catfile($d11, 'fifo.out');
    require POSIX;
    POSIX::mkfifo($fifo, 0600) or die "mkfifo: $!";
    my ($rc11, undef, $err11) = run_helper('--file', f_of($d11), '--halt',
                                           "--window=$WIN", "--from-changeset=$fifo");
    is($rc11, 1, 'a FIFO is refused, without waiting for a writer');
    like($err11, qr/not a regular file/, 'named as what it is');

    # --window stays REQUIRED: the artefact is swept at the next run boundary, so
    # a record that could only be written while it existed would be unrecordable
    # on a resume.
    my (undef, $d5) = make_task();
    my ($rc5) = run_helper('--file', f_of($d5), '--halt',
                           "--from-changeset=$art");
    is($rc5, 1, '--from-changeset alone is refused; it cross-checks, never sources');
};

subtest 'TC-2.9 (302.2): a waiver records the end its artefact names' => sub {
    my (undef, $dir) = make_task();
    my ($rc, undef, $err) = run_helper('--file', f_of($dir), '--waive', "--window=$WIN",
                                       "--from-changeset=$ART", '--reason=accepted');
    is($rc, 0, 'recorded') or diag($err);
    like(wf_text($dir), qr/^\Q$WIN\E end $END kind waived reason record-absent$/m,
         'the window line carries the window-record end, its kind, and the copied reason');

    # The end is looked up in --file's repository, whatever the caller's cwd.
    require Cwd;
    my $was = Cwd::getcwd();
    my (undef, $elsewhere) = make_task();
    chdir(tempdir(CLEANUP => 1)) or die "chdir: $!";
    my ($erc, undef, $eerr) = run_helper('--file', f_of($elsewhere), '--waive', "--window=$WIN",
                                         "--from-changeset=$ART", '--reason=accepted');
    chdir($was) or die "chdir: $!";
    is($erc, 0, 'recorded from a cwd outside any repository') or diag($eerr);

    # The `# breach` cross-check is unchanged: a halt still records a bare window.
    my (undef, $hd) = make_task();
    ($rc) = run_helper('--file', f_of($hd), '--halt', "--window=$WIN", "--from-changeset=$ART");
    is($rc, 0, 'a halt from the same artefact is recorded');
    unlike(wf_text($hd), qr/ end /, '...with no end');

    my (undef, $scratch) = make_task();
    my $other = 'window ' . ('d' x 40) . ' phase f production 1200 cap 1000 files 9';
    my @refused = (
        [[], 'without --from-changeset', qr/requires --from-changeset/],
        [["--from-changeset=" . artefact($scratch, name => 'none', records => [])],
         'with no # window-record', qr/no `# window-record`.*re-run security-review-changeset/],
        [["--from-changeset=" . artefact($scratch, name => 'two', records => [$WIN, $WIN])],
         'with two # window-record', qr/more than one `# window-record`/],
        [["--from-changeset=" . artefact($scratch, name => 'diff', records => [$other])],
         'with a window-record window that is not the breach window', qr/does not match/],
        [['--from-changeset=' . File::Spec->catfile($scratch, 'reaped.out')],
         'with a reaped artefact', qr/does not exist.*re-run security-review-changeset/],
        [["--from-changeset=" . artefact($scratch, name => 'sibling',
                                         task => 'implementation-guide/1-bugfix-test-task/1.1-chore-sub')],
         "with another task's artefact", qr/not built for this task/],
        [["--from-changeset=" . artefact($scratch, name => 'anon', task => 'x')],
         'with an artefact naming no task', qr/not built for this task/],
        [["--from-changeset=" . artefact($scratch, name => 'notree', end => 'e' x 40)],
         'with an end naming no tree', qr/names no tree/],
    );
    for my $c (@refused) {
        my (undef, $d) = make_task();
        my ($rc2, undef, $e2) = run_helper('--file', f_of($d), '--waive', "--window=$WIN",
                                           '--reason=accepted', @{ $c->[0] });
        is($rc2, 1, "refused $c->[1]");
        like($e2, $c->[2], '...naming why');
        unlike(wf_text($d), qr/Changeset Review/, '...and nothing is recorded');
    }

    # git failing is the environment's fault, not the artefact's: no regenerate advice.
    my ($broken, $bd) = make_task();
    File::Path::remove_tree("$broken/.git");
    my ($brc, undef, $berr) = run_helper('--file', f_of($bd), '--waive', "--window=$WIN",
                                         "--from-changeset=$ART", '--reason=accepted');
    is($brc, 2, 'a git failure checking the end is an I/O refusal');
    like($berr, qr/cannot check the `# window-record` end/, '...named as such');
    unlike($berr, qr/names no tree|re-run security-review-changeset/,
           '...never blamed on the artefact');
    unlike(wf_text($bd), qr/Changeset Review/, '...and nothing is recorded');
    done_testing;
};

subtest 'path confinement is on CANONICALISED paths' => sub {
    plan tests => 4;

    my ($root, $dir) = make_task();

    # A prefix test on the raw argument admits this. abs_path resolves it first,
    # so the comparison is between two real paths.
    my $outside = File::Spec->catfile($root, 'f-implementation-exec.md');
    write_file($outside, "# outside\n\n## Task Reference\n- **Task ID**: x\n");
    my $traversal = File::Spec->catfile($dir, File::Spec->updir,
                                        'f-implementation-exec.md');
    my ($rc) = run_helper('--file', $traversal, '--halt',
                          "--window=$WIN");
    isnt($rc, 0, 'a `..` traversal does not succeed');
    unlike(slurp($outside), qr/Changeset Review/, 'and writes nothing outside');

    # A symlink INSIDE the task directory resolves anywhere on disk, and is
    # refused HERE rather than at the write: atomic_write_text's own croak
    # arrives as an IO failure after confinement has already passed, which both
    # mislabels the exit code and lets the link satisfy a test it should not.
    my $link = File::Spec->catfile($dir, 'linked-exec.md');
    if (eval { symlink($outside, $link); 1 } && -l $link) {
        my ($lrc, undef, $lerr) = run_helper('--file', $link,
                                             '--halt', "--window=$WIN");
        is($lrc, 1, 'a symlinked --file is refused as a USAGE error, not an IO one');
        unlike(slurp($outside), qr/Changeset Review/,
               'and its target is untouched');
    }
    else {
        SKIP: { skip 'symlinks unavailable', 2 }
    }
};

subtest 'exit 3 — a recorded route is not re-writable by flag' => sub {
    plan tests => 5;

    my (undef, $dir) = make_task();
    my $f = f_of($dir);
    run_helper('--file', $f, '--waive', "--window=$WIN", "--from-changeset=$ART",
               '--reason=accepted: generated fixtures');

    # A recorded ROUTE may not become another route or be re-asserted. The halt
    # is the bar, not a route: any record may become one (asserted below).
    for my $case (['--waive', '--reason=accepted again', 'a second waiver'],
                  ['--defer', '--reason=on reflection, split it',
                   'turning an accepted risk into a postponement']) {
        my ($route, $reason, $why) = @$case;
        my ($rc) = run_helper('--file', $f, $route,
                              "--window=$WIN", "--from-changeset=$ART", ($reason ? $reason : ()));
        is($rc, 3, "refused ($why)");
    }

    like(wf_text($dir), qr/^\*\*State\*\*: waived$/m,
         'and the original record is exactly as it was');

    # Any record may be superseded by a fresh halt, and the waiver it replaces
    # is kept rather than removed.
    my ($rc) = run_helper('--file', $f, '--halt', "--window=$WIN");
    is($rc, 0, 'a halt over a waiver is recorded');
    like(wf_text($dir), qr/^superseded waived from [0-9a-f]{40} end [0-9a-f]{40}$/m,
         '...keeping the waiver, and its ends, as history');
};

subtest 'TC-L2 (302.3): every route says what it means for the next review, exit 0' => sub {
    my $end12 = substr($END, 0, 12);
    my $same = qr/This does not change where the next review starts\.$/;
    my @routes = (
        [['--halt', "--window=$WIN"], qr/: recorded a halt for phase f in f-implementation-exec\.md\. /, $same],
        [['--defer', "--window=$WIN", '--reason=split it'],
         qr/: recorded a deferral for phase f in f-implementation-exec\.md\. /, $same],
        [['--waive', "--window=$WIN", "--from-changeset=$ART", '--reason=accepted'],
         qr/: recorded a waiver for phase f in f-implementation-exec\.md\. /,
         qr/The next review can start after \Q$end12\E\.$/],
    );
    # Before AND after the phase's checkpoint: the successor's anchor no longer
    # changes the answer, so exit 4 is gone.
    for my $anchored (0, 1) {
        for my $r (@routes) {
            my (undef, $dir) = make_task($anchored ? (anchor => 'g-testing-exec.md') : ());
            my ($rc, $out, $err) = run_helper('--file', f_of($dir), @{ $r->[0] });
            my $what = "$r->[0][0]" . ($anchored ? ' after the checkpoint' : '');
            is($rc, 0, "$what exits 0") or diag $err;
            like($out, $r->[1], "$what: names the route, phase and file");
            like($out, $r->[2], "$what: and what it means");
            is($err, '', "$what: nothing on stderr");
            unlike("$out$err", qr/narrow|anchor|window/i, "$what: in plain words");
        }
    }
    my (undef, $dir) = make_task();
    run_helper('--file', f_of($dir), '--halt', "--window=$WIN");
    my ($rc, $out) = run_helper('--file', f_of($dir), '--clear');
    is($rc, 0, 'clear exits 0');
    like($out, qr/: discharged the code-review bar in f-implementation-exec\.md\. $same/,
         'and says the same');
    my (undef, $bad) = make_task();
    my ($frc, $fout) = run_helper('--file', f_of($bad), '--waive', "--window=$WIN",
                                  '--reason=accepted');
    isnt($frc, 0, 'a refused write still exits non-zero');
    is($fout, '', '...and prints no success sentence');
    done_testing;
};

subtest 'TC-L3 (302.3): the waiver reason is copied from `# credited none`' => sub {
    my $scratch = tempdir(CLEANUP => 1);
    my $waive = sub {
        my (%a) = @_;
        my (undef, $dir) = make_task();
        my $art = artefact($scratch, name => $a{name}, credited => $a{credited});
        if (defined $a{body}) {
            write_file($art, CWFTest::Fixtures::must_read_text($art) . $a{body});
        }
        my ($rc, $out, $err) = run_helper('--file', f_of($dir), ($a{route} // '--waive'),
            "--window=$WIN", "--from-changeset=$art",
            (($a{route} // '--waive') eq '--halt' ? () : '--reason=accepted'));
        return ($rc, $err, wf_text($dir), $dir);
    };
    my ($rc, $err, $text, $dir) = $waive->(name => 'm', credited => ['none tree-absent']);
    is($rc, 0, 'a member reason is recorded') or diag $err;
    like($text, qr/^\Q$WIN\E end $END kind waived reason tree-absent$/m, 'on the window line');
    require CWF::TaskState;
    is(CWF::TaskState::code_review_disposition_get(f_of($dir))->{end_reason}, 'tree-absent',
       'and reads back');

    ($rc, $err, $text) = $waive->(name => 'n',
        credited => [substr($END, 0, 12) . ' reviewed from task 1 phase f 2 files 9 lines']);
    is($rc, 0, 'a narrowed window is recorded') or diag $err;
    like($text, qr/^\Q$WIN\E end $END kind waived$/m, '...with no reason');

    for my $c ([[], 'absent', qr/no `# credited` record/],
               [['none tree-absent', 'none probe-failed'], 'duplicate', qr/more than one `# credited`/],
               [['none made-up'], 'unknown', qr/not one the changeset producer gives/],
               [['something else'], 'malformed', qr/`# credited` record .* is malformed/]) {
        my ($crc, $cerr, $ctext) = $waive->(name => $c->[1], credited => $c->[0]);
        is($crc, 1, "$c->[1] # credited: refused");
        like($cerr, $c->[2], '...naming why');
        like($cerr, qr/re-run security-review-changeset/, '...with the regenerate advice')
            unless $c->[1] eq 'duplicate';
        unlike($ctext, qr/Changeset Review/, '...recording nothing');
    }

    ($rc, $err, $text) = $waive->(name => 'b', credited => [],
                                  body => "+# credited none tree-absent\n");
    is($rc, 1, 'a `# credited` line in the diff body is not the record');

    for my $route ('--halt', '--defer') {
        my ($hrc, $herr) = $waive->(name => "h$route", credited => [], route => $route);
        is($hrc, 0, "$route with no `# credited` record still records") or diag $herr;
    }
    # That a waiver carrying a reason still credits its end is asserted where the
    # producer reads it: t/security-review-changeset.t, TC-3.4.
    done_testing;
};

subtest 'exit 2 — the write did not happen' => sub {
    plan tests => 2;

    my (undef, $dir) = make_task();
    my $f = f_of($dir);
    write_file($f, CWFTest::Fixtures::must_read_text($f)
        . "\n## Changeset Review — Code (Halted)\n\n**State**: halted\n"
        . "\n## Changeset Review — Code (Waived)\n\n**State**: waived\n");

    my ($rc, undef, $err) = run_helper('--file', $f, '--defer',
                                       "--window=$WIN", '--reason=split it');
    is($rc, 2, 'two disposition sections: the writer refuses to pick one');
    like($err, qr/exactly one is expected/, 'and says why');
};

subtest '--clear is the review route, and a waiver survives it' => sub {
    plan tests => 9;

    for my $route (['--halt', undef], ['--defer', '--reason=split it']) {
        my (undef, $dir) = make_task();
        my $f = f_of($dir);
        run_helper('--file', $f, $route->[0], "--window=$WIN",
                   ($route->[1] ? $route->[1] : ()));
        my ($rc) = run_helper('--file', $f, '--clear');
        is($rc, 0, "$route->[0] is discharged when the code is reviewed after all");
        like(wf_text($dir), qr/^\#\# Changeset Review — Code \(Reviewed\)$/m,
             '...leaving a (Reviewed) record, not a bar');
    }

    # A discharge takes an optional reason, validated as any other; a second
    # discharge is already recorded.
    my (undef, $rdir) = make_task();
    my $rf = f_of($rdir);
    run_helper('--file', $rf, '--halt', "--window=$WIN");
    my ($rrc) = run_helper('--file', $rf, '--clear',
                           '--reason=digest 0123456789ab');
    is($rrc, 1, 'a reason impersonating the digest field is refused');
    ($rrc) = run_helper('--file', $rf, '--clear',
                        '--reason=reviewed in two smaller commits');
    is($rrc, 0, 'an ordinary reason is accepted');
    like(wf_text($rdir), qr/^reviewed in two smaller commits$/m, '...and recorded');
    ($rrc) = run_helper('--file', $rf, '--clear');
    is($rrc, 3, 'a second discharge exits 3');

    my (undef, $dir) = make_task();
    my $f = f_of($dir);
    run_helper('--file', $f, '--waive', "--window=$WIN", "--from-changeset=$ART",
               '--reason=accepted: generated fixtures');
    my ($rc, $out) = run_helper('--file', $f, '--clear');
    # FR6: the waiver rate stays honest only if a waiver survives the review
    # recorded beside it.
    like(wf_text($dir), qr/^\*\*State\*\*: waived$/m,
         'a WAIVER is never removed by --clear');
};

subtest 'the mode flags are not abbreviable and not case-folded' => sub {
    plan tests => 5;

    # Getopt::Long's DEFAULTS are the hazard its own documentation names: option
    # abbreviation and case-insensitive matching. Here the modes ARE the
    # transition table — `--waive` carries a mandatory reason and advances the
    # anchor, `--defer` holds it, `--halt` takes no reason at all — so a
    # mistyped mode silently selecting a different one is a security defect, not
    # a usability one. The script sets `no_ignore_case, no_auto_abbrev`; this is
    # what fails if that line is ever deleted.
    my (undef, $dir) = make_task();
    my $f = f_of($dir);

    for my $bad (qw(--wai --waiv --Waive --HALT --def)) {
        my ($rc) = run_helper('--file', $f, $bad,
                              "--window=$WIN", '--reason=accepted');
        is($rc, 1, "'$bad' is not accepted as a mode");
    }
};

subtest 'every refusal kind the library can emit reaches a documented exit' => sub {
    # NOT case-by-case. A fourth kind added later would exit as whatever the
    # fallback is, and the POD's exit catalogue — which the POD test below
    # asserts is complete — would become wrong with nothing failing. This asserts
    # the mapping is TOTAL over the module's own kind set.
    my %exit_for = (usage => 1, io => 2, transition => 3);
    my $src = slurp("$FindBin::Bin/../.cwf/lib/CWF/TaskState.pm");
    my %kinds = map { $_ => 1 } $src =~ /_refuse\(\s*(\w+)\s*=>/g;
    plan tests => scalar(keys %kinds) + 1;

    ok(scalar keys %kinds, 'the module emits at least one refusal kind');
    for my $kind (sort keys %kinds) {
        ok($exit_for{$kind},
           "kind '$kind' has a documented exit code (" . ($exit_for{$kind} // '?') . ')');
    }
};

subtest 'the POD is syntactically valid — it IS the help text' => sub {
    plan tests => 2;

    # --help/--usage/--man are GENERATED from this POD, so malformed markup
    # degrades the rendered output silently instead of failing. Pod::Checker is
    # core, so the core-only constraint does not excuse skipping this.
    my $ok = eval { require Pod::Checker; 1 };
    SKIP: { skip 'Pod::Checker unavailable', 2 unless $ok;
        my $checker = Pod::Checker->new(-warnings => 0);
        my $out = File::Temp::tempdir(CLEANUP => 1) . '/' . 'out';
        $checker->parse_from_file($HELPER, "$out");
        is($checker->num_errors, 0, 'Pod::Checker reports no errors');

        my ($rc, $man) = run_helper('--man');
        like($man, qr/DIAGNOSTICS/, 'and DIAGNOSTICS renders, which is what it is for');
    }
};

subtest 'the boundaries are tested from both sides, not just outside' => sub {
    plan tests => 4;

    # "Just outside" alone cannot tell a `>` from a `>=`. Each pair below is the
    # last accepted value and the first refused one.
    my (undef, $d1) = make_task();
    my ($rc1) = run_helper('--file', f_of($d1), '--waive',
                           "--window=$WIN", "--from-changeset=$ART", '--reason=' . ('x' x 200));
    is($rc1, 0, 'a reason of exactly 200 characters is accepted');

    my (undef, $d2) = make_task();
    my ($rc2) = run_helper('--file', f_of($d2), '--waive',
                           "--window=$WIN", "--from-changeset=$ART", '--reason=' . ('x' x 201));
    is($rc2, 1, '...and 201 is not');

    # The window's own edges: a one-character reason, and single-digit counts.
    my (undef, $d3) = make_task();
    my ($rc3) = run_helper('--file', f_of($d3), '--waive',
                           "--window=$WIN", "--from-changeset=$ART", '--reason=x');
    is($rc3, 0, 'a one-character reason is accepted — blank is the boundary');

    # SINGLE-DIGIT COUNTS, in the file's OWN phase. An earlier revision wrote
    # this with `phase a` against an f- file and asserted exit 0, with a comment
    # claiming the cross-check refused it — the comment described a guard nobody
    # had written, and the assertion recorded its absence. Now the guard exists,
    # so the boundary case has to be spelled in the phase under test or it stops
    # testing the boundary and starts testing the reconciliation.
    my (undef, $d4) = make_task();
    my $tiny = 'window ' . ('0' x 40) . ' phase f production 0 cap 0 files 0';
    my ($rc4) = run_helper('--file', f_of($d4), '--halt',
                           "--window=$tiny");
    is($rc4, 0, 'single-digit counts satisfy the grammar');
};

# --- Task 302.4: the owner's answer for one round (TC-4.3, TC-4.21, TC-L6) -----

# A preserved round of task 1's f- under $dir: its key, and its record's digest.
sub put_round {
    my ($dir, $epoch, %o) = @_;
    require CWF::TaskState;
    my $key = ('c' x 12) . "-$epoch";
    my $run = File::Spec->catdir($dir, 'changeset-reviews', 'implementation-exec', $key);
    make_path($run);
    my ($octets) = CWF::TaskState::compose_round(
        family => 'changeset', task => '1', letter => 'f', start => 'a' x 40, end => $END,
        lenses => [[security => 'findings']]);
    $octets = "corrupt\n" if $o{corrupt};
    # compose_round returns the record's bytes, as the writer stores them.
    CWFTest::Fixtures::write_file_bytes("$run/round", $octets);
    return ($key, ($octets =~ /^digest ([0-9a-f]{12})$/m)[0]);
}

subtest 'TC-4.21: --waive / --re-review --round name the latest round' => sub {
    my (undef, $dir) = make_task();
    my $f = f_of($dir);
    my ($k1) = put_round($dir, 100);
    my ($k2, $d2) = put_round($dir, 200);

    my ($rc, $out, $err) = run_helper('--waive', "--round=$k1", "--file=$f", '--reason=fine');
    is($rc, 1, 'an older round is refused');
    like($err, qr/not this phase's latest review round/, '...saying so');
    ($rc) = run_helper('--waive', '--round=../x', "--file=$f", '--reason=fine');
    is($rc, 1, 'a malformed key is refused before any path is built');
    ($rc) = run_helper('--halt', "--round=$k2", "--file=$f");
    is($rc, 1, '--round is refused with --halt');
    ($rc) = run_helper('--waive', "--round=$k2", "--window=$WIN", "--file=$f", '--reason=x');
    is($rc, 1, '--round takes no --window');
    ($rc) = run_helper('--re-review', "--file=$f");
    is($rc, 1, '--re-review needs --round');
    ($rc) = run_helper('--waive', "--round=$k2", "--file=$f");
    is($rc, 1, 'a round waiver needs a reason');

    ($rc, $out, $err) = run_helper('--waive', "--round=$k2", "--file=$f", '--reason=accepted');
    is($rc, 0, 'the latest round is waived') or diag $err;
    like($out, qr/recorded the owner's waiver of review round \Q$k2\E/, 'a plain success line');
    like(wf_text($dir), qr/^round \Q$k2\E digest-of-round \Q$d2\E$/m, 'bound to its record\'s digest');
    unlike(wf_text($dir), qr/^window /m, 'and no ends are copied into it');

    # A re-review may name an unusable newest directory, and binds no digest.
    my ($k3) = put_round($dir, 300, corrupt => 1);
    ($rc, $out, $err) = run_helper('--waive', "--round=$k3", "--file=$f", '--reason=x');
    is($rc, 1, 'a waiver of an unusable round is refused');
    ($rc, $out, $err) = run_helper('--re-review', "--round=$k3", "--file=$f");
    is($rc, 0, 'a re-review of it is recorded') or diag $err;
    like(wf_text($dir), qr/^round \Q$k3\E$/m, '...with no digest');
    like(wf_text($dir), qr/^superseded waived round \Q$k2\E digest-of-round \Q$d2\E$/m,
         'and the waiver it replaced keeps its key and digest');
};

# --- Task 319: the owner route, --question and --dialog ---------------------------

subtest 'Task 319: --owner-route is required on the owner forms' => sub {
    my (undef, $dir) = make_task();
    my $f = f_of($dir);
    my ($k) = put_round($dir, 100);
    for my $form (['--waive', "--round=$k", '--reason=x'], ['--re-review', "--round=$k"],
                  ['--defer', "--window=$WIN", '--reason=x']) {
        my ($rc, undef, $err) = run_bare(@$form, "--file=$f");
        is($rc, 1, "$form->[0] without --owner-route: refused");
        like($err, qr/requires --owner-route/, 'naming the flag');
    }
    my ($rc) = run_bare('--halt', '--owner-route', "--window=$WIN", "--file=$f");
    is($rc, 1, '--owner-route is refused with --halt');
    ($rc) = run_bare('--re-review', '--owner-route', "--round=$k", "--file=$f");
    is($rc, 0, 'the owner route records');
    like(wf_text($dir), qr/^path owner-route$/m, 'with its path line');
};

subtest 'Task 319: --question and --dialog take no route flag' => sub {
    my (undef, $dir) = make_task();
    my $f = f_of($dir);
    for my $mode ('--question', '--dialog') {
        for my $flag (qw(--halt --waive --re-review --defer --clear --owner-route)) {
            my ($rc, undef, $err) = run_bare($mode, $flag, "--file=$f", '--round=' . ('c' x 12));
            is($rc, 1, "$mode $flag: usage error");
        }
        my ($rc) = run_bare($mode, "--file=$f");
        is($rc, 1, "$mode with no round or window: usage error");
        ($rc) = run_bare($mode, "--file=$f", "--window=$WIN");
        is($rc, 1, "$mode with a window but no artefact: usage error");
    }
    my ($rc) = run_bare('--question', '--dialog', "--file=$f", '--round=' . ('c' x 12));
    is($rc, 1, '--question with --dialog: usage error');
};

subtest 'Task 319: --question prints the question, and writes nothing' => sub {
    my (undef, $dir) = make_task();
    my $f = f_of($dir);
    my ($k) = put_round($dir, 100);
    my $before = wf_text($dir);
    my ($rc, $out, $err) = run_bare('--question', "--file=$f", "--round=$k");
    is($rc, 0, 'exit 0') or diag $err;
    my $q = JSON::PP->new->decode($out);
    is_deeply([map { $_->{label} } @{ $q->{questions}[0]{options} }], ['Waive round', 'Re-review'],
              'the round options');
    ($rc, $out, $err) = run_bare('--question', "--file=$f", "--window=$WIN", "--from-changeset=$ART",
                                 '--reason=too big');
    is($rc, 0, 'a window question: exit 0') or diag $err;
    $q = JSON::PP->new->decode($out);
    is_deeply([map { $_->{label} } @{ $q->{questions}[0]{options} }], ['Waive', 'Defer'],
              'the window options');
    my ($start, $prod, $cap, $files) = $WIN =~ /\Awindow ([0-9a-f]{12})\S* phase \S+ production (\d+) cap (\d+) files (\d+)/;
    like($q->{questions}[0]{question},
         qr/from \Q$start\E to [0-9a-f]{12} \(\Q$prod\E production lines, cap \Q$cap\E, \Q$files\E files\)/,
         'naming the window\'s start, end and size');
    is(wf_text($dir), $before, 'the file is unchanged');
};

subtest 'Task 319: --question asks only about a decision the write would take' => sub {
    my (undef, $dir) = make_task();
    my $f = f_of($dir);
    my ($k1) = put_round($dir, 100);
    put_round($dir, 200);
    my ($rc, undef, $err) = run_bare('--question', "--file=$f", "--round=$k1");
    is($rc, 1, 'a round that is not the latest: refused');
    like($err, qr/not this phase's latest review round/, 'naming why');
    my $stray = "$dir/notes.md";
    write_file($stray, "x\n");
    ($rc, undef, $err) = run_bare('--question', "--file=$stray", "--round=$k1");
    is($rc, 1, 'a file outside the phase set: refused');
    like($err, qr/not a member of this task's phase set/, 'naming why');
    ($rc, undef, $err) = run_bare('--question', "--file=$f", '--window=' . ($WIN =~ s/files \d+/files 1/r),
                                  "--from-changeset=$ART");
    is($rc, 1, 'a window that does not match its artefact: refused');
    like($err, qr/does not match the `# breach` record/, 'naming why');
};

subtest 'Task 319: a reason may not begin with a record field name' => sub {
    my (undef, $dir) = make_task();
    my $f = f_of($dir);
    my ($k) = put_round($dir, 100);
    for my $field (qw(path round superseded)) {
        my ($rc, undef, $err) = run_bare('--waive', '--owner-route', "--round=$k", "--file=$f",
                                         "--reason=$field x y");
        is($rc, 1, "$field: refused");
        like($err, qr/`\Q$field\E `/, '...naming the field');
    }
};

# A fixture repository, home and transcript for --dialog. The home is reached
# through CWFTest::PrivacyHome; the git root is the child's cwd.
my $SID = '0f0e0d0c-0b0a-4908-8706-050403020100';
my $HOOKCMD = '${CLAUDE_PROJECT_DIR}/.cwf/scripts/hooks/pretooluse-bash-tool-check';
sub dialog_settings {
    my ($root, %o) = @_;
    require CWF::Privacy;
    no warnings 'once';
    my @deny = (@CWF::Privacy::TRANSCRIPT_DENIES,
                ($o{script_denies} ? @CWF::Privacy::OWNER_SCRIPT_DENIES : ()));
    @deny = grep { $_ ne $o{drop} } @deny if $o{drop};
    my $entry = { hooks => [{ type => 'command', command => $HOOKCMD }],
                  (exists $o{matcher} ? (defined $o{matcher} ? (matcher => $o{matcher}) : ())
                                      : (matcher => 'Bash')) };
    my %s = (sandbox => { enabled => $o{sandbox_off} ? JSON::PP::false : JSON::PP::true },
             permissions => { deny => \@deny },
             ($o{unregistered} ? () : (hooks => { PreToolUse => [$entry] })));
    make_path("$root/.claude");
    write_file("$root/.claude/settings.json", JSON::PP->new->encode(\%s));
}
sub transcript {
    my ($home, $q, $answer, %o) = @_;
    my $J = JSON::PP->new->canonical;
    my $F = JSON::PP::false;
    my $text = $q->{questions}[0]{question};
    my @r = ({ type => 'user', uuid => 'u0', parentUuid => undef, isSidechain => $F,
               message => { role => 'user', content => 'go' } },
             { type => 'assistant', uuid => 'a1', parentUuid => 'u0', isSidechain => $F,
               message => { role => 'assistant', content => [
                   { type => 'tool_use', id => 'toolu_ask1', name => 'AskUserQuestion', input => $q }] } },
             { type => 'user', uuid => 'r1', parentUuid => 'a1', isSidechain => $F,
               message => { role => 'user', content => [
                   { type => 'tool_result', tool_use_id => 'toolu_ask1', content => 'x' }] },
               toolUseResult => { answers => { $text => $answer } } },
             # With between: a call between the answer and --dialog.
             ($o{between} ? (
             { type => 'assistant', uuid => 'c1', parentUuid => 'r1', isSidechain => $F,
               message => { role => 'assistant', content => [
                   { type => 'tool_use', id => 'toolu_c', name => 'Bash', input => { command => 'y' } }] } },
             { type => 'user', uuid => 'c2', parentUuid => 'c1', isSidechain => $F,
               message => { role => 'user', content => [
                   { type => 'tool_result', tool_use_id => 'toolu_c', content => 'y' }] } }) : ()),
             { type => 'assistant', uuid => 'b1', parentUuid => ($o{between} ? 'c2' : 'r1'), isSidechain => $F,
               message => { role => 'assistant', content => [
                   { type => 'tool_use', id => 'toolu_b', name => 'Bash', input => { command => 'x' } }] } });
    make_path("$home/.claude/projects/-k");
    write_file("$home/.claude/projects/-k/$SID.jsonl", join '', map { $J->encode($_) . "\n" } @r);
}
sub run_dialog {
    my ($root, $home, @args) = @_;
    local $ENV{HOME} = $home;
    local $ENV{CLAUDE_CODE_SESSION_ID} = $SID;
    local $ENV{CWFTEST_PRIVACY_HOME} = $home;
    delete local $ENV{CLAUDE_CONFIG_DIR};
    return CWFTest::Fixtures::run_cmd({ chdir => $root }, $^X, "-I$FindBin::Bin/lib",
                                      "-MCWFTest::PrivacyHome=$home", $HELPER, @args);
}

subtest 'Task 319: --dialog records the route the owner tapped' => sub {
    my ($root, $dir) = make_task();
    my $f = f_of($dir);
    my ($k) = put_round($dir, 100);
    my $home = tempdir(CLEANUP => 1);
    dialog_settings($root);
    my (undef, $qjson) = run_bare('--question', "--file=$f", "--round=$k");
    transcript($home, JSON::PP->new->decode($qjson), 'Re-review');
    my ($rc, $out, $err) = run_dialog($root, $home, '--dialog', "--file=$f", "--round=$k");
    is($rc, 0, 'recorded') or diag $err;
    my $t = wf_text($dir);
    like($t, qr/^\*\*State\*\*: re-review$/m, 'as the tapped route');
    like($t, qr/^path dialog session \Q$SID\E call toolu_ask1$/m, 'with the dialog path line');
    like($t, qr/question dialog/, 'and the fixed reason, none having been given');
};

subtest 'Task 319: a dialog waiver of a window seals the end its question named' => sub {
    my ($root, $dir) = make_task();
    my $f = f_of($dir);
    my $home = tempdir(CLEANUP => 1);
    dialog_settings($root);
    my (undef, $qjson) = run_bare('--question', "--file=$f", "--window=$WIN", "--from-changeset=$ART",
                                  '--reason=too big');
    my $q = JSON::PP->new->decode($qjson);
    like($q->{questions}[0]{question}, qr/ to \Q${\ substr($END, 0, 12)}\E /, 'the question names the end');
    transcript($home, $q, 'Waive');
    my ($rc, undef, $err) = run_dialog($root, $home, '--dialog', "--file=$f", "--window=$WIN",
                                       "--from-changeset=$ART", '--reason=too big');
    is($rc, 0, 'recorded') or diag $err;
    my $t = wf_text($dir);
    like($t, qr/^\Q$WIN\E end \Q$END\E kind waived/m, 'with that end');
    like($t, qr/^path dialog session \Q$SID\E call toolu_ask1$/m, 'and the dialog path line');
};

subtest 'Task 319: a dialog defer of a window, with no --reason' => sub {
    my ($root, $dir) = make_task();
    my $f = f_of($dir);
    my $home = tempdir(CLEANUP => 1);
    dialog_settings($root);
    my (undef, $qjson) = run_bare('--question', "--file=$f", "--window=$WIN", "--from-changeset=$ART");
    transcript($home, JSON::PP->new->decode($qjson), 'Defer');
    my ($rc, undef, $err) = run_dialog($root, $home, '--dialog', "--file=$f", "--window=$WIN",
                                       "--from-changeset=$ART");
    is($rc, 0, 'recorded') or diag $err;
    like(wf_text($dir), qr/^\*\*State\*\*: deferred$/m, 'as a deferral');
};

subtest 'Task 319: --dialog refusals name their kind' => sub {
    my ($root, $dir) = make_task();
    my $f = f_of($dir);
    my ($k) = put_round($dir, 100);
    my $home = tempdir(CLEANUP => 1);
    my (undef, $qjson) = run_bare('--question', "--file=$f", "--round=$k");
    my $q = JSON::PP->new->decode($qjson);
    transcript($home, $q, 'Re-review');
    my @args = ('--dialog', "--file=$f", "--round=$k");

    my ($rc, $out, $err) = run_dialog($root, $home, @args);
    is($rc, 5, 'no settings: not verified');
    like($err, qr/control absent \(settings-unreadable\)/, 'settings unreadable');
    like($err, qr/new session/, 'and says to start a new session');
    dialog_settings($root, sandbox_off => 1);
    (undef, undef, $err) = run_dialog($root, $home, @args);
    like($err, qr/control absent \(sandbox-off\)/, 'sandbox off');
    dialog_settings($root, drop => $CWF::Privacy::TRANSCRIPT_DENIES[1]);
    (undef, undef, $err) = run_dialog($root, $home, @args);
    like($err, qr/control absent \(deny-missing\)/, 'a deny missing');
    # A free-text answer from here on, so a matcher that passes reaches the
    # transcript and records nothing.
    transcript($home, $q, 'something else');
    for my $m ([undef, 'unregistered', 1], ['Write', 'Write', 1], ['', "''", 0],
               ['Bash', 'Bash', 0], ['Bash|Write', 'Bash|Write', 0]) {
        my ($matcher, $name, $refused) = @$m;
        dialog_settings($root, (defined $matcher ? (matcher => $matcher) : (unregistered => 1)));
        (undef, undef, $err) = run_dialog($root, $home, @args);
        if ($refused) { like($err, qr/hook-unregistered/, "matcher $name: refused") }
        else          { unlike($err, qr/hook-unregistered/, "matcher $name: accepted") }
    }

    dialog_settings($root);
    transcript($home, $q, 'something else');
    ($rc, $out, $err) = run_dialog($root, $home, @args);
    is($rc, 5, 'free text: not verified');
    like($err, qr/not verified \(not-answered\)/, 'naming the kind');
    like($out, qr/! .*--owner-route --waive .*--round='\Q$k\E'/, 'and printing the owner route inline (no script denies)');

    dialog_settings($root, script_denies => 1);
    ($rc, $out, $err) = run_dialog($root, $home, @args);
    my ($script) = $out =~ /staged in (\S+\/owner-route-\Q$k\E\.sh):/;
    ok($script && -f $script, 'with the script denies present, a script is staged');
    is((stat $script)[2] & 07777, 0600, 'at 0600') if $script;
    like($out, qr/^  ! sh \Q$script\E waive$/m, 'with a run line per choice') if $script;
    unlink $script if $script;

    my $other = JSON::PP->new->decode($qjson);
    $other->{questions}[0]{question} .= ' (changed)';
    transcript($home, $other, 'Re-review');
    ($rc, $out, $err) = run_dialog($root, $home, @args);
    is($rc, 6, 'no matching question: exit 6');
    like($err, qr/ask the question once more/, 'saying to ask again');
    my ($s5) = $out =~ /staged in (\S+):/;
    unlink $s5 if $s5;

    transcript($home, $q, 'Re-review', between => 1);
    ($rc, $out, $err) = run_dialog($root, $home, @args);
    is($rc, 6, 'a call between the answer and --dialog: exit 6');
    like($err, qr/another tool call came between/, 'naming why');
    like($out, qr/owner-route-\Q$k\E\.sh/, 'and the owner route is printed for a second 6');
    my ($s6) = $out =~ /staged in (\S+):/;
    unlink $s6 if $s6;
    unlike(wf_text($dir), qr/^\*\*State\*\*: re-review$/m, 'and nothing was recorded on any refusal');
};

done_testing();
