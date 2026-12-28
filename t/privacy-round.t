#!/usr/bin/env perl
#
# privacy-round.t - the privacy step, the privacy lens and the round discard
# (Task 317, c- C2, C6, D-O8; e- TC-3.1 to TC-3.5). No case reads the owner's
# ~/.cwf or privgrep configuration: the home directory is a temp dir through
# $CWF::ReportPreserve::HOME_OF (a child process gets it from CWFTest::Fixtures),
# every scanner run names its --config, and fixture terms are synthetic.
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use FindBin;
use Cwd ();
use JSON::PP ();
use lib "$FindBin::Bin/lib";
use lib "$FindBin::Bin/../.cwf/lib";
use CWFTest::Fixtures qw(run_cmd write_file must_read_text create_git_repo git_must isolate_git);
use CWFTest::PrivacyFixtures qw(link_scanner preserved_report);
use CWF::Privacy ();
use CWF::ReportPreserve ();
use CWF::TaskState ();
CWFTest::Fixtures::tap_utf8();

my $REPO     = Cwd::realpath("$FindBin::Bin/..");
my $TERM     = 'zzq-private-host';

isolate_git(tempdir(CLEANUP => 1));

# A repository whose project selects cwf-privgrep, with a term list. Returns
# ($tmp, $repo, $cfg).
sub scanner_repo {
    my $tmp  = tempdir(CLEANUP => 1);
    my $repo = create_git_repo($tmp, unborn => 1) or die "no git repository\n";
    make_path("$tmp/home");
    write_file("$repo/implementation-guide/cwf-project.json", '{"privacy":{"scanner":"cwf"}}');
    my $cfg = link_scanner($repo, "$tmp/cfg", terms => "$TERM\tHOSTA\n");
    git_must($repo, 'add', 'implementation-guide');
    git_must($repo, 'commit', '-q', '-m', 'seed');
    return ($tmp, $repo, $cfg);
}

# A preserved report and its round record for task 9, phase f; returns the
# report's repo-relative path.
sub preserved {
    my ($repo, $key, $body, $answer) = @_;
    return preserved_report($repo, key => $key, body => $body, answer => $answer);
}

subtest 'TC-3.1: the privacy step fixes clear findings and lists the rest' => sub {
    my ($tmp, $repo, $cfg) = scanner_repo();
    local $CWF::ReportPreserve::HOME_OF = sub { "$tmp/home" };
    local $CWF::Privacy::PRIVGREP_CONFIG = $cfg;
    write_file("$repo/notes.md", "at $tmp/home/x on $TERM.\n");
    my $step = CWF::Privacy::privacy_step($repo, paths => ['notes.md']);
    is($step->{exit}, 0, 'clear findings only: the round may open') or diag explain $step;
    is(must_read_text("$repo/notes.md"), "at ~/x on HOSTA.\n", 'the location and the term are fixed');
    is_deeply($step->{fixed}, ['notes.md'], 'and the file is named as fixed');

    write_file("$repo/tok.md", "the x${TERM}y token\n");
    $step = CWF::Privacy::privacy_step($repo, paths => ['notes.md', 'tok.md']);
    is($step->{exit}, 5, 'an in-token term: put to the owner (exit 5)');
    like(join("\n", @{ $step->{lines} }), qr/tok\.md:1: core\/private-term-in-token/, 'named by rule');
    unlike(join("\n", @{ $step->{lines} }), qr/\Q$TERM\E/, 'no line holds the term');
    is_deeply([map { $_->{place} } @{ $step->{ask} }], ['tok.md'], 'and it is handed on to be asked about');
    is(must_read_text("$repo/tok.md"), "the x${TERM}y token\n", 'and it is not replaced');

    write_file("$repo/tracked.md", "on $TERM\n");
    write_file("$repo/.cwf/security/script-hashes.json", JSON::PP->new->encode(
        { docs => { t => { path => 'tracked.md', sha256 => '0' x 64 } } }));
    $step = CWF::Privacy::privacy_step($repo, paths => ['tracked.md']);
    is($step->{exit}, 6, 'a hash-tracked file with a term: stop (exit 6)');
    like(join("\n", @{ $step->{lines} }), qr/hash-tracked/, 'saying why');
    is(must_read_text("$repo/tracked.md"), "on $TERM\n", 'and it is never rewritten');
};

subtest 'TC-3.3: not configured, broken, and unvouched acceptances' => sub {
    my $tmp  = tempdir(CLEANUP => 1);
    my $repo = create_git_repo($tmp, unborn => 1) or die;
    make_path("$tmp/home");
    local $CWF::ReportPreserve::HOME_OF = sub { "$tmp/home" };
    write_file("$repo/a.md", "see $tmp/home/x\n");
    my $step = CWF::Privacy::privacy_step($repo, paths => ['a.md']);
    is($step->{exit}, 0, 'not configured: the round runs');
    is(must_read_text("$repo/a.md"), "see ~/x\n", 'with the locations fixed');

    write_file("$repo/implementation-guide/cwf-project.json", '{"privacy":{"required":true}}');
    git_must($repo, 'add', '-A');
    git_must($repo, 'commit', '-q', '-m', 'required');
    $step = CWF::Privacy::privacy_step($repo, paths => ['a.md']);
    is($step->{exit}, 6, 'required with no scanner: broken (exit 6)');

    my ($t2, $r2, $cfg) = scanner_repo();
    local $CWF::ReportPreserve::HOME_OF = sub { "$t2/home" };
    local $CWF::Privacy::PRIVGREP_CONFIG = $cfg;
    write_file("$r2/.privgrep-allow", "0123456789abcdef\ta.md\tgeneric\n");
    $step = CWF::Privacy::privacy_step($r2, paths => ['.privgrep-allow']);
    is($step->{exit}, 5, 'an acceptance line the ledger cannot vouch for: put to the owner');
    like(join("\n", @{ $step->{lines} }), qr/not trusted here/, 'naming why (sandbox off here)');
};

subtest 'TC-3.2: a preserved report is fixed only after its body bound' => sub {
    my ($tmp, $repo, $cfg) = scanner_repo();
    local $CWF::ReportPreserve::HOME_OF = sub { "$tmp/home" };
    local $CWF::Privacy::PRIVGREP_CONFIG = $cfg;
    my $rel = preserved($repo, 'abcdefabcdef-1700000000', "body text\n",
                        "- security-1: applied -- see $tmp/home/z\n");
    my $step = CWF::Privacy::privacy_step($repo, paths => [$rel]);
    is($step->{exit}, 0, 'a location in the Author Response: fixed, round opens') or diag explain $step;
    like(must_read_text("$repo/$rel"), qr{applied -- see ~/z}, 'the region is fixed');
    my ($bound) = CWF::ReportPreserve::body_bound(must_read_text("$repo/$rel"));
    ok($bound, 'and the body bound still holds');

    my $sealed = preserved($repo, 'abcdefabcdef-1700000001', "the reviewer saw $TERM\n");
    $step = CWF::Privacy::privacy_step($repo, paths => [$sealed]);
    is($step->{exit}, 6, 'a term in a sealed body: stop (exit 6)');
    like(join("\n", @{ $step->{lines} }), qr/cwf-review-round-discard/, 'naming the discard route');
    like(must_read_text("$repo/$sealed"), qr/saw \Q$TERM\E/, 'the sealed body is never rewritten');
};

# g- (owner decision): a report a later rule change makes private, committed and
# unchanged, is left for the history rewrite, as at commit time (FR1d).
subtest 'TC-3.2: a committed, unchanged preserved report is reported, not a stop' => sub {
    my ($tmp, $repo, $cfg) = scanner_repo();
    local $CWF::ReportPreserve::HOME_OF = sub { "$tmp/home" };
    local $CWF::Privacy::PRIVGREP_CONFIG = $cfg;
    # With its Author Response filled in, as a closed round's report has.
    my $rel = preserved($repo, 'abcdefabcdef-1700000007', "the reviewer saw $TERM at $tmp/home/q\n",
                        "- security-1: applied -- fixed\n");
    git_must($repo, 'add', '-A');
    git_must($repo, 'commit', '-q', '-m', 'round');
    my $step = CWF::Privacy::privacy_step($repo, paths => [$rel]);
    is($step->{exit}, 0, 'committed and unchanged: the round opens') or diag explain $step;
    like(join("\n", @{ $step->{notes} }), qr/left for the history rewrite/, 'and it is reported');
    is(scalar @{ $step->{notes} }, 1, 'once');
    unlike(join("\n", @{ $step->{notes} }), qr/\Q$TERM\E/, 'with no term');
    like(must_read_text("$repo/$rel"), qr/saw \Q$TERM\E at \Q$tmp\E/, 'and it is not rewritten');

    write_file("$repo/$rel", must_read_text("$repo/$rel") . "x\n");
    $step = CWF::Privacy::privacy_step($repo, paths => [$rel]);
    is($step->{exit}, 6, 'changed since it was committed: stop (exit 6)');
};

subtest 'TC-3.4: discarding a round' => sub {
    my ($tmp, $repo, $cfg) = scanner_repo();
    local $CWF::ReportPreserve::HOME_OF = sub { "$tmp/home" };
    local $CWF::Privacy::PRIVGREP_CONFIG = $cfg;
    my $key = 'abcdefabcdef-1700000002';
    preserved($repo, $key, "the reviewer saw $TERM\n");
    git_must($repo, 'add', '-A');
    git_must($repo, 'commit', '-q', '-m', 'round');
    my $task_dir = "$repo/implementation-guide/9-feature-x";
    my %a = (task_dir => $task_dir, task_num => '9', family => 'changeset',
             phase => 'implementation-exec', key => $key);

    my ($plan, $why) = CWF::Privacy::discard_plan($repo, %a, key => '../x');
    ok(!$plan, 'a forged run key: refused');
    ($plan, $why) = CWF::Privacy::discard_plan($repo, %a, key => 'abcdefabcdef-9');
    like($why // '', qr/no round/, 'a round that does not exist: refused');

    my $clean = 'abcdefabcdef-1700000003';
    preserved($repo, $clean, "nothing private\n");
    ($plan, $why) = CWF::Privacy::discard_plan($repo, %a, key => $clean);
    like($why // '', qr/no private text/, 'a round with nothing private: kept');

    my $phase_dir = "$task_dir/changeset-reviews/implementation-exec";
    my $link = 'abcdefabcdef-1700000004';
    symlink "$phase_dir/$clean", "$phase_dir/$link" or die;
    ($plan, $why) = CWF::Privacy::discard_plan($repo, %a, key => $link);
    like($why // '', qr/symlink is never followed/, 'a symlinked run directory: refused');
    unlink "$phase_dir/$link";

    # Task 324: a committed round is sealed history; only an unsealed one goes.
    ($plan, $why) = CWF::Privacy::discard_plan($repo, %a);
    like($why // '', qr/is sealed/, 'a committed round: refused');
    my $unsealed = 'abcdefabcdef-1700000005';
    preserved($repo, $unsealed, "the reviewer saw $TERM\n");
    ($plan, $why) = CWF::Privacy::discard_plan($repo, %a, key => $unsealed);
    ok($plan, 'an unsealed round whose report holds a term: may be discarded') or diag $why;
    like(join("\n", @{ $plan->{reports} || [] }), qr/security\.md/, 'naming the report');
    unlike(join("\n", @{ $plan->{reports} || [] }), qr/\Q$TERM\E/, 'never the term');
    my ($ok, $awhy) = CWF::Privacy::discard_apply($repo, $plan, %a, key => $unsealed);
    ok($ok, 'and is discarded') or diag $awhy;
    ok(!-e "$phase_dir/$unsealed", 'the run directory is gone');

    # f- round 3: a failure names the finish by hand, as a path, never a command.
    my $part = 'abcdefabcdef-1700000006';
    preserved($repo, $part, "the reviewer saw $TERM\n");
    ($plan, $why) = CWF::Privacy::discard_plan($repo, %a, key => $part);
    ok($plan, 'another unsealed round may be discarded') or diag $why;
    mkdir "$phase_dir/$part/sub" or die;
    ($ok, $awhy) = CWF::Privacy::discard_apply($repo, $plan, %a, key => $part);
    ok(!$ok, 'a run directory holding a directory: not removed');
    like($awhy // '', qr{finish by hand: remove \S+/changeset-reviews/implementation-exec/\Q$part\E and stage its removal\z},
         'naming the directory left to remove');
    unlike($awhy // '', qr/git add/, 'and no command to paste');
    rmdir "$phase_dir/$part/sub";

    my $stuck = 'abcdefabcdef-1700000007';
    preserved($repo, $stuck, "the reviewer saw $TERM\n");
    ($plan, $why) = CWF::Privacy::discard_plan($repo, %a, key => $stuck);
    ok($plan, 'a third unsealed round may be discarded') or diag $why;
    CWFTest::Fixtures::write_file("$repo/.git/index.lock", '');
    ($ok, $awhy) = CWF::Privacy::discard_apply($repo, $plan, %a, key => $stuck);
    unlink "$repo/.git/index.lock";
    ok(!$ok, 'a staging failure: reported');
    like($awhy // '', qr{staging it failed: stage the removal under \S+/changeset-reviews/implementation-exec\z},
         'naming the path to stage');
    unlike($awhy // '', qr/git add/, 'and no command to paste');

    my ($rc, $out, $err) = run_cmd({ chdir => $repo, stdin => '' },
        "$REPO/.cwf/scripts/command-helpers/cwf-review-round-discard", '--task-num=9',
        '--family=changeset', '--phase=implementation-exec', "--run-key=$clean");
    isnt($rc, 0, 'the owner route with no terminal: refused');
};

# f- round 3 (robustness-1): a location outside the Author Response region is
# sealed, needs no scanner to be seen, and stops the round; a report whose
# region cannot be found is checked whole; the discard sees a location too.
subtest 'TC-3.2: a location in a sealed body, with no scanner' => sub {
    my $tmp  = tempdir(CLEANUP => 1);
    my $repo = create_git_repo($tmp, unborn => 1) or die;
    make_path("$tmp/home");
    local $CWF::ReportPreserve::HOME_OF = sub { "$tmp/home" };
    my $key = 'abcdefabcdef-1700000010';
    my $rel = preserved($repo, $key, "the reviewer saw $tmp/home/q\n");
    my $step = CWF::Privacy::privacy_step($repo, paths => [$rel]);
    is($step->{exit}, 6, 'a location after the region (the sealed tail): stop') or diag explain $step;
    like(join("\n", @{ $step->{lines} }), qr/sealed body.*cwf-review-round-discard/s,
         'naming the discard route');
    like(must_read_text("$repo/$rel"), qr{saw \Q$tmp\E/home/q}, 'and the sealed body is untouched');

    # The body no longer matches its record: no region can be found.
    write_file("$repo/$rel", must_read_text("$repo/$rel") . "edited after $tmp/home/r\n");
    $step = CWF::Privacy::privacy_step($repo, paths => [$rel]);
    is($step->{exit}, 6, 'an unlocatable region: the whole file is checked, and stops');

    # Left uncommitted: only an unsealed round is discarded (Task 324).
    my ($plan, $why) = CWF::Privacy::discard_plan($repo, task_dir => "$repo/implementation-guide/9-feature-x",
        task_num => '9', family => 'changeset', phase => 'implementation-exec', key => $key);
    ok($plan, 'with no scanner, a round holding a location may be discarded') or diag $why;
    unlike(join("\n", @{ ($plan // {})->{reports} || [] }), qr/\Q$tmp\E/, 'never naming the location');
};

subtest 'TC-3.1/3.2: the producer runs the step' => sub {
    my $tmp  = tempdir(CLEANUP => 1);
    my $repo = create_git_repo($tmp, unborn => 1) or die;
    my $home = $ENV{CWFTEST_PRIVACY_HOME} or return plan skip_all => 'no test privacy home';
    my $task = "$repo/implementation-guide/1-bugfix-fix-thing";
    write_file("$repo/README.md", "seed\n");
    git_must($repo, 'add', '-A');
    git_must($repo, 'commit', '-q', '-m', 'seed');
    # An exec run needs a baseline and reviews committed work only (Task 324).
    write_file("$task/a-task-plan.md", "# Plan\n\n## Task Reference\n- **Branch**: bugfix/1-fix-thing\n"
                                     . CWFTest::Fixtures::baseline_line($repo)
                                     . "- **Template Version**: 2.2\n\n");
    git_must($repo, 'add', '-A');
    git_must($repo, 'commit', '-q', '-m', 'plan');
    git_must($repo, 'branch', '-M', 'main');
    git_must($repo, 'checkout', '-q', '-b', 'bugfix/1-fix-thing');
    my $helper = "$REPO/.cwf/scripts/command-helpers/security-review-changeset";
    write_file("$repo/notes.md", "see $home/x\n");
    git_must($repo, 'add', '-A');
    git_must($repo, 'commit', '-q', '-m', 'notes');
    my ($rc, $out, $err) = run_cmd({ chdir => $repo }, $helper, '--phase-stem=implementation-exec');
    is($rc, 0, 'a clear finding fixed: the round opens') or diag $err;
    is(must_read_text("$repo/notes.md"), "see ~/x\n", 'the window file is fixed before capture');
    like($err, qr/privacy: fixed notes\.md/, 'and named');
    my ($path) = $out =~ /wrote \d+ lines to (.+)$/m;
    unlike(defined $path ? must_read_text($path) : '', qr/\Q$home\E/, 'the .out holds no home path');
    unlink $path if defined $path;

    write_file("$repo/kept.md", "see $home/y\n");
    write_file("$repo/.cwf/security/script-hashes.json", JSON::PP->new->encode(
        { docs => { t => { path => 'kept.md', sha256 => '0' x 64 } } }));
    git_must($repo, 'add', '-A');
    git_must($repo, 'commit', '-q', '-m', 'kept');
    ($rc, $out, $err) = run_cmd({ chdir => $repo }, $helper, '--phase-stem=implementation-exec');
    is($rc, 6, 'a location in a hash-tracked file: privacy-stop (exit 6)');
    like($err, qr/privacy-stop/, 'saying so') and unlike($out, qr/wrote \d+ lines/, 'with no round');
};

subtest 'TC-3.5: the privacy lens in the roster' => sub {
    ok(CWF::Common::is_changeset_reviewer('privacy'), 'privacy is a reviewer');
    is_deeply(CWF::TaskState::expected_lenses('g', 318), ['Security', 'Best-Practice', 'Privacy'],
              'g- runs Security, Best-Practice, Privacy');
    ok((grep { $_ eq 'Privacy' } @{ CWF::TaskState::expected_lenses('f', 318) }),
       'expected from Task 318');
    ok(!(grep { $_ eq 'Privacy' } @{ CWF::TaskState::expected_lenses('f', 317) }),
       'not before it (earlier records were reviewed before the lens existed)');
};

done_testing();
