#!/usr/bin/env perl
#
# limit-decision-agreement.t — Task 305: the review-round stopping rule.
#
# Task 324 removed the limit decision's readers (closure is a seal now); what
# remains is the flag helper's refusals and the owner-question wording.
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(remove_tree make_path);
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(write_file write_file_bytes must_read_bytes must_read_text run_cmd
                         commit_all);
use CWF::TaskState ();
use CWF::Common ();
use CWF::ReportPreserve ();
use CWF::SecurityReview ();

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
    my $plan = must_read_text("$dir/a-task-plan.md");
    $plan =~ s/^(- \*\*Template Version\*\*: 2\.2\n)/$1 . CWFTest::Fixtures::baseline_line($root)/me;
    write_file("$dir/a-task-plan.md", $plan);
    commit_all($root, 'baseline');
    my ($parent) = CWF::Common::scratch_parent($root);
    push @CLEANUP_SCRATCH, $parent;
    make_path("$parent/task-1", { mode => 0700 });
    return ($root, $dir, "$parent/task-1", $parent);
}

# A report with a numbered ## Findings list of $n and the count keys; grades =>
# each finding's last line.
sub report {
    my ($n, $sec, %o) = @_;
    my $list = join '', map { "$_. **finding $_**\nWhy.\n\n"
                              . ($o{grades} ? "$o{grades}[$_ - 1]\n\n" : '') } 1 .. $n;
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
    my ($key) = $out =~ m{^round: recorded \S+/([^/]+)/round$}m or die "no round key: $out";
    return $key;
}

sub flag {
    my ($root, $letter, $key, $finding, @rest) = @_;
    my ($lens) = $finding =~ /\A(.+)-\d+\z/;
    return in_repo($root, "$HELPERS/cwf-record-finding-resolution", '--task-num=1',
                   "--phase=$letter", "--run-key=$key", "--lens=$lens", "--finding=$finding", @rest);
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

# A resolutions record of @flags (lens, n, res, uid) and @sec ([lens, n]).
sub flags_record {
    my ($letter, $key, $flags, $sec) = @_;
    my ($o, $why) = CWF::TaskState::compose_resolutions(task => '1', letter => $letter, key => $key,
        flags => [map { [$_->[0], CWF::TaskState::finding_key("$_->[0]-$_->[1]"), $_->[2], $_->[3]] }
                  @$flags],
        security => [map { [$_->[0], CWF::TaskState::finding_key("$_->[0]-$_->[1]")] } @{ $sec // [] }]);
    die "compose_resolutions: $why" unless defined $o;
    return $o;
}

# The resolutions record of the latest round replaced.
sub put_flags {
    my ($dir, $letter, $key, $flags, $sec) = @_;
    my $path = "$dir/changeset-reviews/$STEP{$letter}[0]/$key/resolutions";
    write_file_bytes($path, flags_record($letter, $key, $flags, $sec));
    stage($path);
}

my %REPORTS = (robustness => report(2, 2), security => report(1, undef));

my ($root, $dir, $scratch, $parent) = repo();
# The seal readers find the repository from the cwd (Task 324).
chdir $root or die "chdir $root: $!";
END { chdir "/" }    # before File::Temp removes the cwd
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
    is_deeply($rec->{lens_detail}{robustness}{security}, [2], 'and the reviewer\'s designation');
    is($rec->{lens_detail}{robustness}{count}, 2, 'and the count');
    is(CWF::TaskState::at_limit($dir, 'changeset', 'f', $wf), 0, 'one round is not at the limit');
    is((CWF::TaskState::limit_decision($dir, 'changeset', 'f', $wf))[0], 'not-at-limit',
       'the decision says not-at-limit');
    my ($rc, $o, $e) = flag($root, 'f', $key, 'robustness-1', '--resolution=dropped');
    isnt($rc, 0, 'dropped is no longer written');
    like($e, qr/use --resolution=declined/, '...naming its replacement');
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
    # A lens whose count cannot be read: declined and backlog are refused, since
    # neither says which finding it settles (backlog: Task 340).
    my ($rec) = CWF::TaskState::round_record_read($dir, family => 'changeset', letter => 'f', key => $key);
    my $back = rewrite_round($dir, 'f', $key,
        detail => { robustness => { %{ $rec->{lens_detail}{robustness} }, count => undef } });
    put_flags($dir, 'f', $key, []);
    ($rc, $o, $e) = flag($root, 'f', $key, 'robustness-1', '--resolution=declined');
    isnt($rc, 0, 'declined on a lens with no readable count: refused');
    like($e, qr/no readable finding count/, '...naming the cause');
    ($rc, $o, $e) = flag($root, 'f', $key, 'robustness-1', '--resolution=backlog', "--backlog-uid=$UID");
    isnt($rc, 0, 'backlog on that lens: refused');
    like($e, qr/no readable finding count; backlog is refused/, '...naming the cause');
    for my $how (qw(applied raised)) {
        ($rc, $o, $e) = flag($root, 'f', $key, 'robustness-1', "--resolution=$how");
        is($rc, 0, "$how on that lens: recorded") or diag "$o$e";
        put_flags($dir, 'f', $key, []);
    }
    $back->();
    put_flags($dir, 'f', $key, []);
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

subtest 'an uncountable phase is not said to be at the limit' => sub {
    my $l = CWF::TaskState::owner_question([], undef, sub { () },
        ['owner', { condition => 'uncountable', detail => 'x' }]);
    like($l->[1], qr/\Aput this to the owner: the round records/, 'control names the repair');
    $l = CWF::TaskState::owner_question([], undef, sub { () },
        ['owner', { condition => 'limit-config', detail => 'x' }]);
    like($l->[1], qr/\Afix the max_review_rounds setting/, 'an invalid setting is the agent\'s fix');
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

# ---- Task 338: a round of minor fixes closes its phase below the limit ---------

# The decision for one round made here: %$reports maps a lens to its body, or to
# a state with no findings. The records go in as seals, so no round is run.
#   author => {lens => [lines]}, mangle => sub($octets) for robustness's kept
#   report (undef: no file), rounds => n, count => 'unreadable', unsealed => 1:
#   the round's seal does not pass
my $made = 0;
sub decide {
    my ($dir, $letter, $reports, $flags, %o) = @_;
    my $family = CWF::TaskState::round_family($letter, $dir);
    my $phase  = CWF::TaskState::round_phase($family, $letter);
    my $key = ('a' x 12) . '-' . (1797000000 + ++$made);
    my $run = "$dir/" . CWF::Common::preserved_rel(family => $family, phase => $phase, key => $key);
    my %rec = (limit => 3, lens_order => [sort keys %$reports]);
    for my $lens (@{ $rec{lens_order} }) {
        my $body = $reports->{$lens};
        if ($body !~ /\n/) { $rec{lenses}{$lens} = $body; next }
        my $kept = CWF::ReportPreserve::compose_header({ family => $family, phase => $phase, task_num => '1',
            rev => 'a' x 40, key => $key, over_cap => 'no', version => '2.2' }, $lens, 'findings') . "\n$body";
        my $d = CWF::SecurityReview::verdict_detail($body);
        $rec{lenses}{$lens} = 'findings';
        $rec{lens_detail}{$lens} = { count => ($o{count} ? undef : $d->{count}), security => $d->{security},
                                     body => CWF::ReportPreserve::body_bound($kept) };
        my $lines = join '', map { "- $_\n" } @{ $o{author}{$lens} // [] };
        $kept =~ s/(# Author Response\n)/$1$lines/;
        $kept = $o{mangle}->($kept) if $o{mangle} && $lens eq 'robustness';
        write_file_bytes("$run/$lens.md", $kept) if defined $kept;
    }
    write_file_bytes("$run/resolutions", flags_record($letter, $key, $flags, $o{security})) if $flags;
    my ($file) = glob("$dir/$letter-*.md");
    my $seal = { kind => 'review', phase => $letter, key => $key, record => \%rec, pass => $o{unsealed} ? 0 : 1,
                 $o{unsealed} ? (problem => 'lens security is missing') : () };
    return CWF::TaskState::limit_decision($dir, $family, $letter, $file, records_only => 1,
                                          seals => [($seal) x ($o{rounds} // 1)]);
}
# A report whose findings end in these grade lines ('' for none).
sub graded {
    my ($sec, @grades) = @_;
    return report(scalar @grades, $sec, grades => \@grades);
}
my ($MINOR, $BIG) = ('Grade: Correct, minor', 'Grade: Correct, important');
my $applied = [['robustness', 1, 'applied']];

subtest 'a round of minor fixes closes its phase (TC-3)' => sub {
    my (undef, $d) = repo();
    my $one = { robustness => graded(undef, $MINOR), security => 'no findings' };
    for my $l (qw(b c d f)) {
        my ($ans, $x) = decide($d, $l, $one, $applied);
        is($ans, 'agent-close', "$l-: a first round closes it") or diag explain $x;
    }
    for my $r (['no grade at all',      { robustness => graded(undef, '') }, $applied],
               ['a weight of minor',    $one, $applied, author => { robustness => ["robustness-1: applied $DASH minor; ok"] }],
               ['a reason with no weight', $one, $applied, author => { robustness => ["robustness-1: applied $DASH fixed"] }],
               ['two author lines',     $one, $applied,
                author => { robustness => [("robustness-1: applied $DASH important; x") x 2] }],
               ['a stray grade in a privacy report', { privacy => graded(undef, $BIG) }, [['privacy', 1, 'applied']]],
               ['an important one declined', { robustness => graded(undef, $MINOR, $BIG) },
                [@$applied, ['robustness', 2, 'declined']]],
               ['an important one in the backlog', { robustness => graded(undef, $MINOR, $BIG) },
                [@$applied, ['robustness', 2, 'backlog', $UID]]]) {
        my ($name, @args) = @$r;
        my ($ans, $x) = decide($d, 'f', @args);
        is($ans, 'agent-close', $name) or diag explain $x;
    }
    my ($ans, $x) = decide($d, 'f', { robustness => graded(undef, $BIG) }, $applied, rounds => 3);
    is($ans, 'agent-close', 'at the limit an important fix still closes it (TC-6)');
    done_testing;
};

subtest 'every other round leaves it open, and says why (TC-4)' => sub {
    my (undef, $d) = repo();
    my $ok = graded(undef, $MINOR);
    my @rows = (
        ['an important grade',  { robustness => graded(undef, $BIG) }, $applied, {}, qr/\Arobustness-1 is important\z/],
        ['the second finding',  { robustness => graded(undef, $MINOR, $BIG) },
         [@$applied, ['robustness', 2, 'applied']], {}, qr/\Arobustness-2 is important\z/],
        ['an unreadable grade', { robustness => graded(undef, 'Grade: Correct, moderate') }, $applied, {},
         qr/\Arobustness-1 has a grade that cannot be read\z/],
        ["the author's weight", { robustness => $ok }, $applied,
         { author => { robustness => ["robustness-1: applied $DASH Important; it loses data"] } },
         qr/\Arobustness-1 is important\b.*author/],
        ["the author's weight on privacy", { privacy => $ok }, [['privacy', 1, 'applied']],
         { author => { privacy => ["privacy-1: applied $DASH important; a name"] } }, qr/\Aprivacy-1 is important/],
        ['a body changed since', { robustness => graded(undef, $BIG) }, $applied,
         { mangle => sub { $_[0] =~ s/Correct, important/Correct, minor/r } }, qr/robustness-1.*report cannot be read/],
        ['no report',           { robustness => $ok }, $applied, { mangle => sub { undef } },
         qr/robustness-1.*report cannot be read/],
        ['not UTF-8',           { robustness => $ok =~ s/Why/W\xffy/r }, $applied, {},
         qr/robustness-1.*report cannot be read/],
        ['a security finding by lens', { security => $ok }, [['security', 1, 'applied']], {}, qr/security-1.*security finding/],
        ['... by the reviewer', { robustness => graded(1, $MINOR) }, $applied, {}, qr/robustness-1.*security finding/],
        ['... by the author',   { robustness => $ok }, $applied, { security => [['robustness', 1]] },
         qr/robustness-1.*security finding/],
        ['a raised finding',    { robustness => graded(undef, $MINOR, $MINOR) },
         [@$applied, ['robustness', 2, 'raised']], {}, qr/robustness-2/],
        ['a round that does not pass', { robustness => $ok }, $applied, { unsealed => 1 },
         qr/\Athe round does not pass: lens security is missing\z/],
        ['a lens with no verdict', { robustness => $ok, security => 'error' }, $applied, {}, qr/security error/],
        ['a count that cannot be read', { robustness => $ok }, $applied, { count => 'unreadable' }, qr/lens robustness/],
    );
    for my $r (@rows) {
        my ($name, $reports, $flags, $o, $why) = @$r;
        my ($ans, $x) = decide($d, 'f', $reports, $flags, %$o);
        is($ans, 'not-at-limit', $name);
        like($x->{why} // '(none)', $why, "$name: the reason");
        unlike($x->{why} // '', qr/\n/, "$name: on one line");
    }
    my $two = { robustness => graded(undef, $MINOR, $MINOR) };
    is_deeply([decide($d, 'f', $two, $applied)], ['not-at-limit', { labels => ['robustness-2'] }],
              'a missing flag is named, so control can ask for it');
    is_deeply([decide($d, 'f', $two, undef)], ['not-at-limit', { labels => ['robustness-1', 'robustness-2'] }],
              'no flags at all: both are named');
    done_testing;
};

# A count that cannot be read costs another round when a fix gives it something to
# review; with nothing applied the window would be empty.
subtest 'a declined flag beside an unreadable count (Task 338)' => sub {
    my %rec = (lenses => { robustness => 'findings', improvements => 'findings' },
               lens_detail => { robustness => { count => undef, security => [] },
                                improvements => { count => 1, security => [] } });
    my $f = sub { { lens => $_[0], finding => CWF::TaskState::finding_key("$_[0]-1"), resolution => $_[1] } };
    my $route = sub { CWF::TaskState::_per_finding_route(\%rec, { security => {} }, [@_], {}) };
    is($route->($f->('improvements', 'declined'), $f->('robustness', 'applied')), 'fix', 'another round');
    is($route->($f->('improvements', 'declined'), $f->('robustness', 'raised')), 'owner', 'a raised one: the owner');
    is($route->($f->('improvements', 'declined'), $f->('robustness', 'backlog')), 'owner', 'nothing applied: the owner');
    done_testing;
};

subtest 'no reason where today\'s rule decides alone (TC-5, TC-7)' => sub {
    my (undef, $d) = repo();
    my $two = { robustness => graded(undef, $BIG, $BIG) };
    for my $r (['g-',            'g', { security => 'no findings', 'best-practice' => graded(undef, $MINOR) },
                [['best-practice', 1, 'applied']]],
               ['a clean round', 'f', { robustness => 'no findings' }, undef],
               ['all backlog',   'f', $two, [['robustness', 1, 'backlog', $UID], ['robustness', 2, 'backlog', $UID]]],
               ['all declined',  'f', $two, [['robustness', 1, 'declined'], ['robustness', 2, 'declined']]],
               ['one of two in the backlog, the other with no flag', 'f', $two, [['robustness', 1, 'backlog', $UID]]]) {
        my ($name, @args) = @$r;
        is_deeply([decide($d, @args)], ['not-at-limit'], $name);
    }
    done_testing;
};

# A real round, its close, and what the next phase's reviewers are told.
subtest 'the next reviewers hear of an early close (TC-8, TC-10)' => sub {
    my ($r, $d, $s, $p) = repo();
    chdir $r or die;
    my @set = map { lc } @{ CWF::TaskState::expected_lenses('f', 1) };
    my $clean = "# R\n\nNothing.\n\n```cwf-review\nstate: no findings\nsummary: s\n```\n";
    write_file("$r/tools/x.sh", "#!/bin/sh\necho 1\n");
    commit_all($r, 'code');
    my $key = round($r, $d, $s, $p, 'f', { (map { $_ => $clean } @set, 'privacy'), robustness => graded(undef, $MINOR) });
    my $control = sub { (in_repo($r, "$HELPERS/workflow-manager.d/control", '--current-phase=f-implementation-exec',
                                 '--task-num=1'))[1] };
    like($control->(), qr/record a flag for each finding/, 'control asks for the flag first');
    my ($rc, $o, $e) = flag($r, 'f', $key, 'robustness-1', '--resolution=applied');
    is($rc, 0, 'flagged') or diag "$o$e";
    like($control->(), qr/\Acontinue\nagent close: .*commit the phase.*then apply the fixes/, 'then says to commit, then fix');
    my $task = { full_path => $d, num => '1' };
    is_deeply([CWF::Seal::closure($task, 'f')], [], 'the closing gate accepts it (TC-3)');
    write_file("$r/tools/x.sh", "#!/bin/sh\necho early\n");
    my ($cause, $route) = CWF::Seal::closure($task, 'f');
    like($cause // '', qr/work changed since the last review/, 'a fix made too early is refused (TC-9)');
    like($route // '', qr/cwf-seal work.*run a review round/, '...and sent to another round');
    write_file("$r/tools/x.sh", "#!/bin/sh\necho 1\n");
    my $file = "$d/f-implementation-exec.md";
    write_file($file, must_read_text($file) =~ s/\*\*Status\*\*: In Progress/**Status**: Finished/r);
    commit_all($r, 'Task 1: Complete implementation exec phase');
    my (undef, $walk) = in_repo($r, "$HELPERS/workflow-manager", 'status', '1', '--workflow');
    like($walk, qr/AGENT-CLOSED \(round \Q$key\E; fixed unreviewed 1/, 'the status walk shows the close');
    write_file("$r/tools/x.sh", "#!/bin/sh\necho 2\n");
    commit_all($r, 'the fix');
    my $notes = sub {
        my ($prc, $po, $pe) = in_repo($r, "$HELPERS/security-review-changeset", '--phase-stem=testing-exec', '--task-num=1');
        die "producer exited $prc: $pe" if $prc;
        my ($path) = $po =~ /wrote \d+ lines to (\S+)/ or die $po;
        my $text = must_read_text($path);
        like($text, qr/no round has checked their fixes/, 'the legend says what the note asks for');
        return [$text =~ /^# (note agent-closed .*)$/mg];
    };
    my $run = "implementation-guide/1-feature-rounds/changeset-reviews/implementation-exec/$key";
    is_deeply($notes->(), ["note agent-closed f $run none"], 'the note names the phase and the round');
    my $kept = must_read_bytes("$r/$run/robustness.md");
    write_file_bytes("$r/$run/robustness.md", $kept =~ s/Why/Who/r);
    is_deeply($notes->(), ['note agent-closed undetermined f'], 'a report changed since: undetermined');
    write_file_bytes("$r/$run/robustness.md", $kept);
    unlink "$r/$run/resolutions" or die;
    is_deeply($notes->(), ['note agent-closed undetermined f'], 'the flags lost since: undetermined');
    chdir $root or die;
    done_testing;
};

done_testing;
