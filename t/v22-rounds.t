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

CWFTest::Fixtures::tap_utf8();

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
    is(scalar CWF::TaskState::closure_refusal("$dir/g-testing-exec.md", 'g'), 'format-version-mixed',
       'closure_refusal refuses with the class');
    is(scalar CWF::TaskState::closure_refusal("$dir/a-task-plan.md", 'a'), 'format-version-mixed',
       'for a phase that keeps no rounds too');
    like(CWF::TaskState::closure_refusal_explain('format-version-mixed', {detail => 'x'}),
         qr/format version cannot be read \(format-version-mixed\)/, 'and explains it');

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

# ---- Step 4: the previous round (D4) -----------------------------------------

# The empty tree, which exists in any repository once written.
sub empty_tree {
    my ($root) = @_;
    my (undef, $out) = run_cmd({ chdir => $root }, 'git', 'write-tree');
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
    # compose_round returns the record's bytes, as the writer stores them.
    write_file_bytes("$dir/$family-reviews/$ROUND_PHASE{$letter}/$key/round", $o);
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
    is_deeply($p, {kind => 'unusable', reason => 'tree-absent', key => ('1' x 12) . '-1'},
              'an end git cannot find: unusable, naming its run');

    write_file("$dir/plan-reviews/requirements/" . ('1' x 12) . '-1/round', "junk\n");
    $p = $prev->('plan', 'requirements');
    is($p->{kind}, 'unusable', 'a record failing its grammar: unusable');
    ok($reasons{ $p->{reason} }, "its reason ($p->{reason}) is a decline reason");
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
    CWF::TaskState::reviewers_launched_set("$dir/$file", \@expect);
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
        like($out, qr/^round: recorded /m, 'round 1: the round is recorded');
        like($out, qr/^block: written /m, 'round 1: the review block is written');
        like($pout, qr/^prior_round_lens_review\[security\]: none: first round$/m,
             'round 1: the reviewers are told it is the first round');

        my ($rec, $why, $key1) = CWF::TaskState::round_record_of_wf("$dir/$file");
        ok($rec, 'round 1: the wf file names a verifying record') or diag $why;
        like($rec->{start} // '', qr/\A[0-9a-f]{40}\z/, 'with a start');
        like($rec->{end} // '', qr/\A[0-9a-f]{40}\z/, 'and an end');
        my $text = slurp("$dir/$file");
        like($text, qr/^## Review: \Q$phase\E\n\nRun key: `\Q$key1\E`\n\n### Security Review\n\n\*\*State\*\*: findings\n\nSummary: round summary findings\n\nReport: `/m,
             'the block is in the D3a form');
        unlike($text, qr/\x{2014}/, 'with no em dash');

        my ($other, $ophase) = $letter eq 'c' ? ('b', 'requirements') : ('g', 'testing-exec');
        my $src = "$dir/$family-reviews/$phase/$key1/round";
        my $bytes = must_read_bytes($src);
        write_file_bytes("$dir/$family-reviews/$ophase/$key1/round", $bytes);   # a copy, byte for byte
        my (undef, $cwhy) = CWF::TaskState::round_record_read($dir,
            family => $family, letter => $other, key => $key1);
        is($cwhy, 'digest-unverified', 'a record copied to another phase does not verify');
        remove_tree("$dir/$family-reviews/$ophase");

        # Round 2, after an uncommitted edit: credited from round 1's end, and
        # handed round 1's report.
        my $t = slurp("$dir/a-task-plan.md");
        write_file("$dir/a-task-plan.md", "$t\nAn uncommitted edit.\n");
        sleep 1;
        ($rc, $out, $err, $pout) = one_round($root, $dir, $scratch, $parent, %o, state => 'no findings');
        is($rc, 0, 'round 2: preserve exits 0') or diag "$out$err";
        like($pout, qr{^prior_round_lens_review\[security\]: \S+/security\.md \(run key \Q$key1\E\)$}m,
             "round 2: the reviewer is handed round 1's report");
        my $art = slurp("$scratch/security-review-changeset-$step.out");
        like($art, qr/^# anchor [0-9a-f]+ step 0 credited/m, 'round 2: the window is credited (step 0)');
        unlike($pout, qr/\x{2014}/, 'no disposition carries an em dash');
        my ($rec2, $why2, $key2) = CWF::TaskState::round_record_of_wf("$dir/$file");
        ok($rec2 && $key2 ne $key1, 'round 2 has its own verifying record') or diag $why2;
        is($rec2->{start}, $rec->{end}, 'round 2 starts at round 1\'s end');

        my ($prc, $probe) = in_repo($root, "$HELPERS/security-review-changeset", '--probe',
                                    "--phase-stem=$step", '--task-num=1');
        is($prc, 0, '--probe is admitted for the step');
        like($probe, qr/\A(?:post-round files \d+ worktree \d+ index \d+ integrity (?:\d+|unreadable)|end-unusable [a-z-]+)\n\z/,
             'and answers in its grammar');

        # An aborted round: its run directory opened, no record. It is never
        # skipped: the next round is told why it has no previous report.
        sleep 1;
        File::Path::make_path("$dir/$family-reviews/$phase/" . ('9' x 12) . '-' . (time + 5));
        my ($rc3, $p3, $e3) = in_repo($root, "$HELPERS/security-review-changeset",
                                      "--phase-stem=$step", '--task-num=1');
        is($rc3, 3, 'the aborted round counts: a fourth needs the owner');
        like($e3, qr/round-limit-reached: this phase has had 3 review rounds/, 'naming the count');
        write_file("$root/implementation-guide/cwf-project.json",
                   '{"phase_config":{"review":{"max_review_rounds":5}}}');
        ($rc3, $p3, $e3) = in_repo($root, "$HELPERS/security-review-changeset",
                                   "--phase-stem=$step", '--task-num=1');
        like($p3, qr/^prior_round_lens_review\[security\]: not supplied: record-absent$/m,
             'after an aborted round: not supplied, with its reason') or diag "rc $rc3: $e3";
        done_testing;
    };
}

# ---- Task 316: the block's summary carries no private location ------------------

subtest 'Task 316: the Summary: line is rewritten, and a long one still recorded' => sub {
    my ($root, $dir, $scratch, $parent) = v22_repo();
    my $real = Cwd::realpath($root);
    my $long = 'x' x 440;
    my ($rc, $out, $err) = one_round($root, $dir, $scratch, $parent,
        step => 'implementation-exec', family => 'changeset', phase => 'implementation-exec',
        file => 'f-implementation-exec.md',
        reports => { security => "# R\n\n```cwf-review\nstate: findings\n"
                               . "summary: see $real/lib/x.pm in $parent/task-1\n```\n",
                     robustness => "# R\n\n```cwf-review\nstate: findings\n"
                               . "summary: $long $real/a\n```\n" });
    is($rc, 0, 'preserve exits 0') or diag "$out$err";
    my $text = slurp("$dir/f-implementation-exec.md");
    like($text, qr{^Summary: see \./lib/x\.pm in <scratch>/task-1$}m, 'the summary is rewritten');
    like($text, qr{^Summary: \Q$long\E \./a$}m, 'a summary near the cap is recorded');
    unlike($text, qr/\Q$real\E|\Q$parent\E/, 'no location in the phase file');
    done_testing;
};

subtest 'Task 316: locations undetermined refuse a v2.2 round whose lenses are clean' => sub {
    my ($root, $dir, $scratch, $parent) = v22_repo();
    my $lib = Cwd::realpath("$FindBin::Bin/../.cwf/lib");
    my $driver = tempdir(CLEANUP => 1) . '/driver.pl';
    write_file($driver, "use lib '$lib';\nrequire CWF::ReportPreserve;\n"
                      . "\$CWF::ReportPreserve::HOME_OF = sub { undef };\n"
                      . "\$0 = shift \@ARGV;\n"
                      . "defined(do \$0) or die(\$@ || \"cannot run \$0: \$!\\n\");\nexit 0;\n");
    my ($rc, $out, $err) = one_round($root, $dir, $scratch, $parent,
        step => 'implementation-exec', family => 'changeset', phase => 'implementation-exec',
        file => 'f-implementation-exec.md', state => 'no findings', runner => [$^X, $driver]);
    is($rc, 3, 'exit 3') or diag "$out$err";
    like($out, qr/^block: refused \(location-undetermined\)$/m, 'the block is refused');
    like($err, qr/location-undetermined: the user database could not be read/, 'the fail line');
    unlike(slurp("$dir/f-implementation-exec.md"), qr/^## Review:/m, 'no block written');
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

# The f- file holding non-ASCII prose, as octets, committed.
sub nonascii_repo {
    my @r = v22_repo();
    my ($root, $dir) = @r;
    write_file("$dir/f-implementation-exec.md",
        "# T\n**Task**: 1 (feature)\n\n## Task Reference\n- **Template Version**: 2.2\n\n"
      . "## Goal\nx \x{2014} y \x{2013} z \x{a7}1 \x{2192} w\n\n## Status\n**Status**: In Progress\n");
    commit_all($root, 'non-ascii');
    return @r;
}

subtest '303.1.1 AC1: non-ASCII text survives a round' => sub {
    my ($root, $dir, $scratch, $parent) = nonascii_repo();
    my $f = "$dir/f-implementation-exec.md";
    my $base;
    my ($rc, $out, $err) = one_round($root, $dir, $scratch, $parent, %F,
        reports => { security => report_of('no findings', "done \x{2014} ok") },
        before_preserve => sub { $base = must_read_bytes($f) });   # compared byte for byte below
    is($rc, 0, 'preserve exits 0') or diag "$out$err";
    my $after = must_read_bytes($f);   # the assertions below are on bytes
    (my $outside = $after) =~ s/^## Review: implementation-exec\n.*?(?=^## Status)//ms;
    is($outside, $base, 'the bytes outside the block are unchanged');
    like($after, qr/^Summary: done \xE2\x80\x94 ok$/m, 'the summary is UTF-8, encoded once');
    unlike($after, qr/\xC3[\x80-\xBF]\xC2[\x80-\xBF]/, 'nothing is double-encoded');
    done_testing;
};

subtest '303.1.1 FR1: line ends' => sub {
    my $tmp = tempdir(CLEANUP => 1);
    my @lenses = (['security', 'no findings', 'fine', undef]);
    my $crlf = "$tmp/crlf.md";
    my $lf = "# T\n\n## Goal\nx \x{2014} y\n\n";
    (my $crlf_text = $lf) =~ s/\n/\r\n/g;
    write_file($crlf, "$crlf_text## Status\r\n**Status**: In Progress\r\n");
    CWF::TaskState::review_block_set($crlf, phase => 'implementation-exec', key => $KEY,
                                     lenses => \@lenses);
    my $got = read_file($crlf);
    unlike($got, qr/\r/, 'CRLF become LF');
    like($got, qr/\A\Q$lf\E## Review: implementation-exec\n.*^## Status\n\*\*Status\*\*: In Progress\n\z/ms,
         'nothing else outside the block changes');

    my $bare = "$tmp/bare.md";
    write_file($bare, $lf . 'last line');
    CWF::TaskState::review_block_set($bare, phase => 'implementation-exec', key => $KEY,
                                     lenses => \@lenses);
    like(read_file($bare), qr/\A\Q$lf\Elast line\n\n## Review: implementation-exec\n/,
         'no Status and no final newline: one newline, then the block');
    done_testing;
};

subtest '303.1.1 AC2: one five-lens round with bad reports' => sub {
    my ($root, $dir, $scratch, $parent) = nonascii_repo();
    my $bad_bytes = report_of('findings', 'bad byte here');
    $bad_bytes =~ s/bad byte/bad \xFF byte/;
    my ($rc, $out, $err) = one_round($root, $dir, $scratch, $parent, %F, reports => {
        security        => $bad_bytes,
        improvements    => report_of('findings', "flip \x{202E}x"),
        robustness      => report_of('findings', "tag \x{E0041}x"),
        misalignment    => report_of('findings', "nonchar \x{FDD0}x"),
        'best-practice' => report_of('no findings', 'clean summary'),
    });
    is($rc, 0, 'preserve exits 0') or diag "$out$err";
    like($out, qr/^block: written /m, 'the block is written');
    my $after = read_file("$dir/f-implementation-exec.md");
    for my $h (qw(Security Improvements Robustness Misalignment)) {
        my $s = lens_section($after, $h);
        like($s, qr/^\*\*State\*\*: \S/m, "$h: a state");
        like($s, qr/^Report: `/m, "$h: a report");
        unlike($s, qr/^Summary:/m, "$h: no summary");
    }
    like(lens_section($after, 'Best-Practice'), qr/^Summary: clean summary$/m, 'the clean lens keeps its summary');
    done_testing;
};

subtest '303.1.1 AC2: every refused code point, direct' => sub {
    my $tmp = tempdir(CLEANUP => 1);
    my $REL = "implementation-guide/1-feature-rounds/changeset-reviews/implementation-exec/$KEY";
    for my $cp (0x202E, 0x2066, 0x200E, 0x200B, 0xFEFF, 0xE0041, 0x3164, 0x034F, 0xFE0F,
                0xE000, 0xFDD0) {
        my $f = "$tmp/wf.md";
        write_file($f, wf_body('f'));
        CWF::TaskState::review_block_set($f, phase => 'implementation-exec', key => $KEY, lenses => [
            ['security', 'findings', 'bad ' . chr($cp) . 'x', "$REL/security.md"],
            ['robustness', 'no findings', 'clean', "$REL/robustness.md"]]);
        my $got = read_file($f);
        my $s = lens_section($got, 'Security');
        my $name = sprintf 'U+%04X', $cp;
        ok($s =~ /^\*\*State\*\*: findings$/m && $s =~ /^Report: `/m && $s !~ /^Summary:/m,
           "$name: state and report, no summary");
        like(lens_section($got, 'Robustness'), qr/^Summary: clean$/m, "$name: the clean lens keeps its summary");
    }
    done_testing;
};

subtest '303.1.1 AC3: an invalid wf file through the helper' => sub {
    my ($root, $dir, $scratch, $parent) = nonascii_repo();
    my $f = "$dir/f-implementation-exec.md";
    my $before;
    my ($rc, $out, $err) = one_round($root, $dir, $scratch, $parent, %F,
        reports => { security => report_of('no findings', 'fine') },
        before_preserve => sub {
            # Bytes: the wf file is made invalid UTF-8.
            write_file_bytes($f, must_read_bytes($f) . "\xFF\n");
            $before = must_read_bytes($f);
        });
    is($rc, 3, 'exit 3');
    like($out, qr/^block: refused \(block-unwritable\)$/m, 'block-unwritable');
    like($err, qr/f-implementation-exec\.md/, 'naming the file');
    is(must_read_bytes($f), $before, 'the file is byte-identical');
    done_testing;
};

# Task 303.1.2 (FR6, D10): every input is read and decoded before the first
# write, and a failure after it names what was written and what was not.
subtest '303.1.2 D10: an undecodable wf file refuses before any report is copied' => sub {
    my ($root, $dir, $scratch, $parent) = nonascii_repo();
    my $f = "$dir/f-implementation-exec.md";
    my ($rc, $out, $err) = one_round($root, $dir, $scratch, $parent, %F,
        reports => { security => report_of('findings', 'a finding') },
        before_preserve => sub { write_file_bytes($f, must_read_bytes($f) . "\xFF\n") });   # made invalid UTF-8
    is($rc, 3, 'exit 3');
    like($out, qr/^block: refused \(block-unwritable\)$/m, 'block-unwritable');
    ok(!glob("$dir/changeset-reviews/*/*/security.md"), 'no report was copied: the refusal came first');
    unlike($out, qr/^wrote: /m, 'nothing written, so no wrote: line');
    done_testing;
};

subtest '303.1.2 D10: a failure after the first write lists wrote: and not written:' => sub {
    my ($root, $dir, $scratch, $parent) = nonascii_repo();
    # The run directory's parents exist and stay writable; the task directory,
    # where the wf file's write takes its temp file, does not.
    my ($rc, $out, $err) = one_round($root, $dir, $scratch, $parent, %F,
        reports => { security => report_of('findings', 'a finding') },
        before_preserve => sub {
            File::Path::make_path("$dir/changeset-reviews/implementation-exec");
            chmod 0500, $dir or die "chmod: $!";
        });
    chmod 0700, $dir;
    is($rc, 3, 'exit 3');
    like($out, qr/^block: refused \(block-unwritable\)$/m, 'the block write failed');
    like($out, qr{^wrote: \S+/security\.md$}m, 'the copied report is listed as written');
    like($out, qr{^not written: \S+/f-implementation-exec\.md$}m, 'the wf file as not written');
    done_testing;
};

subtest '303.1.1 AC3: direct refusals' => sub {
    my $tmp = tempdir(CLEANUP => 1);
    my $target = write_file("$tmp/target.md", wf_body('f'));
    symlink $target, "$tmp/link.md" or die "symlink: $!";
    for my $c (['empty.md', '', qr/is empty/], ['invalid.md', "# T\n\xFF\n", qr/Cannot decode/],
               ['link.md', undef, qr/symlink/]) {
        my ($name, $bytes, $re) = @$c;
        my $f = "$tmp/$name";
        write_file_bytes($f, $bytes) if defined $bytes;   # the cases include invalid UTF-8
        my $was = must_read_bytes(-l $f ? readlink $f : $f);
        ok(!eval { CWF::TaskState::review_block_set($f, phase => 'implementation-exec', key => $KEY,
                       lenses => [['security', 'no findings', 'fine', undef]]); 1 }, "$name: refused");
        like($@, qr/$re.*\Q$name\E|\Q$name\E.*$re/, "$name: naming the file");
        is(must_read_bytes(-l $f ? readlink $f : $f), $was, "$name: unchanged");
    }
    done_testing;
};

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
                               "--current-phase=$cur", '--task-num=1');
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

        my $t = slurp($wf);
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

subtest '318 FR6: a capture-absent lens gets no summary, not a previous round\'s' => sub {
    my ($root, $dir, $scratch, $parent) = v22_repo();
    my ($rc, $out, $err) = one_round($root, $dir, $scratch, $parent, %F,
        reports => { security => $report_of->('findings', 'ROUND-ONE-TEXT') });
    is($rc, 0, 'round 1 recorded') or diag "$out$err";
    sleep 1;
    my $left = must_read_bytes("$scratch/security-review-output-implementation-exec.out");
    ($rc, $out, $err) = one_round($root, $dir, $scratch, $parent, %F,
        reports => { robustness => $report_of->('no findings', 'r2') },
        expect  => [qw(robustness security)],
        before_preserve => sub {
            # Round 1's security report is still in scratch, older than this run.
            write_file_bytes("$scratch/security-review-output-implementation-exec.out", $left);
            utime(time - 3600, time - 3600, "$scratch/security-review-output-implementation-exec.out");
        });
    is($rc, 0, 'round 2 recorded') or diag "$out$err";
    my $text = slurp("$dir/f-implementation-exec.md");
    like($text, qr/### Security Review\n\n\*\*State\*\*: capture-absent\n/, 'security is capture-absent');
    unlike($text, qr/ROUND-ONE-TEXT/, 'and round 1\'s summary is nowhere in the block');
};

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

subtest '318 FR4: the held: notice, both classes' => sub {
    my ($root, $dir, $scratch, $parent) = v22_repo();
    my ($rc, $out, $err) = one_round($root, $dir, $scratch, $parent, %F,
        reports => { security => $report_of->('no findings', 's') }, expect => [qw(robustness security)]);
    is($rc, 0, 'round 1 recorded, robustness capture-absent') or diag "$out$err";
    my ($run1) = slurp("$parent/changeset-review-run") =~ /^run=(\S+)$/m;
    my $held = "$parent/review-runs/$run1/robustness-review-output-implementation-exec.out";
    my $late = $report_of->('findings', 'late');
    write_file_bytes($held, $late);
    my ($line) = CWF::Common::capture_record_line($run1, 'implementation-exec', 'robustness', $late);
    my $rec = "$parent/review-capture-record-changeset";
    write_file($rec, slurp($rec) . $line);
    ($rc, $out) = in_repo($root, "$HELPERS/review-report-preserve", '--family=changeset',
                          '--task-num=1', '--expect=robustness,security');
    like($out, qr/^held: robustness \(round \S+\) — not recorded; take it in with review-report-preserve --refresh --family=changeset --task-num=1 --phase-stem=implementation-exec$/m,
         'a takeable report names the refresh');
    sleep 1;
    ($rc, $out, $err) = one_round($root, $dir, $scratch, $parent, %F, state => 'no findings');
    like($out, qr/^held: robustness \(round \S+\) — not recorded \(superseded: a later round was recorded\); it is at \Q$held\E; it is removed at retention$/m,
         'after a later round it is superseded, with its path');
};

# ---- Task 318: --refresh -------------------------------------------------------

# Round 1 with robustness capture-absent, then a late robustness report held under
# round 1's run with its capture-record line. Returns the fixture and run id.
my $late_round = sub {
    my (%o) = @_;
    my ($root, $dir, $scratch, $parent) = v22_repo();
    my ($rc, $out, $err) = one_round($root, $dir, $scratch, $parent, %F,
        reports => { security => $report_of->('no findings', 's') }, expect => [qw(robustness security)]);
    die "round 1: $out$err" if $rc;
    my ($run) = slurp("$parent/changeset-review-run") =~ /^run=(\S+)$/m;
    my $late = $report_of->($o{state} // 'findings', 'LATE-SUMMARY');
    write_file_bytes("$parent/review-runs/$run/robustness-review-output-implementation-exec.out", $late);
    unless ($o{unrecorded}) {
        my ($line) = CWF::Common::capture_record_line($run, 'implementation-exec', 'robustness', $late);
        my $rec = "$parent/review-capture-record-changeset";
        write_file($rec, slurp($rec) . $line);
    }
    return ($root, $dir, $scratch, $parent, $run);
};
my $refresh = sub { in_repo($_[0], "$HELPERS/review-report-preserve", '--refresh', '--family=changeset',
                            '--task-num=1', '--phase-stem=implementation-exec') };

subtest '318 FR3: a refresh takes a late report into its round' => sub {
    my ($root, $dir, $scratch, $parent, $run) = $late_round->();
    my ($rc, $out, $err) = $refresh->($root);
    is($rc, 0, 'exit 0') or diag "$out$err";
    like($out, qr/^round: refreshed \S+\/round$/m, 'the round record is refreshed');
    like($out, qr/^robustness: taken in \(round \S+\)$/m, 'the lens is taken in');
    my ($rec, $why) = CWF::TaskState::round_record_of_wf("$dir/f-implementation-exec.md");
    ok($rec, 'the refreshed record verifies') or diag $why;
    is($rec->{lenses}{robustness}, 'findings', 'robustness now has its verdict');
    is_deeply($rec->{refreshed}, ['robustness'], 'and refreshed: names it');
    is($rec->{lenses}{security}, 'no findings', 'every other lens is unchanged');
    my $text = slurp("$dir/f-implementation-exec.md");
    like($text, qr/### Robustness Review\n\n\*\*State\*\*: findings\n\nSummary: LATE-SUMMARY\n\nReport: `/, 'the block is updated');
    ok(!-e "$parent/review-runs/$run/robustness-review-output-implementation-exec.out", 'the held file is removed');
    ($rc, $out) = $refresh->($root);
    is($rc, 0, 'a second refresh: nothing to do');
    like($out, qr/^nothing held$/m, 'nothing held');
};

subtest '318 FR6: a no-findings lens taken in gets its summary from the held report' => sub {
    my ($root, $dir) = $late_round->(state => 'no findings');
    my ($rc, $out) = $refresh->($root);
    is($rc, 0, 'exit 0') or diag $out;
    like(slurp("$dir/f-implementation-exec.md"),
         qr/### Robustness Review\n\n\*\*State\*\*: no findings\n\nSummary: LATE-SUMMARY\n/,
         'the summary, and no pointer (nothing was preserved)');
};

subtest '318 FR3: refusals leave the report held, named' => sub {
    my ($root, $dir, $scratch, $parent, $run) = $late_round->(unrecorded => 1);
    my $held = "$parent/review-runs/$run/robustness-review-output-implementation-exec.out";
    my ($rc, $out, $err) = $refresh->($root);
    is($rc, 3, 'an unrecorded (planted) held report: exit 3');
    like($out, qr/^robustness: refused \(source-untrusted\)$/m, 'source-untrusted');
    ok(-e $held, 'it stays held');

    ($root, $dir, $scratch, $parent, $run) = $late_round->();
    write_file_bytes("$parent/review-runs/$run/security-review-output-implementation-exec.out", "x\n");
    ($rc, $out) = $refresh->($root);
    like($out, qr/^security: refused \(refresh-has-verdict\)$/m, 'a lens with a verdict: refresh-has-verdict');
    like($out, qr/^robustness: taken in/m, 'beside a takeable one, which is taken in');

    ($root, $dir, $scratch, $parent, $run) = $late_round->();
    sleep 1;
    one_round($root, $dir, $scratch, $parent, %F, state => 'no findings');
    ($rc, $out) = $refresh->($root);
    like($out, qr/^robustness: refused \(refresh-superseded\)$/m, 'a superseded round: refresh-superseded');

    ($root, $dir, $scratch, $parent, $run) = $late_round->();
    my $newer = sprintf('%d-%d-abcdef77', time + 2, $$);
    # Written to the fixture's scratch parent by path: this process's own
    # scratch parent is the real repository's.
    write_file("$parent/review-runs/$newer/marker", scalar CWF::Common::run_marker_text(
        task => '1', phase => 'implementation-exec', run => $newer, rev => 'a' x 40));
    write_file_bytes("$parent/review-runs/$newer/privacy-review-output-implementation-exec.out", "p\n");
    sleep 3;
    ($rc, $out) = $refresh->($root);
    like($out, qr/^privacy: refused \(refresh-not-recorded\)$/m, 'a run not yet recorded: refresh-not-recorded');

    ($root, $dir, $scratch, $parent, $run) = $late_round->();
    my $f = slurp("$dir/f-implementation-exec.md");
    write_file("$dir/f-implementation-exec.md", $f =~ s/\*\*Status\*\*: In Progress/**Status**: Finished/r);
    ($rc, $out) = $refresh->($root);
    like($out, qr/^robustness: refused \(refresh-finished\)$/m, 'a Finished phase: refresh-finished');
};

subtest '318 FR3: one outcome under contention; an interrupted refresh completes' => sub {
    my ($root, $dir, $scratch, $parent, $run) = $late_round->();
    my $lock = "$parent/review-capture-changeset.lock";
    my $pid = CWFTest::Fixtures::held_by_child(sub {
        my ($held) = @_;
        CWF::IO::with_flock($lock, 'ex', undef, sub { $held->(); sleep 30 });
    });
    my ($rc, $out) = $refresh->($root);
    kill 'TERM', $pid; waitpid $pid, 0;
    is($rc, 3, 'a held lock: exit 3');
    like($out, qr/^refresh: refused \(capture-busy\)$/m, 'capture-busy');

    # Interrupted after the round-file rewrite: the round says refreshed, the
    # held file is still there and the block is the old one.
    my $held = "$parent/review-runs/$run/robustness-review-output-implementation-exec.out";
    my $keep = must_read_bytes($held);
    my $wf = slurp("$dir/f-implementation-exec.md");
    ($rc, $out) = $refresh->($root);
    is($rc, 0, 'the refresh runs') or diag $out;
    write_file_bytes($held, $keep);
    write_file("$dir/f-implementation-exec.md", $wf);
    ($rc, $out) = in_repo($root, "$HELPERS/review-report-preserve", '--family=changeset',
                          '--task-num=1', '--expect=robustness,security');
    like($out, qr/^held: robustness \(round \S+\) — not recorded; take it in with/m,
         'between the runs the notice offers the refresh (refresh-incomplete)');
    ($rc, $out) = $refresh->($root);
    is($rc, 0, 'a second refresh completes') or diag $out;
    unlike($out, qr/^round: refreshed/m, 'without writing the round file again');
    like(slurp("$dir/f-implementation-exec.md"),
         qr/### Robustness Review\n\n\*\*State\*\*: findings\n\nSummary: LATE-SUMMARY\n\nReport: `[^`]+\/robustness\.md`/,
         'the block is updated, with the summary and the pointer the first run preserved');
    ok(!-e $held, 'and the held file removed');
};

subtest '318: round_refresh_ok permits only capture-absent to a verdict' => sub {
    my $base = { family => 'changeset', task => 1, phase => 'f', start => 'a', end => 'b',
                 lens_order => [qw(robustness security)], skipped => {},
                 lenses => { robustness => 'capture-absent', security => 'no findings' } };
    my $new = { %$base, lenses => { robustness => 'findings', security => 'no findings' },
                refreshed => ['robustness'] };
    is_deeply([ CWF::TaskState::round_refresh_ok($base, $new) ], [1], 'capture-absent to findings, named');
    my ($ok, $why) = CWF::TaskState::round_refresh_ok($base,
        { %$new, lenses => { robustness => 'findings', security => 'findings' } });
    ok(!$ok, 'a verdict changed is refused') and like($why, qr/security changed/, 'named');
    ($ok) = CWF::TaskState::round_refresh_ok($base, { %$new, end => 'c' });
    ok(!$ok, 'any other field changed is refused');
    ($ok) = CWF::TaskState::round_refresh_ok($base, { %$new, refreshed => [] });
    ok(!$ok, 'a refresh that does not name its lens is refused');
};

done_testing;
