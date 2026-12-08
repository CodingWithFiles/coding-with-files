#!/usr/bin/env perl
#
# checkpoint-anchor.t - The review-anchor write side.
#
# Two layers, deliberately:
#   - CWF::TaskState::anchor_get/anchor_set/review_complete as units, against
#     temp files. The completeness rule is a pure decision over text, so it is
#     table-testable and every branch is reachable without a repo.
#   - cwf-checkpoint-commit end-to-end in a synthetic repo, for the parts that
#     are genuinely about git and about which file is next.
#
# The failure direction is the subject under test. Every branch here can fail
# two ways and they are NOT symmetric: refusing to advance the anchor costs
# tokens, advancing it wrongly means content reaches no reviewer. So each
# assertion is "it behaves AND the degraded path widens".
#
use strict;
use warnings;
use utf8;

use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use FindBin;
use Cwd qw(cwd);
use File::Spec;
use POSIX ();
use JSON::PP ();
use lib "$FindBin::Bin/../.cwf/lib";
use CWF::IO ();
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(sealed_disposition);
use CWF::Common ();

use CWF::TaskState qw(anchor_get anchor_set baseline_get review_complete reviewers_launched_set
                      review_round_state
                      ROUND_COMPLETE ROUND_EVIDENCE_FREE ROUND_PARTIAL
                      ROUND_NONE ROUND_UNDECIDABLE);
use CWF::Common qw(changeset_reviewers);
CWFTest::Fixtures::tap_utf8();

my $HELPER = "$FindBin::Bin/../.cwf/scripts/command-helpers/cwf-checkpoint-commit";

my $SHA_A = 'a' x 40;
my $SHA_B = 'b' x 40;

# ---------------------------------------------------------------------------
# Fixtures
# ---------------------------------------------------------------------------

sub write_file {
    my ($path, $text) = @_;
    CWFTest::Fixtures::write_file($path, $text);
    return $path;
}

sub slurp {
    my ($path) = @_;
    return CWFTest::Fixtures::must_read_text($path);
}

# A wf file with a Task Reference block and whatever review record the caller
# supplies.
#
# `status` defaults to Finished for the ~10 unit-layer callers below, which only
# care about the Task Reference block. `make_repo` overrides it with `Backlog`,
# because every .cwf/templates/pool/*.md.template ships Backlog and the anchor
# guard reads the successor's own status: a fixture that hardcodes a terminal
# status makes every successor refuse.
#
# `status => undef` writes NO `## Status` section at all — the unreadable-status
# case, which `status_get` reports as the string "Unknown".
sub wf_file {
    my ($dir, $name, %opt) = @_;
    my $status = exists $opt{status} ? $opt{status} : 'Finished';
    my $text = "# Thing - Phase\n\n## Task Reference\n"
             . "- **Task ID**: internal-1\n"
             . ($opt{anchor} ? "- **Review Anchor**: $opt{anchor}\n" : '')
             . ($opt{anchor_raw} // '')
             . (defined $opt{roster} ? "- **Reviewers launched**: $opt{roster}\n" : '')
             . "- **Template Version**: 2.1\n\n"
             . ($opt{body} // '')
             . (defined $status ? "\n## Status\n**Status**: $status\n" : "\n");
    return write_file("$dir/$name", $text);
}

# The five-lens plan-shape block. %state maps lens => token; a lens omitted
# from %state gets no section at all, which is the "died before writing"
# case the fixed denominator exists to catch.
sub plan_block {
    my ($type, %opt) = @_;
    my $state  = $opt{state}  || {};
    my $report = $opt{report} || {};
    my $out = "## Plan Review — $type\n\nRun key: `deadbeefcafe`\n\n";
    for my $lens (@CWF::TaskState::REVIEW_LENSES) {
        next unless exists $state->{$lens};
        $out .= "### $lens Review\n\n**State**: $state->{$lens}\n\n";
        $out .= "Report: `$report->{$lens}`\n\n" if $report->{$lens};
    }
    return $out;
}

# The exec-shape record: top-level `## <Lens> Review` sections.
sub exec_block {
    my (%opt) = @_;
    my $state = $opt{state} || {};
    my $out = '';
    for my $lens (@CWF::TaskState::REVIEW_LENSES) {
        next unless exists $state->{$lens};
        $out .= "## $lens Review\n\n**State**: $state->{$lens}\n\n";
        $out .= "Report: `$opt{report}{$lens}`\n\n" if $opt{report} && $opt{report}{$lens};
    }
    return $out;
}

my %ALL_CLEAN = map { $_ => 'no findings' }
    ('Security', 'Best-Practice', 'Improvements', 'Robustness', 'Misalignment');

# ---------------------------------------------------------------------------
# TC4 — single-key replacement
# ---------------------------------------------------------------------------
subtest 'TC4: the anchor is a single key, replaced in place' => sub {
    plan tests => 6;
    my $d = tempdir(CLEANUP => 1);

    my $f = wf_file($d, 'c-design-plan.md');
    is(anchor_get($f), undef, 'absent to begin with');

    is(anchor_set($f, $SHA_A), 1, 'first write reports a change');
    is(anchor_get($f), $SHA_A, 'and reads back');

    anchor_set($f, $SHA_B);
    is(anchor_get($f), $SHA_B, 'a second write replaces');

    # Asserted by COUNT, not by reading the first match: two lines would let a
    # first-wins reader and a last-wins reader pick different anchors, and only
    # one of those narrows further.
    my @hits = (slurp($f) =~ /^- \*\*Review Anchor\*\*:/mg);
    is(scalar @hits, 1, 'exactly one **Review Anchor** line survives');

    is(anchor_set($f, $SHA_B), 0, 'rewriting the same value is a no-op');
};

subtest 'TC4b: a MALFORMED existing anchor is replaced, not duplicated' => sub {
    plan tests => 2;
    my $d = tempdir(CLEANUP => 1);
    # A malformed value does not match the strict key regex, so the naive
    # implementation appends and leaves two lines.
    my $f = wf_file($d, 'c-design-plan.md', anchor_raw => "- **Review Anchor**: not-a-sha\n");

    anchor_set($f, $SHA_A);
    my @hits = (slurp($f) =~ /^- \*\*Review Anchor\*\*:/mg);
    is(scalar @hits, 1, 'still exactly one line');
    is(anchor_get($f), $SHA_A, 'and it carries the new value');
};

subtest 'TC4c: an invalid sha is refused rather than recorded' => sub {
    plan tests => 2;
    my $d = tempdir(CLEANUP => 1);
    my $f = wf_file($d, 'c-design-plan.md');
    ok(!eval { anchor_set($f, 'nope'); 1 }, 'dies on a non-sha');
    is(anchor_get($f), undef, 'and records nothing');
};

# ---------------------------------------------------------------------------
# TC5–TC10 — completeness, per record shape
# ---------------------------------------------------------------------------
subtest 'TC5/TC6: both record shapes are read, and all-terminal is complete' => sub {
    plan tests => 4;
    my $d = tempdir(CLEANUP => 1);

    my $plan = wf_file($d, 'c-design-plan.md',
                       body => plan_block('design', state => {%ALL_CLEAN}));
    ok(review_complete($plan, $d, 'c'), 'plan shape: five clean lenses is complete');

    my $exec = wf_file($d, 'f-implementation-exec.md',
                       body => exec_block(state => {%ALL_CLEAN}));
    ok(review_complete($exec, $d, 'f'), 'exec shape: five clean lenses is complete');

    # TC-A3: `g`'s expected set is two lenses, but Robustness is RECORDED here
    # and non-terminal. The union keeps it in the denominator — an out-of-set
    # lens is not required, but a broken one is still evidence of an incomplete
    # review. An expected-set-only implementation would pass this.
    my $one_error = wf_file($d, 'g-testing-exec.md',
        body => exec_block(state => {%ALL_CLEAN, Robustness => 'error'}));
    ok(!review_complete($one_error, $d, 'g'),
       'one errored lens is NOT complete, even outside the phase\'s own set');

    my $no_review = wf_file($d, 'e-testing-plan.md');
    ok(!review_complete($no_review, $d, 'e'),
       'a phase with no review concept is never complete — intent, not a defect');
};

subtest 'TC7: `deferred` is not terminal' => sub {
    plan tests => 3;
    # A parseable task directory: the disposition record's identity comes from it.
    my $d = tempdir(CLEANUP => 1) . '/1-bugfix-fixture';
    make_path($d);

    # The five lenses are all clean — the docs WERE reviewed. What was not
    # reviewed is the code, and that is what the deferred section says.
    my $f = wf_file($d, 'f-implementation-exec.md',
        body => exec_block(state => {%ALL_CLEAN}));
    sealed_disposition($f, 'deferred',
                       reason => 'cap exceeded: 1731 production lines > 1000');

    ok(!review_complete($f, $d, 'f'),
       'a deferred code review makes the phase incomplete despite five clean lenses');

    # Without this the anchor advances past unreviewed code and it drops out of
    # every later window — the one forbidden direction.
    my $without = wf_file($d, 'f2.md', body => exec_block(state => {%ALL_CLEAN}));
    ok(review_complete($without, $d, 'f'), 'and the same file without the section IS complete');

    # TC-A5: no denominator may outvote "the code was not reviewed" — including
    # `g`'s narrower one, with a valid roster on the file.
    my $g = wf_file($d, 'g-testing-exec.md', roster => 'security,best-practice',
        body => exec_block(state => {Security => 'no findings',
                                     'Best-Practice' => 'no findings'}));
    sealed_disposition($g, 'deferred',
                       reason => 'cap exceeded: 1731 production lines > 1000');
    ok(!review_complete($g, $d, 'g'), 'deferred outranks the narrowed set and the roster too');
};

# `g` is the ONLY overridden letter, so every five-lens assertion here is pinned
# to a non-overridden one. Under 'g' the four-lens record below satisfies the
# two-lens set and this assertion would INVERT into a pass — a green test no
# longer guarding what it names. The fixture filenames are not a shortcut to the
# letter, so the letter is chosen deliberately at every call.
subtest 'TC8: the denominator is the phase\'s declared lens set, not the sections present' => sub {
    plan tests => 5;
    my $d = tempdir(CLEANUP => 1);

    my %four = %ALL_CLEAN;
    delete $four{Misalignment};
    my $f = wf_file($d, 'f-implementation-exec.md', body => exec_block(state => \%four));
    ok(!review_complete($f, $d, 'f'),
       'a lens with no section counts as a MISSING STATE, not as an absent lens');

    my $none = wf_file($d, 'f2.md', body => "## Notes\n\nnothing here\n");
    ok(!review_complete($none, $d, 'f'), 'and no review record at all is not complete');

    # TC-B1 — the defect this task fixes. `cwf-testing-exec` runs a deliberate
    # two-reviewer MAP, so under the old fixed five-lens denominator EVERY `g-`
    # file was structurally incomplete and the anchor never once advanced past
    # a testing phase.
    my $two = wf_file($d, 'g-testing-exec.md',
        body => exec_block(state => {Security => 'no findings',
                                     'Best-Practice' => 'no findings'}));
    ok(review_complete($two, $d, 'g'), 'g: its own two-lens MAP, recorded clean, IS complete');

    # TC-A1 — the override is a set, not "any recorded subset passes".
    my $one = wf_file($d, 'g2.md',
        body => exec_block(state => {Security => 'no findings'}));
    ok(!review_complete($one, $d, 'g'), 'g: one of its two lenses is not enough');

    # TC-A2 — `g`'s set must not leak to its neighbours.
    my $leak = wf_file($d, 'f3.md',
        body => exec_block(state => {Security => 'no findings',
                                     'Best-Practice' => 'no findings'}));
    ok(!review_complete($leak, $d, 'f'), 'f still needs five — the override is per-phase');
};

subtest 'TC-A4: an out-of-set lens keeps its shape-specific corroboration' => sub {
    plan tests => 2;
    my $d = tempdir(CLEANUP => 1);
    write_file("$d/kept.out", "a report\n");

    # A second pass that re-checked only %REVIEW_TERMINAL would let this
    # through: the state token IS terminal. Running the SAME per-lens body over
    # the union is what keeps the dangling-pointer rule applied to a lens
    # outside the phase's own set.
    my $dangling = wf_file($d, 'g-testing-exec.md',
        body => exec_block(state => {Security => 'no findings',
                                     'Best-Practice' => 'no findings',
                                     Robustness => 'no findings'},
                           report => { Robustness => "$d/gone.out" }));
    ok(!review_complete($dangling, $d, 'g'),
       'a dangling pointer on an OUT-OF-SET lens still makes the phase incomplete');

    my $present = wf_file($d, 'g2.md',
        body => exec_block(state => {Security => 'no findings',
                                     'Best-Practice' => 'no findings',
                                     Robustness => 'no findings'},
                           report => { Robustness => "$d/kept.out" }));
    ok(review_complete($present, $d, 'g'), 'and a resolving one does not');
};

subtest 'TC-A6: no phase may map to an empty lens set' => sub {
    plan tests => 2;
    my $d = tempdir(CLEANUP => 1);

    # `[]` is truthy in Perl. Without the `return 0 unless @$expected` guard a
    # future empty entry would iterate no expected lenses, iterate no recorded
    # ones, and return TRUE for a file with NO review record at all — the worst
    # reachable value. A prohibition in a comment does not stop that, so the
    # guard is asserted against a locally injected empty entry.
    my $none = wf_file($d, 'h-rollout.md', body => exec_block(state => {Security => 'no findings'}));
    {
        no warnings 'once';
        local $CWF::TaskState::PHASE_LENS_OVERRIDE{h} = [];
        ok(!review_complete($none, $d, 'h'), 'an empty expected set never reads complete');
    }

    ok(!review_complete($none, $d, 'h'),
       'and with the entry gone `h` is back on the five-lens default');
};

subtest 'TC-A7: a phase with no review concept has no back door' => sub {
    plan tests => 3;
    my $d = tempdir(CLEANUP => 1);

    my $bare = wf_file($d, 'a-task-plan.md');
    ok(!review_complete($bare, $d, 'a'), 'a: no review record at all is incomplete');

    # A roster line is evidence of what ran, never a replacement denominator.
    # If it were, recording `security` on an `a-` file with one clean section
    # would make an unreviewed planning phase read complete.
    my $rostered = wf_file($d, 'a2.md', roster => 'security',
        body => exec_block(state => {Security => 'no findings'}));
    ok(!review_complete($rostered, $d, 'a'),
       'a: a roster naming one lens does not shrink the five-lens set');

    my $five = wf_file($d, 'a3.md', body => exec_block(state => {%ALL_CLEAN}));
    ok(review_complete($five, $d, 'a'),
       'and `a` is never complete only because it never records five — not by rule');
};

subtest 'TC31: an out-of-set state is non-terminal' => sub {
    plan tests => 4;
    my $d = tempdir(CLEANUP => 1);
    # Permissive parsing NARROWS, so each of these must fail closed. `approved`
    # is the plausible synonym; the qualified form is what the SKILLs actually
    # write for a degraded run; capture-absent is the capture failure itself.
    for my $bad ('approved', 'no findings (see below)', 'capture-absent',
                 'error: capture unavailable (no run marker)') {
        my $f = wf_file($d, 'f-implementation-exec.md',
            body => exec_block(state => {%ALL_CLEAN, Security => $bad}));
        ok(!review_complete($f, $d, 'f'), "state '$bad' reads as unreviewed");
    }
};

subtest 'TC-B3: the D6 record shape — bare token, reason on its own line' => sub {
    plan tests => 1;
    my $d = tempdir(CLEANUP => 1);

    # What `plan-review.md` now instructs when the conditional 5th agent is
    # skipped. The pair with TC-B4: this shape is terminal, and the shape with
    # the reason appended to the **State** line is not.
    my %clean = %ALL_CLEAN;
    delete $clean{'Best-Practice'};
    my $f = wf_file($d, 'c-design-plan.md',
        body => plan_block('design', state => \%clean)
              . "### Best-Practice Review\n\n**State**: no findings\n\n"
              . "no findings: no applicable best practices\n\n");
    ok(review_complete($f, $d, 'c'),
       'a skipped 5th agent recorded in the sanctioned shape completes the phase');
};

subtest 'TC-B4: a qualified token on the **State** line is not terminal' => sub {
    plan tests => 1;
    my $d = tempdir(CLEANUP => 1);

    # %REVIEW_TERMINAL is an EXACT-key table and must stay one. The tempting
    # repair when a skill writes `**State**: no findings: <reason>` is a prefix
    # or split-on-colon match — that would make `no findings: <any reason>`
    # terminal for every lens in every phase, deleting the closed-token-set
    # guarantee the whole anchor mechanism rests on. The fix belongs on the
    # RECORD side: bare token on the State line, reason on its own line.
    my $f = wf_file($d, 'c-design-plan.md',
        body => plan_block('design', state => {%ALL_CLEAN,
            'Best-Practice' => 'no findings: no applicable best practices'}));
    ok(!review_complete($f, $d, 'c'),
       'a reason appended to the State line makes the lens non-terminal');
};

subtest 'TC9/TC10: disk corroboration is PLAN-SHAPE ONLY' => sub {
    plan tests => 3;
    my $d = tempdir(CLEANUP => 1);
    make_path("$d/preserved");
    write_file("$d/preserved/security.md", "a preserved report\n");

    my %found = (%ALL_CLEAN, Security => 'findings');

    # TC9 — plan shape: a `findings` state whose preserved report is absent
    # means the record outran what was kept.
    my $missing = wf_file($d, 'c-design-plan.md',
        body => plan_block('design', state => \%found,
                           report => { Security => 'preserved/nope.md' }));
    ok(!review_complete($missing, $d, 'c'), 'plan shape: findings with no report on disk is incomplete');

    my $present = wf_file($d, 'c2.md',
        body => plan_block('design', state => \%found,
                           report => { Security => 'preserved/security.md' }));
    ok(review_complete($present, $d, 'c'), 'plan shape: findings with the report present is complete');

    # TC10 — exec shape, PRE-CUTOVER: no corroboration required.
    #
    # RE-SCOPED by Task 274, not deleted. Its original premise — "exec reports are
    # swept scratch files, never preserved" — stopped being true when the exec
    # skills gained a preservation step. What stays true is that every exec phase
    # recorded BEFORE that step existed is legitimate as it stands: applied
    # retroactively the rule would make every one of them permanently incomplete,
    # the anchor would never advance past them, and each later window would
    # re-ship the whole implementation phase.
    #
    # This file is in a bare tempdir, so `_wf_file_task_num` finds no task number
    # and the record reads pre-cutover. That is the assertion.
    my $exec = wf_file($d, 'f-implementation-exec.md', body => exec_block(state => \%found));
    ok(review_complete($exec, $d, 'f'),
       'exec shape, pre-cutover: findings with no preserved report is still terminal');
};

# ---------------------------------------------------------------------------
# TC9b (Task 274) — the exec shape's VINTAGE rule.
#
# From task 274 the exec skills own preservation, so a post-cutover record with a
# terminal state and no preserved report means the step was not run.
#
# The discriminator is the TASK NUMBER of the directory the file sits in, and
# every case below turns on why: a `Report:` line and a run key are both
# model-written, so a phase that skipped the step records neither and would
# present as pre-cutover — passing the gate in exactly the case it exists to
# catch. The task number is structural.
# ---------------------------------------------------------------------------
subtest 'TC9b: the exec shape is vintage-scoped on the task number' => sub {
    plan tests => 6;
    my $d = tempdir(CLEANUP => 1);

    # A real repo, because the post-cutover rule requires the report to be
    # TRACKED and not merely present.
    my $git = sub { system('git', '-C', $d, @_) == 0 or die "git @_ failed\n" };
    $git->('init', '-q');
    $git->('config', 'user.email', 't@example.invalid');
    $git->('config', 'user.name', 'T');

    my %found = (%ALL_CLEAN, Security => 'findings');

    my $pre  = "$d/implementation-guide/273-bugfix-old";
    my $post = "$d/implementation-guide/274-feature-new";
    make_path("$pre/changeset-reviews/implementation-exec/aaaaaaaaaaaa-1000");
    make_path("$post/changeset-reviews/implementation-exec/bbbbbbbbbbbb-2000");

    my $pre_rel  = 'implementation-guide/273-bugfix-old/changeset-reviews/'
                 . 'implementation-exec/aaaaaaaaaaaa-1000/security.md';
    my $post_rel = 'implementation-guide/274-feature-new/changeset-reviews/'
                 . 'implementation-exec/bbbbbbbbbbbb-2000/security.md';
    write_file("$d/$pre_rel",  "an old report\n");
    write_file("$d/$post_rel", "a preserved report\n");

    # (a) pre-cutover, `findings`, no pointer at all: passes, for ever.
    my $a = wf_file($pre, 'f-implementation-exec.md',
                    body => exec_block(state => \%found));
    ok(review_complete($a, $d, 'f'),
       '(a) pre-cutover with no pointer is terminal');

    # (b) post-cutover, `findings`, no pointer: FAILS. This is the case the whole
    # rule turns on — by its own content this record is indistinguishable from
    # (a), so only the task number can tell them apart.
    my $b = wf_file($post, 'f-implementation-exec.md',
                    body => exec_block(state => \%found));
    ok(!review_complete($b, $d, 'f'),
       '(b) post-cutover with no pointer is NOT terminal');

    # (e) post-cutover, pointer present on disk but UNTRACKED: fails. Asserted
    # before (c) because (c) is what makes it tracked.
    my $e = wf_file($post, 'f2.md',
                    body => exec_block(state => \%found,
                                       report => { Security => $post_rel }));
    ok(!review_complete($e, $d, 'f'),
       '(e) post-cutover pointer present but untracked is NOT terminal');

    # (c) post-cutover, pointer resolving AND tracked: passes.
    $git->('add', '--', $post_rel);
    ok(review_complete($e, $d, 'f'),
       '(c) post-cutover pointer resolving and tracked is terminal');

    # (d) post-cutover, `error` with no pointer: fails. An error report is
    # precisely the one a later reader needs, since the state alone does not say
    # what broke.
    my $dd = wf_file($post, 'f3.md',
                     body => exec_block(state => {%ALL_CLEAN, Security => 'error'}));
    ok(!review_complete($dd, $d, 'f'),
       '(d) post-cutover `error` with no pointer is NOT terminal');

    # A subtask inherits its parent's vintage: it runs the same skills.
    make_path("$post/274.1-bugfix-sub");
    my $sub = wf_file("$post/274.1-bugfix-sub", 'f-implementation-exec.md',
                      body => exec_block(state => \%found));
    ok(!review_complete($sub, $d, 'f'),
       'a subtask of a post-cutover task is post-cutover too');
};

# ---------------------------------------------------------------------------
# TC9c (Task 274) — the pointer must be SCOPED, not merely resolvable.
#
# The `Report:` line is model-written, so a bare "does this path exist" test is
# satisfied by any committed file in the repo. The gate detects an ACCIDENT — a
# preservation that did not run — and a pointer to README.md is exactly the
# accident shape that would otherwise pass.
# ---------------------------------------------------------------------------
subtest 'TC9c: a post-cutover pointer must name a preserved report of THIS task' => sub {
    plan tests => 4;
    my $d = tempdir(CLEANUP => 1);
    my $git = sub { system('git', '-C', $d, @_) == 0 or die "git @_ failed\n" };
    $git->('init', '-q');
    $git->('config', 'user.email', 't@example.invalid');
    $git->('config', 'user.name', 'T');

    my %found = (%ALL_CLEAN, Security => 'findings');
    my $task = "$d/implementation-guide/274-feature-new";
    make_path("$task/changeset-reviews/implementation-exec/bbbbbbbbbbbb-2000");
    my $good = 'implementation-guide/274-feature-new/changeset-reviews/'
             . 'implementation-exec/bbbbbbbbbbbb-2000/security.md';
    write_file("$d/$good", "a preserved report\n");
    write_file("$d/README.md", "not a review report\n");

    # A different task's preserved report, correctly shaped but not this task's.
    make_path("$d/implementation-guide/275-feature-other/changeset-reviews/"
            . "implementation-exec/cccccccccccc-3000");
    my $other = 'implementation-guide/275-feature-other/changeset-reviews/'
              . 'implementation-exec/cccccccccccc-3000/security.md';
    write_file("$d/$other", "another task's report\n");

    $git->('add', '-A');
    $git->('commit', '-q', '-m', 'fixture');

    my $readme = wf_file($task, 'f-implementation-exec.md',
                         body => exec_block(state => \%found,
                                            report => { Security => 'README.md' }));
    ok(!review_complete($readme, $d, 'f'),
       'a tracked file that is not a preserved report does not corroborate');

    my $foreign = wf_file($task, 'f2.md',
                          body => exec_block(state => \%found,
                                             report => { Security => $other }));
    ok(!review_complete($foreign, $d, 'f'),
       "another task's preserved report does not corroborate this one");

    my $bad_key = wf_file($task, 'f3.md',
        body => exec_block(state => \%found, report => { Security =>
            'implementation-guide/274-feature-new/changeset-reviews/'
          . 'implementation-exec/not-a-run-key/security.md' }));
    ok(!review_complete($bad_key, $d, 'f'),
       'a malformed run-key segment does not corroborate');

    my $ok = wf_file($task, 'f4.md',
                     body => exec_block(state => \%found,
                                        report => { Security => $good }));
    ok(review_complete($ok, $d, 'f'),
       'and this task\'s own preserved report does');
};

# ---------------------------------------------------------------------------
# TC9d (Task 274) — the cutover is a DEFAULT, not a universal constant.
#
# REVIEW_PRESERVE_CUTOVER is CwF's own task number, and task numbering is
# per-project: `.cwf/lib/` ships, so a project adopting this version at its own
# task 40 would read every phase as pre-cutover and run with the gate silently
# off. `workflow.closure.preserve-cutover-task` is the lever that fixes that.
# ---------------------------------------------------------------------------
subtest 'TC9d: the cutover is overridable per project' => sub {
    plan tests => 2;
    my $d = tempdir(CLEANUP => 1);
    my %found = (%ALL_CLEAN, Security => 'findings');
    my $task = "$d/implementation-guide/40-feature-downstream";
    make_path($task);
    my $f = wf_file($task, 'f-implementation-exec.md',
                    body => exec_block(state => \%found));

    # Unconfigured: 40 < 274, so the pre-cutover rule applies and it closes.
    ok(review_complete($f, $d, 'f'),
       'a downstream task below CwF\'s own cutover keeps the pre-cutover rule');

    # Configured to that project's own cutover, the gate engages.
    {
        no warnings 'redefine';
        local *CWF::TaskState::load_config = sub {
            return { workflow => { closure => { 'preserve-cutover-task' => 30 } } };
        };
        local $CWF::TaskState::_cutover_cache;
        # The cache is file-scoped and `local` on a lexical is not possible, so
        # reach the value through the accessor's own reset instead.
        CWF::TaskState::_reset_cutover_cache();
        ok(!review_complete($f, $d, 'f'),
           'and with the project\'s own cutover set, the gate engages');
        CWF::TaskState::_reset_cutover_cache();
    }
};

# ---------------------------------------------------------------------------
# Task 318 FR7 — a pointer is bound to the record's own round, post-cutover
# ---------------------------------------------------------------------------
subtest '318 FR7: a pointer to another round\'s report does not corroborate' => sub {
    my $d = tempdir(CLEANUP => 1);
    my $git = sub { system('git', '-C', $d, @_) == 0 or die "git @_ failed\n" };
    $git->('init', '-q');
    $git->('config', 'user.email', 't@example.invalid');
    $git->('config', 'user.name', 'T');
    my %found = (%ALL_CLEAN, Privacy => 'no findings', Security => 'findings');
    my %rel;
    for my $num (318, 300) {
        my $task = "$d/implementation-guide/$num-feature-bind";
        for my $key (qw(aaaaaaaaaaaa-1000 bbbbbbbbbbbb-2000)) {
            make_path("$task/changeset-reviews/implementation-exec/$key");
            $rel{$num}{$key} = "implementation-guide/$num-feature-bind/changeset-reviews/"
                             . "implementation-exec/$key/security.md";
            write_file("$d/$rel{$num}{$key}", "report $key\n");
        }
    }
    $git->('add', '-A');
    $git->('commit', '-q', '-m', 'fixture');
    for my $num (318, 300) {
        my $task = "$d/implementation-guide/$num-feature-bind";
        my $round2 = "Run key: `bbbbbbbbbbbb-2000`\n\n";
        my $other = wf_file($task, "f-$num-a.md", body => $round2 . exec_block(state => \%found,
                            report => { Security => $rel{$num}{'aaaaaaaaaaaa-1000'} }));
        my $own   = wf_file($task, "f-$num-b.md", body => $round2 . exec_block(state => \%found,
                            report => { Security => $rel{$num}{'bbbbbbbbbbbb-2000'} }));
        if ($num == 318) {
            ok(!review_complete($other, $d, 'f'), "task $num: round 1's report does not corroborate round 2");
            ok(review_complete($own, $d, 'f'), "task $num: round 2's own report does");
        } else {
            ok(review_complete($other, $d, 'f'), "task $num (pre-cutover): unchanged, round 1's report still corroborates");
        }
    }
};

subtest '318 FR11: an unread State line is returned with its line and class' => sub {
    my @lines = map { "$_\n" } ('# f', '', 'Run key: `bbbbbbbbbbbb-2000`', '',
        '## Security Review', '', '**State**: findings — `x`', '',
        '## Robustness Review', '', '**state** no findings', '',
        '## Privacy Review', '', '**State**: no findings');
    my (undef, $states, undef, $about) = CWF::TaskState::review_states_of_lines(\@lines, '2.1');
    is_deeply($about->{rejected}, [[7, 'unknown-token'], [11, 'malformed']], 'both returned, by line and class');
    is($about->{run_key}, 'bbbbbbbbbbbb-2000', 'and the record\'s run key');
    is($states->{Privacy}{state}, 'no findings', 'a good line is read as before');
};

# ---------------------------------------------------------------------------
# TC-2.1..2.4 (Task 293) — preserve_cutover_unconfigured: the shipped default
# when no valid value is configured, so validate can say the gate is off; and a
# config of the wrong SHAPE reads as unset rather than dying.
# ---------------------------------------------------------------------------
subtest 'TC-2.1..2.4: preserve_cutover_unconfigured and config shape' => sub {
    my $default = CWF::TaskState::REVIEW_PRESERVE_CUTOVER();
    my @cases = (
        [ 'unset',               {},                                                     $default ],
        [ "leaf 'abc'",          { workflow => { closure => { 'preserve-cutover-task' => 'abc' } } }, $default ],
        [ 'leaf -1',             { workflow => { closure => { 'preserve-cutover-task' => -1 } } },    $default ],
        [ 'leaf []',             { workflow => { closure => { 'preserve-cutover-task' => [] } } },    $default ],
        [ 'closure true',        { workflow => { closure => JSON::PP::true() } },        $default ],
        [ 'closure []',          { workflow => { closure => [] } },                      $default ],
        [ 'workflow []',         { workflow => [] },                                     $default ],
        [ 'valid 30',            { workflow => { closure => { 'preserve-cutover-task' => 30 } } },    undef ],
    );
    plan tests => 3 * @cases;
    no warnings 'redefine';
    for my $c (@cases) {
        my ($name, $config, $want) = @$c;
        local *CWF::TaskState::load_config = sub { return $config };
        CWF::TaskState::_reset_cutover_cache();
        my $got = eval { CWF::TaskState::preserve_cutover_unconfigured() };
        is($@, '', "$name: no die");
        is($got, $want, "$name: unconfigured => " . ($want // 'undef'));
        CWF::TaskState::_reset_cutover_cache();
        is(eval { CWF::TaskState::_preserve_cutover() }, $want // 30,
           "$name: the gate's cutover is " . ($want // 30));
        CWF::TaskState::_reset_cutover_cache();
    }
};

subtest '318: the round-binding cutover shares the mechanism, under its own key' => sub {
    no warnings 'redefine';
    {
        local *CWF::TaskState::load_config = sub { {} };
        CWF::TaskState::_reset_cutover_cache();
        is(CWF::TaskState::cutover_unconfigured('round-binding-cutover-task'), 318, 'default 318, unconfigured');
        is(CWF::TaskState::_cutover('round-binding-cutover-task'), 318, 'the gate reads 318');
    }
    {
        local *CWF::TaskState::load_config = sub {
            { workflow => { closure => { 'round-binding-cutover-task' => 12, 'preserve-cutover-task' => 'x' } } } };
        CWF::TaskState::_reset_cutover_cache();
        is(CWF::TaskState::cutover_unconfigured('round-binding-cutover-task'), undef, 'configured');
        is(CWF::TaskState::_cutover('round-binding-cutover-task'), 12, 'the gate reads it');
        is(CWF::TaskState::_preserve_cutover(), CWF::TaskState::REVIEW_PRESERVE_CUTOVER(),
           'and the other key is independent');
    }
    CWF::TaskState::_reset_cutover_cache();
};

# ---------------------------------------------------------------------------
# TC9e (Task 274) — a tracked-ness check that could not run is not corroboration.
#
# Fail-closed. The opposite convention would make "arrange for git to fail" the
# way to pass the gate, and broken must never read as clean.
#
# Named TC9e, not TC-10: this file already has `TC9/TC10` and `TC10b`, and two
# distinct test-case identities separated by a hyphen and adjacent in the source
# is a report that cannot be read. It belongs to the TC9* family anyway.
# ---------------------------------------------------------------------------
subtest 'TC9e: a tracked-ness check that could not run is not corroboration' => sub {
    plan tests => 3;
    my $d = tempdir(CLEANUP => 1);          # deliberately NOT a git repository
    my %found = (%ALL_CLEAN, Security => 'findings');
    my $task = "$d/implementation-guide/274-feature-new";
    make_path("$task/changeset-reviews/implementation-exec/bbbbbbbbbbbb-2000");
    my $rel = 'implementation-guide/274-feature-new/changeset-reviews/'
            . 'implementation-exec/bbbbbbbbbbbb-2000/security.md';
    write_file("$d/$rel", "a preserved report\n");

    # THE DISCRIMINATOR. Without it this subtest is green whether git failed,
    # succeeded-with-no-output, or found an enclosing repository — and an
    # assertion whose outcome does not depend on the branch it is named for is
    # not a test of that branch. GIT_CEILING_DIRECTORIES stops the upward repo
    # search at the tempdir, so `git ls-files` deterministically refuses, and
    # the assertion below is confirmed to be exercising the failure path.
    local $ENV{GIT_CEILING_DIRECTORIES} = $d;
    my ($out, $status) = CWF::Common::capture_git(
        { chdir => $d, stderr => 'discard' }, 'ls-files', '-z', '--', $rel);
    isnt($status, 0, 'git genuinely cannot run here — the failure path is live');

    # Everything except tracked-ness passes: the file is present and correctly
    # shaped, so a green result could only come from the failure being read as
    # success.
    my $f = wf_file($task, 'f-implementation-exec.md',
                    body => exec_block(state => \%found,
                                       report => { Security => $rel }));
    ok(-f "$d/$rel", 'the report is on disk and correctly shaped');
    ok(!review_complete($f, $d, 'f'),
       'but with no index to consult, the lens is not corroborated');
};

subtest 'TC10b: exec shape — a RECORDED report pointer that does not resolve is not terminal' => sub {
    plan tests => 3;
    my $d = tempdir(CLEANUP => 1);
    write_file("$d/kept.out", "a report\n");

    # This is the only NARROWING path the design had. Everything else fails
    # wide; a `**State**: no findings` typed into an exec file with no review
    # behind it advanced the anchor and dropped that phase's content out of
    # every later window.
    my $dangling = wf_file($d, 'f-implementation-exec.md',
        body => exec_block(state => {%ALL_CLEAN},
                           report => { Security => "$d/gone.out" }));
    ok(!review_complete($dangling, $d, 'f'),
       'a recorded pointer that does not resolve makes the lens non-terminal');

    my $present = wf_file($d, 'f2.md',
        body => exec_block(state => {%ALL_CLEAN},
                           report => { Security => "$d/kept.out" }));
    ok(review_complete($present, $d, 'f'), 'and a resolving pointer is terminal');

    # The residual, asserted so it is a stated boundary rather than an
    # accident: NO pointer at all still counts, because that is the legitimate
    # shape once the scratch dir has been swept. Requiring one would make every
    # exec phase permanently incomplete, which is the failure TC10 exists for.
    my $none = wf_file($d, 'f4.md', body => exec_block(state => {%ALL_CLEAN}));
    ok(review_complete($none, $d, 'f'), 'a state with no pointer at all is still terminal');
};

subtest 'TC-plan-supersede: only the LAST plan block is read' => sub {
    plan tests => 1;
    my $d = tempdir(CLEANUP => 1);
    my %broken = (%ALL_CLEAN, Security => 'error');
    my $f = wf_file($d, 'c-design-plan.md',
        body => plan_block('design', state => \%broken) . plan_block('design', state => {%ALL_CLEAN}));
    ok(review_complete($f, $d, 'c'),
       'a superseded block is evidence, not a record — the current block decides');
};

# ---------------------------------------------------------------------------
# Group C — the recorded reviewer roster
#
# The roster is EVIDENCE of what a phase launched. It composes with the phase's
# declared set by UNION and can only ever widen. The single case that separates
# this from the rejected override design is TC-C3.
# ---------------------------------------------------------------------------
subtest 'TC-C1/C3/C4: the recorded roster may only WIDEN the denominator' => sub {
    plan tests => 4;
    my $d = tempdir(CLEANUP => 1);

    my %two = (Security => 'no findings', 'Best-Practice' => 'no findings');

    my $ok = wf_file($d, 'g-testing-exec.md', roster => 'security,best-practice',
                     body => exec_block(state => {%two}));
    ok(review_complete($ok, $d, 'g'), 'TC-C1: a roster matching the map, both terminal, is complete');

    my $partial = wf_file($d, 'g2.md', roster => 'security,best-practice',
                          body => exec_block(state => {Security => 'no findings'}));
    ok(!review_complete($partial, $d, 'g'), 'TC-C2: a rostered lens with no section is incomplete');

    # THE case. Under an override the roster would REPLACE the map, `security`
    # alone would be the whole denominator, and this file would read complete —
    # which is how a run that died before launching Best-Practice would advance
    # the anchor past its own unreviewed content. If this passes as complete the
    # implementation has become an override and is wrong.
    my $narrow = wf_file($d, 'g3.md', roster => 'security',
                         body => exec_block(state => {Security => 'no findings'}));
    ok(!review_complete($narrow, $d, 'g'),
       'TC-C3: a roster NARROWER than the map does not shrink it');

    my $wide = wf_file($d, 'g4.md',
                       roster => 'security,best-practice,improvements,robustness,misalignment',
                       body => exec_block(state => {%two}));
    ok(!review_complete($wide, $d, 'g'),
       'TC-C4: a roster WIDER than the map does widen it');
};

subtest 'TC-C5/C9: an absent roster changes nothing; casing and spacing do not either' => sub {
    plan tests => 4;
    my $d = tempdir(CLEANUP => 1);

    # Every wf file written before this field existed has no roster line. They
    # must be judged exactly as the map judges them — this is the regression
    # surface for the whole existing tree.
    my $plan = wf_file($d, 'c-design-plan.md',
                       body => plan_block('design', state => {%ALL_CLEAN}));
    ok(review_complete($plan, $d, 'c'), 'TC-C5: plan shape, no roster: judged by the map alone');

    my $exec = wf_file($d, 'f-implementation-exec.md', body => exec_block(state => {%ALL_CLEAN}));
    ok(review_complete($exec, $d, 'f'), 'TC-C5: exec shape, no roster: judged by the map alone');

    my %two = (Security => 'no findings', 'Best-Practice' => 'no findings');
    my $cased = wf_file($d, 'g-testing-exec.md', roster => 'Security, BEST-PRACTICE',
                        body => exec_block(state => {%two}));
    ok(review_complete($cased, $d, 'g'),
       'TC-C9: `Security, BEST-PRACTICE` composes the same set as `security,best-practice`');

    my ($got) = CWF::TaskState::reviewers_launched_get(
        ['## Task Reference', "- **Reviewers launched**: Security, BEST-PRACTICE"]);
    is_deeply($got, ['Security', 'Best-Practice'],
              'and the reader returns CANONICAL HEADINGS, not the tokens it validated');
};

subtest 'TC-C6/C7/C8: an invalid roster is incomplete WITH a diagnostic, never a degrade' => sub {
    plan tests => 8;
    my $d = tempdir(CLEANUP => 1);

    my %two = (Security => 'no findings', 'Best-Practice' => 'no findings');

    # Degrading an invalid line to the map fallback would make MALFORMING the
    # line the way to defeat it. And a silent false is the indistinguishable
    # stall this whole task exists to remove, so the diagnostic is asserted
    # alongside the verdict — not instead of it.
    my @cases = (
        ['<empty>',                 'g2.md', '',                   'an empty roster'],
        ['<unknown reviewer name>', 'g3.md', 'security,perfrmance', 'an unknown reviewer name'],
    );
    for my $c (@cases) {
        my ($class, $name, $roster, $label) = @$c;
        my $f = wf_file($d, $name, roster => $roster, body => exec_block(state => {%two}));
        my @warned;
        {
            local $SIG{__WARN__} = sub { push @warned, $_[0] };
            ok(!review_complete($f, $d, 'g'), "$label is incomplete");
        }
        like(join('', @warned), qr/\Q$class\E/, "$label names the failure class");
        # TC-C7: the offending text is model-written markdown from the artefact
        # under review, and this diagnostic is read by an agent.
        unlike(join('', @warned), qr/perfrmance/, "$label does not echo the offending text");
    }

    # TC-C8: `## Task Reference` scoping means a roster line elsewhere would read
    # as ABSENT and take the map fallback. Invalid, not absent.
    my $outside = wf_file($d, 'g4.md', body => exec_block(state => {%two})
                        . "- **Reviewers launched**: security\n");
    my @warned;
    {
        local $SIG{__WARN__} = sub { push @warned, $_[0] };
        ok(!review_complete($outside, $d, 'g'), 'a roster line outside Task Reference is incomplete');
    }
    like(join('', @warned), qr/\Qoutside Task Reference\E/, 'and says so');
};

subtest 'TC-C10: the roster is emitted without spaces — both readers must agree' => sub {
    plan tests => 2;
    my $d = tempdir(CLEANUP => 1);

    # `security-review-classify --expect` splits on /,/ and does NOT trim. A
    # spaced roster would pass the denominator and hard-error the classifier with
    # exit 1, killing reconciliation. The writer therefore emits no spaces even
    # when handed them.
    my $f = wf_file($d, 'g-testing-exec.md');
    reviewers_launched_set($f, [' Security ', 'BEST-PRACTICE']);
    like(slurp($f), qr/^- \*\*Reviewers launched\*\*: security,best-practice$/m,
         'emitted lowercase and unspaced');

    my ($got) = CWF::TaskState::reviewers_launched_get([split /^/, slurp($f)]);
    is_deeply($got, ['Security', 'Best-Practice'], 'and reads back through the denominator');
};

subtest 'TC-C11: a fenced example of the field is documentation, not data' => sub {
    plan tests => 5;
    my $d = tempdir(CLEANUP => 1);

    # The defect this guards: both the reader's scan and the writer's fallback
    # were fence-blind, while every sibling markdown scanner in the module is
    # not. A wf file that QUOTES this field in a fenced block — which is exactly
    # what the contract doc prints for agents to copy, and what a task
    # implementing the field will quote — had that quoted line silently
    # rewritten by the writer, got nothing in `## Task Reference`, and then read
    # `<outside Task Reference>` forever. The phase stalls permanently, on the
    # files the field was built for, with no repair path.
    my %two = (Security => 'no findings', 'Best-Practice' => 'no findings');
    my $fenced = "## Notes\n\n```\n- **Reviewers launched**: security\n```\n\n";

    my $f = wf_file($d, 'g-testing-exec.md', anchor => $SHA_A,
                    body => $fenced . exec_block(state => {%two}));

    my @warned;
    {
        local $SIG{__WARN__} = sub { push @warned, $_[0] };
        ok(review_complete($f, $d, 'g'),
           'a fenced example is not an out-of-section roster');
    }
    is(join('', @warned), '', 'and the fenced example raises NO diagnostic');

    reviewers_launched_set($f, ['security', 'best-practice']);
    my $text = slurp($f);
    like($text, qr/^```\n- \*\*Reviewers launched\*\*: security\n```$/m,
         'the writer leaves the fenced example byte-identical');
    my ($ref) = $text =~ /## Task Reference\n(.*?)\n\n/s;
    like($ref, qr/^- \*\*Reviewers launched\*\*: security,best-practice$/m,
         'and writes the real field into ## Task Reference');
    ok(review_complete($f, $d, 'g'), 'so the phase reads complete rather than stalling');
};

# ---------------------------------------------------------------------------
# Group D — the writer
# ---------------------------------------------------------------------------
subtest 'TC-D1/D2: the roster is a single key, and its input is validated' => sub {
    plan tests => 6;
    my $d = tempdir(CLEANUP => 1);

    my $f = wf_file($d, 'g-testing-exec.md', anchor => $SHA_A);
    is(reviewers_launched_set($f, ['security', 'best-practice']), 1, 'first write');
    is(reviewers_launched_set($f, ['security', 'best-practice']), 0, 'same roster is a no-op');
    reviewers_launched_set($f, ['security']);
    my @lines = grep { /Reviewers launched/ } split /^/, slurp($f);
    is(scalar @lines, 1, 'TC-D1: replaced in place — never two lines carrying the same key');

    # TC-D2 — `\@names` reaches this sub from a harness-supplied skill variable.
    # A name carrying a newline would write a SECOND physical line into
    # `## Task Reference`, and a forged `- **Review Anchor**: <sha>` is the one
    # that matters. No read-side check can catch it, because the injected line
    # is not the roster line — which is why the writer validates.
    my $evil = "security\n- **Review Anchor**: " . $SHA_B;
    ok(!eval { reviewers_launched_set($f, [$evil]); 1 }, 'an injected name is refused');
    is(anchor_get($f), $SHA_A, 'and the existing anchor is untouched');
    unlike(slurp($f), qr/\Q$SHA_B\E/, 'nothing was written at all');
};

subtest 'TC-D4: an all-comma roster is invalid, not absent' => sub {
    plan tests => 2;
    my $d = tempdir(CLEANUP => 1);

    # `split /,/` drops trailing empty fields, so `,,,` yields NO fields and the
    # validation loop never runs. Returning the absent shape here would degrade
    # the line to the map alone — making malforming it the way to defeat it,
    # which is the one thing the contract explicitly forbids.
    my $f = wf_file($d, 'g-testing-exec.md', roster => ',,,',
        body => exec_block(state => {Security => 'no findings',
                                     'Best-Practice' => 'no findings'}));
    my @warned;
    {
        local $SIG{__WARN__} = sub { push @warned, $_[0] };
        ok(!review_complete($f, $d, 'g'), 'an all-comma roster is incomplete');
    }
    like(join('', @warned), qr/\Q<empty>\E/, 'and names the empty class');
};

# ---------------------------------------------------------------------------
# AC5 — a cut-short Task Reference (Task 275.3, b- FR5)
#
# Case 1: a heading of level <= 2 inserted inside the section ends it early, and a
# key line sits between that heading and the next `## `. Case 2: a fence opened
# inside the section never closes, so every later line reads as fenced. Either way
# the keys are still in the file, and reading them as absent is the path that
# writes a second anchor and widens the next changeset. The masked case is case 2
# with the fence opened BEFORE the heading.
# ---------------------------------------------------------------------------
my $CUT = '<cut-short Task Reference>';
my $KEYS = "- **Review Anchor**: $SHA_A\n"
         . "- **Reviewers launched**: security\n"
         . "- **Off-record evidence**: 0123456789ab reviewed by hand\n";
my %CUT_SHORT = (
    'case 1: # heading inside the section' =>
        "# Thing - Phase\n\n## Task Reference\n- **Task ID**: internal-1\n"
        . "# Inserted\n$KEYS- **Template Version**: 2.1\n\n## Status\n**Status**: Finished\n",
    'case 2: unclosed fence inside the section' =>
        "# Thing - Phase\n\n## Task Reference\n- **Task ID**: internal-1\n```\n$KEYS",
    'case 2, masked: unclosed fence before the section' =>
        "# Thing - Phase\n```\n## Task Reference\n$KEYS",
);

subtest 'AC5: readers report a cut-short Task Reference, never absence' => sub {
    plan tests => 5 * keys %CUT_SHORT;
    my $d = tempdir(CLEANUP => 1);
    for my $name (sort keys %CUT_SHORT) {
        my $f = write_file("$d/cut.md", $CUT_SHORT{$name});
        my @lines = split /^/, $CUT_SHORT{$name};

        my ($sha, $why) = anchor_get($f);
        is_deeply([$sha, $why], [undef, $CUT], "$name: anchor_get list form");
        my $err = eval { my $s = anchor_get($f); 1 } ? '' : "$@";
        like($err, qr/\Q$CUT\E/, "$name: anchor_get in scalar context croaks with the class");
        ok($err ne '' && $err !~ /\Q$SHA_A\E|reviewed by hand/,
           "$name: and the croak carries no line content");
        is((CWF::TaskState::reviewers_launched_get(\@lines))[1], $CUT,
           "$name: reviewers_launched_get");
        is((CWF::TaskState::off_record_evidence_get(\@lines))[1], $CUT,
           "$name: off_record_evidence_get");
    }
};

# Task 280 TC-11. The Baseline Commit key is read the same way as the anchor, and
# a cut-short section is the same class, never "absent": absent only switches off
# an optional pre-filter, so reading a cut section as absent would hide the damage.
subtest 'baseline_get: present, absent, malformed, out of section, cut short' => sub {
    plan tests => 11 + 3 * keys %CUT_SHORT;
    my $d = tempdir(CLEANUP => 1);
    my $plan = sub {
        my ($ref, $after) = @_;
        write_file("$d/a-task-plan.md",
            "# T - Task Plan\n\n## Task Reference\n- **Task ID**: internal-1\n$ref"
            . "- **Template Version**: 2.1\n\n## Goal\n" . ($after // '') . "x\n");
    };

    my $f = $plan->("- **Baseline Commit**: $SHA_A\n");
    is_deeply([baseline_get($f)], [$SHA_A, undef], 'present: the sha');
    is(scalar baseline_get($f), $SHA_A, 'present: scalar form');

    $f = $plan->('');
    is_deeply([baseline_get($f)], [undef, 'absent'], 'absent');
    is(scalar baseline_get($f), undef, 'absent: scalar undef, no croak');

    for my $bad ('abc123', uc($SHA_A), "-$SHA_A", "$SHA_A extra") {
        $f = $plan->("- **Baseline Commit**: $bad\n");
        is_deeply([baseline_get($f)], [undef, 'malformed'], "malformed: '$bad'");
    }

    $f = $plan->("```\n- **Baseline Commit**: $SHA_A\n```\n");
    is_deeply([baseline_get($f)], [undef, 'absent'], 'inside a fence: ignored');

    $f = $plan->('', "- **Baseline Commit**: $SHA_A\n");
    is_deeply([baseline_get($f)], [undef, 'absent'], 'outside ## Task Reference: ignored');

    is_deeply([baseline_get("$d/missing.md")], [undef, 'absent'], 'missing file reads absent');

    for my $name (sort keys %CUT_SHORT) {
        my $text = $CUT_SHORT{$name} =~ s/Review Anchor/Baseline Commit/r;
        my $cut = write_file("$d/cut.md", $text);
        is_deeply([baseline_get($cut)], [undef, $CUT], "$name: list form");
        my $err = eval { my $s = baseline_get($cut); 1 } ? '' : "$@";
        like($err, qr/\Q$CUT\E/, "$name: scalar context croaks with the class");
        unlike($err, qr/\Q$SHA_A\E/, "$name: and the croak carries no line content");
    }
};

# Task 309: CWF::Upstream reads the Baseline from a blob, not a file, so the
# parse is split out. It must answer exactly as the file form on every case.
subtest 'baseline_from_lines agrees with baseline_get' => sub {
    my $d = tempdir(CLEANUP => 1);
    my $head = "# T - Task Plan\n\n## Task Reference\n- **Task ID**: internal-1\n";
    my @texts = (
        "$head- **Baseline Commit**: $SHA_A\n- **Template Version**: 2.1\n\n## Goal\nx\n",
        "$head- **Template Version**: 2.1\n\n## Goal\nx\n",
        "$head- **Baseline Commit**: abc123\n\n## Goal\nx\n",
        "$head- **Baseline Commit**: -$SHA_A\n\n## Goal\nx\n",
        "$head```\n- **Baseline Commit**: $SHA_A\n```\n\n## Goal\nx\n",
        '',
        map { s/Review Anchor/Baseline Commit/r } values %CUT_SHORT,
    );
    plan tests => scalar @texts;
    for my $i (0 .. $#texts) {
        my $f = write_file("$d/p$i.md", $texts[$i]);
        my @lines = split /^/, $texts[$i];
        is_deeply([CWF::TaskState::baseline_from_lines(\@lines)], [baseline_get($f)], "case $i");
    }
};

subtest 'AC5: writers refuse a cut-short Task Reference and leave it byte-identical' => sub {
    plan tests => 6 * keys %CUT_SHORT;
    my $d = tempdir(CLEANUP => 1);
    my %write = (
        anchor_set               => sub { anchor_set($_[0], $SHA_B) },
        reviewers_launched_set   => sub { reviewers_launched_set($_[0], ['security', 'robustness']) },
        off_record_evidence_set  => sub { CWF::TaskState::off_record_evidence_set($_[0], 'a new reason') },
    );
    for my $name (sort keys %CUT_SHORT) {
        for my $w (sort keys %write) {
            my $f = write_file("$d/cut.md", $CUT_SHORT{$name});
            my $refused = !eval { $write{$w}->($f); 1 };
            ok($refused && "$@" =~ /\Q$CUT\E/, "$name: $w refuses with the class");
            is(slurp($f), $CUT_SHORT{$name}, "$name: $w leaves the file byte-identical");
        }
    }
};

subtest 'AC5: a dangling fence that does not reach the section is not cut-short' => sub {
    plan tests => 7;
    my $d = tempdir(CLEANUP => 1);

    # Scalar reads throughout: a guard must pass before and after the change, and
    # the scalar form is the one both versions share.
    my $after = write_file("$d/after.md",
        "# T\n\n## Task Reference\n- **Task ID**: x\n\n## Goal\n```\nnever closed\n");
    my $got = eval { anchor_get($after) };
    ok(!$@, 'fence opened after the section: no croak');
    is($got, undef, 'and the anchor reads absent');
    is(anchor_set($after, $SHA_A), 1, 'and the anchor is written');

    my $none = write_file("$d/none.md", "# T\n```\nno section here\n");
    $got = eval { anchor_get($none) };
    ok(!$@, 'no section at all, dangling fence elsewhere: no croak');
    is($got, undef, 'and the anchor reads absent, not cut');

    my $ok = write_file("$d/ok.md", $CUT_SHORT{'case 1: # heading inside the section'} =~ s/# Inserted\n//r);
    is(anchor_get($ok), $SHA_A, 'the same file without the inserted heading reads normally');
    is((CWF::TaskState::reviewers_launched_get([split /^/, slurp($ok)]))[1], undef,
       'with no class set');
};

subtest 'TC-D5: every POD-bearing file under .cwf/ parses' => sub {
    # `podchecker` as a manual criterion is how TaskState.pm carried non-ASCII
    # POD with no `=encoding` line undetected for some time. Pod::Checker is
    # core (Test::Pod is not, so `all_pod_files_ok` is unavailable), and a gate
    # over ONE hand-picked path has the same weakness as the manual route it
    # replaced: it cannot catch the next omission unless it lands in that file.
    require Pod::Checker;
    my $root = "$FindBin::Bin/..";

    my @files;
    my @dirs = ("$root/.cwf/lib", "$root/.cwf/scripts");
    while (my $dir = shift @dirs) {
        opendir(my $dh, $dir) or next;
        for my $e (sort grep { !/\A\.\.?\z/ } readdir $dh) {
            my $path = "$dir/$e";
            next if -l $path;
            if (-d $path) { push @dirs, $path; next }
            next unless -f $path;
            # Classified by CONTENT, not by extension: a `.pm`, a `.pl` and an
            # extensionless helper with a shebang are all the same question.
            push @files, $path if CWFTest::Fixtures::must_read_text($path) =~ /^=head1\b/m;
        }
        closedir $dh;
    }

    ok(scalar @files >= 10, 'the sweep found the POD-bearing files at all')
        or diag("found only " . scalar(@files));
    plan tests => 1 + scalar @files;

    for my $path (sort @files) {
        my $checker = Pod::Checker->new(-warnings => 0);
        $checker->parse_from_file($path, File::Spec->devnull);
        (my $rel = $path) =~ s{\A\Q$root\E/}{};
        is($checker->num_errors, 0, "$rel POD has no syntax errors");
    }
};

# ---------------------------------------------------------------------------
# Group E — the contract
# ---------------------------------------------------------------------------
subtest 'TC-E1/E2/E3: the phase letter is required, and the two vocabularies agree' => sub {
    plan tests => 4;
    my $d = tempdir(CLEANUP => 1);
    my $f = wf_file($d, 'f-implementation-exec.md', body => exec_block(state => {%ALL_CLEAN}));

    # A die and a false return are different answers to different questions: one
    # says "this phase is not reviewed", the other says "you did not say which
    # phase". Collapsing them would let a caller that forgot the argument read
    # as a stalled window forever.
    ok(!eval { review_complete($f, $d); 1 }, 'TC-E1: an absent phase letter croaks');
    ok(!eval { review_complete($f, $d, 'z'); 1 }, 'TC-E1: so does a letter outside a-j');

    my $none = wf_file($d, 'e-testing-plan.md');
    my $ret = eval { review_complete($none, $d, 'e') };
    ok(defined $ret && !$ret, 'TC-E2: a valid letter for a review-less phase returns false');

    # TC-E3 — this assertion stands in for the rejected CWF::Common bridge. The
    # lens headings and the agent-name allowlist are two vocabularies for one
    # roster; a test is cheaper than a runtime dependency and it fails at
    # `prove` time rather than at checkpoint time.
    no warnings 'once';
    # `sort changeset_reviewers()` parses as `sort SUBNAME LIST` — the sub
    # becomes the comparator and the list is empty. The temporary is not style.
    my @common = changeset_reviewers();
    is_deeply([sort map { lc } @CWF::TaskState::REVIEW_LENSES],
              [sort @common],
              'TC-E3: @REVIEW_LENSES and CWF::Common::changeset_reviewers() agree');
};

# ---------------------------------------------------------------------------
# cwf-checkpoint-commit, end to end
# ---------------------------------------------------------------------------

sub git_in {
    my ($dir, @args) = @_;
    return system('git', '-C', $dir, @args);
}

sub git_out {
    my ($dir, @args) = @_;
    my (undef, $out) = CWFTest::Fixtures::run_cmd({ chdir => $dir }, 'git', @args);
    $out =~ s/\s+\z//;
    return $out;
}

# A synthetic CWF repo with a full task directory of the given type. Every wf
# file the type expects is created as a stub, so `next_wf_file` has something
# real to resolve against.
sub make_repo {
    my (%opt) = @_;
    my $type = $opt{type} // 'feature';
    my $num  = $opt{num}  // '1';
    # Overridable so a subtest can put whitespace in the task path: File::Glob
    # word-splits, and every repo here otherwise lives under a space-free
    # tempdir with a hardcoded slug, so the bug could not be reached.
    my $slug = $opt{slug} // 'do-a-thing';

    my $repo = tempdir(CLEANUP => 1) . '/repo';
    make_path($repo);
    die 'git init' if git_in($repo, 'init', '-q', '--initial-branch=main') != 0;
    git_in($repo, 'config', 'user.email', 'test@example.com');
    git_in($repo, 'config', 'user.name', 'CWFTest');
    git_in($repo, 'config', 'commit.gpgsign', 'false');

    make_path("$repo/implementation-guide");
    write_file("$repo/implementation-guide/cwf-project.json", "{}\n");
    write_file("$repo/README.md", "seed\n");
    git_in($repo, 'add', '-A');
    git_in($repo, 'commit', '-q', '-m', 'seed');

    my $task_dir = "$repo/implementation-guide/$num-$type-$slug";
    make_path($task_dir);

    require CWF::WorkflowFiles::V21;
    my $files = CWF::WorkflowFiles::V21::get_workflow_files($type);
    for my $name (@$files) {
        wf_file($task_dir, $name,
                status => 'Backlog',
                body   => $opt{body_for} ? $opt{body_for}->($name) : '');
    }

    # Refnames cannot contain spaces, so the branch uses a sanitised slug. The
    # TASK PATH is what this file cares about, and that keeps the whitespace.
    (my $ref_slug = $slug) =~ s/\s+/-/g;
    git_in($repo, 'checkout', '-q', '-b', "$type/$num-$ref_slug");
    return ($repo, $task_dir, $files);
}

sub run_checkpoint {
    my ($repo, $task_path, $letter) = @_;
    my ($rc, undef, $err) = CWFTest::Fixtures::run_cmd({ chdir => $repo },
        $HELPER, $task_path, $letter, 'because', '--co-developed-by=Test Model test-model');
    return ($rc, $err);
}

subtest 'TC1: the next file comes from the phase set, not the alphabet' => sub {
    plan tests => 4;

    # Retargeted from `bugfix` at Task 260, when every type gained a b-.
    # `chore` still has no c-, so this keeps testing what it always tested: the
    # successor comes from the phase set, not from the next letter.
    my ($repo, $task_dir, $files) = make_repo(
        type => 'chore',
        body_for => sub { $_[0] =~ /\Aa-/ ? plan_block('requirements', state => {%ALL_CLEAN}) : '' },
    );
    my ($rc) = run_checkpoint($repo, $task_dir, 'a');
    is($rc, 0, 'checkpoint succeeds');

    ok(!-e "$task_dir/c-design-plan.md", 'no c- file is created for a chore');

    my $next = $files->[1];
    like($next, qr/\A[a-j]-/, "the type's second entry is $next");
    like(anchor_get("$task_dir/$next") // '', qr/\A[0-9a-f]{40}\z/,
         "the anchor lands in $next");
};

subtest 'TC-B2: a two-lens testing-exec advances the anchor to its OWN checkpoint' => sub {
    plan tests => 4;

    # The defect, end to end. Before this task `g` was judged against the fixed
    # five-lens set, `review_complete` was structurally false for every testing
    # phase ever written, and the anchor silently inherited forever.
    my ($repo, $task_dir, $files) = make_repo(
        type => 'bugfix',
        body_for => sub {
            return '' unless $_[0] =~ /\Ag-/;
            return exec_block(state => {Security => 'no findings',
                                        'Best-Practice' => 'no findings'});
        },
    );
    my ($g) = grep { /\Ag-/ } @$files;
    reviewers_launched_set("$task_dir/$g", ['security', 'best-practice']);

    my ($rc, $err) = run_checkpoint($repo, $task_dir, 'g');
    is($rc, 0, 'checkpoint succeeds');

    # The provenance string, not just the sha: asserting the sha alone passes on
    # a stale inherit whenever the inherited value happens to be HEAD. The word
    # is the discriminator, and it is also the only thing that made this defect
    # visible in the first place.
    like($err, qr/\Qthis phase's checkpoint\E/, 'and reports the anchor as its own checkpoint');
    unlike($err, qr/inherited from/, 'not as an inherited one');

    my ($next) = grep { $files->[$_] eq $g } 0 .. $#$files;
    my $head = git_out($repo, 'rev-parse', 'HEAD');
    is(anchor_get("$task_dir/$files->[$next + 1]"), $head,
       'the successor anchors on this phase\'s own commit');
};

subtest 'TC2: no successor is a silent no-op' => sub {
    plan tests => 2;
    my ($repo, $task_dir, $files) = make_repo(type => 'feature');
    my $last = $files->[-1];
    my ($letter) = $last =~ /\A([a-j])-/;

    my ($rc, $err) = run_checkpoint($repo, $task_dir, $letter);
    is($rc, 0, 'exit 0 on the final phase');
    unlike($err, qr/review anchor/i, 'and no anchor warning — there is simply nowhere to write');
};

subtest 'TC3: an already-anchored, committed target is not overwritten' => sub {
    plan tests => 3;
    my ($repo, $task_dir, $files) = make_repo(
        type => 'feature',
        body_for => sub { plan_block('requirements', state => {%ALL_CLEAN}) },
    );

    # Commit phase a, which writes the anchor into b.
    run_checkpoint($repo, $task_dir, 'a');
    my $b = "$task_dir/" . $files->[1];
    my $first = anchor_get($b);
    ok(defined $first, 'phase a recorded an anchor into b');

    # Commit phase b — b is now tracked. Re-checkpointing a must not overwrite
    # it with a LATER sha, which would anchor b's re-review after its own content.
    run_checkpoint($repo, $task_dir, 'b');
    # Re-checkpointing needs something to commit, or the run stops at `git
    # commit` before it ever reaches the anchor decision — which would make this
    # subtest pass for the wrong reason.
    my $a = "$task_dir/" . $files->[0];
    write_file($a, slurp($a) . "\nrevisited\n");
    my ($rc, $err) = run_checkpoint($repo, $task_dir, 'a');

    is(anchor_get($b), $first, 'the older, wider value survives');
    like($err, qr/already records a review anchor/,
         'and the refusal is stated rather than silent');
};

subtest 'TC5e: an incomplete phase carries its inherited anchor forward' => sub {
    plan tests => 3;
    my ($repo, $task_dir, $files) = make_repo(
        type => 'feature',
        body_for => sub {
            # a- is complete; b- has an errored lens.
            return plan_block('requirements', state => {%ALL_CLEAN}) if $_[0] =~ /\Aa-/;
            return plan_block('requirements', state => {%ALL_CLEAN, Security => 'error'});
        },
    );

    run_checkpoint($repo, $task_dir, 'a');
    my $b = "$task_dir/" . $files->[1];
    my $inherited = anchor_get($b);
    ok(defined $inherited, 'a recorded an anchor into b');

    my (undef, $err) = run_checkpoint($repo, $task_dir, 'b');
    my $c = "$task_dir/" . $files->[2];
    is(anchor_get($c), $inherited,
       'b was not complete, so c inherits b\'s value unchanged — the window stays wide');
    like($err, qr/recorded review anchor [0-9a-f]{7} .*\(inherited from b-/,
         'and the outcome line says the window did NOT advance');
};

subtest 'AC5: a cut-short Task Reference is named and never written past, at both reads' => sub {
    plan tests => 6;
    my $cut_body = "# Inserted\n- **Review Anchor**: $SHA_A\n";

    # :150 — the SUCCESSOR is cut short. Read as "no anchor", a second anchor
    # would be written into a section that no longer reaches the first.
    {
        my ($repo, $task_dir, $files) = make_repo(
            type => 'feature',
            body_for => sub {
                return plan_block('requirements', state => {%ALL_CLEAN}) if $_[0] =~ /\Aa-/;
                return $_[0] eq 'b-requirements-plan.md' ? $cut_body : '';
            },
        );
        my $b = "$task_dir/$files->[1]";
        my $before = slurp($b);
        my ($rc, $err) = run_checkpoint($repo, $task_dir, 'a');
        is($rc, 0, 'successor cut short: the checkpoint itself still succeeds');
        like($err, qr/\Q$CUT\E/, 'and the class is named');
        is(slurp($b), $before, 'and the successor is byte-identical');
    }

    # :218 — THIS phase is incomplete and cut short. Its anchor is still in the
    # file, so neither inheriting nothing nor the baseline window is right.
    {
        my ($repo, $task_dir, $files) = make_repo(
            type => 'feature',
            body_for => sub { $_[0] =~ /\Aa-/ ? $cut_body : '' },
        );
        my ($rc, $err) = run_checkpoint($repo, $task_dir, 'a');
        is($rc, 0, 'phase cut short: the checkpoint itself still succeeds');
        like($err, qr/\Q$CUT\E/, 'and the class is named');
        is(anchor_get("$task_dir/$files->[1]"), undef, 'and nothing is carried into the successor');
    }
};

subtest 'TC11: a bulk-committed task dir still gets an anchor' => sub {
    plan tests => 3;

    # The defect this task exists for. Task 253's a-phase committed all ten
    # templates in one go, so every successor was TRACKED before it had an
    # anchor and the old guard refused on every phase of every task.
    #
    # The ALL_CLEAN body is load-bearing: with make_repo's default empty body
    # `review_complete` is false, there is nothing to inherit, and the run exits
    # before the anchor is written — so the subtest would fail both before AND
    # after the fix, for a reason that has nothing to do with the guard.
    my ($repo, $task_dir, $files) = make_repo(
        type => 'bugfix',
        body_for => sub { plan_block('requirements', state => {%ALL_CLEAN}) },
    );
    git_in($repo, 'add', '-A');
    git_in($repo, 'commit', '-q', '-m', 'commit the whole template set at once');

    my ($rc, $err) = run_checkpoint($repo, $task_dir, 'a');
    is($rc, 0, 'checkpoint succeeds');
    like(anchor_get("$task_dir/" . $files->[1]) // '', qr/\A[0-9a-f]{40}\z/,
         'the anchor lands in the successor even though it was already tracked');
    # The suffix is the whole point of the outcome line: without it a healthy
    # run and a stalled one read identically, which is how the mechanism this
    # task revives stayed dead for a whole task.
    like($err, qr/recorded review anchor [0-9a-f]{7} .*\(this phase's checkpoint\)/,
         "the outcome line names the sha's source as this phase's own checkpoint");
};

subtest 'TC13: a successor that already records an anchor is not clobbered' => sub {
    plan tests => 2;

    my ($repo, $task_dir, $files) = make_repo(
        type => 'feature',
        body_for => sub { plan_block('requirements', state => {%ALL_CLEAN}) },
    );
    # 40 zeros: a well-formed sha that cannot equal any real HEAD, so the
    # assertion below can actually fail.
    my $b = "$task_dir/" . $files->[1];
    my $planted = '0' x 40;
    anchor_set($b, $planted);

    my ($rc, $err) = run_checkpoint($repo, $task_dir, 'a');
    is(anchor_get($b), $planted, 'the recorded value survives');
    like($err, qr/already records a review anchor/,
         'and the refusal is stated rather than silent');
};

subtest 'TC12: a committed, terminal, anchorless successor is never anchored forward' => sub {
    plan tests => 3;

    # Row 3b of the guard truth table, and the reason trackedness could not
    # simply be swapped for anchor-presence: re-checkpointing an earlier phase
    # after a later one has been committed would write a sha that POST-DATES the
    # later phase's own checkpoint, starting its re-review after its own content.
    my ($repo, $task_dir, $files) = make_repo(type => 'feature');
    my $a = "$task_dir/" . $files->[0];
    my $b = "$task_dir/" . $files->[1];

    run_checkpoint($repo, $task_dir, 'a');    # a is incomplete: nothing reaches b
    run_checkpoint($repo, $task_dir, 'b');    # b is now committed and Finished
    is(anchor_get($b), undef, 'b is committed, terminal and carries no anchor');

    # The body rewrite is load-bearing: `status_set` is idempotent once a is
    # Finished, so with no real content change the re-run stops at `git commit`
    # before it ever reaches the anchor decision — the same trap TC3 documents.
    write_file($a, slurp($a) . "\n" . plan_block('requirements', state => {%ALL_CLEAN}));
    my (undef, $err) = run_checkpoint($repo, $task_dir, 'a');

    is(anchor_get($b), undef, 'and re-checkpointing a does not anchor it forward');
    like($err, qr/already a terminal phase/, 'and the terminal term is named');
};

subtest 'TC14: a status that is not canonical fails WIDE' => sub {
    plan tests => 4;

    # `status_get` returns whatever follows `**Status**:`, and the string
    # "Unknown" when the heading is absent. Neither "Unknown" nor a
    # non-canonical value is terminal, so a bare `unless terminal` would WRITE
    # in both cases. That is the one direction this helper forbids: everything
    # else degrades to a wider window.
    for my $status (undef, 'Finished (blocked on X)') {
        my $label = defined $status ? "'$status'" : 'no ## Status section at all';
        my ($repo, $task_dir, $files) = make_repo(
            type => 'feature',
            body_for => sub { plan_block('requirements', state => {%ALL_CLEAN}) },
        );
        my $b = "$task_dir/" . $files->[1];
        wf_file($task_dir, $files->[1], status => $status);

        my (undef, $err) = run_checkpoint($repo, $task_dir, 'a');
        is(anchor_get($b), undef, "no anchor is written when the status is $label");
        like($err, qr/has no status an anchor can be written into/,
             "and the reason is stated for $label");
    }
};

subtest 'TC15: every terminal successor is refused, not just Finished' => sub {
    plan tests => 4;

    # The guard's argument ("a later sha would post-date its own checkpoint")
    # only literally covers Finished. Skipped never had a checkpoint, and
    # Cancelled is the status TaskState goes out of its way to distinguish
    # (terminal at 0%) — so both are asserted rather than left to inherit a
    # one-status rationale.
    for my $status ('Skipped', 'Cancelled') {
        my ($repo, $task_dir, $files) = make_repo(
            type => 'feature',
            body_for => sub { plan_block('requirements', state => {%ALL_CLEAN}) },
        );
        my $b = "$task_dir/" . $files->[1];
        wf_file($task_dir, $files->[1], status => $status);

        my (undef, $err) = run_checkpoint($repo, $task_dir, 'a');
        is(anchor_get($b), undef, "a $status phase is not anchored");
        # "terminal", not "completed": the message must not teach the
        # conflation TaskState warns against.
        like($err, qr/already a terminal phase/,
             "and the terminal term is named accurately for $status");
    }
};

subtest 'TC19: an unrecognised status is refused, however it got there' => sub {
    plan tests => 2;

    # A consumer's cwf-project.json can rename its terminal states ("Done",
    # "Closed"). Testing "valid AND not terminal" would draw on two sources —
    # the configured map and a hardcoded triple — that disagree exactly there,
    # letting an anchor land in a phase that has in fact ended. The guard names
    # the states it will write into instead, so anything else refuses.
    my ($repo, $task_dir, $files) = make_repo(
        type => 'feature',
        body_for => sub { plan_block('requirements', state => {%ALL_CLEAN}) },
    );
    my $b = "$task_dir/" . $files->[1];
    wf_file($task_dir, $files->[1], status => 'Done');

    my (undef, $err) = run_checkpoint($repo, $task_dir, 'a');
    is(anchor_get($b), undef, 'a status this helper does not recognise is not anchored');
    like($err, qr/has no status an anchor can be written into \('Done'\)/,
         'and the offending value is quoted back rather than swallowed');
};

# NOT COVERED, and stated here rather than left as a silence: `phase_files`'
# readdir-based listing (an `opendir` replacing `glob`, and since Task 289.4
# list_md_files) has no end-to-end subtest for a whitespace path, because the
# whitespace path it hardens against cannot reach it.
#
# Measured, not assumed (both runs under an identical fixture, differing only in
# the repo's parent directory):
#   - task dir `1-feature-do a thing`      -> `cwf-checkpoint-commit: invalid identifier`
#   - repo under `.../my dir/repo`         -> `cannot enumerate tasks (not in a CWF repo?)`
#   - the same fixture with neither        -> anchor recorded normally
#
# So CWF's own task resolution refuses a whitespace path before `next_wf_file`
# is ever called. That is a much larger defect than this helper's glob and is on
# the BACKLOG; the `opendir` change stays as correct hardening at the site where
# the class lives, not as a fix with a demonstrated red state. `make_repo`'s
# `slug` option is kept — it is what made the measurement possible.

subtest 'TC16: an unresolvable successor is reported, not silent' => sub {
    plan tests => 3;

    # Today both branches collapse into the same silent `return` as a genuine
    # end-of-set — this task's own failure mode in miniature. One message shape
    # for both, because they are one condition; the COUNT is what tells "create
    # the file" apart from "remove one".
    my ($repo, $task_dir, $files) = make_repo(
        type => 'feature',
        body_for => sub { plan_block('requirements', state => {%ALL_CLEAN}) },
    );
    unlink "$task_dir/" . $files->[1] or die "unlink: $!";
    my ($rc, $err) = run_checkpoint($repo, $task_dir, 'a');
    is($rc, 0, 'the checkpoint itself still succeeds');
    like($err, qr/expected 1 wf file for phase 'b', found 0.*no anchor recorded/,
         'a missing successor is named on stderr, with its count');

    # And the ambiguous half of the same guard: two files matching one phase.
    my ($repo2, $task_dir2, $files2) = make_repo(
        type => 'feature',
        body_for => sub { plan_block('requirements', state => {%ALL_CLEAN}) },
    );
    wf_file($task_dir2, 'b-duplicate.md', status => 'Backlog');
    my (undef, $err2) = run_checkpoint($repo2, $task_dir2, 'a');
    like($err2, qr/expected 1 wf file for phase 'b', found 2.*no anchor recorded/,
         'and an ambiguous successor is refused rather than picked between');
};

subtest 'TC16b: the SAME message shape guards the checkpointed phase itself' => sub {
    plan tests => 2;

    # phase_files_problem has two call sites: this one, which exits 1, and the
    # successor-side one, which returns undef and appends "; no anchor
    # recorded". Merging them onto one shape was right, but it also makes both
    # look covered when only one is — so the exit-1 site gets its own case.
    my ($repo, $task_dir) = make_repo(type => 'feature');
    wf_file($task_dir, 'a-duplicate.md', status => 'Backlog');

    my ($rc, $err) = run_checkpoint($repo, $task_dir, 'a');
    isnt($rc, 0, 'an ambiguous phase file is a hard failure, not a warning');
    like($err, qr/expected 1 wf file for phase 'a', found 2/,
         'and it is stated in the shared shape, without the anchor suffix');
};

subtest 'TC17: an incomplete phase with nothing to inherit says so' => sub {
    plan tests => 2;

    # The standing state of every task's a-phase: not review-complete, no
    # anchor of its own. The successor legitimately keeps the baseline window,
    # and the point of the line is that a reader can tell this from a failure.
    my ($repo, $task_dir, $files) = make_repo(type => 'feature');
    my (undef, $err) = run_checkpoint($repo, $task_dir, 'a');

    is(anchor_get("$task_dir/" . $files->[1]), undef, 'nothing is recorded');
    like($err, qr/is not review-complete and has no anchor to inherit/,
         'and the outcome line distinguishes this from an error');
};

subtest 'TC18: a phase outside the task type\'s set is named as such' => sub {
    plan tests => 2;

    # A leftover c- file in a chore task dir resolves as phase c and commits,
    # but c- is not in chore's expected set — so there is no "next" to compute.
    # Without the message this is indistinguishable from the last phase of the
    # set, which is the silent-by-design case.
    #
    # Was bugfix/b- until Task 260, when every type gained a b-. The branch is
    # still reachable; only this worked example of it ceased to exist.
    my ($repo, $task_dir) = make_repo(type => 'chore');
    wf_file($task_dir, 'c-design-plan.md', status => 'Backlog');

    my ($rc, $err) = run_checkpoint($repo, $task_dir, 'c');
    is($rc, 0, 'the checkpoint itself still succeeds');
    like($err, qr/'c' is not a phase of this task type/,
         'and the unexpected phase is named rather than passed over in silence');
};

# ---------------------------------------------------------------------------
# The round taxonomy (Task 267). `review_complete` collapses four different
# rounds into one false; these assert the shape of that false, and that
# `review_complete` still returns exactly what it returned before.
# ---------------------------------------------------------------------------

my @ALL_LENSES = @CWF::TaskState::REVIEW_LENSES;
my $FULL_ROSTER = join(',', map { lc } @ALL_LENSES);
sub all_lenses { my ($tok) = @_; return map { $_ => $tok } @ALL_LENSES }

subtest 'TC-2..TC-11: the round taxonomy' => sub {
    my @cases = (
        # [label, expected round, wf_file options]
        ['TC-2 complete: all terminal, corroborated',
         ROUND_COMPLETE,
         {roster => $FULL_ROSTER, body => exec_block(state => {all_lenses('no findings')})}],

        ['TC-3 evidence-free: roster present, every lens capture-absent',
         ROUND_EVIDENCE_FREE,
         {roster => $FULL_ROSTER, body => exec_block(state => {all_lenses('capture-absent')})}],

        # The case a `eq 'capture-absent'` token test would have missed. The
        # rule is MEMBERSHIP of the terminal set, not equality with one token.
        ['TC-4 evidence-free: mixed non-terminal states',
         ROUND_EVIDENCE_FREE,
         {roster => $FULL_ROSTER,
          body => exec_block(state => {all_lenses('capture-absent'), Security => 'error'})}],

        # The second case a token test would have missed: the qualified form
        # plan-review.md prescribes.
        ['TC-5 evidence-free: qualified states',
         ROUND_EVIDENCE_FREE,
         {roster => $FULL_ROSTER,
          body => exec_block(state => {all_lenses('capture-absent: no report captured (see log)')})}],

        ['TC-6 evidence-free: roster present, zero sections',
         ROUND_EVIDENCE_FREE,
         {roster => $FULL_ROSTER, body => ''}],

        # THE STATED BOUNDARY. One terminal lens among four capture-absent is
        # PARTIAL and closes: the requirement is a round that produced NO
        # evidence, not one that produced POOR evidence. This is the case an
        # implementer might "fix"; this test is what stops them.
        ['TC-7 partial: one terminal lens among four absent',
         ROUND_PARTIAL,
         {roster => $FULL_ROSTER,
          body => exec_block(state => {all_lenses('capture-absent'),
                                       Security => 'no findings'})}],

        # Orthogonality: `deferred` bars COMPLETE, and nothing else. It does not
        # make an otherwise-evidenced round evidence-free.
        ['TC-8 partial: all terminal but a deferred code review',
         ROUND_PARTIAL,
         {roster => $FULL_ROSTER,
          body => exec_block(state => {all_lenses('no findings')}),
          seal => 'deferred'}],

        # The regression guard for the design's largest correction: membership
        # is satisfied, corroboration is not, so the round is not COMPLETE and
        # the anchor must not advance.
        ['TC-9 partial: all terminal, dangling Report:',
         ROUND_PARTIAL,
         {roster => $FULL_ROSTER,
          body => exec_block(state  => {all_lenses('no findings')},
                             report => {map { $_ => '/nonexistent/report.md' } @ALL_LENSES})}],

        ['TC-10 none: no review content at all',
         ROUND_NONE,
         {body => "Just prose.\n"}],

        # The false-refusal path, and the reason launch evidence requires a
        # **State**: line rather than a section SHAPE.
        ['TC-11 none: stray review-shaped prose, no state line',
         ROUND_NONE,
         {body => "As discussed:\n\n## Security Review\n\n…and so on.\n"}],
    );
    plan tests => 2 * scalar @cases;

    for my $case (@cases) {
        my ($label, $expect, $opt) = @$case;
        my $dir = tempdir(CLEANUP => 1) . '/1-bugfix-fixture';
        make_path($dir);
        my %wf = %$opt;
        my $seal = delete $wf{seal};
        my $f = wf_file($dir, 'f-implementation-exec.md', %wf);
        sealed_disposition($f, $seal) if $seal;
        is(review_round_state($f, undef, 'f'), $expect, $label);
        # Non-regression: the boolean has not moved under any of them.
        is(review_complete($f, undef, 'f') ? 1 : 0,
           ($expect eq ROUND_COMPLETE ? 1 : 0),
           "$label — review_complete agrees");
    }
};

subtest 'TC-12..TC-14: undecidable gates rather than passes' => sub {
    plan tests => 8;

    my $dir = tempdir(CLEANUP => 1);

    my $fenced = wf_file($dir, 'f-fence.md',
                         roster => $FULL_ROSTER,
                         body => exec_block(state => {all_lenses('no findings')})
                               . "```\nnever closed\n");
    is(review_round_state($fenced, undef, 'f'), ROUND_UNDECIDABLE, 'TC-12 unclosed fence');

    # TC-13: an unusable roster is UNDECIDABLE with a diagnostic naming a
    # CLASS. A degrade to the map alone would make malforming the line the way
    # to defeat it.
    my $secret = 'ROSTER-payload-4471';
    my %rosters = (
        'empty'        => '',
        'unknown name' => $secret,
    );
    for my $label (sort keys %rosters) {
        my $f = wf_file($dir, "f-roster-$label.md", roster => $rosters{$label},
                        body => exec_block(state => {all_lenses('no findings')}));
        my @warned;
        local $SIG{__WARN__} = sub { push @warned, $_[0] };
        is(review_round_state($f, undef, 'f'), ROUND_UNDECIDABLE, "TC-13 roster: $label");
        my $all = join '', @warned;
        unlike($all, qr/\Q$secret\E/, "TC-13 roster: $label — the text is never echoed");
    }

    # TC-14: empty, absent and unreadable all arrive as () from _read_lines, and
    # all three must GATE. This is the gate's answer to "the file could not be
    # read", and reading it as clean is the one forbidden direction.
    my $empty = write_file("$dir/f-empty.md", '');
    is(review_round_state($empty, undef, 'f'), ROUND_UNDECIDABLE, 'TC-14 empty file');
    is(review_round_state("$dir/f-absent.md", undef, 'f'), ROUND_UNDECIDABLE,
       'TC-14 absent file');

    my $unreadable = write_file("$dir/f-mode0.md", "x\n");
    chmod 0, $unreadable;
  SKIP: {
        skip 'running as root: mode 0 is still readable', 1 if $> == 0;
        is(review_round_state($unreadable, undef, 'f'), ROUND_UNDECIDABLE,
           'TC-14 unreadable file');
    }
};

subtest 'TC-15: an empty declared lens set is undecidable, never complete' => sub {
    plan tests => 2;

    # TC-A6's successor. The guard is NOT subsumed by the tally: with an empty
    # override and terminal sections recorded, %want would be keys %$states,
    # $full would equal $seen, and the round would newly read COMPLETE — the
    # worst reachable value. It is ordered BEFORE the launch test so it fires
    # whatever shape the fixture has.
    my $dir = tempdir(CLEANUP => 1);
    my $f = wf_file($dir, 'f-implementation-exec.md',
                    roster => $FULL_ROSTER,
                    body => exec_block(state => {all_lenses('no findings')}));

    local $CWF::TaskState::PHASE_LENS_OVERRIDE{f} = [];
    is(review_round_state($f, undef, 'f'), ROUND_UNDECIDABLE,
       'an empty lens set cannot be judged');
    is(review_complete($f, undef, 'f') ? 1 : 0, 0, 'and is certainly not complete');
};

subtest 'TC-267-1: a round in which EVERY reviewer was capture-absent refuses closure' => sub {
    plan tests => 4;

    # Task 267's defect, end to end. `capture-absent` is non-terminal, so the
    # anchor correctly refuses to advance — but nothing stopped the phase being
    # marked Finished and committed. A phase could close having produced no
    # review evidence at all, and the only trace was a stderr line saying the
    # window had stalled.
    my ($repo, $task_dir, $files) = make_repo(
        type => 'feature',
        body_for => sub {
            return '' unless $_[0] =~ /\Af-/;
            return exec_block(state => {map { $_ => 'capture-absent' }
                                        @CWF::TaskState::REVIEW_LENSES});
        },
    );
    my ($f) = grep { /\Af-/ } @$files;
    reviewers_launched_set("$task_dir/$f", [map { lc } @CWF::TaskState::REVIEW_LENSES]);

    my $before = slurp("$task_dir/$f");
    my $head_before = git_out($repo, 'rev-parse', 'HEAD');

    my ($rc, $err) = run_checkpoint($repo, $task_dir, 'f');

    is($rc, 4, 'closure is refused with the documented exit code');
    like($err, qr/the review round produced no evidence/,
         'and the refusal names the condition');
    is(slurp("$task_dir/$f"), $before,
       'the wf file is byte-identical: the gate runs BEFORE the status write');
    is(git_out($repo, 'rev-parse', 'HEAD'), $head_before,
       'and nothing was committed');
};

done_testing();
