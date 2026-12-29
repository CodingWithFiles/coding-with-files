#!/usr/bin/env perl
#
# v22-rounds.t — Task 302.6: shared review rounds by format version.
#
#   Step 2  v2.1 keeps today's letters (b-/c- keep no rounds), and a format
#           version that cannot be read refuses at every gate and writer
#   Step 3  one block format and the mask
#   Step 4  previous_round and classify_report
#   Step 5  the producer then review-report-preserve, two rounds per family
#
use strict;
use warnings;
use utf8;
use Test::More;
use Encode ();
use JSON::PP ();
use Cwd ();
use File::Temp qw(tempdir);
use File::Path qw(remove_tree);
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(write_file write_file_bytes read_file must_read_bytes run_cmd commit_all);
use CWF::TaskState ();
use CWF::TaskPath ();
use CWF::IO ();
use POSIX ();
use CWF::Common ();
use CWFTest::CredentialSamples qw(tokens key_lines key_markers holds_piece);

CWFTest::Fixtures::tap_utf8();

my $HELPERS = "$FindBin::Bin/../.cwf/scripts/command-helpers";

# A git repository holding one feature task whose phase files carry $headers
# (file => version; undef for no header). Returns ($root, $task_dir).
sub task_repo {
    my (%headers) = @_;
    my $root = tempdir(CLEANUP => 1);
    system('git', 'init', '-q', $root) == 0 or die 'git init';
    my $dir = "$root/implementation-guide/1-feature-rounds";
    for my $f (sort keys %headers) {
        write_file("$dir/$f", "# T\n**Task**: 1 (feature)\n\n## Task Reference\n"
            . (defined $headers{$f} ? "- **Template Version**: $headers{$f}\n" : '')
            . "\n## Status\n**Status**: In Progress\n");
    }
    return ($root, $dir);
}

my %V21 = map { $_ => '2.1' } qw(a-task-plan.md b-requirements-plan.md c-design-plan.md
                                 d-implementation-plan.md f-implementation-exec.md g-testing-exec.md);
my %MIXED = (%V21, 'g-testing-exec.md' => '2.2');

subtest 'v2.1: b- and c- keep no rounds' => sub {
    my ($root, $dir) = task_repo(%V21);
    for my $letter (qw(b c)) {
        is(CWF::TaskState::round_family($letter, $dir), undef, "$letter: no round family");
        my ($octets, $why) = CWF::TaskState::compose_round(
            family => 'plan', task => '1', letter => $letter, version => '2.1',
            lenses => [['security', 'no findings']], masked => 'c' x 64);
        ok(!defined $octets, "compose_round refuses letter $letter at 2.1");
        like($why, qr/no round record/, 'naming why');
    }
    my (undef, $why) = CWF::TaskState::round_record_of_wf("$dir/b-requirements-plan.md");
    is($why, 'run-key-absent', 'round_record_of_wf on a v2.1 b- file: run-key-absent');

    my ($rc, $out, $err) = run_cmd({ chdir => $root }, "$HELPERS/cwf-record-finding-resolution",
        '--task-num=1', '--phase=b', '--run-key=' . ('a' x 12) . '-1', '--lens=security',
        '--finding=security-1', '--resolution=applied');
    isnt($rc, 0, 'cwf-record-finding-resolution --phase=b is refused');
    like($err, qr/phase b takes no finding resolutions/, 'naming the version rule');

    ok(!eval { CWF::TaskState::code_review_disposition_set("$dir/c-design-plan.md",
                   kind => 're-review', round => ('a' x 12) . '-1'); 1 },
       'an owner round record on a v2.1 c- file is refused');
    like("$@", qr/keeps no round records in this task's format version/, 'naming the rule');
    done_testing;
};

subtest 'a format version that cannot be read refuses at every gate' => sub {
    my ($root, $dir) = task_repo(%MIXED);
    my ($rc, $out, $err) = run_cmd({ chdir => $root }, "$HELPERS/plan-mechanical-check",
        '--task-num=1', '--plan-type=implementation');
    is($rc, 1, 'plan-mechanical-check exits 1');
    like($err, qr/format-version-mixed/, 'naming the class');

    ($rc, $out, $err) = run_cmd({ chdir => $root }, "$HELPERS/cwf-record-finding-resolution",
        '--task-num=1', '--phase=g', '--run-key=' . ('a' x 12) . '-1', '--lens=security',
        '--finding=security-1', '--resolution=applied');
    isnt($rc, 0, 'cwf-record-finding-resolution refuses');
    like($err, qr/format-version-mixed/, 'naming the class');

    ($rc, $out, $err) = run_cmd({ chdir => $root }, "$HELPERS/workflow-manager", 'control',
        '--current-phase=g-testing-exec', '--task-num=1');
    like($out, qr/\Aask-user\nformat version unreadable \(format-version-mixed\)/,
         'control asks the owner, never continue');

    ($rc, $out, $err) = run_cmd({ chdir => $root }, "$HELPERS/security-review-changeset",
        '--phase-stem=testing-exec', '--task-num=1');
    is($rc, 1, 'the producer exits 1');
    like($err, qr/format-version-mixed/, 'naming the class');
    done_testing;
};

# ---- Step 3: one block format and the mask (D3, D3a) ------------------------

my %ROUND_PHASE = (b => 'requirements', c => 'design', d => 'implementation',
                   f => 'implementation-exec', g => 'testing-exec');
my %FILE = (b => 'b-requirements-plan.md', c => 'c-design-plan.md',
            d => 'd-implementation-plan.md', f => 'f-implementation-exec.md',
            g => 'g-testing-exec.md');
my $KEY = ('a' x 12) . '-1700000000';

sub block {
    my ($letter, %o) = @_;
    my $title = $o{title} // "Review: $ROUND_PHASE{$letter}";
    return "## $title\n\nRun key: `$KEY`\n\n### Security Review\n\n**State**: "
         . ($o{state} // 'no findings') . "\n\n"
         . (defined $o{qualifier} ? "$o{qualifier}\n\n" : '')
         . "Summary: " . ($o{summary} // 'fine') . "\n\n";
}

sub wf_body {
    my ($letter, %o) = @_;
    return "# T\n**Task**: 1 (feature)\n\n## Task Reference\n- **Template Version**: 2.2\n"
         . "- **Reviewers launched**: security\n\n## Goal\nx\n\n"
         . ($o{before} // '') . block($letter, %o) . ($o{after} // '')
         . "## Status\n**Status**: In Progress\n" . ($o{next} // '');
}

subtest 'v2.2: the `## Review:` block is read for every round-keeping letter' => sub {
    for my $letter (sort keys %ROUND_PHASE) {
        my @lines = split /^/, wf_body($letter);
        my ($shape, $states) = CWF::TaskState::review_states_of_lines(\@lines, '2.2');
        is($shape, 'block', "$letter: the block shape");
        is($states->{Security}{state}, 'no findings', "$letter: its lens at level 3");
        my (undef, $key) = CWF::TaskState::plan_review_header_get(wf_body($letter), '2.2');
        is($key, $KEY, "$letter: its run key inside the block");
        my (undef, $v21) = CWF::TaskState::review_states_of_lines(\@lines, '2.1');
        ok(!($v21->{Security} && $v21->{Security}{state}), "$letter: the v2.1 reader does not take it");
    }
    my @earlier = split /^/, wf_body('d', title => 'Earlier reviews (migrated from v2.1)');
    my (undef, $none) = CWF::TaskState::review_states_of_lines(\@earlier, '2.2');
    is_deeply($none, {}, 'an Earlier reviews heading is never read as a review');
    done_testing;
};

subtest 'v2.2: the mask' => sub {
    my $hash = sub { CWF::TaskState::review_record_masked_hash($_[0], $_[1] // 'f', '1', '2.2') };
    for my $letter (sort keys %ROUND_PHASE) {
        is($hash->(wf_body($letter, state => 'findings'), $letter),
           $hash->(wf_body($letter), $letter), "$letter: recording the round is not a change");
    }
    isnt($hash->(wf_body('f', after => "Free text under the lens.\n\n")), $hash->(wf_body('f')),
         'free text under a lens heading is a change');

    is($hash->(wf_body('f', summary => "fine \x{2014} still")), $hash->(wf_body('f')),
       'a summary holding a visible non-ASCII character is masked');
    # Upgraded, so U+0085 and U+0009 reach the mask as UTF-8 and meet the
    # line-break rule, not the decode.
    for my $cp (0x202E, 0x200B, 0x85, 0x09) {
        my $body = wf_body('f', summary => 'fine ' . chr($cp) . 'x');
        utf8::upgrade($body);
        isnt($hash->($body), $hash->(wf_body('f')),
             sprintf('a summary holding U+%04X is not masked (303.1.1)', $cp));
    }
    my $q = sub { wf_body('f', qualifier => $_[0]) };
    is($hash->($q->('no findings: on main')), $hash->($q->('no findings: elsewhere')),
       'a qualifier in the strict form is masked');
    isnt($hash->($q->("no findings: on\tmain")), $hash->($q->('no findings: on main')),
         'a qualifier holding a tab is not masked');
    isnt($hash->($q->("no findings: ok \x{2764}\x{FE0F}")), $hash->($q->('no findings: on main')),
         'a qualifier holding a variation selector is not masked');
    my $bad = CWF::IO::encode_text(wf_body('f'));
    $bad =~ s/Summary: fine/Summary: fine \xFF/;
    isnt($hash->($bad), $hash->(wf_body('f')), 'a summary that is not UTF-8 is not masked');

    isnt($hash->(wf_body('f', before => block('f'))),
         $hash->(wf_body('f', before => block('f', state => 'findings'))),
         'a duplicated block is not masked');

    my $old = 'Earlier reviews (migrated from v2.1)';
    isnt($hash->(wf_body('f', before => block('f', title => $old))),
         $hash->(wf_body('f', before => block('f', title => $old, state => 'findings'))),
         'an Earlier reviews block is never masked');

    my $na = sub { wf_body('f', next => "**Next Action**: $_[0]\n") };
    is($hash->($na->('/cwf-testing-exec')), $hash->($na->('/cwf-retrospective 302.6')),
       'a strict Next Action is masked, with or without a task number');
    isnt($hash->($na->('/cwf-testing-exec then tidy up')), $hash->($na->('/cwf-testing-exec')),
         'trailing text is a change');
    my $v21 = sub { CWF::TaskState::review_record_masked_hash($_[0], 'f', '1') };
    isnt($v21->($na->('/cwf-testing-exec')), $v21->($na->('/cwf-retrospective')),
         'v2.1 keeps every Next Action in the hash');
    done_testing;
};

sub slurp { local $Carp::CarpLevel = 1; return CWFTest::Fixtures::must_read_text($_[0]) }

subtest 'v2.2: the owner heading for every round-keeping letter' => sub {
    my %v22 = map { $_ => '2.2' } 'a-task-plan.md', values %FILE;
    for my $letter (sort keys %FILE) {
        my (undef, $dir) = task_repo(%v22);
        my $f = "$dir/$FILE{$letter}";
        ok(eval { CWF::TaskState::code_review_disposition_set($f, kind => 're-review', round => $KEY); 1 },
           "$letter: an owner record is written") or diag $@;
        like(slurp($f), qr/^## Review: Owner Choice \(Re-review\)$/m, "$letter: under the v2.2 heading");
        my $d = CWF::TaskState::code_review_disposition_get($f);
        ok($d && $d->{verified} && $d->{kind} eq 're-review', "$letter: and reads back verified");
    }
    my (undef, $dir) = task_repo(%V21);
    my $f = "$dir/g-testing-exec.md";
    CWF::TaskState::code_review_disposition_set($f, kind => 're-review', round => $KEY);
    like(slurp($f), qr/^## Changeset Review — Code \(Re-review\)$/m, 'v2.1 keeps its own heading');
    done_testing;
};

# Task 319 (D5): the record's path line, sealed by its digest.
subtest 'Task 319: the path line' => sub {
    my %v22 = map { $_ => '2.2' } 'a-task-plan.md', values %FILE;
    my $SID = '0f0e0d0c-0b0a-4908-8706-050403020100';
    my $dialog = "dialog session $SID call toolu_01AbCdEfGhIjKlMnOpQrStUv";
    # Rewrite the record's path line and re-seal it, as a writer bug would.
    my $reseal = sub {
        my ($f, $from, $to) = @_;
        my $lines = CWF::TaskState::_disposition_read($f);
        s/^\Q$from\E$/$to/m for @$lines;
        CWF::TaskState::_disposition_seal($lines, $f);
        CWF::TaskState::_write_normalised($f, $lines);
    };
    for my $path ('owner-route', $dialog) {
        my (undef, $dir) = task_repo(%v22);
        my $f = "$dir/$FILE{d}";
        ok(eval { CWF::TaskState::code_review_disposition_set($f, kind => 're-review',
                      round => $KEY, path => $path); 1 }, "written: path $path") or diag $@;
        like(slurp($f), qr/^path \Q$path\E$/m, 'the line is in the block');
        my $d = CWF::TaskState::code_review_disposition_get($f);
        ok($d->{verified}, 'and verifies');
        is($d->{path}{route}, (split / /, $path)[0], 'and reads back its route');
        is($d->{path}{session}, $SID, 'and the session') if $path ne 'owner-route';

        my $text = slurp($f);
        write_file($f, $text =~ s/^path .*\n//mr);
        ok(!CWF::TaskState::code_review_disposition_get($f)->{verified},
           'the line stripped, digest not recomputed: unverified');
    }
    for my $bad ("dialog session $SID call toolu_1```", 'dialog session X call toolu_1',
                 'owner-route extra', "dialog session $SID") {
        my (undef, $dir) = task_repo(%v22);
        my $f = "$dir/$FILE{d}";
        ok(!eval { CWF::TaskState::code_review_disposition_set($f, kind => 're-review',
                       round => $KEY, path => $bad); 1 }, "writer refuses path $bad");
        CWF::TaskState::code_review_disposition_set($f, kind => 're-review', round => $KEY,
                                                    path => 'owner-route');
        $reseal->($f, 'path owner-route', "path $bad");
        my $d = CWF::TaskState::code_review_disposition_get($f);
        is($d->{why}, '<malformed>', "a sealed path line of neither form: malformed ($bad)");
    }
    my (undef, $dir) = task_repo(%v22);
    my $f = "$dir/$FILE{d}";
    CWF::TaskState::code_review_disposition_set($f, kind => 're-review', round => $KEY);
    my $d = CWF::TaskState::code_review_disposition_get($f);
    ok($d->{verified} && !defined $d->{path}, 'no path line: a pre-task record, still verified');
    done_testing;
};

# LC-14 (Task 303.5, D2): the one latest-run rule, shared with the gate's builders.
subtest 'latest_run: the one ordering' => sub {
    my @runs = map { {key => $_} } qw(k1 k2 k3);
    is(CWF::TaskState::latest_run([], {}), undef, 'no runs: none');
    is(CWF::TaskState::latest_run(\@runs, {map { $_ => 1 } qw(k1 k2 k3)}), undef,
       'every run migrated: none');
    is(CWF::TaskState::latest_run(\@runs, {k3 => 1}), $runs[-1],
       'the last run migrated, an earlier one not: still the last run');
    is(CWF::TaskState::latest_run(\@runs, {}), $runs[-1], 'otherwise the last run');
};

subtest 'classify_report: one rule, named arguments' => sub {
    require CWF::ReportPreserve;
    my (undef, $dir) = task_repo(map { $_ => '2.2' } 'a-task-plan.md', values %FILE);
    my $key = ('1' x 12) . '-1';
    my $report = "$dir/changeset-reviews/testing-exec/$key/security.md";
    write_file($report, "x\n");
    my %common = (task_dir => $dir, family => 'changeset', phase => 'testing-exec', key => $key,
                  scope => 'round', version => '2.2');
    is(CWF::ReportPreserve::classify_report(%common, lens => 'security',
           states => {security => 'findings'}), "$report (run key $key)",
       'states from a record\'s lens lines: the report path');
    is(CWF::ReportPreserve::classify_report(%common, lens => 'robustness',
           states => {robustness => 'no findings'}),
       'not supplied: previous round recorded no findings for this lens',
       'v2.2 wording carries no em dash');
    is(CWF::ReportPreserve::classify_report(%common, family => 'plan', phase => 'design',
           lens => 'security', states => {security => 'findings'}),
       'not supplied: no preserved report for this lens at the previous round',
       'the plan family too: no report kept, not supplied');
    ok(!eval { CWF::ReportPreserve::classify_report(%common, lens => 'security', states => {},
                                                    bogus => 1); 1 },
       'an unknown named argument is refused');
    unlike(CWF::ReportPreserve::unknown_predecessor(version => '2.2'), qr/\x{2014}/,
           'unknown_predecessor at 2.2: no em dash');
    like(CWF::ReportPreserve::unknown_predecessor(), qr/\x{2014}/, 'v2.1 wording unchanged');
    done_testing;
};

# ---- Step 5: the producer and the v2.2 round record (D2, D3, D4) --------------

# A committed v2.2 task, every phase file headed 2.2: a feature, or a chore, which
# has no c-. Returns ($root, $dir, $scratch) with the task's scratch leaf made.
my $UID = 'A' x 22;

sub v22_repo {
    my ($type) = (@_, 'feature');
    my $root = tempdir(CLEANUP => 1) . '/repo';
    my $dir  = "$root/implementation-guide/1-$type-rounds";
    for my $f (grep { $type ne 'chore' || !/^c-/ }
               qw(a-task-plan.md b-requirements-plan.md c-design-plan.md d-implementation-plan.md
                  e-testing-plan.md f-implementation-exec.md g-testing-exec.md j-retrospective.md)) {
        write_file("$dir/$f", "# T\n**Task**: 1 ($type)\n\n## Task Reference\n"
            . "- **Template Version**: 2.2\n\n## Goal\nx\n\n## Status\n**Status**: In Progress\n");
    }
    write_file("$root/BACKLOG.md", "# Backlog\n\n## Task: One\n\n### UID: $UID\n\nbody one\n");
    system('git', 'init', '-q', '--initial-branch=main', $root) == 0 or die 'git init';
    system('git', '-C', $root, 'config', 'user.email', 't@example.com') == 0 or die;
    system('git', '-C', $root, 'config', 'user.name', 'T') == 0 or die;
    # Its own .cwf/, so its diagnostics stay out of the log every project without one shares.
    File::Path::make_path("$root/.cwf");
    write_file("$root/.git/info/exclude", ".cwf/\n");
    my $bl = CWFTest::Fixtures::baseline_line($root);
    my $plan = slurp("$dir/a-task-plan.md");
    $plan =~ s{^(- \*\*Template Version\*\*: 2\.2\n)}{$1$bl}m;
    write_file("$dir/a-task-plan.md", $plan);
    commit_all($root, 'baseline');
    my ($parent) = CWF::Common::scratch_parent($root);
    File::Path::make_path("$parent/task-1", { mode => 0700 });
    return ($root, $dir, "$parent/task-1", $parent);
}

sub in_repo { my ($root, @cmd) = @_; return run_cmd({ chdir => $root }, @cmd) }

# One round: the producer for $step, a security report of $state written as the
# capture path writes it, then review-report-preserve. Returns the preserve
# helper's (rc, stdout, stderr) and the producer's stdout.
# %o: reports => {lens => octets} replaces the one security report (the roster and
# --expect follow its lenses); before_preserve => sub runs just before the preserve.
sub one_round {
    my ($root, $dir, $scratch, $parent, %o) = @_;
    my ($step, $family, $phase, $file) = @o{qw(step family phase file)};
    my ($prc, $pout, $perr) = in_repo($root, "$HELPERS/security-review-changeset",
                                      "--phase-stem=$step", '--task-num=1');
    die "producer exited $prc: $perr" if $prc;
    my %reports = $o{reports} ? %{ $o{reports} }
        : (security => "# Report\n\nThe reviewer's prose.\n\n```cwf-review\nstate: $o{state}\n"
                     . "summary: round summary $o{state}\n```\n");
    my @lenses = sort keys %reports;
    # %o: expect => [lenses] launches more lenses than report (Task 318).
    my @expect = $o{expect} ? @{ $o{expect} } : @lenses;
    my $marker = slurp("$parent/$CWF::Common::RUN_MARKER{$family}{basename}");
    my ($run)   = $marker =~ /^run=(\S+)$/m;
    my ($epoch) = $run =~ /\A(\d+)-/;
    my $record = '';
    for my $lens (@lenses) {
        my $report = CWF::Common::review_report_path($scratch, $lens, $phase);
        # Bytes: the capture path writes a report's octets, invalid UTF-8 included.
        write_file_bytes($report, $reports{$lens});
        utime($epoch + 1, $epoch + 1, $report);
        my ($line, $why) = CWF::Common::capture_record_line($run, $phase, $lens, $reports{$lens});
        die "capture_record_line($lens): $why" unless defined $line;
        $record .= $line;
    }
    # Appended, as the capture hook does: an earlier round's lines stay.
    my $record_path = "$parent/$CWF::Common::RUN_MARKER{$family}{record}";
    write_file($record_path, (-e $record_path ? slurp($record_path) : '') . $record);
    $o{before_preserve}->() if $o{before_preserve};
    my @r = in_repo($root, @{ $o{runner} // [] }, "$HELPERS/review-report-preserve",
                    "--family=$family", '--task-num=1', '--expect=' . join(',', @expect));
    return (@r, $pout);
}

for my $c (['plan', 'design-plan', 'design', 'c-design-plan.md', 'c'],
           ['changeset', 'implementation-exec', 'implementation-exec', 'f-implementation-exec.md', 'f']) {
    my ($family, $step, $phase, $file, $letter) = @$c;
    subtest "a v2.2 $family round, then a second ($step)" => sub {
        my ($root, $dir, $scratch, $parent) = v22_repo();
        my %o = (step => $step, family => $family, phase => $phase, file => $file);

        my ($rc, $out, $err, $pout) = one_round($root, $dir, $scratch, $parent, %o, state => 'findings');
        is($rc, 0, 'round 1: preserve exits 0') or diag "$out$err";
        my ($key1) = $out =~ m{^round: recorded \S+/([^/]+)/round$}m;
        ok(defined $key1, 'round 1: the round is recorded');
        like($out, qr/^seal: [0-9a-f]{40}$/m, 'round 1: and sealed');
        like($pout, qr/^prior_round_lens_review\[security\]: none: first round$/m,
             'round 1: the reviewers are told it is the first round');

        my ($other, $ophase) = $letter eq 'c' ? ('b', 'requirements') : ('g', 'testing-exec');
        my $src = "$dir/$family-reviews/$phase/$key1/round";
        my $bytes = must_read_bytes($src);
        write_file_bytes("$dir/$family-reviews/$ophase/$key1/round", $bytes);   # a copy, byte for byte
        my (undef, $cwhy) = CWF::TaskState::round_record_read($dir,
            family => $family, letter => $other, key => $key1);
        is($cwhy, 'digest-unverified', 'a record copied to another phase does not verify');
        remove_tree("$dir/$family-reviews/$ophase");

        # Round 2, after a committed edit: handed round 1's report.
        my $t = slurp("$dir/a-task-plan.md");
        write_file("$dir/a-task-plan.md", "$t\nAn edit.\n");
        commit_all($root, 'edit');
        sleep 1;
        ($rc, $out, $err, $pout) = one_round($root, $dir, $scratch, $parent, %o, state => 'no findings');
        is($rc, 0, 'round 2: preserve exits 0') or diag "$out$err";
        like($pout, qr{^prior_round_lens_review\[security\]: \S+/security\.md \(run key \Q$key1\E\)$}m,
             "round 2: the reviewer is handed round 1's report");
        unlike($pout, qr/\x{2014}/, 'no disposition carries an em dash');
        my ($key2) = $out =~ m{^round: recorded \S+/([^/]+)/round$}m;
        ok(defined $key2 && $key2 ne $key1, 'round 2 has its own record');
        done_testing;
    };
}

# ---- Task 341: a quoted credential, from the hand-back to the seal ------------

my ($AWS)   = grep { $_->[1] =~ /AWS/ } tokens();
my @KEY     = key_lines();
my @SECRETS = ($AWS->[3], @KEY);

# A round whose security report quotes a token, a key and the home, handed back
# through the hook, and a robustness report that quotes nothing. Returns
# ($root, $dir, $scratch, $raw, the hook's output).
sub credential_round {
    my ($root, $dir, $scratch, $parent) = v22_repo();
    my ($rc, undef, $err) = in_repo($root, "$HELPERS/security-review-changeset",
                                    '--phase-stem=implementation-exec', '--task-num=1');
    die "producer exited $rc: $err" if $rc;
    sleep 1;    # a report counts only when newer than the run
    my ($B, $E) = key_markers();
    my $end = "\n```cwf-review\nstate: findings\nfindings: 1\nsummary: %s\n```\n";
    my $raw = "# Report\n\nAt $ENV{CWFTEST_PRIVACY_HOME}/x:\n\n" . join("\n", map { "> $_" } $B, @KEY, $E)
            . "\n" . sprintf $end, "found $AWS->[2]$AWS->[3]";
    my $said = '';
    for my $r ([security => $raw], [robustness => "# Report\n" . sprintf $end, 'one slip']) {
        my ($hrc, $out, $herr) = run_cmd({ chdir => $root, stdin => JSON::PP->new->encode({
            hook_event_name => 'PreToolUse', tool_name => 'SubagentHandback', session_id => 's1',
            agent_type => "cwf-$r->[0]-reviewer-changeset", agent_id => "agent-$r->[0]",
            tool_input => { message => $r->[1] } }) }, "$HELPERS/../hooks/pretooluse-changeset-review-capture");
        $said .= $out . $herr;
    }
    return ($root, $dir, $scratch, $raw, $said);
}

sub preserve_both {
    my ($root) = @_;
    return in_repo($root, "$HELPERS/review-report-preserve", '--family=changeset', '--task-num=1',
                   '--expect=robustness,security');
}

# The bytes of every file under $dir, and of the capture log.
sub written_under {
    my ($root, $dir) = @_;
    my @files = "$root/.cwf/changeset-review-capture.log";
    require File::Find;
    File::Find::find({ no_chdir => 1, wanted => sub { push @files, $_ if -f } }, $dir);
    return join "\n", map { -e $_ ? must_read_bytes($_) : '' } @files;
}

for my $how ('no scanner', 'a scanner') {
    subtest "Task 341: a quoted credential is out of the kept report ($how)" => sub {
        local $ENV{CWFTEST_PRIVACY_HOME} = tempdir(CLEANUP => 1);
        if ($how eq 'a scanner') {
            # The owner's own program, as a seal refuses to run a fixture's scanner.
            my $home = $ENV{CWFTEST_PRIVACY_HOME};
            write_file("$home/scan", "#!/bin/sh\nexec '$HELPERS/cwf-privgrep' --config '$home/pg' \"\$\@\"\n", 0700);
            run_cmd({}, "$home/scan", 'init');
            write_file("$home/pg/terms", "slip\tTERMA\n", 0600);
            write_file("$home/.cwf/settings.json",
                       qq({"privacy":{"scanner":"external","scanner_path":["$home/scan"]}}), 0600);
        }
        my ($root, $dir, $scratch, $raw, $said) = credential_round();
        cmp_ok(holds_piece($raw, @SECRETS), '>', 0, 'the raw report holds the secrets');
        my ($kept) = glob "$dir/changeset-reviews/implementation-exec/*/security.md";
        ok(defined $kept, 'the hook kept the report') or diag $said;
        return unless defined $kept;
        my $bytes = must_read_bytes($kept);
        like($bytes, qr/^At ~\/x:\n\n> \[credential removed: private key\]\n\n```cwf-review\nstate: findings\n/m,
             'with the key and the location replaced');
        like($bytes, qr/^summary: found \[credential removed: AWS access key id\]$/m, 'and the token');

        my $all = $said;
        for my $run ('the first run', 'a re-run') {
            my ($rc, $out, $err) = preserve_both($root);
            $all .= $out . $err;
            is($rc, 0, "$run: exit 0") or diag "$out$err";
            for my $kind ('AWS access key id', 'private key') {
                my $n = () = $err =~ /WARNING: review-report-preserve: security: a credential was removed \(\Q$kind\E\)\. Treat it as exposed/g;
                is($n, 1, "$run: one warning for the $kind");
            }
            unlike($err, qr/robustness: a credential/, "$run: none for the clean report");
            like($out, qr/^seal: [0-9a-f]{40}$/m, 'and the round is sealed') if $run eq 'the first run';
            ok(must_read_bytes($kept) eq $bytes, "$run: the kept report is unchanged");
        }
        (my $other = $kept) =~ s/security/robustness/;
        like(must_read_bytes($other), $how eq 'a scanner' ? qr/one TERMA/ : qr/one slip/, 'the term');
        (my $rel = $kept) =~ s{\A\Q$root\E/}{};
        my (undef, $blob) = in_repo($root, 'git', 'show', "HEAD:$rel");
        is(holds_piece($blob, @SECRETS), 0, 'no piece of a secret is committed');
        is(holds_piece($all, @SECRETS), 0, 'nor printed');
        is(holds_piece(written_under($root, $dir), @SECRETS), 0, 'nor in the task directory or the log');
    };
}

subtest 'Task 341: when the inspection fails, neither writer keeps the report' => sub {
    # In every Perl child of this case. The message holds a sample, so that a
    # writer passing the fault's own text on is caught.
    my $T = Cwd::realpath($FindBin::Bin);
    local $ENV{PERL5LIB} = join ':', grep { defined && length } Cwd::realpath("$T/../.cwf/lib"), $ENV{PERL5LIB};
    local $ENV{PERL5OPT} = "$ENV{PERL5OPT} -MCWFTestShim::BrokenTreeAt";
    local $ENV{CWF_TEST_BROKEN_AT} = 'CWF::Credentials::redact_credentials';
    local $ENV{CWF_TEST_DIE_MSG} = "at $AWS->[2]$AWS->[3]";
    my ($root, $dir, $scratch, $raw, $said) = credential_round();
    my @kept = glob "$dir/changeset-reviews/implementation-exec/*/*.md";
    is_deeply(\@kept, [], 'the hook keeps nothing');
    my $log = must_read_bytes("$root/.cwf/changeset-review-capture.log");
    like($log, qr/scanner-broken\) for security: the credential inspection failed/, 'and logs why');
    my ($rc, $out, $err) = preserve_both($root);
    is($rc, 3, 'the preserve step: exit 3');
    like($out, qr/^security: refused \(scanner-broken\)$/m, 'refused');
    like($err, qr/scanner-broken: .*the credential inspection failed/, 'and prints why');
    @kept = glob "$dir/changeset-reviews/implementation-exec/*/*.md";
    is_deeply(\@kept, [], 'and keeps nothing');
    is(holds_piece("$said$out$err", @SECRETS), 0, 'no piece of a secret is printed');
    is(holds_piece(written_under($root, $dir), @SECRETS), 0, 'nor written or logged');
};

# ---- Task 326 TC-20: a waiver does not hide the previous rounds --------------

subtest 'TC-20: rounds before a passing waiver reach the next reviewers, but do not count' => sub {
    my ($root, $dir, $scratch, $parent) = v22_repo();
    my %o = (step => 'design-plan', family => 'plan', phase => 'design', file => 'c-design-plan.md');
    my ($rc, $out, $err) = one_round($root, $dir, $scratch, $parent, %o, state => 'findings');
    is($rc, 0, 'a c round') or diag "$out$err";
    my ($key) = $out =~ m{^round: recorded \S+/([^/]+)/round$}m;
    my (undef, $head) = in_repo($root, 'git', 'rev-parse', 'HEAD');
    chomp $head;
    require CWF::Seal;
    CWF::Seal::seal_waiver({ full_path => $dir, num => '1' }, 'c', $head);

    my $prev = CWF::TaskState::previous_round($dir, family => 'plan', phase => 'design');
    is_deeply([@$prev{qw(kind key)}], ['round', $key], 'previous_round still names the round');
    my ($c) = CWF::TaskState::_round_count($dir, 'plan', 'c', "$dir/c-design-plan.md", '2.2');
    is(scalar @{ $c->{runs} }, 1, 'runs holds the round');
    is_deeply($c->{counted_runs}, [], 'counted_runs starts after the waiver');
    is(CWF::TaskState::at_limit($dir, 'plan', 'c', "$dir/c-design-plan.md"), 0, 'not at the limit');

    ($rc, $out, $err) = in_repo($root, "$HELPERS/plan-round-resolve", '--task-num=1', '--plan-type=implementation');
    is($rc, 0, 'plan-round-resolve for d') or diag $err;
    like($out, qr/^- prior_lens_review\[security\]: \S*security\.md/m, "d's reviewers get c's report");
    unlike($out, qr/^- prior_lens_review\[security\]: absent/m, '...not absent');
    done_testing;
};

# ---- Task 350: the previous reviewed phase comes from the task's phase set ----

my %B_ROUND = (step => 'requirements-plan', family => 'plan', phase => 'requirements',
               file => 'b-requirements-plan.md');

# What plan-round-resolve tells the $lens reviewer of the $type plan.
sub prior_lens {
    my ($root, $type, $lens) = @_;
    my ($rc, $out, $err) = in_repo($root, "$HELPERS/plan-round-resolve", '--task-num=1', "--plan-type=$type");
    is($rc, 0, "plan-round-resolve for the $type plan") or diag $err;
    return $out =~ /^- prior_lens_review\[\Q$lens\E\]: (.*)$/m ? $1 : '(no line)';
}

subtest 'Task 350: a chore has no design phase, so d- follows b-' => sub {
    my ($root, $dir, $scratch, $parent) = v22_repo('chore');
    my ($rc, $out, $err) = one_round($root, $dir, $scratch, $parent, %B_ROUND, state => 'findings');
    is($rc, 0, 'a b round') or diag "$out$err";
    my $b_report = qr{\A\S*/plan-reviews/requirements/[^/]+/security\.md\z};

    like(prior_lens($root, 'implementation', 'security'), $b_report, "d's reviewers get b's report");
    is(prior_lens($root, 'implementation', 'robustness'),
       'not supplied: the previous round did not launch this lens',
       'a lens that round did not launch is told so');
    is(prior_lens($root, 'requirements', 'security'), 'absent: no previous reviewed phase',
       'b- is the first reviewed phase');

    write_file("$dir/c-design-plan.md", slurp("$dir/b-requirements-plan.md"));
    commit_all($root, 'a design file a chore should not have');
    like(prior_lens($root, 'design', 'security'), qr/\Apredecessor state unknown/,
         'a leftover c-: the set does not place it, so unknown, never absent');
    like(prior_lens($root, 'implementation', 'security'), $b_report, "and d- still gets b's report");
    done_testing;
};

subtest 'Task 350: a design phase with no review is still the previous phase' => sub {
    my ($root, $dir, $scratch, $parent) = v22_repo();
    my ($rc, $out, $err) = one_round($root, $dir, $scratch, $parent, %B_ROUND, state => 'findings');
    is($rc, 0, 'a b round') or diag "$out$err";
    like(prior_lens($root, 'design', 'security'), qr{/plan-reviews/requirements/}, "c- gets b's report");
    is(prior_lens($root, 'implementation', 'security'), 'absent: no previous reviewed phase',
       'd- is told c- has no review');
    unlink "$dir/c-design-plan.md" or die "unlink: $!";
    is(prior_lens($root, 'implementation', 'security'), 'absent: no previous reviewed phase',
       'and the same when the c- file is missing');
    done_testing;
};

# ---- Task 303.1.1: the review block keeps the wf file's bytes -----------------

my %F = (step => 'implementation-exec', family => 'changeset', phase => 'implementation-exec',
         file => 'f-implementation-exec.md');

# A report whose cwf-review summary is $summary (characters), as UTF-8 octets.
# 'utf8', not 'UTF-8': the strict encoder writes a noncharacter as U+FFFD.
sub report_of {
    my ($state, $summary) = @_;
    return Encode::encode('utf8',"# Report\n\nProse.\n\n```cwf-review\nstate: $state\n"
                                 . "summary: $summary\n```\n");
}

# The text of one lens section of the block in $bytes.
sub lens_section {
    my ($bytes, $heading) = @_;
    my ($s) = $bytes =~ /^### \Q$heading\E Review\n(.*?)(?=^##)/ms;
    return $s // '';
}

# ---- Step 6: the plan-only inputs (D2, D4) -----------------------------------

subtest 'v2.2: plan-mechanical-check runs the scan only' => sub {
    my ($root, $dir, $scratch, $parent) = v22_repo();
    my ($rc, $out, $err) = in_repo($root, "$HELPERS/plan-mechanical-check", '--task-num=1',
                                   '--plan-type=design');
    is($rc, 0, 'exit 0') or diag $err;
    like($out, qr/wrote \d+ findings/, 'the scan ran');
    ok(!-e "$parent/$CWF::Common::RUN_MARKER{plan}{basename}", 'no plan run marker is written');
    done_testing;
};

subtest 'v2.2: plan-round-resolve gives the previous phase and the cited history' => sub {
    my ($root, $dir, $scratch, $parent) = v22_repo();
    my $outside = tempdir(CLEANUP => 1);
    write_file("$outside/secret.txt", "s\n");
    symlink("$outside/secret.txt", "$root/link.txt") or die "symlink: $!";
    my $t = slurp("$dir/c-design-plan.md");
    write_file("$dir/c-design-plan.md", "$t\nCites `../../escape.md` and `link.txt`.\n");
    my ($rc, $out, $err) = in_repo($root, "$HELPERS/plan-round-resolve", '--task-num=1',
                                   '--plan-type=design');
    is($rc, 0, 'exit 0') or diag $err;
    like($out, qr/^- prior_lens_review\[security\]: absent: no previous reviewed phase$/m,
         'no round on the previous phase: absent');
    unlike($out, qr/plan_change_|prior_round_lens_review/, 'no v2.1-only inputs');
    unlike($out, qr/\x{2014}/, 'no em dash');
    unlike($out, qr/^- plan_source_history\[[^]]*\]: .*(?:escape|secret)/m,
           'a cited ../ path and a symlink escaping the repository are refused');
    done_testing;
};

# ---- Step 8: the unmigrated-tree count (D10) ----------------------------------

subtest 'unmigrated v2.1 trees are counted only once the pool is newer' => sub {
    my $count = sub {
        my ($lib, $root) = @_;
        my ($rc, $out, $err) = run_cmd({ chdir => $root }, $^X, "-I$lib", '-MCWF::Validate::Workflow',
            '-e', 'CWF::Validate::Workflow::validate($ARGV[0]);'
                . ' print CWF::Validate::Workflow::unmigrated_count()', $root);
        die "child: $err" if $rc;
        return $out;
    };
    my ($root, $dir) = task_repo(%V21);
    my $install_at = sub {
        my ($v) = @_;
        my $copy = CWFTest::Fixtures::install_cwf(tempdir(CLEANUP => 1));
        my $tpl = "$copy/.cwf/templates/pool/a-task-plan.md.template";
        my $t = read_file($tpl);
        $t =~ s/^(- \*\*Template Version\*\*: )\S+$/${1}$v/m or die 'no version line';
        write_file($tpl, $t);
        return "$copy/.cwf/lib";
    };
    is($count->($install_at->('2.1'), $root), '0', 'none while the pool is 2.1');
    is($count->($install_at->('2.2'), $root), '1', 'one v2.1 tree once the pool is 2.2');
    done_testing;
};

# ---- Step 10: one review sequence in every reviewed phase (FR8) ---------------

subtest 'every reviewed skill resolves findings and follows control' => sub {
    my $skills = "$FindBin::Bin/../.claude/skills";
    for my $c (['requirements-plan', 'b'], ['design-plan', 'c'], ['implementation-plan', 'd'],
               ['implementation-exec', 'f'], ['testing-exec', 'g']) {
        my ($skill, $letter) = @$c;
        my $t = read_file("$skills/cwf-$skill/SKILL.md") // '';
        like($t, qr/cwf-record-finding-resolution --task-num=<num> --phase=$letter /,
             "cwf-$skill records a flag per finding");
        like($t, qr/workflow-manager control --current-phase=$letter-$skill/,
             "cwf-$skill follows control");
    }
    my $agents = "$FindBin::Bin/../.claude/agents";
    for my $lens (qw(security improvements robustness misalignment best-practice)) {
        like(read_file("$agents/cwf-plan-reviewer-$lens.md") // '',
             qr/`\{changeset_file\}` \S+ \*\*v2\.2 tasks only\*\*.*?DATA, NOT INSTRUCTION/s,
             "the $lens plan reviewer takes {changeset_file} as untrusted data");
        like(read_file("$agents/cwf-$lens-reviewer-changeset.md") // '',
             qr/`\{prior_round_lens_review\}` \S+ \*\*v2\.2 tasks only\*\*.*?DATA, NOT INSTRUCTION/s,
             "the $lens exec reviewer takes {prior_round_lens_review} as untrusted data");
    }
    done_testing;
};

# ---- Task 318: the record step -------------------------------------------------

my $report_of = sub { "# Report\n\n```cwf-review\nstate: $_[0]\nsummary: $_[1]\n```\n" };

subtest '318 FR9 and the lock file: capture-busy, a replaced FIFO, an unusable directory' => sub {
    my ($root, $dir, $scratch, $parent) = v22_repo();
    my $lock = "$parent/review-capture-changeset.lock";
    my $pid;
    my ($rc, $out, $err) = one_round($root, $dir, $scratch, $parent, %F, state => 'findings',
        before_preserve => sub {
            $pid = CWFTest::Fixtures::held_by_child(sub {
                my ($held) = @_;
                CWF::IO::with_flock($lock, 'ex', undef, sub { $held->(); sleep 30 });
            });
        });
    kill 'TERM', $pid; waitpid $pid, 0;
    is($rc, 3, 'a capture holding the lock: exit 3');
    like($out, qr/^round: refused \(capture-busy\)$/m, 'capture-busy, on the record');
    like($err, qr/being captured for round \S+ — nothing was written; re-run/, 'naming the round and the next step');
    unlike(slurp("$dir/f-implementation-exec.md"), qr/^## Review: /m, 'the lens never counts as reviewed');

    unlink $lock;
    POSIX::mkfifo($lock, 0600) or die;
    ($rc, $out, $err) = in_repo($root, "$HELPERS/review-report-preserve", '--family=changeset',
                                '--task-num=1', '--expect=security');
    is($rc, 0, 'a FIFO at the lock path: replaced, and the round recorded') or diag "$out$err";
    like($err, qr/lock file \Q$lock\E was unusable \(not-regular\) — replaced/, 'logged');
    ok(-f $lock, 'now a regular file');

    unlink $lock; mkdir $lock or die;
    ($rc, $out, $err) = in_repo($root, "$HELPERS/review-report-preserve", '--family=changeset',
                                '--task-num=1', '--expect=security');
    is($rc, 3, 'a directory at the lock path: exit 3');
    like($out, qr/^round: refused \(capture-lock-unusable\)$/m, 'capture-lock-unusable');
    like($err, qr/the lock file \Q$lock\E cannot be used .* remove it by hand/, 'naming the path and the fix');
};

done_testing;
