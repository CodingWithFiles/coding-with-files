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
use File::Temp qw(tempdir);
use File::Path qw(remove_tree);
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(write_file run_cmd commit_all);
use CWF::TaskState ();
use CWF::TaskPath ();
use CWF::Common ();

# Scratch namespaces hang off the scratch base, outside the fixture tempdirs.
my @CLEANUP_SCRATCH;
END { remove_tree($_) for grep { defined && m{/cwf-} } @CLEANUP_SCRATCH }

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

    my ($rc, $out, $err) = run_cmd({ cwd => $root }, "$HELPERS/cwf-record-finding-resolution",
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
    is(scalar CWF::TaskState::closure_refusal("$dir/g-testing-exec.md", 'g'), 'format-version-mixed',
       'closure_refusal refuses with the class');
    is(scalar CWF::TaskState::closure_refusal("$dir/a-task-plan.md", 'a'), 'format-version-mixed',
       'for a phase that keeps no rounds too');
    like(CWF::TaskState::closure_refusal_explain('format-version-mixed', {detail => 'x'}),
         qr/format version cannot be read \(format-version-mixed\)/, 'and explains it');

    my ($rc, $out, $err) = run_cmd({ cwd => $root }, "$HELPERS/plan-mechanical-check",
        '--task-num=1', '--plan-type=implementation');
    is($rc, 1, 'plan-mechanical-check exits 1');
    like($err, qr/format-version-mixed/, 'naming the class');

    ($rc, $out, $err) = run_cmd({ cwd => $root }, "$HELPERS/cwf-record-finding-resolution",
        '--task-num=1', '--phase=g', '--run-key=' . ('a' x 12) . '-1', '--lens=security',
        '--finding=security-1', '--resolution=applied');
    isnt($rc, 0, 'cwf-record-finding-resolution refuses');
    like($err, qr/format-version-mixed/, 'naming the class');

    ($rc, $out, $err) = run_cmd({ cwd => $root }, "$HELPERS/workflow-manager", 'control',
        '--current-step=g-testing-exec', '--task-num=1');
    like($out, qr/\Aask-user\nformat version unreadable \(format-version-mixed\)/,
         'control asks the owner, never continue');

    ($rc, $out, $err) = run_cmd({ cwd => $root }, "$HELPERS/security-review-changeset",
        '--wf-step=testing-exec', '--task-num=1');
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
         . ($o{state} // 'no findings') . "\n\nSummary: fine\n\n";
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

sub slurp { my ($f) = @_; open my $fh, '<', $f or die "$f: $!"; local $/; return <$fh> }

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

# ---- Step 4: the previous round (D4) -----------------------------------------

# The empty tree, which exists in any repository once written.
sub empty_tree {
    my ($root) = @_;
    my (undef, $out) = run_cmd({ cwd => $root }, 'git', 'write-tree');
    chomp $out;
    return $out;
}

# A v2.2 round record for $letter at run key $key, ending at $end.
sub put_v22_round {
    my ($dir, $letter, $key, $end, @lenses) = @_;
    my $family = $letter =~ /\A[bcd]\z/ ? 'plan' : 'changeset';
    my ($o, $why) = CWF::TaskState::compose_round(family => $family, task => '1', letter => $letter,
        version => '2.2', start => 'a' x 40, end => $end,
        lenses => @lenses ? \@lenses : [['security', 'findings']]);
    die "compose_round: $why" unless defined $o;
    write_file("$dir/$family-reviews/$ROUND_PHASE{$letter}/$key/round", $o);
    return $o;
}

subtest 'previous_round: the one selector' => sub {
    my %v22 = map { $_ => '2.2' } 'a-task-plan.md', values %FILE;
    my ($root, $dir) = task_repo(%v22);
    my $tree = empty_tree($root);
    my $prev = sub { CWF::TaskState::previous_round($dir, family => $_[0], phase => $_[1]) };
    my %reasons = map { $_ => 1 } @CWF::TaskState::DECLINE_REASONS;

    is_deeply($prev->('plan', 'design'), {kind => 'none'}, 'no run: none');
    put_v22_round($dir, 'c', ('1' x 12) . '-1', $tree);
    put_v22_round($dir, 'c', ('2' x 12) . '-2', $tree, ['security', 'no findings']);
    my $p = $prev->('plan', 'design');
    is($p->{kind}, 'round', 'a verified latest run: round');
    is($p->{key}, ('2' x 12) . '-2', 'the latest, by run key epoch');
    is($p->{record}{lenses}{security}, 'no findings', 'with its record');

    my $aborted = "$dir/changeset-reviews/implementation-exec/" . ('3' x 12) . '-3';
    put_v22_round($dir, 'f', ('1' x 12) . '-1', $tree);
    File::Path::make_path($aborted);
    $p = $prev->('changeset', 'implementation-exec');
    is($p->{kind}, 'unusable', 'an aborted latest run is unusable, never skipped');
    ok($reasons{ $p->{reason} }, "its reason ($p->{reason}) is a decline reason");

    put_v22_round($dir, 'g', ('1' x 12) . '-1', 'f' x 40);
    $p = $prev->('changeset', 'testing-exec');
    is_deeply($p, {kind => 'unusable', reason => 'tree-absent'}, 'an end git cannot find: unusable');

    write_file("$dir/plan-reviews/requirements/" . ('1' x 12) . '-1/round', "junk\n");
    $p = $prev->('plan', 'requirements');
    is($p->{kind}, 'unusable', 'a record failing its grammar: unusable');
    ok($reasons{ $p->{reason} }, "its reason ($p->{reason}) is a decline reason");
    done_testing;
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

# A committed v2.2 feature task, every phase file headed 2.2. Returns
# ($root, $dir, $scratch) with the task's scratch leaf made.
my $UID = 'A' x 22;

sub v22_repo {
    my $root = tempdir(CLEANUP => 1) . '/repo';
    my $dir  = "$root/implementation-guide/1-feature-rounds";
    for my $f (qw(a-task-plan.md b-requirements-plan.md c-design-plan.md d-implementation-plan.md
                  e-testing-plan.md f-implementation-exec.md g-testing-exec.md j-retrospective.md)) {
        write_file("$dir/$f", "# T\n**Task**: 1 (feature)\n\n## Task Reference\n"
            . "- **Template Version**: 2.2\n\n## Goal\nx\n\n## Status\n**Status**: In Progress\n");
    }
    write_file("$root/BACKLOG.md", "# Backlog\n\n## Task: One\n\n### UID: $UID\n\nbody one\n");
    system('git', 'init', '-q', '--initial-branch=main', $root) == 0 or die 'git init';
    system('git', '-C', $root, 'config', 'user.email', 't@example.com') == 0 or die;
    system('git', '-C', $root, 'config', 'user.name', 'T') == 0 or die;
    commit_all($root, 'baseline');
    my ($parent) = CWF::Common::scratch_parent($root);
    push @CLEANUP_SCRATCH, $parent;
    File::Path::make_path("$parent/task-1", { mode => 0700 });
    return ($root, $dir, "$parent/task-1", $parent);
}

sub in_repo { my ($root, @cmd) = @_; return run_cmd({ cwd => $root }, @cmd) }

# One round: the producer for $step, a security report of $state written as the
# capture path writes it, then review-report-preserve. Returns the preserve
# helper's (rc, stdout, stderr) and the producer's stdout.
sub one_round {
    my ($root, $dir, $scratch, $parent, %o) = @_;
    my ($step, $family, $phase, $file) = @o{qw(step family phase file)};
    my ($prc, $pout, $perr) = in_repo($root, "$HELPERS/security-review-changeset",
                                      "--wf-step=$step", '--task-num=1');
    die "producer exited $prc: $perr" if $prc;
    CWF::TaskState::reviewers_launched_set("$dir/$file", ['security']);
    my $marker = do { local (@ARGV, $/) = ("$parent/$CWF::Common::RUN_MARKER{$family}{basename}"); <> };
    my ($run)   = $marker =~ /^run=(\S+)$/m;
    my ($epoch) = $run =~ /\A(\d+)-/;
    my $body = "# Report\n\nThe reviewer's prose.\n\n```cwf-review\nstate: $o{state}\n"
             . "summary: round summary $o{state}\n```\n";
    my $report = CWF::Common::review_report_path($scratch, 'security', $phase);
    write_file($report, $body);
    utime($epoch + 1, $epoch + 1, $report);
    my ($line) = CWF::Common::capture_record_line($run, $phase, 'security', $body);
    write_file("$parent/$CWF::Common::RUN_MARKER{$family}{record}", $line);
    my @r = in_repo($root, "$HELPERS/review-report-preserve", "--family=$family", '--task-num=1',
                    '--expect=security');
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
        like($out, qr/^round: recorded /m, 'round 1: the round is recorded');
        like($out, qr/^block: written /m, 'round 1: the review block is written');
        like($pout, qr/^prior_round_lens_review\[security\]: none: first round$/m,
             'round 1: the reviewers are told it is the first round');

        my ($rec, $why, $key1) = CWF::TaskState::round_record_of_wf("$dir/$file");
        ok($rec, 'round 1: the wf file names a verifying record') or diag $why;
        like($rec->{start} // '', qr/\A[0-9a-f]{40}\z/, 'with a start');
        like($rec->{end} // '', qr/\A[0-9a-f]{40}\z/, 'and an end');
        my $text = do { local (@ARGV, $/) = ("$dir/$file"); <> };
        like($text, qr/^## Review: \Q$phase\E\n\nRun key: `\Q$key1\E`\n\n### Security Review\n\n\*\*State\*\*: findings\n\nSummary: round summary findings\n\nReport: `/m,
             'the block is in the D3a form');
        unlike($text, qr/\x{2014}/, 'with no em dash');

        my ($other, $ophase) = $letter eq 'c' ? ('b', 'requirements') : ('g', 'testing-exec');
        my $src = "$dir/$family-reviews/$phase/$key1/round";
        my $bytes = do { local (@ARGV, $/) = ($src); <> };
        write_file("$dir/$family-reviews/$ophase/$key1/round", $bytes);
        my (undef, $cwhy) = CWF::TaskState::round_record_read($dir,
            family => $family, letter => $other, key => $key1);
        is($cwhy, 'digest-unverified', 'a record copied to another phase does not verify');
        remove_tree("$dir/$family-reviews/$ophase");

        # Round 2, after an uncommitted edit: credited from round 1's end, and
        # handed round 1's report.
        my $t = do { local (@ARGV, $/) = ("$dir/a-task-plan.md"); <> };
        write_file("$dir/a-task-plan.md", "$t\nAn uncommitted edit.\n");
        sleep 1;
        ($rc, $out, $err, $pout) = one_round($root, $dir, $scratch, $parent, %o, state => 'no findings');
        is($rc, 0, 'round 2: preserve exits 0') or diag "$out$err";
        like($pout, qr{^prior_round_lens_review\[security\]: \S+/security\.md \(run key \Q$key1\E\)$}m,
             "round 2: the reviewer is handed round 1's report");
        my $art = do { local (@ARGV, $/) = ("$scratch/security-review-changeset-$step.out"); <> };
        like($art, qr/^# anchor [0-9a-f]+ step 0 credited/m, 'round 2: the window is credited (step 0)');
        unlike($pout, qr/\x{2014}/, 'no disposition carries an em dash');
        my ($rec2, $why2, $key2) = CWF::TaskState::round_record_of_wf("$dir/$file");
        ok($rec2 && $key2 ne $key1, 'round 2 has its own verifying record') or diag $why2;
        is($rec2->{start}, $rec->{end}, 'round 2 starts at round 1\'s end');

        my ($prc, $probe) = in_repo($root, "$HELPERS/security-review-changeset", '--probe',
                                    "--wf-step=$step", '--task-num=1');
        is($prc, 0, '--probe is admitted for the step');
        like($probe, qr/\A(?:post-round files \d+ worktree \d+ index \d+|end-unusable [a-z-]+)\n\z/,
             'and answers in its grammar');

        # An aborted round: its run directory opened, no record. It is never
        # skipped: the next round is told why it has no previous report.
        sleep 1;
        File::Path::make_path("$dir/$family-reviews/$phase/" . ('9' x 12) . '-' . (time + 5));
        my ($rc3, $p3, $e3) = in_repo($root, "$HELPERS/security-review-changeset",
                                      "--wf-step=$step", '--task-num=1');
        is($rc3, 3, 'the aborted round counts: a fourth needs the owner');
        like($e3, qr/round-limit-reached: this phase has had 3 review rounds/, 'naming the count');
        write_file("$root/implementation-guide/cwf-project.json",
                   '{"wf_step_config":{"review":{"max_review_rounds":5}}}');
        ($rc3, $p3, $e3) = in_repo($root, "$HELPERS/security-review-changeset",
                                   "--wf-step=$step", '--task-num=1');
        like($p3, qr/^prior_round_lens_review\[security\]: not supplied: record-absent$/m,
             'after an aborted round: not supplied, with its reason') or diag "rc $rc3: $e3";
        done_testing;
    };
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
    my $t = do { local (@ARGV, $/) = ("$dir/c-design-plan.md"); <> };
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

# ---- Step 7: closure, the record helpers and control (D5, D7, D8) -------------

my %STEP_OF = (b => ['plan', 'requirements-plan', 'requirements'],
               c => ['plan', 'design-plan', 'design'],
               d => ['plan', 'implementation-plan', 'implementation'],
               f => ['changeset', 'implementation-exec', 'implementation-exec'],
               g => ['changeset', 'testing-exec', 'testing-exec']);

sub round_of {
    my ($root, $dir, $scratch, $parent, $letter, $state) = @_;
    my ($family, $step, $phase) = @{ $STEP_OF{$letter} };
    my ($rc, $out, $err) = one_round($root, $dir, $scratch, $parent, family => $family,
        step => $step, phase => $phase, file => $FILE{$letter}, state => $state);
    die "round on $letter: $out$err" if $rc;
    my (undef, undef, $key) = CWF::TaskState::round_record_of_wf("$dir/$FILE{$letter}");
    return $key;
}

sub flag {
    my ($root, $letter, $key, $res, @uid) = @_;
    return in_repo($root, "$HELPERS/cwf-record-finding-resolution", '--task-num=1', "--phase=$letter",
                   "--run-key=$key", '--lens=security', '--finding=security-1', "--resolution=$res",
                   map { "--backlog-uid=$_" } @uid);
}

sub control_of {
    my ($root, $letter) = @_;
    (my $cur = $FILE{$letter}) =~ s/\.md\z//;
    my (undef, $out) = in_repo($root, "$HELPERS/workflow-manager", 'control',
                               "--current-step=$cur", '--task-num=1');
    return [split /\n/, $out];
}

for my $letter (qw(c f)) {
    subtest "v2.2 closure for $letter-: findings, flags, owner, post-round edits" => sub {
        my ($root, $dir, $scratch, $parent) = v22_repo();
        my $wf = "$dir/$FILE{$letter}";
        my $key = round_of($root, $dir, $scratch, $parent, $letter, 'findings');
        my $close = sub { [CWF::TaskState::closure_refusal($wf, $letter)] };

        my $r = $close->();
        is($r->[0], 'finding-unresolved', 'an unflagged finding refuses');
        is($r->[1]{route}, 'flag', 'routed to flagging');
        is_deeply(control_of($root, $letter),
                  ['continue', 'record a flag for each finding (cwf-record-finding-resolution)'],
                  'control: record a flag');

        my ($rc, $o, $e) = flag($root, $letter, $key, 'backlog', $UID);
        is($rc, 0, 'a backlog flag is recorded') or diag "$o$e";
        is_deeply($close->(), [undef, undef], 'every finding backlogged: closes');

        my $t = do { local (@ARGV, $/) = ($wf); <> };
        (my $closing = $t) =~ s/^\*\*Status\*\*: In Progress$/**Status**: Finished/m;
        write_file($wf, "$closing**Next Action**: /cwf-testing-plan 1\n");
        is_deeply($close->(), [undef, undef], 'the closing edits alone do not refuse');

        write_file($wf, "$t## Lessons Learned\nAn edit after the round.\n");
        $r = $close->();
        is($r->[0], 'post-round-change', 'content after the round refuses');
        sleep 1;
        round_of($root, $dir, $scratch, $parent, $letter, 'no findings');
        is_deeply($close->(), [undef, undef], 'a further round clears it');

        # A raised finding, in a fresh task: refused until the owner answers.
        ($root, $dir, $scratch, $parent) = v22_repo();
        $wf = "$dir/$FILE{$letter}";
        $key = round_of($root, $dir, $scratch, $parent, $letter, 'findings');
        ($rc, $o, $e) = flag($root, $letter, $key, 'raised');
        is($rc, 0, 'a raised flag is recorded') or diag "$o$e";
        $r = $close->();
        is($r->[1]{route}, 'owner', 'a raised flag refuses until the owner answers');
        is_deeply(control_of($root, $letter),
                  ['ask-user', 'owner-choice: waive or re-review (finding-unresolved)'],
                  'control: ask the owner');
        my ($rec) = CWF::TaskState::round_record_read($dir, family => $STEP_OF{$letter}[0],
                                                      letter => $letter, key => $key);
        CWF::TaskState::code_review_disposition_set($wf, kind => 'waived', round => $key,
            round_digest => $rec->{digest}, reason => 'owner accepts');
        is_deeply($close->(), [undef, undef], 'the owner waiver clears it');
        done_testing;
    };
}

subtest 'v2.2: control asks the owner for a raised finding in each reviewed phase' => sub {
    for my $letter (sort keys %STEP_OF) {
        my ($root, $dir, $scratch, $parent) = v22_repo();
        my $key = round_of($root, $dir, $scratch, $parent, $letter, 'findings');
        flag($root, $letter, $key, 'raised');
        is_deeply(control_of($root, $letter),
                  ['ask-user', 'owner-choice: waive or re-review (finding-unresolved)'],
                  "$letter-: ask-user, owner choice");
        is(scalar CWF::TaskState::closure_refusal("$dir/$FILE{$letter}", $letter),
           'finding-unresolved', "$letter-: the round gate engages");
    }
    done_testing;
};

# ---- Step 8: the unmigrated-tree count (D10) ----------------------------------

subtest 'unmigrated v2.1 trees are counted only once the pool is newer' => sub {
    my $count = sub {
        my ($lib, $root) = @_;
        my ($rc, $out, $err) = run_cmd({ cwd => $root }, $^X, "-I$lib", '-MCWF::Validate::Workflow',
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
        my $t = CWFTest::Fixtures::read_file($tpl);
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
        my $t = CWFTest::Fixtures::read_file("$skills/cwf-$skill/SKILL.md") // '';
        like($t, qr/cwf-record-finding-resolution --task-num=<num> --phase=$letter /,
             "cwf-$skill records a flag per finding");
        like($t, qr/workflow-manager control --current-step=$letter-$skill/,
             "cwf-$skill follows control");
    }
    my $agents = "$FindBin::Bin/../.claude/agents";
    for my $lens (qw(security improvements robustness misalignment best-practice)) {
        like(CWFTest::Fixtures::read_file("$agents/cwf-plan-reviewer-$lens.md") // '',
             qr/`\{changeset_file\}` \S+ \*\*v2\.2 tasks only\*\*.*?DATA, NOT INSTRUCTION/s,
             "the $lens plan reviewer takes {changeset_file} as untrusted data");
        like(CWFTest::Fixtures::read_file("$agents/cwf-$lens-reviewer-changeset.md") // '',
             qr/`\{prior_round_lens_review\}` \S+ \*\*v2\.2 tasks only\*\*.*?DATA, NOT INSTRUCTION/s,
             "the $lens exec reviewer takes {prior_round_lens_review} as untrusted data");
    }
    done_testing;
};

done_testing;
