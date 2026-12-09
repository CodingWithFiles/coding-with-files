#!/usr/bin/env perl
#
# limit-decision-agreement.t — Task 305: the review-round stopping rule.
#
# One v2.2 f- phase taken to its round limit by three real rounds (the producer,
# then review-report-preserve), then each condition of the limit decision set up
# in its records and asked of every reader: the closure gate, `control`, the
# status walk (phase_review_audit) and `cwf-manage validate`'s check (AC17). The
# walk and validate read the records only, so steps 8-9 are the gate's and
# control's alone. Also the flag helper's new refusals (AC2, AC4).
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(remove_tree make_path);
use Cwd ();
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(write_file write_file_bytes must_read_bytes must_read_text run_cmd
                         commit_all);
use CWF::TaskState ();
use CWF::Common ();
use CWF::Validate::Workflow ();
use CWF::Validate::Security ();

CWFTest::Fixtures::tap_utf8();

my @CLEANUP_SCRATCH;
END { remove_tree($_) for grep { defined && m{/cwf-} } @CLEANUP_SCRATCH }

my $HELPERS = "$FindBin::Bin/../.cwf/scripts/command-helpers";
my $UID = 'A' x 22;
my %STEP = (f => ['implementation-exec', 'f-implementation-exec.md'],
            g => ['testing-exec', 'g-testing-exec.md']);

sub in_repo { my ($root, @cmd) = @_; return run_cmd({ chdir => $root }, @cmd) }

# A committed v2.2 feature task with a hash manifest naming one script.
sub repo {
    my (%o) = @_;
    my $root = tempdir(CLEANUP => 1) . '/repo';
    write_file("$root/implementation-guide/cwf-project.json", $o{config}) if defined $o{config};
    my $dir  = "$root/implementation-guide/1-feature-rounds";
    for my $f (qw(a-task-plan.md b-requirements-plan.md c-design-plan.md d-implementation-plan.md
                  e-testing-plan.md f-implementation-exec.md g-testing-exec.md j-retrospective.md)) {
        write_file("$dir/$f", "# T\n**Task**: 1 (feature)\n\n## Task Reference\n"
            . "- **Template Version**: 2.2\n\n## Goal\nx\n\n## Status\n**Status**: In Progress\n");
    }
    write_file("$root/BACKLOG.md", "# Backlog\n\n## Task: One\n\n### UID: $UID\n\nbody one\n");
    write_file("$root/tools/x.sh", "#!/bin/sh\necho x\n");
    write_file("$root/.cwf/security/script-hashes.json",
               '{"scripts":{"x":{"path":"tools/x.sh","sha256":"' . ('0' x 64) . '"}}}');
    system('git', 'init', '-q', '--initial-branch=main', $root) == 0 or die 'git init';
    system('git', '-C', $root, 'config', 'user.email', 't@example.com') == 0 or die;
    system('git', '-C', $root, 'config', 'user.name', 'T') == 0 or die;
    commit_all($root, 'baseline');
    my ($parent) = CWF::Common::scratch_parent($root);
    push @CLEANUP_SCRATCH, $parent;
    make_path("$parent/task-1", { mode => 0700 });
    return ($root, $dir, "$parent/task-1", $parent);
}

# A report with a numbered ## Findings list of $n and the count keys.
sub report {
    my ($n, $sec, %o) = @_;
    my $list = join '', map { "$_. **finding $_**\nWhy.\n\n" } 1 .. $n;
    return "# Report\n\nProse.\n\n## Findings\n\n$list```cwf-review\nstate: findings\n"
         . (defined $o{count} ? ($o{count} eq '' ? '' : "findings: $o{count}\n") : "findings: $n\n")
         . (defined $sec ? "security: $sec\n" : '') . "summary: s\n```\n";
}

# One round over $reports (lens => octets): the producer, the capture, preserve.
sub round {
    my ($root, $dir, $scratch, $parent, $letter, $reports) = @_;
    my ($step, $file) = @{ $STEP{$letter} };
    my ($prc, undef, $perr) = in_repo($root, "$HELPERS/security-review-changeset",
                                      "--phase-stem=$step", '--task-num=1');
    die "producer exited $prc: $perr" if $prc;
    my @lenses = sort keys %$reports;
    CWF::TaskState::reviewers_launched_set("$dir/$file", \@lenses);
    my $marker = must_read_text("$parent/$CWF::Common::RUN_MARKER{changeset}{basename}");
    my ($run)   = $marker =~ /^run=(\S+)$/m;
    my ($epoch) = $run =~ /\A(\d+)-/;
    my $record = '';
    for my $lens (@lenses) {
        my $report = CWF::Common::review_report_path($scratch, $lens, $step);
        write_file_bytes($report, $reports->{$lens});
        utime($epoch + 1, $epoch + 1, $report);
        my ($line, $why) = CWF::Common::capture_record_line($run, $step, $lens, $reports->{$lens});
        die "capture_record_line: $why" unless defined $line;
        $record .= $line;
    }
    write_file("$parent/$CWF::Common::RUN_MARKER{changeset}{record}", $record);
    my ($rc, $out, $err) = in_repo($root, "$HELPERS/review-report-preserve", '--family=changeset',
                                   '--task-num=1', '--expect=' . join(',', @lenses));
    die "preserve exited $rc: $out$err" if $rc;
    my (undef, undef, $key) = CWF::TaskState::round_record_of_wf("$dir/$file");
    return $key;
}

sub flag {
    my ($root, $letter, $key, $finding, @rest) = @_;
    my ($lens) = $finding =~ /\A(.+)-\d+\z/;
    return in_repo($root, "$HELPERS/cwf-record-finding-resolution", '--task-num=1',
                   "--phase=$letter", "--run-key=$key", "--lens=$lens", "--finding=$finding", @rest);
}

sub control_of {
    my ($root, $letter) = @_;
    (my $cur = $STEP{$letter}[1]) =~ s/\.md\z//;
    my (undef, $out) = in_repo($root, "$HELPERS/workflow-manager", 'control',
                               "--current-phase=$cur", '--task-num=1');
    return [split /\n/, $out];
}

# The four readers' answers for the phase, as comparable strings.
sub readers {
    my ($root, $dir, $letter) = @_;
    my $wf = "$dir/$STEP{$letter}[1]";
    my ($gc, $gd) = CWF::TaskState::closure_refusal($wf, $letter);
    my (undef, undef, undef, $ld) = CWF::TaskState::phase_review_audit($wf);
    my ($ans, $d) = CWF::TaskState::limit_decision($dir, 'changeset', $letter, $wf);
    return { gate => defined $gc ? $gc . ($gd->{condition} ? " $gd->{condition}" : '')
                                       . ($gd->{route} ? " $gd->{route}" : '') : 'closes',
             control => control_of($root, $letter),
             walk => $ld ? $ld->[0] . ($ld->[1]{condition} ? " $ld->[1]{condition}" : '') : 'none',
             decision => $ans . ($d->{condition} ? " $d->{condition}" : ''),
             detail => $d->{detail} };
}

# validate's agent-close violations for the task, with the phase marked Finished.
sub validate_says {
    my ($root, $dir, $letter) = @_;
    my $wf = "$dir/$STEP{$letter}[1]";
    my $t = must_read_text($wf);
    (my $fin = $t) =~ s/^\*\*Status\*\*: In Progress$/**Status**: Finished/m;
    write_file($wf, $fin);
    my @v = grep { $_->{field} eq 'review round limit' } CWF::Validate::Workflow::validate($root);
    write_file($wf, $t);
    return @v ? 'violation' : 'clean';
}

# The latest round rewritten with %chg (limit, ignored, detail => {lens => …}).
sub rewrite_round {
    my ($dir, $letter, $key, %chg) = @_;
    my ($rec, $why) = CWF::TaskState::round_record_read($dir, family => 'changeset',
                                                        letter => $letter, key => $key);
    die "round_record_read: $why" unless $rec;
    my %detail = (%{ $rec->{lens_detail} }, %{ $chg{detail} // {} });
    my ($o, $cwhy) = CWF::TaskState::compose_round(family => 'changeset', task => '1',
        letter => $letter, version => '2.2', start => $rec->{start}, end => $rec->{end},
        lenses => [map { [$_, $rec->{lenses}{$_}, $detail{$_}] } @{ $rec->{lens_order} }],
        (exists $chg{limit} ? (defined $chg{limit} ? (limit => $chg{limit}) : ())
                            : (limit => $rec->{limit})),
        (exists $chg{ignored} ? (defined $chg{ignored} ? (ignored => $chg{ignored}) : ())
                              : (ignored => $rec->{ignored})),
        (exists $chg{head} ? (defined $chg{head} ? (head => $chg{head}) : ())
                           : (defined $rec->{head} ? (head => $rec->{head}) : ())));
    die "compose_round: $cwhy" unless defined $o;
    my $path = "$dir/changeset-reviews/$STEP{$letter}[0]/$key/round";
    my $before = must_read_bytes($path);
    write_file_bytes($path, $o);
    stage($path);
    return sub { write_file_bytes($path, $before); stage($path) };
}

# Staged, as the helpers that write these records stage them.
sub stage {
    my ($path) = @_;
    (my $at = $path) =~ s{/[^/]+\z}{};
    (in_repo($at, 'git', 'add', '--', $path))[0] == 0 or die "git add $path";
}

# The resolutions record of the latest round replaced by @flags (lens, n, res,
# uid) and @sec ([lens, n]).
sub put_flags {
    my ($dir, $letter, $key, $flags, $sec) = @_;
    my ($o, $why) = CWF::TaskState::compose_resolutions(task => '1', letter => $letter, key => $key,
        flags => [map { [$_->[0], CWF::TaskState::finding_key("$_->[0]-$_->[1]"), $_->[2], $_->[3]] }
                  @$flags],
        security => [map { [$_->[0], CWF::TaskState::finding_key("$_->[0]-$_->[1]")] } @{ $sec // [] }]);
    die "compose_resolutions: $why" unless defined $o;
    my $path = "$dir/changeset-reviews/$STEP{$letter}[0]/$key/resolutions";
    write_file_bytes($path, $o);
    stage($path);
}

my %REPORTS = (robustness => report(2, 2), security => report(1, undef));

my ($root, $dir, $scratch, $parent) = repo();
my $wf = "$dir/f-implementation-exec.md";

# The kept report of $lens with @lines added to its Author Response block (or,
# with body => 1, above its ## Findings, inside the reviewer's own text); the
# restore sub puts the kept bytes back.
my $DASH = "\xe2\x80\x94";
sub with_lines {
    my ($dir, $key, $lens, $lines, %o) = @_;
    my $report = "$dir/changeset-reviews/implementation-exec/$key/$lens.md";
    my $kept = must_read_bytes($report);
    my $add = join '', map { "$_\n" } @$lines;
    my $new = $o{body} ? $kept =~ s/(\n## Findings\n)/\n$add$1/r
                       : $kept =~ s/(# Author Response\n)/$1$add/r;
    die "no insertion point in $report" if $new eq $kept;
    write_file_bytes($report, $new);
    return sub { write_file_bytes($report, $kept) };
}

my $key1;
subtest 'below the limit: the old rules, and dropped is refused (AC1, AC2)' => sub {
    my $key = $key1 = round($root, $dir, $scratch, $parent, 'f', \%REPORTS);
    my ($rec) = CWF::TaskState::round_record_read($dir, family => 'changeset', letter => 'f', key => $key);
    is($rec->{limit}, 3, 'the round records its limit');
    like($rec->{ignored} // '', qr/\A[0-9a-f]{12}\z/, 'and the ignored digest');
    is_deeply($rec->{lens_detail}{robustness}{security}, [2], 'and the reviewer\'s designation');
    is($rec->{lens_detail}{robustness}{count}, 2, 'and the count');
    is(CWF::TaskState::at_limit($dir, 'changeset', 'f', $wf), 0, 'one round is not at the limit');
    is((CWF::TaskState::limit_decision($dir, 'changeset', 'f', $wf))[0], 'not-at-limit',
       'the decision says not-at-limit');
    my ($rc, $o, $e) = flag($root, 'f', $key, 'robustness-1', '--resolution=dropped');
    isnt($rc, 0, 'dropped is no longer written');
    like($e, qr/use --resolution=declined/, '...naming its replacement');
    is_deeply(control_of($root, 'f'),
              ['continue', 'record a flag for each finding (cwf-record-finding-resolution)'],
              'control answers as before');
    done_testing;
};

# Task 312.3: declined below the limit, at the recorder (TC-1, TC-2, TC-4).
subtest 'declined below the limit: the recorder' => sub {
    my $key = $key1;
    put_flags($dir, 'f', $key, []);
    my ($rc, $o, $e) = flag($root, 'f', $key, 'robustness-1', '--resolution=declined');
    isnt($rc, 0, 'no Author Response line: refused');
    like($e, qr/'- robustness-1: declined \x{2014} <reason naming an objective>'/,
         '...naming the line to write');
    my $restore = with_lines($dir, $key, 'robustness', ["- robustness-1: declined $DASH not worth it"]);
    ($rc, $o, $e) = flag($root, 'f', $key, 'robustness-1', '--resolution=declined');
    isnt($rc, 0, 'a reason naming no objective: refused');
    like($e, qr/names no objective.*Useful, Correct, Simple or Efficient/, '...naming them');
    $restore->();
    $restore = with_lines($dir, $key, 'robustness', ["- robustness-1: declined $DASH correct already"]);
    ($rc, $o, $e) = flag($root, 'f', $key, 'robustness-1', '--resolution=declined');
    isnt($rc, 0, 'a lower-case objective is not one');
    $restore->();
    $restore = with_lines($dir, $key, 'robustness', ["- robustness-1: applied $DASH fixed"]);
    ($rc, $o, $e) = flag($root, 'f', $key, 'robustness-1', '--resolution=declined');
    isnt($rc, 0, 'another verb: refused');
    like($e, qr/says 'applied', not declined/, '...naming it');
    $restore->();
    $restore = with_lines($dir, $key, 'robustness', ["- robustness-1: declined $DASH "]);
    ($rc, $o, $e) = flag($root, 'f', $key, 'robustness-1', '--resolution=declined');
    isnt($rc, 0, 'an empty reason: refused');
    $restore->();
    $restore = with_lines($dir, $key, 'robustness',
                          ["- robustness-1: declined $DASH the guard costs more than it saves (Simple)"]);
    ($rc, $o, $e) = flag($root, 'f', $key, 'robustness-1', '--security', '--resolution=declined');
    isnt($rc, 0, 'declined with --security in the same call: refused');
    put_flags($dir, 'f', $key, []);
    ($rc, $o, $e) = flag($root, 'f', $key, 'robustness-1', '--resolution=declined');
    is($rc, 0, 'a reason naming an objective: recorded below the limit') or diag "$o$e";
    my ($res) = CWF::TaskState::resolutions_read($dir, family => 'changeset', letter => 'f', key => $key);
    is($res->{flags}[0]{resolution}, 'declined', '...as declined');
    $restore->();
    $restore = with_lines($dir, $key, 'robustness', ["- robustness-2: declined $DASH not needed (Simple)"]);
    ($rc, $o, $e) = flag($root, 'f', $key, 'robustness-2', '--resolution=declined');
    isnt($rc, 0, 'a reviewer-designated security finding is never declined');
    like($e, qr/security finding: it is never declined/, '...naming why');
    $restore->();
    ($rc, $o, $e) = flag($root, 'f', $key, 'security-1', '--resolution=declined');
    isnt($rc, 0, 'a security-lens finding is never declined');
    like($e, qr/security finding: it is never declined/, '...for that reason');
    for my $how ('applied', 'declined') {
        ($rc, $o, $e) = flag($root, 'f', $key, 'robustness-3', "--resolution=$how");
        isnt($rc, 0, "$how on a label past the count: refused");
        like($e, qr/robustness-3 is not a finding of round \S+: the robustness report has 2/,
             '...naming the count');
    }
    # A lens whose count cannot be read: declined only is refused.
    my ($rec) = CWF::TaskState::round_record_read($dir, family => 'changeset', letter => 'f', key => $key);
    my $back = rewrite_round($dir, 'f', $key,
        detail => { robustness => { %{ $rec->{lens_detail}{robustness} }, count => undef } });
    put_flags($dir, 'f', $key, []);
    ($rc, $o, $e) = flag($root, 'f', $key, 'robustness-1', '--resolution=declined');
    isnt($rc, 0, 'declined on a lens with no readable count: refused');
    like($e, qr/no readable finding count/, '...naming the cause');
    for my $r (['applied'], ['backlog', "--backlog-uid=$UID"], ['raised']) {
        ($rc, $o, $e) = flag($root, 'f', $key, 'robustness-1', "--resolution=$r->[0]", @$r[1 .. $#$r]);
        is($rc, 0, "$r->[0] on that lens: recorded") or diag "$o$e";
        put_flags($dir, 'f', $key, []);
    }
    $back->();
    put_flags($dir, 'f', $key, []);
    done_testing;
};

# Task 312.3: a round holding a decline is settled finding by finding (TC-6).
subtest 'declined below the limit: the gate' => sub {
    my $key = $key1;
    my $NOUID = 'B' x 22;
    my @gate = (
        ['declined and backlogged: closes', [[robustness => 1, 'declined'],
            [robustness => 2, 'backlog', $UID], [security => 1, 'backlog', $UID]], undef, undef],
        ['backlog only, no decline: closes as before', [[robustness => 1, 'backlog', $UID],
            [security => 1, 'backlog', $UID]], undef, undef],
        ['a decline and an applied: fix', [[robustness => 1, 'declined'],
            [robustness => 2, 'applied'], [security => 1, 'backlog', $UID]], undef, 'fix'],
        ['a lens partly flagged: flag', [[robustness => 1, 'declined'],
            [security => 1, 'backlog', $UID]], undef, 'flag'],
        ['a decline and a raised: owner', [[robustness => 1, 'declined'],
            [robustness => 2, 'raised'], [security => 1, 'backlog', $UID]], undef, 'owner'],
        ['raised with an unflagged finding: owner, not flag', [[robustness => 1, 'declined'],
            [robustness => 2, 'raised']], undef, 'owner'],
        ['raised with an applied: owner, not fix', [[robustness => 1, 'declined'],
            [robustness => 2, 'raised'], [security => 1, 'applied']], undef, 'owner'],
        ['an unmapped decline: owner', [[robustness => 1, 'declined'], [robustness => 3, 'declined'],
            [robustness => 2, 'backlog', $UID], [security => 1, 'backlog', $UID]], undef, 'owner'],
        ['a declined security finding: owner', [[robustness => 1, 'declined'],
            [robustness => 2, 'declined'], [security => 1, 'backlog', $UID]], undef, 'owner'],
        ['a decline then --security: owner', [[robustness => 1, 'declined'],
            [robustness => 2, 'backlog', $UID], [security => 1, 'backlog', $UID]],
            [[robustness => 1]], 'owner'],
        ['owner and unflagged mixed: owner', [[robustness => 1, 'declined'],
            [robustness => 3, 'declined']], undef, 'owner'],
        ['a backlog flag with no entry: owner', [[robustness => 1, 'declined'],
            [robustness => 2, 'backlog', $NOUID], [security => 1, 'backlog', $UID]], undef, 'owner'],
        ['a legacy dropped flag is a decline', [[robustness => 1, 'dropped'],
            [robustness => 2, 'backlog', $UID], [security => 1, 'backlog', $UID]], undef, undef],
    );
    for my $g (@gate) {
        my ($label, $flags, $sec, $route) = @$g;
        put_flags($dir, 'f', $key, $flags, $sec);
        my ($class, $d) = CWF::TaskState::finding_resolution_refusal($wf, 'f');
        is(defined $class ? $d->{route} : 'closes', $route // 'closes', $label);
    }
    my ($rec) = CWF::TaskState::round_record_read($dir, family => 'changeset', letter => 'f', key => $key);
    my $back = rewrite_round($dir, 'f', $key,
        detail => { robustness => { %{ $rec->{lens_detail}{robustness} }, count => undef } });
    put_flags($dir, 'f', $key, [[robustness => 1, 'declined'], [robustness => 2, 'backlog', $UID],
                                [security => 1, 'backlog', $UID]]);
    my ($class, $d) = CWF::TaskState::finding_resolution_refusal($wf, 'f');
    is(defined $class ? $d->{route} : 'closes', 'owner', 'a decline on a lens with no count: owner');
    # The migration's shape (TC-9): a count-less round, one backlog per lens, no
    # decline, is judged per lens as before and closes.
    put_flags($dir, 'f', $key, [[robustness => 1, 'backlog', $UID], [security => 1, 'backlog', $UID]]);
    ($class, $d) = CWF::TaskState::finding_resolution_refusal($wf, 'f');
    is(defined $class ? $d->{route} : 'closes', 'closes', 'no decline, no count, a backlog per lens: closes');
    $back->();
    put_flags($dir, 'f', $key, [[robustness => 1, 'declined'], [robustness => 2, 'backlog', $UID],
                                [security => 1, 'backlog', $UID]]);
    my ($rounds) = CWF::TaskState::phase_review_audit($wf);
    is($rounds->[-1]{resolutions}{declined}, 1, 'the walk counts the decline (TC-8)');
    put_flags($dir, 'f', $key, [[robustness => 1, 'dropped']]);
    ($rounds) = CWF::TaskState::phase_review_audit($wf);
    is($rounds->[-1]{resolutions}{declined}, 1, '...and a legacy dropped as one');
    put_flags($dir, 'f', $key, []);
    done_testing;
};

my $key;
subtest 'three rounds reach the limit' => sub {
    sleep 1;
    my $key2 = round($root, $dir, $scratch, $parent, 'f', \%REPORTS);

    # Task 312.3: the step back, from the second counted round (TC-5).
    my ($rc, $o, $e) = flag($root, 'f', $key2, 'robustness-1', '--resolution=applied');
    isnt($rc, 0, 'round 2 with no step-back line: refused');
    like($e, qr/'- step-back: yes \x{2014} <what changes>'/, '...naming the line to write');
    like($e, qr/robustness: .*; security: /, '...and each report with its own cause');
    my $restore = with_lines($dir, $key2, 'robustness', ["- step-back: no $DASH none"], body => 1);
    ($rc, $o, $e) = flag($root, 'f', $key2, 'robustness-1', '--resolution=applied');
    isnt($rc, 0, 'a step-back line only in a reviewer body: refused');
    $restore->();
    $restore = with_lines($dir, $key2, 'robustness', ["- step-back: maybe $DASH none"]);
    ($rc, $o, $e) = flag($root, 'f', $key2, 'robustness-1', '--resolution=applied');
    isnt($rc, 0, 'a wrong verb: refused');
    like($e, qr/says 'maybe', not yes or no/, '...naming it');
    $restore->();
    $restore = with_lines($dir, $key2, 'robustness', ["- step-back: no $DASH "]);
    ($rc, $o, $e) = flag($root, 'f', $key2, 'robustness-1', '--resolution=applied');
    isnt($rc, 0, 'an empty text: refused');
    $restore->();
    ($rc, $o, $e) = flag($root, 'f', $key2, 'robustness-1', '--resolution=raised');
    is($rc, 0, 'raised is not gated') or diag "$o$e";
    put_flags($dir, 'f', $key2, []);
    ($rc, $o, $e) = flag($root, 'f', $key2, 'robustness-1', '--security');
    is($rc, 0, '--security alone is not gated') or diag "$o$e";
    rename $wf, "$wf.away" or die "rename: $!";
    ($rc, $o, $e) = flag($root, 'f', $key2, 'robustness-1', '--security');
    is($rc, 0, '...nor with the phase file missing') or diag "$o$e";
    ($rc, $o, $e) = flag($root, 'f', $key2, 'robustness-1', '--resolution=applied');
    isnt($rc, 0, 'applied with the phase file missing: refused');
    like($e, qr/cannot count.*Put this to the owner/, '...to the owner');
    rename "$wf.away", $wf or die "rename: $!";
    put_flags($dir, 'f', $key2, []);
    my $mig = "$dir/changeset-reviews/implementation-exec/migrated";
    write_file($mig, "not a migrated record\n");
    ($rc, $o, $e) = flag($root, 'f', $key2, 'robustness-1', '--resolution=applied');
    isnt($rc, 0, 'an unreadable migrated-rounds record: refused');
    like($e, qr/migrated-rounds record cannot be read.*Put this to the owner/, '...with its cause');
    my ($m, $mwhy) = CWF::TaskState::compose_run_record(task => '1', letter => 'f', keys => [$key1]);
    die "compose_run_record: $mwhy" unless defined $m;
    write_file_bytes($mig, $m);
    ($rc, $o, $e) = flag($root, 'f', $key2, 'robustness-1', '--resolution=applied');
    is($rc, 0, 'a migrated predecessor does not count: not gated') or diag "$o$e";
    unlink $mig or die "unlink: $!";
    put_flags($dir, 'f', $key2, []);
    $restore = with_lines($dir, $key2, 'security', ["- step-back: no $DASH the findings are local"]);
    ($rc, $o, $e) = flag($root, 'f', $key2, 'robustness-1', '--resolution=applied');
    is($rc, 0, 'the line in another findings report: recorded') or diag "$o$e";
    $restore->();
    put_flags($dir, 'f', $key2, []);

    sleep 1;
    $key = round($root, $dir, $scratch, $parent, 'f', \%REPORTS);
    is(CWF::TaskState::at_limit($dir, 'changeset', 'f', $wf), 1, 'at the limit');
    done_testing;
};

# Every condition: [label, set-up, expected decision, expected gate].
my @all_applied = ([robustness => 1, 'applied'], [robustness => 2, 'applied'],
                   [security => 1, 'applied']);
my @CASES = (
    ['no flags: flags pending', sub { put_flags($dir, 'f', $key, []) },
     'flags-pending', 'finding-unresolved flag'],
    ['every finding applied: agent close', sub { put_flags($dir, 'f', $key, \@all_applied) },
     'agent-close', 'closes'],
    ['a raised flag', sub { put_flags($dir, 'f', $key,
        [[robustness => 1, 'raised'], @all_applied[1, 2]]) },
     'owner raised', 'limit-needs-owner raised'],
    ['a security finding backlogged', sub { put_flags($dir, 'f', $key,
        [@all_applied[0, 1], [security => 1, 'backlog', $UID]]) },
     'owner security', 'limit-needs-owner security'],
    ['a designated security finding dropped', sub { put_flags($dir, 'f', $key,
        [$all_applied[0], [robustness => 2, 'dropped'], $all_applied[2]]) },
     'owner flags', 'limit-needs-owner flags'],
    ['an author designation then a drop', sub { put_flags($dir, 'f', $key,
        [[robustness => 1, 'dropped'], @all_applied[1, 2]], [[robustness => 1]]) },
     'owner flags', 'limit-needs-owner flags'],
    ['a flag out of range', sub { put_flags($dir, 'f', $key,
        [@all_applied, [robustness => 3, 'applied']]) },
     'owner flags', 'limit-needs-owner flags'],
    ['a legacy minor dropped flag', sub { put_flags($dir, 'f', $key,
        [[robustness => 1, 'dropped'], @all_applied[1, 2]]) },
     'agent-close', 'closes'],
    ['a minor finding declined', sub { put_flags($dir, 'f', $key,
        [[robustness => 1, 'declined'], @all_applied[1, 2]]) },
     'agent-close', 'closes'],
    ['a decline then --security', sub { put_flags($dir, 'f', $key,
        [[robustness => 1, 'declined'], @all_applied[1, 2]], [[robustness => 1]]) },
     'owner flags', 'limit-needs-owner flags'],
);

for my $c (@CASES) {
    my ($label, $setup, $want, $gate) = @$c;
    subtest "AC17: $label" => sub {
        $setup->();
        my $r = readers($root, $dir, 'f');
        is($r->{decision}, $want, 'the decision');
        is($r->{gate}, $gate, 'the gate agrees');
        is($r->{walk}, $want, 'the status walk agrees');
        my $want_control = $want eq 'agent-close' ? 'continue'
                         : $want eq 'flags-pending' ? 'continue' : 'ask-user';
        is($r->{control}[0], $want_control, 'control agrees') or diag explain $r->{control};
        is(scalar @{ $r->{control} }, 2, 'control prints two lines');
        is(validate_says($root, $dir, 'f'), $want eq 'agent-close' ? 'clean' : 'violation',
           'validate agrees');
        unlike($r->{detail} // '', qr/\n/, 'the detail is one line');
        done_testing;
    };
}

subtest 'AC17: record conditions (steps 2, 3, 5)' => sub {
    put_flags($dir, 'f', $key, \@all_applied);
    my @rec_cases = (
        ['no limit line', [limit => undef], 'owner limit'],
        ['a limit below 3', [limit => 2], 'owner limit'],
        ['ignored unreadable', [ignored => 'unreadable'], 'owner ignored'],
        ['ignored changed', [ignored => 'f' x 12], 'owner ignored'],
        ['no head line', [head => undef], 'owner head'],
        ['a count missing', [detail => { robustness => { count => undef, security => [2],
                                                         body => [1, 'a' x 12] } }], 'owner count'],
    );
    for my $rc (@rec_cases) {
        my ($label, $chg, $want) = @$rc;
        my $undo = rewrite_round($dir, 'f', $key, @$chg);
        my $r = readers($root, $dir, 'f');
        is($r->{decision}, $want, "$label: the decision");
        is($r->{walk}, $want, "$label: the walk");
        like($r->{gate}, qr/\Alimit-needs-owner/, "$label: the gate");
        is($r->{control}[0], 'ask-user', "$label: control");
        # validate examines only a round that records its limit (c- D8, AC19).
        is(validate_says($root, $dir, 'f'), $label eq 'no limit line' ? 'clean' : 'violation',
           "$label: validate");
        $undo->();
    }
    done_testing;
};

subtest 'AC6: an integrity-relevant change after the round (step 9)' => sub {
    put_flags($dir, 'f', $key, \@all_applied);
    my $t = must_read_text("$root/tools/x.sh");
    write_file("$root/tools/x.sh", "$t# edited\n");
    my $r = readers($root, $dir, 'f');
    is($r->{decision}, 'owner integrity', 'the decision names integrity');
    is($r->{gate}, 'limit-needs-owner integrity', 'the gate refuses');
    is($r->{walk}, 'agent-close', 'the walk, from the records, does not see it');
    write_file("$root/tools/x.sh", $t);
    $r = readers($root, $dir, 'f');
    is($r->{decision}, 'agent-close', 'restored: agent close again');
    done_testing;
};

# The changeset excludes tools/** from review, so an edit there changes no
# counted file: the integrity count must still see it (f- round 1, security-1).
subtest 'AC6: an excluded hashed script edited after the round' => sub {
    my ($xr, $xd, $xs, $xp) = repo(config => qq({ "versioning": { "major_minor": "v1.0" },\n)
        . qq(  "security": { "review": { "exclude-paths": { "review": ["tools/**", ".claude/**"] } } } }\n));
    # Unstaged work before the rounds on a reviewed integrity file (the
    # manifest): the round end holds it and the live index does not, which is
    # no post-round change.
    my $mf = "$xr/.cwf/security/script-hashes.json";
    write_file($mf, must_read_text($mf) . "\n");
    my $xk;
    for my $i (1 .. 3) {
        sleep 1 if $i > 1;
        $xk = round($xr, $xd, $xs, $xp, 'f', \%REPORTS);
    }
    put_flags($xd, 'f', $xk, \@all_applied);
    is((readers($xr, $xd, 'f'))->{decision}, 'agent-close', 'unchanged: agent close');
    my $t = must_read_text("$xr/tools/x.sh");
    write_file("$xr/tools/x.sh", "$t# edited\n");
    my $r = readers($xr, $xd, 'f');
    is($r->{decision}, 'owner integrity', 'the decision names integrity');
    is($r->{gate}, 'limit-needs-owner integrity', 'the gate refuses');
    write_file("$xr/tools/x.sh", $t);
    is((readers($xr, $xd, 'f'))->{decision}, 'agent-close', 'restored: agent close');
    # A named file new since the round, under an exclusion and unstaged.
    write_file("$xr/.claude/settings.json", "{}\n");
    $r = readers($xr, $xd, 'f');
    is($r->{decision}, 'owner integrity', 'a new excluded settings file: integrity');
    is($r->{gate}, 'limit-needs-owner integrity', '...and the gate refuses');
    unlink "$xr/.claude/settings.json";
    is((readers($xr, $xd, 'f'))->{decision}, 'agent-close', 'removed: agent close');

    # Staged only: the worktree back at the round end, the edit in the live index.
    write_file("$xr/tools/x.sh", "$t# staged\n");
    stage("$xr/tools/x.sh");
    write_file("$xr/tools/x.sh", $t);
    $r = readers($xr, $xd, 'f');
    is($r->{decision}, 'owner integrity', 'a staged-only edit: integrity');
    is($r->{gate}, 'limit-needs-owner integrity', '...and the gate refuses');
    (in_repo($xr, 'git', 'reset', '-q', '--', 'tools/x.sh'))[0] == 0 or die 'git reset';
    is((readers($xr, $xd, 'f'))->{decision}, 'agent-close', 'unstaged: agent close');

    # Committed since the round, the worktree reverted to the reviewed copy. In
    # this fixture the commit also moves the review mark (no checkpoint commits),
    # so the probe refuses first; _committed_since is checked on its own below.
    my ($xrec) = CWF::TaskState::round_record_read($xd, family => 'changeset', letter => 'f',
                                                   key => $xk);
    like($xrec->{head} // '', qr/\A[0-9a-f]{40}\z/, 'the round records its HEAD');
    my $set = CWF::Validate::Security::integrity_set($xr, $xrec->{end});
    is(CWF::TaskState::_committed_since($xr, $xrec->{head}, $xrec->{end}, $set), undef,
       'no commit: nothing');
    # The manifest's unstaged pre-round edit is in E: committing exactly that is
    # no change since the round.
    (in_repo($xr, 'git', 'commit', '-q', '-m', 'reviewed content', '--',
             '.cwf/security/script-hashes.json'))[0] == 0 or die 'git commit';
    is(CWF::TaskState::_committed_since($xr, $xrec->{head}, $xrec->{end}, $set), undef,
       'a commit of the reviewed content: nothing');
    write_file("$xr/tools/x.sh", "$t# committed\n");
    (in_repo($xr, 'git', 'commit', '-q', '-m', 'out of band', '--', 'tools/x.sh'))[0] == 0
        or die 'git commit';
    write_file("$xr/tools/x.sh", $t);
    stage("$xr/tools/x.sh");
    like(CWF::TaskState::_committed_since($xr, $xrec->{head}, $xrec->{end}, $set) // '',
         qr/1 integrity-relevant file\(s\) committed since the round/, 'a commit is counted');
    like(CWF::TaskState::_committed_since($xr, 'e' x 40, $xrec->{end}, $set) // '',
         qr/not a commit/, 'an unknown recorded HEAD is a cause, never a pass');
    $r = readers($xr, $xd, 'f');
    like($r->{decision}, qr/\Aowner /, 'the decision goes to the owner');
    like($r->{gate}, qr/\Alimit-needs-owner /, '...and the gate refuses');

    # The decision's own call, with a probe that sees nothing: only the
    # recorded HEAD can catch the commit.
    my $pdir = tempdir(CLEANUP => 1);
    write_file("$pdir/probe", "#!/usr/bin/env perl\n"
        . "print qq(post-round files 0 worktree 0 index 0 integrity 0\\n);\nexit 0;\n");
    chmod 0700, "$pdir/probe" or die "chmod: $!";
    {
        local $CWF::TaskState::PROBE_HELPER = "$pdir/probe";
        my ($ans, $d) = CWF::TaskState::limit_decision($xd, 'changeset', 'f',
                                                       "$xd/f-implementation-exec.md");
        is("$ans $d->{condition}", 'owner integrity', 'the decision catches the commit');
        like($d->{detail}, qr/committed since the round/, '...naming it');
    }
    done_testing;
};

subtest 'AC12: an owner waiver stands in place of the close' => sub {
    put_flags($dir, 'f', $key, [[robustness => 1, 'raised'], @all_applied[1, 2]]);
    my ($rec) = CWF::TaskState::round_record_read($dir, family => 'changeset', letter => 'f', key => $key);
    my $t = must_read_text($wf);
    CWF::TaskState::code_review_disposition_set($wf, kind => 'waived', round => $key,
        round_digest => $rec->{digest}, reason => 'owner accepts');
    is((CWF::TaskState::limit_decision($dir, 'changeset', 'f', $wf))[0], 'not-at-limit',
       'a binding waiver: the old rules');
    is(scalar CWF::TaskState::closure_refusal($wf, 'f'), undef, 'and the gate closes');
    write_file($wf, $t);
    done_testing;
};

subtest 'AC2: the declined flag and its Author Response line, at the limit' => sub {
    put_flags($dir, 'f', $key, []);
    my $sb = "- step-back: no $DASH the findings are local";
    my $restore = with_lines($dir, $key, 'robustness', [$sb]);
    my ($rc, $o, $e) = flag($root, 'f', $key, 'robustness-1', '--resolution=declined');
    isnt($rc, 0, 'no Author Response line: refused');
    like($e, qr/Author Response line/, '...naming it');
    $restore->();

    # A line inside the reviewer's own body supplies nothing.
    my $r1 = with_lines($dir, $key, 'robustness', ["- robustness-1: declined $DASH says so (Simple)"],
                        body => 1);
    my $r2 = with_lines($dir, $key, 'robustness', [$sb]);
    ($rc, $o, $e) = flag($root, 'f', $key, 'robustness-1', '--resolution=declined');
    isnt($rc, 0, 'a line in the reviewer body: refused');
    $r2->();
    $r1->();

    $restore = with_lines($dir, $key, 'robustness', [$sb, "- robustness-1: declined $DASH not worth it (Simple)"]);
    ($rc, $o, $e) = flag($root, 'f', $key, 'robustness-1', '--resolution=declined');
    is($rc, 0, 'a valid line: recorded') or diag "$o$e";
    $restore->();
    $restore = with_lines($dir, $key, 'robustness', [$sb, "- robustness-2: declined $DASH no (Simple)"]);
    ($rc, $o, $e) = flag($root, 'f', $key, 'robustness-2', '--resolution=declined');
    isnt($rc, 0, 'a reviewer-designated security finding is never declined');
    like($e, qr/security finding/, '...naming why');
    ($rc, $o, $e) = flag($root, 'f', $key, 'security-1', '--resolution=declined');
    isnt($rc, 0, 'a security-lens finding is never declined');
    like($e, qr/security finding: it is never declined/, '...for that reason');

    # A legacy record keeps its value when a flag is added (FR6).
    put_flags($dir, 'f', $key, [[robustness => 1, 'dropped']]);
    ($rc, $o, $e) = flag($root, 'f', $key, 'security-1', '--resolution=applied');
    is($rc, 0, 'a flag added to a legacy record') or diag "$o$e";
    my ($res) = CWF::TaskState::resolutions_read($dir, family => 'changeset', letter => 'f', key => $key);
    my ($legacy) = grep { $_->{lens} eq 'robustness' } @{ $res->{flags} };
    is($legacy->{resolution}, 'dropped', '...leaves its dropped line');
    $restore->();
    done_testing;
};

subtest 'AC2, NFR4: --security is raise-only' => sub {
    put_flags($dir, 'f', $key, []);
    my $restore = with_lines($dir, $key, 'robustness', ["- step-back: no $DASH the findings are local"]);
    my ($rc, $o, $e) = flag($root, 'f', $key, 'robustness-1', '--security');
    is($rc, 0, 'a designation is recorded') or diag "$o$e";
    ($rc, $o, $e) = flag($root, 'f', $key, 'robustness-1', '--resolution=applied');
    is($rc, 0, 'a later flag') or diag "$o$e";
    my ($res) = CWF::TaskState::resolutions_read($dir, family => 'changeset', letter => 'f', key => $key);
    ok($res->{security}{ 'robustness ' . CWF::TaskState::finding_key('robustness-1') },
       'keeps the designation');
    $restore->();
    done_testing;
};

subtest 'TC-12: control lines name their next step on one line' => sub {
    for my $ld (['flags-pending', { labels => ['security-1'] }], ['agent-close', { round => 'k' }],
                map { ['owner', { condition => $_, detail => "d\nx" }] }
                    sort keys %CWF::TaskState::LIMIT_OWNER_TEXT) {
        my $l = CWF::TaskState::owner_question([], undef, sub { () }, $ld);
        is(scalar @$l, 2, "$ld->[0]: two lines");
        unlike($l->[1], qr/\n|D[0-9]/, "$ld->[0] " . ($ld->[1]{condition} // '') . ': one line, no decision IDs');
    }
    is(CWF::TaskState::owner_question([], undef, sub { () }, ['not-at-limit']), undef,
       'not-at-limit: the old routing');
    done_testing;
};

subtest 'the agent close names its applied security findings' => sub {
    put_flags($dir, 'f', $key, \@all_applied);
    my ($ans, $d) = CWF::TaskState::limit_decision($dir, 'changeset', 'f', $wf);
    is($ans, 'agent-close', 'agent close');
    is_deeply($d->{security}, ['robustness-2', 'security-1'], 'the designated and the security-lens one');
    done_testing;
};

subtest 'an uncountable phase is not said to be at the limit' => sub {
    my $text = CWF::TaskState::closure_refusal_explain(CWF::TaskState::REFUSAL_LIMIT_NEEDS_OWNER(),
        { condition => 'uncountable', detail => 'x' });
    unlike($text, qr/is at its review round limit/, 'the explanation does not claim the limit');
    like($text, qr/cannot be told/, 'it says the limit cannot be told');
    unlike($text, qr/--waive/, 'and names the repair, not an owner route');
    like($text, qr/put this to the owner/i, 'the repair is the owner\'s');
    my $l = CWF::TaskState::owner_question([], undef, sub { () },
        ['owner', { condition => 'uncountable', detail => 'x' }]);
    like($l->[1], qr/\Aput this to the owner: the round records/, 'control names the repair');
    $l = CWF::TaskState::owner_question([], undef, sub { () },
        ['owner', { condition => 'limit-config', detail => 'x' }]);
    like($l->[1], qr/\Afix the max_review_rounds setting/, 'an invalid setting is the agent\'s fix');
    $text = CWF::TaskState::closure_refusal_explain(CWF::TaskState::REFUSAL_LIMIT_NEEDS_OWNER(),
        { condition => 'limit-config', detail => 'x' });
    unlike($text, qr/--waive|put this to the owner/, '...and the gate does not send it to the owner');
    done_testing;
};

# g- additions: the e- cases f- left without a test of their own.

subtest 'TC-14: a v2.1 phase at the limit keeps the old rules' => sub {
    put_flags($dir, 'f', $key, \@all_applied);
    # Every phase file, as a task's format version is the same in all of them.
    my %was = map { $_ => must_read_text($_) } glob "$dir/*.md";
    write_file($_, $was{$_} =~ s/Template Version\*\*: 2\.2/Template Version**: 2.1/r) for keys %was;
    my ($ans, $d) = CWF::TaskState::limit_decision($dir, 'changeset', 'f', $wf);
    is($ans, 'not-at-limit', 'v2.1: not-at-limit') or diag explain $d;
    write_file($_, $was{$_}) for keys %was;
    done_testing;
};

subtest 'TC-10: the configured limit, changed after a close' => sub {
    put_flags($dir, 'f', $key, \@all_applied);
    my $cfg = "$root/implementation-guide/cwf-project.json";
    my $here = Cwd::getcwd() // die "getcwd: $!";
    for my $n (2, 4) {
        write_file($cfg, qq({"phase_config":{"review":{"max_review_rounds":$n}}}\n));
        chdir $root or die "chdir: $!";
        my ($ans) = CWF::TaskState::limit_decision($dir, 'changeset', 'f', $wf, records_only => 1);
        my (undef, undef, undef, $ld) = CWF::TaskState::phase_review_audit($wf);
        chdir $here or die "chdir: $!";
        is($ans, 'agent-close', "limit set to $n after the close: still agent close");
        is($ld->[0], 'agent-close', '...in the walk too');
        is(validate_says($root, $dir, 'f'), 'clean', '...and validate');
    }
    unlink $cfg;
    done_testing;
};

sub walk_of {
    my ($root) = @_;
    my (undef, $out) = in_repo($root, "$HELPERS/workflow-manager", 'status', '1', '--workflow');
    my ($line) = $out =~ /^\s*(code review: .*)$/m;
    return $line // '';
}

subtest 'TC-11: the walk names the close, and the close only once Finished' => sub {
    put_flags($dir, 'f', $key, \@all_applied);
    is(walk_of($root), "code review: agent close eligible (round $key)", 'In Progress: eligible');
    my $t = must_read_text($wf);
    CWF::TaskState::status_set($wf, 'Finished');
    like(walk_of($root), qr/\Acode review: AGENT-CLOSED \(round \Q$key\E; fixed unreviewed 3, declined 0\b/,
         'Finished: AGENT-CLOSED with its counts');
    write_file($wf, $t);
    put_flags($dir, 'f', $key, []);
    like(walk_of($root), qr/\Acode review: flags pending \(/, 'no flags: flags pending');
    done_testing;
};

subtest 'TC-18: no agent route wrote an owner record' => sub {
    is(CWF::TaskState::code_review_disposition_get($wf), undef,
       'after flags, preserve, control and the decision: no disposition');
    done_testing;
};

# The g- producer's notes about f-, and its window over f-'s post-round fixes.
sub g_changeset {
    my ($root) = @_;
    my ($rc, $out, $err) = in_repo($root, "$HELPERS/security-review-changeset",
                                   '--phase-stem=testing-exec', '--task-num=1');
    my ($path) = $out =~ /wrote \d+ lines to (\S+)/;
    die "producer exited $rc: $out$err" unless defined $path;
    return must_read_text($path);
}

subtest 'TC-9: the next phase is told of the close and sees its fixes' => sub {
    my $t = must_read_text($wf);
    put_flags($dir, 'f', $key, \@all_applied);
    CWF::TaskState::status_set($wf, 'Finished');
    write_file("$root/src/fix.pl", "# a fix made after f-'s last round\n");
    my $cs = g_changeset($root);
    like($cs, qr/^# note agent-closed f \S+\Q$key\E robustness-2 security-1$/m,
         'the note names the close and its security findings');
    like($cs, qr/a fix made after f-'s last round/, 'the post-round fix is in the window');
    put_flags($dir, 'f', $key, []);
    like(g_changeset($root), qr/^# note agent-closed undetermined f$/m,
         'a Finished phase left with flags pending: undetermined');
    unlink "$root/src/fix.pl";
    write_file($wf, $t);
    done_testing;
};

subtest 'TC-5: in g-, a security fix at the limit is the owner\'s' => sub {
    my ($gr, $gd, $gs, $gp) = repo();
    my $gk;
    for my $i (1 .. 3) {
        sleep 1 if $i > 1;
        $gk = round($gr, $gd, $gs, $gp, 'g', \%REPORTS);
    }
    my $report = "$gd/changeset-reviews/testing-exec/$gk/robustness.md";
    write_file_bytes($report, must_read_bytes($report)
        =~ s/(# Author Response\n)/$1- step-back: no $DASH the findings are local\n/r);
    my ($rc, $o, $e) = flag($gr, 'g', $gk, 'security-1', '--resolution=applied');
    isnt($rc, 0, 'applied on a security-lens finding: refused');
    like($e, qr/put it to the owner/, '...naming the owner');
    ($rc, $o, $e) = flag($gr, 'g', $gk, 'robustness-2', '--resolution=applied');
    isnt($rc, 0, 'applied on a designated one: refused');
    ($rc, $o, $e) = flag($gr, 'g', $gk, 'robustness-1', '--resolution=applied');
    is($rc, 0, 'applied on a minor one: recorded') or diag "$o$e";
    done_testing;
};

subtest 'a lens that reported no findings takes no flag (312.3)' => sub {
    my ($nr, $nd, $ns, $np) = repo();
    my $clean = "# Report\n\nNothing.\n\n```cwf-review\nstate: no findings\nsummary: s\n```\n";
    my $nk = round($nr, $nd, $ns, $np, 'f', { robustness => report(1, undef), misalignment => $clean });
    for my $r (['applied'], ['backlog', "--backlog-uid=$UID"], ['raised']) {
        my ($rc, $o, $e) = flag($nr, 'f', $nk, 'misalignment-1', "--resolution=$r->[0]", @$r[1 .. $#$r]);
        isnt($rc, 0, "$r->[0] on a no-findings lens: refused");
        like($e, qr/lens misalignment reported 'no findings' in round \S+, not findings/,
             '...naming the lens state');
    }
    my ($rc, $o, $e) = flag($nr, 'f', $nk, 'robustness-1', '--resolution=applied');
    is($rc, 0, 'a findings lens in the same round still takes one') or diag "$o$e";
    done_testing;
};

sub re_review {
    my ($k) = @_;
    my ($rec) = CWF::TaskState::round_record_read($dir, family => 'changeset', letter => 'f', key => $k);
    CWF::TaskState::code_review_disposition_set($wf, kind => 're-review', round => $k,
                                                round_digest => $rec->{digest});
}

subtest 'TC-13: a re-review opens round 4, at the limit again; a clean round is not' => sub {
    re_review($key);
    sleep 1;
    my $k4 = round($root, $dir, $scratch, $parent, 'f', \%REPORTS);
    isnt($k4, $key, 'round 4 is a new round');
    is(CWF::TaskState::at_limit($dir, 'changeset', 'f', $wf), 1, 'round 4 is at the limit');
    is((CWF::TaskState::limit_decision($dir, 'changeset', 'f', $wf))[0], 'flags-pending',
       'the old close no longer applies: round 4 needs its own flags');
    re_review($k4);
    sleep 1;
    my $clean = "# Report\n\nProse.\n\n```cwf-review\nstate: no findings\nsummary: s\n```\n";
    round($root, $dir, $scratch, $parent, 'f', { robustness => $clean, security => $clean });
    is((CWF::TaskState::limit_decision($dir, 'changeset', 'f', $wf))[0], 'not-at-limit',
       'a clean round at the limit: not-at-limit');
    done_testing;
};

# Task 320 D6: the judged weight is warned about, never refused. Its own repo: a
# first, below-limit round, so no step-back gate fires before the weight check.
subtest 'D6: the judged weight is warned about, never refused' => sub {
    my ($wr, $wd, $ws, $wp) = repo();
    my $wk = round($wr, $wd, $ws, $wp, 'f', { %REPORTS, privacy => report(1, undef) });
    my $line = sub { with_lines($wd, $wk, $_[0] =~ s/-\d+\z//r, ["- $_[0]: $_[1] $DASH $_[2]"]) };
    my $no_warn = sub {
        my ($finding, $res, $name) = @_;
        my ($rc, $o, $e) = flag($wr, 'f', $wk, $finding, "--resolution=$res");
        is($rc, 0, "$name: recorded") or diag "$o$e";
        unlike($e, qr/warning:/, "$name: no warning");
    };
    my $warns = sub {
        my ($finding, $res, $name) = @_;
        my ($rc, $o, $e) = flag($wr, 'f', $wk, $finding, "--resolution=$res");
        is($rc, 0, "$name: recorded, never refused") or diag "$o$e";
        like($e, qr/warning: \Q$finding\E's Author Response line is incomplete .*the flag is recorded/,
             "$name: warns, naming the finding");
        is(scalar(() = $e =~ /warning:/g), 1, "$name: one warning line");
    };

    $warns->('robustness-1', 'applied', 'applied with no line');
    my ($res) = CWF::TaskState::resolutions_read($wd, family => 'changeset', letter => 'f', key => $wk);
    is($res->{flags}[0]{resolution}, 'applied', '...and the flag is in the record');

    my $r = $line->('robustness-1', 'applied', 'minor; one guard (Simple)');
    $no_warn->('robustness-1', 'applied', 'minor; (re-flag after the line is written)');
    ($res) = CWF::TaskState::resolutions_read($wd, family => 'changeset', letter => 'f', key => $wk);
    is(scalar @{ $res->{flags} }, 1, '...the flag is replaced, not added');
    $r->();
    $r = $line->('robustness-1', 'applied', 'important (reviewer: minor) because it loses data (Correct)');
    $no_warn->('robustness-1', 'applied', 'important with the reviewer\'s weight');
    $r->();
    $r = $line->('robustness-1', 'applied', 'fixed (Correct)');
    $warns->('robustness-1', 'applied', 'no weight word');
    $r->();
    $r = $line->('robustness-1', 'applied', 'minority view (Simple)');
    $warns->('robustness-1', 'applied', 'a word that only starts with minor');
    $r->();
    $r = $line->('robustness-1', 'declined', 'minor; not worth it (Simple)');
    $warns->('robustness-1', 'applied', 'applied over a line naming another verb');
    $r->();
    $r = $line->('robustness-1', 'declined', 'not worth it (Simple)');
    $warns->('robustness-1', 'declined', 'declined with no weight');
    $r->();
    $r = $line->('robustness-1', 'declined', 'minor; not worth it');
    my ($rc, $o, $e) = flag($wr, 'f', $wk, 'robustness-1', '--resolution=declined');
    isnt($rc, 0, 'declined naming no objective: still refused');
    unlike($e, qr/warning:/, '...with no warning');
    $r->();

    ($rc, $o, $e) = flag($wr, 'f', $wk, 'robustness-1', '--resolution=backlog', "--backlog-uid=$UID");
    is($rc, 0, 'backlog: recorded') or diag "$o$e";
    unlike($e, qr/warning:/, 'backlog: no warning');

    $r = $line->('security-1', 'applied', 'minor; the reviewer over-weighs it (Correct)');
    $no_warn->('security-1', 'applied', 'a security finding judged minor');
    $r->();
    $no_warn->('privacy-1', 'applied', 'privacy with no weight');

    $no_warn->('robustness-2', 'raised', 'raised');
    ($rc, $o, $e) = flag($wr, 'f', $wk, 'robustness-2', '--resolution=applied');
    isnt($rc, 0, 'a raised finding re-flagged applied: refused');
    unlike($e, qr/warning:/, '...with no warning');
    done_testing;
};

done_testing;
