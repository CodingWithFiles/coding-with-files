#!/usr/bin/env perl
#
# The closure gate (Task 267).
#
# `review_complete` already refused to ADVANCE the review anchor past a phase
# whose reviewers all came back `capture-absent`. Nothing refused to CLOSE that
# phase: it was marked Finished and committed, and the only trace was a stderr
# line saying the review window had stalled. This file covers the gate that now
# stands between an evidence-free round and closure, the off-record evidence
# marker that is the one documented way past it, and the per-project strictness
# knob that sits above it.
#
# Group C  — the marker (unit)
# Group D  — the digest binding (unit)
# Group E  — the refusal classes and the two enforcement points (integration)
# Group F  — the marker helper (integration)
# Group G  — CWF::WorkflowFiles::phase_letter_of (unit)
# Group H  — the strictness knob (integration; see the note on Group H below)
#
use strict;
use warnings;
use utf8;

use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use File::Copy ();
use FindBin;
use Cwd qw(cwd);
use POSIX ();
use lib "$FindBin::Bin/../.cwf/lib";
use CWF::IO ();
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(sealed_disposition);

use CWF::TaskState qw(
    closure_refusal closure_refusal_explain review_round_state
    off_record_evidence_get off_record_evidence_set reviewers_launched_set
    ROUND_COMPLETE ROUND_EVIDENCE_FREE ROUND_PARTIAL ROUND_NONE ROUND_UNDECIDABLE
    REFUSAL_EVIDENCE_FREE REFUSAL_UNDECIDABLE_FENCE REFUSAL_UNDECIDABLE_ROSTER
    REFUSAL_UNDECIDABLE_HEADING
    REFUSAL_MARKER_UNUSABLE REFUSAL_CONFIGURED_STATE
);
use CWF::WorkflowFiles qw(phase_letter_of);
CWFTest::Fixtures::tap_utf8();

my $CHECKPOINT = "$FindBin::Bin/../.cwf/scripts/command-helpers/cwf-checkpoint-commit";
my $SET_STATUS = "$FindBin::Bin/../.cwf/scripts/command-helpers/cwf-set-status";
my $MARKER     = "$FindBin::Bin/../.cwf/scripts/command-helpers/cwf-mark-off-record-evidence";

# A reason nothing else in the tree could produce, so "the reason is never
# echoed" cannot pass vacuously.
my $SENTINEL_REASON = 'ZZQX-sentinel-reason-do-not-echo';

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
    local $Carp::CarpLevel = 1;    # a failure names the test, not this line
    return CWFTest::Fixtures::must_read_text($path);
}

sub wf_file {
    my ($dir, $name, %opt) = @_;
    my $status = exists $opt{status} ? $opt{status} : 'Backlog';
    my $text = "# Thing - Phase\n\n## Task Reference\n"
             . "- **Task ID**: internal-1\n"
             . ($opt{marker_raw} // '')
             . (defined $opt{roster} ? "- **Reviewers launched**: $opt{roster}\n" : '')
             . "- **Template Version**: 2.1\n\n"
             . ($opt{body} // '')
             . (defined $status ? "\n## Status\n**Status**: $status\n" : "\n");
    return write_file("$dir/$name", $text);
}

my @LENSES = ('Security', 'Best-Practice', 'Improvements', 'Robustness', 'Misalignment');
my $ROSTER = join(',', map { lc } @LENSES);

sub exec_block {
    my (%opt) = @_;
    my $state = $opt{state} || {};
    my $out = '';
    for my $lens (@LENSES) {
        next unless exists $state->{$lens};
        $out .= "## $lens Review\n\n**State**: $state->{$lens}\n\n";
        $out .= "Report: `$opt{report}{$lens}`\n\n" if $opt{report} && $opt{report}{$lens};
    }
    return $out;
}

sub all_of { my ($tok) = @_; return map { $_ => $tok } @LENSES }

# A temp task directory with one wf file in it — enough for every unit-level
# case, which never needs a repo. A parseable `<num>-<type>-<slug>` name rather
# than a bare tempdir, because a disposition record's identity comes from it.
sub scratch_wf {
    my (%opt) = @_;
    my $dir = tempdir(CLEANUP => 1) . '/1-bugfix-fixture';
    make_path($dir);
    return wf_file($dir, ($opt{name} // 'f-implementation-exec.md'), %opt);
}

# ---------------------------------------------------------------------------
# Group C — the marker
# ---------------------------------------------------------------------------

subtest 'TC-16/TC-17: round-trip, and the marker is a single key' => sub {
    plan tests => 5;

    my $f = scratch_wf(roster => $ROSTER, body => exec_block(state => {all_of('capture-absent')}));

    ok(off_record_evidence_set($f, 'reviewers run by hand, see the log'),
       'first write reports a change');
    my ($v, $why) = off_record_evidence_get([split /^/, slurp($f)]);
    ok(defined $v,  'reads back');
    is($why, undef, 'with no failure class');

    off_record_evidence_set($f, 'a different reason entirely');
    my @hits = grep { /^- \*\*Off-record evidence\*\*:/ } split /^/, slurp($f);
    is(scalar @hits, 1, 'exactly one marker line survives a second write');
    like($hits[0], qr/a different reason entirely/, 'and it carries the newer value');
};

subtest 'TC-18: a reason cannot forge a second Task Reference line' => sub {
    plan tests => 4;

    # THE highest-value case here. _task_reference_set forms its line from the
    # value verbatim, so a newline in the reason writes a SECOND physical line
    # into ## Task Reference — and that line can be a well-formed
    # `- **Review Anchor**: <40 hex>`, which advances the review anchor past
    # unreviewed content. No read-side check can catch it: the injected line is
    # not the marker line.
    my $f = scratch_wf(roster => $ROSTER, body => exec_block(state => {all_of('capture-absent')}));
    my $before = slurp($f);

    my $forged = "ok\n- **Review Anchor**: " . ('a' x 40);
    my $died = !eval { off_record_evidence_set($f, $forged); 1 };
    ok($died, 'the whole call is refused');
    like($@, qr/control character/, 'and named for what it is');

    is(slurp($f), $before, 'the file is byte-identical afterwards');
    unlike(slurp($f), qr/Review Anchor/, 'and no anchor line was written');
};

subtest 'TC-19: the rest of the write guard croaks rather than repairing' => sub {
    my @bad = (
        ["a\rb",                      'carriage return'],
        ["a\x00b",                    'NUL'],
        ["a\x1bb",                    'escape'],
        ["a\x{2028}b",                'line separator'],
        ["a\x{2029}b",                'paragraph separator'],
        ['- **Review Anchor**: x',    'a Task Reference key shape'],
        ['   ',                       'whitespace only'],
        ['x' x 201,                   'over 200 characters'],
    );
    plan tests => 2 * scalar @bad;

    for my $case (@bad) {
        my ($reason, $label) = @$case;
        my $f = scratch_wf(roster => $ROSTER,
                           body => exec_block(state => {all_of('capture-absent')}));
        my $before = slurp($f);
        ok(!eval { off_record_evidence_set($f, $reason); 1 }, "croaks on $label");
        is(slurp($f), $before, "and writes nothing for $label");
    }
};

subtest 'TC-20/TC-22: read-side classes name a class, never the text' => sub {
    plan tests => 9;

    # The absent case first: a bare `return`, so BOTH bind to undef. A
    # `return (undef)` would make $why true and every absent marker read as a
    # failure.
    my $clean = scratch_wf();
    my ($v0, $w0) = off_record_evidence_get([split /^/, slurp($clean)]);
    is($v0, undef, 'absent: value is undef');
    is($w0, undef, 'absent: why is undef too');

    my $secret = 'SEKRIT-payload-9931';
    my %cases = (
        '<empty>'                 => "- **Off-record evidence**:\n",
        '<malformed>'             => "- **Off-record evidence**: notadigest $secret\n",
    );
    my @whys;
    for my $class (sort keys %cases) {
        my $f = scratch_wf(marker_raw => $cases{$class});
        my ($v, $w) = off_record_evidence_get([split /^/, slurp($f)]);
        is($v, undef, "$class: no value");
        is($w, $class, "$class: the class is named");
        push @whys, $w;
    }

    # A digest with no reason after it is malformed, not empty — the reason is
    # the one field that makes the exemption auditable.
    my $noreason = scratch_wf(marker_raw => '- **Off-record evidence**: ' . ('a' x 12) . "\n");
    my (undef, $w2) = off_record_evidence_get([split /^/, slurp($noreason)]);
    is($w2, '<malformed>', 'a digest with no reason is malformed');

    # Sited outside ## Task Reference. Reading it as ABSENT would make
    # relocating the line the way to clear a marker's own validation.
    my $out = scratch_wf();
    write_file($out, slurp($out) . "\n## Elsewhere\n- **Off-record evidence**: "
                   . ('a' x 12) . " $secret\n");
    my (undef, $w3) = off_record_evidence_get([split /^/, slurp($out)]);
    is($w3, '<outside Task Reference>', 'a marker outside the section is named as such');

    # The $why values ONLY — not the fixture lines, which of course contain the
    # payload. Getting this wrong makes the assertion look like a real failure.
    my $all_why = join '|', grep { defined } ($w0, $w2, $w3, @whys);
    unlike($all_why, qr/\Q$secret\E/, 'no class ever carries the offending text');
};

subtest 'TC-21: a fenced example of the marker is documentation, not data' => sub {
    plan tests => 2;

    # CwF wf files routinely quote the very contracts they implement. A scanner
    # without the ``` toggle reads the documentation as a record — the exact
    # defect the roster's own reader was fixed for.
    my $f = scratch_wf(body => "Example:\n\n```\n- **Off-record evidence**: "
                             . ('b' x 12) . " quoted\n```\n");
    my ($v, $w) = off_record_evidence_get([split /^/, slurp($f)]);
    is($v, undef, 'a fenced marker is not read as a value');
    is($w, undef, 'and not as an out-of-section one either');
};

# ---------------------------------------------------------------------------
# Group D — the digest binding
# ---------------------------------------------------------------------------

subtest 'TC-23/TC-25: a marker validates on the file it was recorded against' => sub {
    plan tests => 2;

    my $f = scratch_wf(roster => $ROSTER, body => exec_block(state => {all_of('capture-absent')}));
    is(closure_refusal($f, 'f'), REFUSAL_EVIDENCE_FREE, 'unmarked: the floor refuses');

    off_record_evidence_set($f, $SENTINEL_REASON);
    # This is also the assertion that the digest EXCLUDES the marker's own line:
    # if it did not, recording a marker would invalidate it in the same breath.
    is(closure_refusal($f, 'f'), undef, 'marked: the round may close');
};

subtest 'TC-24: any later edit invalidates the marker' => sub {
    plan tests => 2;

    # The case a digest over the LENS STATES could not have caught: those are
    # constant across every evidence-free round of a fixed roster, which is the
    # only case the digest is ever consulted in. A states digest would have made
    # a marker a standing exemption.
    my $f = scratch_wf(roster => $ROSTER, body => exec_block(state => {all_of('capture-absent')}));
    off_record_evidence_set($f, $SENTINEL_REASON);
    is(closure_refusal($f, 'f'), undef, 'valid before the edit');

    write_file($f, slurp($f) . "\nan unrelated later edit\n");
    is(closure_refusal($f, 'f'), REFUSAL_MARKER_UNUSABLE,
       'and stale after it — a marker is effectively single-use');
};

subtest 'TC-26: a marker recorded for one phase does not carry to another' => sub {
    plan tests => 2;

    # The marker is bound to the FILE, and each phase has its own file, so the
    # binding is per-phase by construction. Asserted rather than argued.
    my $dir = tempdir(CLEANUP => 1);
    my $f = wf_file($dir, 'f-implementation-exec.md',
                    roster => $ROSTER, body => exec_block(state => {all_of('capture-absent')}));
    my $g = wf_file($dir, 'g-testing-exec.md',
                    roster => 'security,best-practice',
                    body => exec_block(state => {Security => 'capture-absent',
                                                 'Best-Practice' => 'capture-absent'}));
    off_record_evidence_set($f, $SENTINEL_REASON);

    is(closure_refusal($f, 'f'), undef, 'f is marked and may close');
    is(closure_refusal($g, 'g'), REFUSAL_EVIDENCE_FREE, 'g is untouched by it');
};

# ---------------------------------------------------------------------------
# Group E — the refusal classes, and the two enforcement points
# ---------------------------------------------------------------------------

subtest 'TC-27: every refusal class produces a distinct, non-empty message' => sub {
    my @classes = (REFUSAL_EVIDENCE_FREE, REFUSAL_UNDECIDABLE_FENCE,
                   REFUSAL_UNDECIDABLE_ROSTER, REFUSAL_UNDECIDABLE_HEADING,
                   REFUSAL_MARKER_UNUSABLE, REFUSAL_CONFIGURED_STATE);
    plan tests => scalar(@classes) + 1;

    # The `use constant` hash-key trap fails EXACTLY here: a table written with
    # bare constant names keys on the literal name, every lookup misses, and the
    # result is an empty warn beside a correct exit code — indistinguishable
    # from a silent success.
    my %seen;
    for my $class (@classes) {
        my $msg = closure_refusal_explain($class, {token => 'findings', where => 'Security'});
        ok(length($msg) > 20 && $msg !~ /unrecognised class/,
           "$class has a real message");
        $seen{$msg}++;
    }
    is(scalar keys %seen, scalar @classes, 'and all are distinct');
};

subtest 'TC-28/TC-33/TC-34: cwf-set-status is the second enforcement point' => sub {
    plan tests => 9;

    my ($repo, $task_dir, $files) = make_repo();
    my ($f) = grep { /\Af-/ } @$files;
    my $path = "$task_dir/$f";
    wf_file($task_dir, $f, roster => $ROSTER,
            body => exec_block(state => {all_of('capture-absent')}));
    my $before = slurp($path);

    # Gated: a TERMINAL transition on an evidence-free round.
    my ($rc, $err) = run($repo, $SET_STATUS, $path, 'Finished');
    is($rc, 4, 'a terminal transition is refused');
    like($err, qr/refusing to set 'Finished'/, 'and says so');
    is(slurp($path), $before, 'the file is byte-identical: the gate is PRE-write');

    # Pass-through 1: a non-terminal new status is not a closure.
    my ($rc2) = run($repo, $SET_STATUS, $path, 'In Progress');
    is($rc2, 0, 'a non-terminal status passes through');
    like(slurp($path), qr/\*\*Status\*\*: In Progress/, 'and is actually written');

    # Pass-through 2: a basename that yields no phase letter.
    my $odd = write_file("$task_dir/notes.md", "# n\n\n## Status\n**Status**: Backlog\n");
    my ($rc3) = run($repo, $SET_STATUS, $odd, 'Finished');
    is($rc3, 0, 'a non-phase-shaped name passes through unjudged');

    # Pass-through 3: THE CONTAINMENT CASE. status_set is confined by file
    # CONTENT, not by path, so without this test any file anywhere named
    # `f-*.md` with a **Status**: line would be judged — a new failure on a path
    # that works today.
    my $outside = wf_file($repo, 'f-implementation-exec.md', roster => $ROSTER,
                          body => exec_block(state => {all_of('capture-absent')}));
    my ($rc4, $err4) = run($repo, $SET_STATUS, $outside, 'Finished');
    is($rc4, 0, 'a phase-shaped file OUTSIDE a task directory passes through');
    unlike($err4, qr/refusing/, 'and is not judged at all');
    like(slurp($outside), qr/\*\*Status\*\*: Finished/, 'its status is written as before');
};

subtest 'TC-29/TC-30/TC-31: a marked round closes, and the anchor does NOT advance' => sub {
    plan tests => 6;

    my ($repo, $task_dir, $files) = make_repo();
    my ($f) = grep { /\Af-/ } @$files;
    wf_file($task_dir, $f, roster => $ROSTER,
            body => exec_block(state => {all_of('capture-absent')}));
    off_record_evidence_set("$task_dir/$f", $SENTINEL_REASON);

    my ($rc, $err, $out) = run($repo, $CHECKPOINT, $task_dir, 'f', 'because',
                               '--co-developed-by=Test Model test-model');
    is($rc, 0, 'a marked round closes');
    like(slurp("$task_dir/$f"), qr/\*\*Status\*\*: Finished/, 'and is recorded Finished');

    # THE most important non-regression assertion here. The marker clears the
    # CLOSURE gate. It says nothing about whether the review happened, so the
    # anchor must still refuse to advance — otherwise a marker would drop the
    # phase's content out of every later reviewer's window, which is the exact
    # harm the anchor exists to prevent.
    my ($idx) = grep { $files->[$_] eq $f } 0 .. $#$files;
    my $next = $files->[$idx + 1];
    if (defined $next) {
        unlike($err, qr/this phase's checkpoint/,
               'the anchor is NOT advanced to this checkpoint');
    }
    else {
        pass('no successor to anchor into');
    }

    unlike($err, qr/\Q$SENTINEL_REASON\E/, 'the reason is not echoed on stderr');
    unlike($out, qr/\Q$SENTINEL_REASON\E/, 'nor on stdout');

    # And the refusal messages do not echo it either.
    my $msg = closure_refusal_explain(REFUSAL_MARKER_UNUSABLE, {class => '<stale>'});
    unlike($msg, qr/\Q$SENTINEL_REASON\E/, 'nor does any refusal message');
};

subtest 'TC-52: closure_refusal\'s two contexts agree on the class' => sub {
    plan tests => 4;

    # The module now has two context-sensitive returns and previously tested one
    # (TC-22 covers off_record_evidence_get). A dual-context return earns its
    # keep here — the detail hash carries what a message needs — but it has to
    # be asserted rather than assumed.
    my $f = scratch_wf(roster => $ROSTER, body => exec_block(state => {all_of('capture-absent')}));

    my $scalar = closure_refusal($f, 'f');
    my ($class, $detail) = closure_refusal($f, 'f');
    is($scalar, REFUSAL_EVIDENCE_FREE, 'scalar context yields the class');
    is($class,  REFUSAL_EVIDENCE_FREE, 'list context agrees');
    is(ref $detail, 'HASH', 'and carries the detail a message needs');
    is_deeply($detail->{roster}, [@LENSES], 'here, the roster the phase recorded');
};

subtest 'TC-32: a thrown closure_refusal is a refusal, not an escape' => sub {
    plan tests => 3;

    # NOT reachable from either enforcement point today: cwf-checkpoint-commit
    # validates $letter from @ARGV before it gets here, and cwf-set-status only
    # calls the gate when phase_letter_of returned a letter. Both wrap the call
    # anyway, so a croak from a future caller — or from a change inside the
    # module — refuses with exit 4 rather than escaping as an uncaught die with
    # a library-worded message and a different code. The croak itself is what is
    # assertable, and it is asserted.
    my $f = scratch_wf();
    ok(!eval { closure_refusal($f, 'k'); 1 }, 'an invalid phase letter croaks');
    like($@, qr/phase letter a-j/, 'with the caller-contract message');
    ok(!eval { closure_refusal($f, undef); 1 }, 'and so does a missing one');
};

subtest 'TC-35: cwf-set-status adds no subprocess of its own' => sub {
    plan tests => 2;

    # A grep-shaped assertion, and stated as such: the claim is about this
    # script's own source, which is where the constraint lives.
    my $src = slurp($SET_STATUS);
    unlike($src, qr/^use CWF::Common/m, 'it imports no CWF::Common');
    # Code only: a backtick in a comment or POD is prose, and matching it here
    # would make this assertion fire on documentation.
    my @code = grep { !/^\s*#/ } split /^/, $src;
    unlike(join('', @code), qr/\b(?:system|exec|qx)\s*[(\/{]|`[^`]*`/,
           'and spawns nothing');
};

# ---------------------------------------------------------------------------
# Group F — the marker helper
# ---------------------------------------------------------------------------

subtest 'TC-36: the helper refuses on any round that is not evidence-free' => sub {
    my %rounds = (
        ROUND_COMPLETE() => exec_block(state => {all_of('no findings')}),
        ROUND_PARTIAL()  => exec_block(state => {all_of('capture-absent'),
                                                 Security => 'no findings'}),
        ROUND_NONE()     => '',
    );
    plan tests => 2 * scalar keys %rounds;

    # This message is the ONLY consumer of ROUND_PARTIAL and ROUND_NONE, so it
    # is also their reachability case.
    for my $expect (sort keys %rounds) {
        my $dir = tempdir(CLEANUP => 1);
        my $f = wf_file($dir, 'f-implementation-exec.md',
                        ($expect eq ROUND_NONE() ? () : (roster => $ROSTER)),
                        body => $rounds{$expect});
        my ($rc, $err) = run($dir, $MARKER, "--file=$f", '--phase=f',
                             "--reason=$SENTINEL_REASON");
        is($rc, 1, "refuses on a $expect round");
        like($err, qr/\Q$expect\E/, "and names the state ($expect)");
    }
};

subtest 'TC-37/TC-38: both outcomes are distinct, and usage errors are refused' => sub {
    plan tests => 8;

    my $dir = tempdir(CLEANUP => 1);
    my $f = wf_file($dir, 'f-implementation-exec.md', roster => $ROSTER,
                    body => exec_block(state => {all_of('capture-absent')}));

    my ($rc, $err, $out) = run($dir, $MARKER, "--file=$f", '--phase=f',
                               "--reason=$SENTINEL_REASON");
    is($rc, 0, 'records on an evidence-free round');
    like($out, qr/\brecorded off-record evidence marker\b/, 'and says so');

    my ($rc2, $err2, $out2) = run($dir, $MARKER, "--file=$f", '--phase=f',
                                  "--reason=$SENTINEL_REASON");
    is($rc2, 0, 'a second run succeeds');
    like($out2, qr/already recorded/, 'and is distinguishable from the first');

    unlike("$out$err$out2$err2", qr/\Q$SENTINEL_REASON\E/,
           'neither outcome echoes the reason');

    my ($u1) = run($dir, $MARKER, '--phase=f', "--reason=$SENTINEL_REASON");
    is($u1, 1, 'missing --file is a usage error');
    my ($u2) = run($dir, $MARKER, "--file=$f", '--phase=f');
    is($u2, 1, 'missing --reason is a usage error');
    my ($u3) = run($dir, $MARKER, "--file=$dir/nope.md", '--phase=f', '--reason=x');
    is($u3, 1, 'a non-existent file is refused');
};

# ---------------------------------------------------------------------------
# Group G — phase_letter_of
# ---------------------------------------------------------------------------

subtest 'TC-39: phase_letter_of' => sub {
    plan tests => 24;

    for my $l ('a' .. 'j') {
        is(phase_letter_of("$l-some-phase.md"), $l, "$l- with .md");
        is(phase_letter_of("$l-some-phase"),    $l, "$l- without .md");
    }
    is(phase_letter_of('k-nope.md'),   undef, 'a letter outside a-j');
    is(phase_letter_of('README.md'),   undef, 'a non-phase-shaped name');
    is(phase_letter_of('dir/f-x.md'),  undef, 'a name with a path separator');
    is(phase_letter_of(undef),         undef, 'undef in, undef out');
};

# ---------------------------------------------------------------------------
# Group H — the strictness knob
#
# EVERY case here runs the enforcement point as a SUBPROCESS, including the ones
# e- lists as unit cases. CWF::WorkflowFiles::load_config caches the parsed
# document in a file-scope `my`, so an in-process test cannot present a second
# config to a second case — the first config read would be the only one the
# whole test file ever saw. A fresh process per case is the only way to vary it.
# ---------------------------------------------------------------------------

sub with_config {
    my ($repo, $json) = @_;
    return write_file("$repo/implementation-guide/cwf-project.json", $json);
}

sub knob { return '{"workflow":{"closure":{"refuse-on-states":' . $_[0] . '}}}' . "\n" }

# A round that closes by DEFAULT — all lenses terminal — so anything that
# refuses here refuses because of the knob and nothing else.
sub closing_repo {
    my (%state) = @_;
    my ($repo, $task_dir, $files) = make_repo();
    my ($f) = grep { /\Af-/ } @$files;
    wf_file($task_dir, $f, roster => $ROSTER,
            body => exec_block(state => {all_of('no findings'), %state}));
    return ($repo, $task_dir, "$task_dir/$f");
}

subtest 'TC-40b: one bad entry costs that entry, not the whole policy' => sub {
    plan tests => 6;

    # THE most likely operator error on this key, and the wholesale degrade the
    # design first specified was fail-open on it: `["findings","not-a-state"]`
    # would have silently stopped refusing on `findings` too, leaving a project
    # that HAS configured strictness quietly back at the floor. Per-entry is
    # strictly stricter and costs nothing.
    for my $bad ('["findings","not-a-state"]', '["findings",42]') {
        my ($repo, $task_dir, $f) = closing_repo(Security => 'findings');
        with_config($repo, knob($bad));
        my ($rc, $err) = run($repo, $SET_STATUS, $f, 'Finished');
        is($rc, 4, "the valid entry still refuses despite $bad");
        like($err, qr/entry 1 /, 'and the diagnostic names the entry INDEX');
        # Naming the index is what makes the warning actionable; naming the
        # VALUE would breach the rule that config text is echoed only after it
        # has passed validation — and this text is exactly what failed it.
        unlike($err, qr/not-a-state/, 'never the offending value');
    }
};

subtest 'TC-40: the default, and every malformed value, degrades to the floor' => sub {
    my @configs = (
        ['{}',                            'the key absent'],
        [knob('[]'),                      'an empty list'],
        [knob('"findings"'),              'a non-array'],
        [knob('[42]'),                    'a non-string entry'],
        [knob('["nonsense"]'),            'an unknown token'],
        [knob('["no findings"]'),         '"no findings", which is not a value'],
    );
    plan tests => 2 * scalar @configs;

    for my $case (@configs) {
        my ($json, $label) = @$case;

        # 1. an all-terminal round still closes (the knob adds nothing)
        my ($r1, $d1, $f1) = closing_repo();
        with_config($r1, $json);
        my ($rc1) = run($r1, $SET_STATUS, $f1, 'Finished');
        is($rc1, 0, "closes as today with $label");

        # 2. AND THE FLOOR STILL REFUSES. A degrade that took the floor with it
        #    would turn a malformed config into a disabled gate.
        my ($r2, $d2, $files2) = make_repo();
        my ($f) = grep { /\Af-/ } @$files2;
        wf_file($d2, $f, roster => $ROSTER,
                body => exec_block(state => {all_of('capture-absent')}));
        with_config($r2, $json);
        my ($rc2) = run($r2, $SET_STATUS, "$d2/$f", 'Finished');
        is($rc2, 4, "and the floor still refuses with $label");
    }
};

subtest 'TC-41: an unparseable cwf-project.json warns and holds the floor' => sub {
    plan tests => 3;

    # NOT a malformed value — a file that does not parse at all. load_config
    # wraps decode_json in a bare eval and returns undef, so without the
    # file-present probe this is indistinguishable from an unconfigured project
    # and "degrades loudly" would be an overclaim.
    my ($repo, $task_dir, $files) = make_repo();
    my ($f) = grep { /\Af-/ } @$files;
    wf_file($task_dir, $f, roster => $ROSTER,
            body => exec_block(state => {all_of('capture-absent')}));
    with_config($repo, "{ this is not json\n");

    my ($rc, $err) = run($repo, $SET_STATUS, "$task_dir/$f", 'Finished');
    is($rc, 4, 'the floor still refuses');

    # And on a round the floor would let through, the diagnostic is what tells
    # the operator their configured strictness is not in force.
    my ($r2, $d2, $f2) = closing_repo();
    with_config($r2, "{ this is not json\n");
    my ($rc2, $err2) = run($r2, $SET_STATUS, $f2, 'Finished');
    is($rc2, 0, 'a clean round still closes');
    like($err2, qr/cwf-project\.json could not be read/,
         'and the silent degrade is made loud');
};

subtest 'TC-42/TC-43/TC-44: the match rule is the corpus, not a colon split' => sub {
    my @qualifiers = ('', ' — see below', '. see below', ', see below',
                      ' (see below)', ' -> see below');
    plan tests => scalar(@qualifiers) + 3;

    for my $q (@qualifiers) {
        # TC-43's shape throughout: a MIXED round, one lens bare-terminal and one
        # qualified. A colon split would have read `findings — …` as an unknown
        # token and closed it.
        my ($repo, $task_dir, $f) = closing_repo(Security => "findings$q");
        with_config($repo, knob('["findings"]'));
        my ($rc) = run($repo, $SET_STATUS, $f, 'Finished');
        is($rc, 4, "refuses on 'findings$q'");
    }

    # `findings` must NOT match `no findings` — it is not a prefix of it, and
    # this is the assertion that keeps it that way.
    my ($r2, $d2, $f2) = closing_repo();
    with_config($r2, knob('["findings"]'));
    my ($rc2) = run($r2, $SET_STATUS, $f2, 'Finished');
    is($rc2, 0, "'findings' does not match 'no findings'");

    my ($r3, $d3, $f3) = closing_repo();
    write_file($f3, slurp($f3) =~ s/\*\*State\*\*: no findings/**State**: no findings — all clear/r);
    with_config($r3, knob('["findings"]'));
    my ($rc3) = run($r3, $SET_STATUS, $f3, 'Finished');
    is($rc3, 0, "nor a QUALIFIED 'no findings — …'");

    # Case and surrounding whitespace in the CONFIG resolve identically.
    my ($r4, $d4, $f4) = closing_repo(Security => 'findings');
    with_config($r4, knob('["  FiNdInGs  "]'));
    my ($rc4) = run($r4, $SET_STATUS, $f4, 'Finished');
    is($rc4, 4, 'config entries are trimmed and case-folded');
};

subtest 'TC-45: capture-absent is configurable, which is the point of admitting it' => sub {
    plan tests => 2;

    # Four clean lenses plus one capture-absent is PARTIAL, and partial closes.
    # That is Task 239's failure mode at one-lens granularity, and before
    # `capture-absent` was admitted to the vocabulary it was both the default
    # behaviour and inexpressible.
    my ($repo, $task_dir, $f) = closing_repo(Misalignment => 'capture-absent');
    my ($rc) = run($repo, $SET_STATUS, $f, 'Finished');
    is($rc, 0, 'it closes by default — the stated boundary');

    my ($r2, $d2, $f2) = closing_repo(Misalignment => 'capture-absent');
    with_config($r2, knob('["capture-absent"]'));
    my ($rc2) = run($r2, $SET_STATUS, $f2, 'Finished');
    is($rc2, 4, 'and a project that wants it refused can say so');
};

subtest 'TC-46: `deferred` matches the heading, which is where it lives' => sub {
    plan tests => 3;

    # `deferred` is never a LENS state: both exec SKILLs write it under
    # `## Changeset Review — Code (Deferred)`, a heading that does not end in
    # " Review" and so is never collected as one. Without the heading clause the
    # token is dead and the over-cap case — the one an operator configuring it
    # means — still closes.
    my ($repo, $task_dir, $f) = closing_repo();
    sealed_disposition($f, 'deferred');
    my ($rc) = run($repo, $SET_STATUS, $f, 'Finished');
    is($rc, 0, 'the heading alone does not refuse by default');

    my ($r2, $d2, $f2) = closing_repo();
    sealed_disposition($f2, 'deferred');
    with_config($r2, knob('["deferred"]'));
    my ($rc2, $err2) = run($r2, $SET_STATUS, $f2, 'Finished');
    is($rc2, 4, 'and refuses when configured');
    like($err2, qr/Changeset Review/, 'naming the heading, not a lens');
};

subtest 'TC-46b: the halt bars the ROUND, which is what holds the anchor' => sub {
    plan tests => 4;

    # WHAT THE BAR IS, stated because it is easy to assume the stronger one: a
    # `(Halted)` or `(Deferred)` section does NOT refuse closure at the floor —
    # it bars ROUND_COMPLETE, which is what makes `review_complete` false and so
    # stops `cwf-checkpoint-commit` advancing the successor's review anchor.
    # That is the loop this task removes, and the reason D2's provisional
    # `(Halted)` bar had to exist: without it an ignored halt reads COMPLETE and
    # the anchor advances over code no reviewer ever saw.
    my %round;
    for my $qualifier (qw(Halted Deferred Waived)) {
        my ($repo, $task_dir, $f) = closing_repo();
        sealed_disposition($f, lc $qualifier);
        $round{$qualifier} = review_round_state($f, $repo, 'f');
    }

    isnt($round{Halted},   ROUND_COMPLETE, 'a halt bars ROUND_COMPLETE');
    isnt($round{Deferred}, ROUND_COMPLETE, 'so does a deferral, as before');
    # Asserted directly rather than inferred from the two that do bar: the
    # waiver's whole point is that it advances the anchor once, so that a
    # decision already taken is not re-charged to every later phase.
    is($round{Waived}, ROUND_COMPLETE,
       'a WAIVER does not — the asymmetry the route table rests on');

    # And a project that configures `deferred` is never told a halt is a
    # deferral: the halt refuses first, in its own words, whatever the round
    # (Task 275.1). The configured token never meets a halted record.
    my ($r2, $d2, $f2) = closing_repo();
    sealed_disposition($f2, 'halted');
    with_config($r2, knob('["deferred"]'));
    my ($rc2, $err2) = run($r2, $SET_STATUS, $f2, 'Finished');
    like($err2, qr/code review is HALTED/,
         'the halt refuses as a halt, not as the configured deferral');
};

subtest 'TC-46d: with NO lens evidence, the disposition IS the round' => sub {
    plan tests => 11;

    # An over-cap breach now runs NO reviewer at all — not even on the docs — so
    # a breached phase legitimately has zero lens sections. The question "what
    # happened to this review?" is then answered by the record the owner wrote.
    # The three answers are the three round states, and they are not
    # interchangeable.
    my $mk = sub {
        my ($qualifier) = @_;
        my ($repo, $task_dir, $files) = make_repo();
        my ($f) = grep { /\Af-/ } @$files;
        # NO exec_block: no lens sections at all, which is the shape a halted
        # phase actually has.
        wf_file($task_dir, $f, roster => $ROSTER, body => '');
        my $p = "$task_dir/$f";
        sealed_disposition($p, lc $qualifier) if $qualifier;
        return ($repo, $p);
    };

    my ($r0, $f0) = $mk->(undef);
    is(review_round_state($f0, $r0, 'f'), ROUND_EVIDENCE_FREE,
       'no sections and no record is evidence-free, as before');

    my ($rh, $fh) = $mk->('Halted');
    is(review_round_state($fh, $rh, 'f'), ROUND_EVIDENCE_FREE,
       'a HALT is evidence-free — nobody has decided yet');
    my ($rch, $errh) = run($rh, $SET_STATUS, $fh, 'Finished');
    is($rch, 4, '...so the phase cannot close. That is the point of the halt');

    # THE REFUSAL IS ADDRESSED TO A HUMAN, THROUGH AN AGENT. Its reader is
    # almost always a model, and the one thing it must not do is find a way
    # onward — so the message says a person has to take over, names the four
    # routes, and names the ways round it that are NOT available.
    like($errh, qr/human needs to step in/, 'the refusal asks for a human');
    unlike($errh, qr/changeset-review-capture\.log/,
           'and does NOT send it to the capture log — no capture failed, so'
         . ' there is nothing there to find');
    unlike($errh, qr/cwf-mark-off-record-evidence/,
           'nor offer the marker, which cannot clear a halt: the marker is for a'
         . ' round that happened off the record, this is one that did not happen');
    like($errh, qr/hand-roll a commit/, 'it forecloses the obvious workaround');
    like($errh, qr/cwf-record-code-review-disposition/,
         'and names the command that actually resolves it');

    my ($rd, $fd) = $mk->('Deferred');
    is(review_round_state($fd, $rd, 'f'), ROUND_PARTIAL,
       'a DEFERRAL is partial: decided, so it closes; the anchor is held');

    # THE WAIVER MUST REACH COMPLETE. `review_complete` is what lets the
    # checkpoint advance the anchor, and a waiver that did not advance it would
    # leave this code inside the next phase's window — which breaches, halts,
    # and is waived again. That is the deferral loop, re-entered through the
    # other door.
    my ($rw, $fw) = $mk->('Waived');
    is(review_round_state($fw, $rw, 'f'), ROUND_COMPLETE,
       'a WAIVER is complete, so the anchor advances and the decision is taken once');
    my ($rcw) = run($rw, $SET_STATUS, $fw, 'Finished');
    is($rcw, 0, '...and the phase closes');
};

subtest 'TC-46e: a record never overrides a round that DID produce evidence' => sub {
    plan tests => 2;

    # The clause above is reached only when no lens carried a terminal state.
    # If it were not, a `(Waived)` record would be able to promote a round with
    # real `findings` to COMPLETE — a disposition overriding a reviewer.
    my ($repo, $task_dir, $f) = closing_repo(Security => 'findings');
    sealed_disposition($f, 'waived');
    with_config($repo, knob('["findings"]'));
    my ($rc) = run($repo, $SET_STATUS, $f, 'Finished');
    is($rc, 4, 'a waiver does not suppress a lens finding');

    my ($r2, $d2, $f2) = closing_repo(Security => 'capture-absent');
    sealed_disposition($f2, 'waived');
    isnt(review_round_state($f2, $r2, 'f'), ROUND_EVIDENCE_FREE,
         'and a round with four terminal lenses is judged on those, not the record');
};

subtest 'TC-46c: `waived` is a knob with a clause, not a knob alone' => sub {
    plan tests => 2;

    # A vocabulary entry without its own predicate clause accepts the setting
    # and then never fires: `## Changeset Review — Code (Waived)` is not a lens
    # heading, so the generic lens loop can never see it. That is a fail-open on
    # a security gate's configuration, and it is why `deferred` needed a clause.
    my ($repo, $task_dir, $f) = closing_repo();
    sealed_disposition($f, 'waived');
    with_config($repo, knob('["waived"]'));
    my ($rc, $err) = run($repo, $SET_STATUS, $f, 'Finished');
    is($rc, 4, 'a project that wants waivers refused can say so');
    like($err, qr/\(Waived\)/, 'and the message names where it looked');
};

# ---------------------------------------------------------------------------
# Task 275.1 — the halt refuses in every round shape; the record must verify
# ---------------------------------------------------------------------------

subtest '275.1 TC-12: a halt refuses closure in every round shape' => sub {
    plan tests => 9;

    my %shape = (
        partial  => scratch_wf(roster => $ROSTER,
                               body => exec_block(state => {all_of('no findings'),
                                                            Security => 'capture-absent'})),
        none     => scratch_wf(body => "Nothing review-shaped.\n"),
        complete => scratch_wf(roster => $ROSTER,
                               body => exec_block(state => {all_of('no findings')})),
    );
    # Controls first: without the halt, each of these closes.
    is(closure_refusal($shape{$_}, 'f'), undef, "control: the $_ round closes")
        for qw(partial none complete);

    for my $name (qw(partial none complete)) {
        sealed_disposition($shape{$name}, 'halted');
        is(closure_refusal($shape{$name}, 'f'), 'code-review-halted',
           "with a halt, the $name round is refused as halted");
    }

    # Both enforcement points refuse, exit 4, and write nothing.
    my ($repo, $task_dir, $f) = closing_repo(Security => 'capture-absent');
    sealed_disposition($f, 'halted');
    my $before = slurp($f);
    my ($rc) = run($repo, $SET_STATUS, $f, 'Finished');
    is($rc, 4, 'cwf-set-status refuses a partial round carrying a halt');
    is(slurp($f), $before, '...and writes nothing');
    my ($rc2) = run($repo, $CHECKPOINT, $task_dir, 'f', 'because',
                    '--co-developed-by=Test Model test-model');
    is($rc2, 4, 'cwf-checkpoint-commit refuses it too');
};

subtest '275.1 TC-13: the refusal order' => sub {
    plan tests => 3;

    my $fence = scratch_wf(roster => $ROSTER,
                           body => exec_block(state => {all_of('no findings')}));
    sealed_disposition($fence, 'halted');
    write_file($fence, slurp($fence) . "\n```\nan unclosed fence\n");
    is(closure_refusal($fence, 'f'), REFUSAL_UNDECIDABLE_FENCE,
       'an unclosed fence answers before the halt');

    my $edited = scratch_wf(roster => $ROSTER,
                            body => exec_block(state => {all_of('no findings')}));
    sealed_disposition($edited, 'halted');
    my $t = slurp($edited);
    $t =~ s/production 1200/production 12/ or die 'fixture';
    write_file($edited, $t);
    my ($class, $detail) = closure_refusal($edited, 'f');
    is($class, 'disposition-unverified', 'an edited halt answers as unverified');
    my $msg = closure_refusal_explain($class, $detail);
    ok($msg =~ /<digest mismatch>/ && $msg =~ /--halt/,
       'and the message names the class and the re-halt route');
};

subtest '275.1 TC-18/TC-19: (Reviewed) is not evidence, not a bar, not a waiver' => sub {
    plan tests => 6;

    my ($repo, $task_dir, $f) = closing_repo();
    sealed_disposition($f, 'reviewed');
    is(review_round_state($f, $repo, 'f'), ROUND_COMPLETE,
       'a complete round with (Reviewed) is complete — it bars nothing');
    is(closure_refusal($f, 'f'), undef, '...and closes');

    my ($r2, $d2, $f2) = closing_repo(Security => 'capture-absent');
    sealed_disposition($f2, 'reviewed');
    is(review_round_state($f2, $r2, 'f'), ROUND_PARTIAL,
       'a partial round with (Reviewed) is partial');

    my ($r3, $d3, $files) = make_repo();
    my ($name) = grep { /\Af-/ } @$files;
    wf_file($d3, $name, roster => $ROSTER, body => '');
    sealed_disposition("$d3/$name", 'reviewed');
    is(closure_refusal("$d3/$name", 'f'), REFUSAL_EVIDENCE_FREE,
       'and with no lens evidence it is refused evidence-free — it is not evidence');

    my ($r4, $d4, $f4) = closing_repo();
    sealed_disposition($f4, 'reviewed');
    with_config($r4, knob('["waived","deferred"]'));
    my ($rc4) = run($r4, $SET_STATUS, $f4, 'Finished');
    is($rc4, 0, 'configured `waived` and `deferred` do not match (Reviewed)');

    my $src = slurp("$FindBin::Bin/../.cwf/lib/CWF/TaskState.pm");
    my ($vocab) = $src =~ /my %REFUSE_VOCABULARY = map \{ \$_ => 1 \}\s*\(([^)]*)\)/;
    unlike($vocab // 'reviewed', qr/reviewed|halted/,
           'and the refuse-on-states vocabulary names neither reviewed nor halted');
};

subtest 'TC-47: the domain is the denominator, NOT the roster' => sub {
    plan tests => 1;

    # If this only refuses with a roster present, deleting one line is a silent
    # off switch — an absent roster returns the normal, non-diagnostic empty
    # state, so nothing else would fire. That is the one-command bypass the
    # gate's design refused to accept anywhere else.
    my ($repo, $task_dir, $files) = make_repo();
    my ($f) = grep { /\Af-/ } @$files;
    wf_file($task_dir, $f,    # NO roster line at all
            body => exec_block(state => {all_of('no findings'), Security => 'findings'}));
    with_config($repo, knob('["findings"]'));
    my ($rc) = run($repo, $SET_STATUS, "$task_dir/$f", 'Finished');
    is($rc, 4, 'the knob refuses with the roster line absent');
};

subtest 'TC-48/TC-49: the diagnostic, and what a marker does not clear' => sub {
    plan tests => 5;

    my $qualifier = 'QQ-lens-qualifier-sentinel';
    my ($repo, $task_dir, $f) = closing_repo(Security => "findings — $qualifier");
    with_config($repo, knob('["findings"]'));
    my ($rc, $err) = run($repo, $SET_STATUS, $f, 'Finished');

    is($rc, 4, 'configured-state is reachable');
    like($err, qr/Security/, 'the message names the lens');
    like($err, qr/workflow\.closure\.refuse-on-states \(findings\)/,
         'and the token and its key');
    unlike($err, qr/\Q$qualifier\E/,
           'but never the lens\'s recorded qualifier — that is model-written');

    # TC-49: the marker clears the EVIDENCE-FREE floor case and nothing else.
    # Otherwise the owner's own configured strictness would be clearable by the
    # very self-certification it was set to constrain.
    my ($r2, $d2, $f2) = closing_repo(Security => 'findings');
    with_config($r2, knob('["findings"]'));
    # Written directly: the helper legitimately refuses to mark a non-
    # evidence-free round, so the marker is planted to prove the GATE ignores it
    # rather than to prove the helper can be talked into it.
    off_record_evidence_set($f2, $SENTINEL_REASON);
    my ($rc2) = run($r2, $SET_STATUS, $f2, 'Finished');
    is($rc2, 4, 'a valid marker does not clear a configured-state refusal');
};

subtest 'TC-53: the knob is read from the process cwd, not from the wf file' => sub {
    plan tests => 3;

    # CHARACTERISATION, not a guard. `b-` NFR4 recorded threat category (d)
    # (ambient process input reaching a security-critical decision) as "not
    # applicable" — true when it was written, and superseded by D9: the knob
    # reaches `load_config`, whose search path ends in three CWD-RELATIVE names
    # that are pushed unconditionally, with no git root required. So the
    # strictness list can come from any directory holding a `cwf-project.json`,
    # not merely from another repository.
    #
    # `cwf-set-status` is the reachable caller precisely because of the property
    # TC-35 asserts: it spawns no git, so given an absolute path it never
    # anchors itself anywhere. Recorded here so the config-tiering task designs
    # for "any cwd" rather than for "repository-to-repository trust".
    #
    # Direction, so this is not read as more than it is: a wrong-source read can
    # only lose configured strictness or ADD a refusal. It can never close a
    # round the floor would refuse — which is why this is characterised rather
    # than guarded.
    my ($repo, $task_dir, $files) = make_repo();
    my ($f) = grep { /\Af-/ } @$files;
    wf_file($task_dir, $f, roster => $ROSTER,
            body => exec_block(state => {all_of('no findings'), Security => 'findings'}));
    # The wf file's OWN repo says nothing about strictness.
    with_config($repo, '{}');

    my $stray = tempdir(CLEANUP => 1);
    write_file("$stray/cwf-project.json", knob('["findings"]'));

    my ($rc) = run($stray, $SET_STATUS, "$task_dir/$f", 'Finished');
    is($rc, 4, 'a stray cwd config refuses a round its own repo would have closed');

    # And the mirror: strictness configured in the wf file's repo is NOT applied
    # when the process stands somewhere else.
    my ($r2, $d2, $files2) = make_repo();
    my ($f2) = grep { /\Af-/ } @$files2;
    wf_file($d2, $f2, roster => $ROSTER,
            body => exec_block(state => {all_of('no findings'), Security => 'findings'}));
    with_config($r2, knob('["findings"]'));

    my $empty = tempdir(CLEANUP => 1);
    my ($rc2, $err2) = run($empty, $SET_STATUS, "$d2/$f2", 'Finished');
    is($rc2, 0, "the wf file's own repo config is NOT consulted from another cwd");
    unlike($err2, qr/could not be read/,
           'and no diagnostic is emitted — the silence is the residual');
};

subtest 'TC-50: %REVIEW_TERMINAL is untouched by the single extraction' => sub {
    plan tests => 2;

    # The knob's match rule is deliberately looser than terminality's. Loosening
    # TERMINALITY the same way would make `no findings: <any reason>` terminal
    # for every lens in every phase, deleting the closed-token-set guarantee the
    # review anchor rests on.
    my $f = scratch_wf(roster => $ROSTER,
                       body => exec_block(state => {all_of('no findings — all clear')}));
    is(review_round_state($f, undef, 'f'), ROUND_EVIDENCE_FREE,
       'a qualified `no findings` is NOT terminal');

    my $g = scratch_wf(roster => $ROSTER, body => exec_block(state => {all_of('no findings')}));
    is(review_round_state($g, undef, 'f'), ROUND_COMPLETE, 'the bare token still is');
};

subtest 'TC-51: the knob is read once per closure, not once per lens' => sub {
    plan tests => 2;

    # Cached like _ensure_status_map: load_config caches the DOCUMENT but not
    # the validation, and this is consulted on every closure. The carp is the
    # observable: five lenses, one warning.
    my ($repo, $task_dir, $f) = closing_repo();
    with_config($repo, knob('["nonsense"]'));
    my ($rc, $err) = run($repo, $SET_STATUS, $f, 'Finished');
    is($rc, 0, 'the degrade closes a clean round');
    my $n = () = $err =~ /not a recognised state/g;
    is($n, 1, 'and warns exactly once for a five-lens round');
};

# ---------------------------------------------------------------------------
# The no-false-refusal matrix (c- Validation)
#
# The failure mode with the highest operational cost: a gate that fires on a
# legitimate round trains the owner to reach for the exemption, which is worse
# than no gate at all.
# ---------------------------------------------------------------------------

subtest 'no-false-refusal matrix: every legitimate round closes' => sub {
    my @rows = (
        ['plan phase, reports present on disk',   'plan-present'],
        ['plan phase, reports swept (dangling)',  'plan-dangling'],
        ['exec phase, all terminal',              'exec-clean'],
        ['zero-launched: on-main, no findings x5','on-main'],
        ['zero-launched: over-cap with no docs',  'over-cap'],
        ['a/e/h/i/j with no review content',      'no-review'],
        ['j with stray review-shaped prose',      'stray-prose'],
        ['any phase, $repo_root unresolvable',    'no-root'],
    );
    plan tests => scalar @rows;

    for my $row (@rows) {
        my ($label, $key) = @$row;
        my $dir = tempdir(CLEANUP => 1) . '/1-bugfix-fixture';
        make_path($dir);
        my $seal;
        my ($name, $letter, %opt) = ('f-implementation-exec.md', 'f');

        if ($key eq 'plan-present') {
            my $rep = write_file("$dir/report.md", "r\n");
            $opt{roster} = $ROSTER;
            $opt{body} = "## Plan Review — design\n\n"
                . join('', map { "### $_ Review\n\n**State**: findings\n\nReport: `report.md`\n\n" }
                       @LENSES);
        }
        elsif ($key eq 'plan-dangling') {
            $opt{roster} = $ROSTER;
            $opt{body} = "## Plan Review — design\n\n"
                . join('', map { "### $_ Review\n\n**State**: findings\n\nReport: `gone.md`\n\n" }
                       @LENSES);
        }
        elsif ($key eq 'exec-clean' || $key eq 'no-root') {
            $opt{roster} = $ROSTER;
            $opt{body} = exec_block(state => {all_of('no findings')});
        }
        elsif ($key eq 'on-main') {
            # The literal shape both exec SKILLs write when the branch is main.
            $opt{body} = join('', map { "## $_ Review\n\n**State**: no findings\n\n"
                                      . "no findings: on main\n\n" } @LENSES);
        }
        elsif ($key eq 'over-cap') {
            # MEASURED against the SKILLs rather than imagined: the over-cap
            # branches record five TERMINAL `no findings` sections plus a
            # separate `## Changeset Review — Code (Deferred)` section. So the
            # round is PARTIAL — evidence exists — and does not gate.
            $opt{roster} = $ROSTER;
            $opt{body} = join('', map { "## $_ Review\n\n**State**: no findings\n\n"
                                      . "no findings: no docs to review\n\n" } @LENSES);
            $seal = 'cap exceeded: 5000 production lines > 4000';
        }
        elsif ($key eq 'no-review') {
            ($name, $letter) = ('j-retrospective.md', 'j');
            $opt{body} = "Nothing review-shaped here.\n";
        }
        elsif ($key eq 'stray-prose') {
            ($name, $letter) = ('j-retrospective.md', 'j');
            # A bare heading with NO **State**: line. Without the state
            # qualifier on the launch test this would tally zero members and be
            # REFUSED — a new false failure on a phase with no review concept.
            $opt{body} = "Discussing the mechanism:\n\n## Security Review\n\n"
                       . "…and that is how it works.\n";
        }

        my $f = wf_file($dir, $name, %opt);
        sealed_disposition($f, 'deferred', reason => $seal) if defined $seal;
        # The 'no-root' row is about the FLOOR, which is what closure_refusal's
        # two-argument signature rests on: no root argument exists to pass, and
        # none of the floor's classes consults one. It is NOT a claim that the
        # whole function is root-independent — `_refuse_on_states` reaches
        # `load_config`, which resolves a root from cwd. That path closes here
        # because these fixtures live outside any configured repo, so the knob
        # is `[]`; TC-41 is where an unreadable config is asserted.
        is(closure_refusal($f, $letter), undef, "closes: $label");
    }
};

# ---------------------------------------------------------------------------
# Harness
# ---------------------------------------------------------------------------

sub git_in {
    my ($dir, @args) = @_;
    return system('git', '-C', $dir, @args);
}

sub make_repo {
    my (%opt) = @_;
    my $type = $opt{type} // 'feature';
    my $num  = $opt{num}  // '1';
    my $slug = $opt{slug} // 'do-a-thing';

    my $repo = tempdir(CLEANUP => 1) . '/repo';
    make_path($repo);
    die 'git init' if git_in($repo, 'init', '-q', '--initial-branch=main') != 0;
    git_in($repo, 'config', 'user.email', 'test@example.com');
    git_in($repo, 'config', 'user.name', 'CWFTest');
    git_in($repo, 'config', 'commit.gpgsign', 'false');

    make_path("$repo/implementation-guide");
    write_file("$repo/implementation-guide/cwf-project.json", $opt{config} // "{}\n");
    write_file("$repo/README.md", "seed\n");
    git_in($repo, 'add', '-A');
    git_in($repo, 'commit', '-q', '-m', 'seed');

    my $task_dir = "$repo/implementation-guide/$num-$type-$slug";
    make_path($task_dir);

    require CWF::WorkflowFiles::V21;
    my $files = CWF::WorkflowFiles::V21::get_workflow_files($type);
    wf_file($task_dir, $_, status => 'Backlog') for @$files;

    git_in($repo, 'checkout', '-q', '-b', "$type/$num-$slug");
    return ($repo, $task_dir, $files);
}

# Run a helper with cwd inside $dir, capturing both streams. cwd matters: the
# config search and find_git_root both start from it.
sub run {
    my ($dir, @cmd) = @_;
    my ($rc, $out, $err) = CWFTest::Fixtures::run_cmd({ chdir => $dir }, @cmd);
    return ($rc, $err, $out);
}

# TC-2.8 (Task 302.2, FR7a): only the owner waives. The degraded paths — the
# over-cap breach and its halt, a clean-filter refusal — run end to end against
# the real producer here, and then every wf file of the fixture is scanned: none
# may carry a waiver, however the path ended.
subtest 'TC-2.8 (302.2): no degraded path leaves a waiver behind' => sub {
    require CWF::Common;
    require File::Path;
    my $helpers = "$FindBin::Bin/../.cwf/scripts/command-helpers";
    my $git = sub { git_in(@_) == 0 or die "git @_ failed" };

    my @cases = (
        ['over-cap breach, then its halt', sub {
            my ($repo) = @_;
            write_file("$repo/.cwf/scripts/big", join('', map { "line $_\n" } 1 .. 40));
        }, 10],
        ['clean-filter refusal', sub {
            my ($repo) = @_;
            write_file("$repo/.gitattributes", "*.txt filter=x\n");
            $git->($repo, 'config', 'filter.x.clean', 'cat');
            write_file("$repo/a.txt", "x\n");
        }, 1000],
    );
    for my $c (@cases) {
        my ($name, $degrade, $cap) = @$c;
        my ($repo, $task, $wf) = make_repo(type => 'chore', slug => 'degraded',
            config => qq({ "versioning": { "major_minor": "v1.0" } }\n));
        make_path("$repo/.cwf/scripts");
        wf_file($task, 'a-task-plan.md', status => 'Finished',
                body => "- **Branch**: chore/1-degraded\n");
        wf_file($task, 'f-implementation-exec.md', status => 'In Progress', roster => $ROSTER);
        $degrade->($repo);
        $git->($repo, 'add', '-A');
        $git->($repo, 'commit', '-q', '-m', 'work');

        my ($parent) = CWF::Common::scratch_parent($repo);
        my ($rc, $err, $out) = run($repo, "$helpers/security-review-changeset",
                                   '--phase-stem=implementation-exec', "--max-lines=$cap");
        if ($rc == 2) {
            # The breach's own route: the halt, from the breach record it printed.
            my $art = "$parent/task-1/security-review-changeset-implementation-exec.out";
            my ($rec) = CWF::Common::context_records_of($art, 'breach');
            my $win = $rec && $rec->{breach}{prefix};
            run($repo, "$helpers/cwf-record-code-review-disposition", '--halt',
                "--file=$task/f-implementation-exec.md",
                (defined $win ? ("--window=$win", "--from-changeset=$art") : ()));
            like(slurp("$task/f-implementation-exec.md"), qr/\(Halted\)/,
                 "$name: the halt landed, so the scan below is not vacuous");
        }
        my @waived = grep {
            my $d = CWF::TaskState::code_review_disposition_get("$task/$_");
            ($d && ($d->{kind} // '') eq 'waived') || slurp("$task/$_") =~ /\bkind waived\b|\(Waived\)/;
        } @$wf;
        is_deeply(\@waived, [], "$name (producer exit $rc): no wf file carries a waiver");
        # Exactly this fixture's parent: a looser test would also accept the live
        # project's, which holds other tasks' artefacts.
        File::Path::remove_tree($parent)
            if defined $parent && $parent eq "$CWF::Common::SCRATCH_BASE/cwf" . ($repo =~ tr{/}{-}r);
    }
    done_testing;
};

# ===========================================================================
# Task 302.4: the round's own gates — D-E (f, g) against a stub probe, D-I (d),
# D-J (d, g) — and both entry points against the real probe.
# ===========================================================================

# A stub probe whose answer the test sets: prints $line and exits $rc; with
# `signal` it kills itself; with `need_unset` it fails if any of the git
# location variables reached it.
sub stub_probe {
    my (%o) = @_;
    my $dir = tempdir(CLEANUP => 1);
    my $p = "$dir/probe";
    my $line = $o{line} // "post-round files 0 worktree 0 index 0 integrity 0";
    write_file($p, "#!/usr/bin/env perl\n"
        . ($o{need_unset} ? "exit 9 if grep { defined \$ENV{\$_} } qw(@CWF::TaskState::GIT_LOCATION_VARS);\n"
                          : '')
        . ($o{signal} ? "kill 'TERM', \$\$; sleep 5;\n" : '')
        . (defined $o{warn} ? "print STDERR qq($o{warn}\\n);\n" : '')
        . "print qq($line\\n);\nexit " . ($o{rc} // 0) . ";\n");
    chmod 0700, $p or die;
    return $p;
}

# A phase file with a recorded round: ($wf, $task_dir, $key, $digest). %o: letter
# (f, g, d), lenses ([lens, state] pairs), epochs (run directories, latest last),
# body (more wf text), named (the run key the file names; default the latest).
sub rounded_wf {
    my (%o) = @_;
    my $letter = $o{letter} // 'f';
    my $root = tempdir(CLEANUP => 1);
    git_in($root, 'init', '-q') == 0 or die 'git init';    # BACKLOG.md is looked up in it
    my $dir = "$root/1-bugfix-fixture";
    make_path($dir);
    my $lenses = $o{lenses} // [[security => 'no findings']];
    my ($family, $phase, $name) =
        $letter eq 'd' ? ('plan', 'implementation', 'd-implementation-plan.md')
      : $letter eq 'g' ? ('changeset', 'testing-exec', 'g-testing-exec.md')
      :                  ('changeset', 'implementation-exec', 'f-implementation-exec.md');
    my $roster = join ',', map { $_->[0] } @$lenses;
    my @keys = map { ('c' x 12) . "-$_" } @{ $o{epochs} // [100] };
    my $named = exists $o{named} ? $o{named} : $keys[-1];
    my $key_line = defined $named ? "Run key: `$named`\n\n" : '';
    my $sections = join '', map {
        my $h = join '-', map { ucfirst } split /-/, $_->[0];
        ($letter eq 'd' ? '###' : '##') . " $h Review\n\n**State**: $_->[1]\n\n"
    } @$lenses;
    my $body = $letter eq 'd'
        ? ($o{body} // '') . "## Plan Review \x{2014} implementation\n\n$key_line$sections"
        : ($o{body} // '') . $key_line . $sections;
    my $wf = wf_file($dir, $name, roster => $roster, body => $body, status => 'In Progress');
    # The repository tracks the task, as a real one does (known_to_git checks it).
    git_in($root, 'add', '--', $wf) == 0 or die 'git add';
    my $digest;
    for my $key (@keys) {
        my $run = "$dir/$family-reviews/$phase/$key";
        make_path($run);
        my ($octets, $why) = CWF::TaskState::compose_round(
            family => $family, task => '1', letter => $letter, lenses => $lenses,
            ($family eq 'plan'
                ? (masked => CWF::TaskState::review_record_masked_hash(slurp($wf), 'd', '1'))
                : (start => 'a' x 40, end => 'b' x 40)));
        die "compose_round: $why" unless defined $octets;
        # Bytes: compose_round returns the sealed record's octets.
        CWFTest::Fixtures::write_file_bytes("$run/round", $octets);
        ($digest) = $octets =~ /^digest ([0-9a-f]{12})$/m;
    }
    return ($wf, $dir, $keys[-1], $digest);
}

sub refusal_of { my ($wf, $letter) = @_; return [closure_refusal($wf, $letter)] }

subtest 'TC-L5: D-E maps the probe\'s answer, and fails closed' => sub {
    my ($wf, $dir, $key, $digest) = rounded_wf();
    my $is = sub {
        my ($stub, $want, $label) = @_;
        local $CWF::TaskState::PROBE_HELPER = $stub;
        my ($class, $detail) = closure_refusal($wf, 'f');
        is($class, $want, $label);
        return $detail;
    };
    $is->(stub_probe(), undef, 'no post-round content: closes');
    my $d = $is->(stub_probe(line => 'post-round files 2 worktree 1 index 1 integrity 0'),
                  'post-round-change', 'post-round content refuses');
    is_deeply($d, {files => 2, worktree => 1, index => 1, integrity => 0}, '...with the counts');
    $d = $is->(stub_probe(line => 'end-unusable reports-uncorroborated'), 'round-end-unusable',
               'an unusable end refuses');
    is($d->{reason}, 'reports-uncorroborated', '...naming why');
    $is->(stub_probe(rc => 1), 'post-round-probe-failed', 'a failed probe refuses');
    $d = $is->(stub_probe(signal => 1), 'post-round-probe-failed', 'a signalled probe refuses');
    like($d->{cause}, qr/signal 15/, '...naming the signal');
    $is->(stub_probe(line => 'garbage'), 'post-round-probe-failed', 'output outside the grammar refuses');
    $is->('relative/probe', 'post-round-probe-failed', 'a relative helper path is refused');

    # LC-40 (Task 303.5): the probe's own warning (an unordered round key) reaches
    # the owner; a later `stderr => 'discard'` fails this.
    my $log = tempdir(CLEANUP => 1) . '/err.log';
    open my $olderr, '>&', \*STDERR or die "dup stderr: $!";
    open STDERR, '>', $log or die "reopen stderr: $!";
    $is->(stub_probe(line => 'end-unusable record-field-invalid', warn => 'probe: warning: w1'),
          'round-end-unusable', 'LC-40: a warning probe still refuses');
    open STDERR, '>&', $olderr or die "restore stderr: $!";
    like(CWFTest::Fixtures::must_read_text($log), qr/^probe: warning: w1$/m,
         'LC-40: and its stderr reaches the gate\'s caller');

    # The list is the specification, so its contents are pinned here once; the
    # cases below read it, and would pass vacuously were it to shrink.
    is_deeply([sort @CWF::TaskState::GIT_LOCATION_VARS],
              [sort qw(GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR
                       GIT_OBJECT_DIRECTORY GIT_ALTERNATE_OBJECT_DIRECTORIES)],
              'the git location variables removed are exactly these six');
    {
        # Every one of the module's list, set at once; the stub refuses if any arrives.
        local @ENV{@CWF::TaskState::GIT_LOCATION_VARS} =
            map { '/nonexistent' } @CWF::TaskState::GIT_LOCATION_VARS;
        $is->(stub_probe(need_unset => 1), undef, 'inherited git location variables never reach it');
    }

    # The owner's waiver of the latest round clears the change and the failure.
    CWF::TaskState::code_review_disposition_set($wf, kind => 'waived', round => $key,
                                                round_digest => $digest, reason => 'accepted');
    $is->(stub_probe(line => 'post-round files 1 worktree 1 index 0 integrity 0'), undef,
          'a Waived record clears post-round-change');
    $is->(stub_probe(rc => 1), undef, '...and post-round-probe-failed');
    $is->(stub_probe(line => 'end-unusable record-absent'), 'round-end-unusable',
          'but not an unusable end');
};

subtest 'TC-L5: D-E has nothing to ask a phase that kept no round' => sub {
    my $dir = tempdir(CLEANUP => 1) . '/1-bugfix-fixture';
    make_path($dir);
    my $wf = wf_file($dir, 'f-implementation-exec.md', roster => 'security', status => 'In Progress',
                     body => "## Security Review\n\n**State**: no findings\n\n");
    local $CWF::TaskState::PROBE_HELPER = stub_probe(rc => 1);
    is(closure_refusal($wf, 'f'), undef, 'no run directory, no Run key: the existing gates govern');
    wf_file($dir, 'f-implementation-exec.md', roster => 'security', status => 'In Progress',
            body => "Run key: `cccccccccccc-1`\n\n## Security Review\n\n**State**: no findings\n\n");
    is(closure_refusal($wf, 'f'), 'round-end-unusable', 'a Run key with no run directory refuses');
};

subtest 'TC-L5: D-I compares the plan as reviewed' => sub {
    my ($wf, $dir, $key, $digest) = rounded_wf(letter => 'd', body => "## Goal\nx\n\n");
    is(closure_refusal($wf, 'd'), undef, 'unchanged since the round: closes');
    my $text = slurp($wf);
    (my $edited = $text) =~ s/## Goal\nx\n/## Goal\nx, edited\n/ or die;
    CWFTest::Fixtures::write_file($wf, $edited);
    is(closure_refusal($wf, 'd'), 'post-round-change', 'an edit after the round refuses');
    CWF::TaskState::code_review_disposition_set($wf, kind => 'waived', round => $key,
                                                round_digest => $digest, reason => 'accepted');
    is(closure_refusal($wf, 'd'), undef, 'the owner\'s waiver of that round clears it');

    my ($wf2) = rounded_wf(letter => 'd', epochs => [100, 200], named => ('c' x 12) . '-100');
    is(closure_refusal($wf2, 'd'), 'round-end-unusable', 'a file naming an older round refuses');
    my ($wf3, $dir3) = rounded_wf(letter => 'd');
    chmod 0000, "$dir3/plan-reviews/implementation" or die;
    my $c = closure_refusal($wf3, 'd');
    chmod 0700, "$dir3/plan-reviews/implementation";
    is($c, 'round-end-unusable', 'rounds that cannot be listed refuse');
    my ($wf4) = rounded_wf(letter => 'd', lenses => [[security => 'findings']]);
    is(closure_refusal($wf4, 'd'), 'round-end-unusable', 'a findings lens with no report refuses');
};

subtest 'TC-L5: D-J — resolution routes, the Waived record, and an untrusted record' => sub {
    local $CWF::TaskState::PROBE_HELPER = stub_probe();
    my ($wf, $dir, $key, $digest) = rounded_wf(letter => 'g', lenses => [[security => 'findings']]);
    my $run = "$dir/changeset-reviews/testing-exec/$key";
    # A findings lens with no report is already unusable for D-E; this exercises
    # D-J on its own, which is its contract.
    my @j = CWF::TaskState::finding_resolution_refusal($wf, 'g');
    is_deeply(\@j, ['finding-unresolved', {route => 'flag'}], 'no flag yet: route flag');
    my $flags = sub {
        my ($octets) = CWF::TaskState::compose_resolutions(task => '1', letter => 'g', key => $key,
            flags => [map { [security => CWF::TaskState::finding_key($_->[0]), @$_[1 .. $#$_]] } @_]);
        # Bytes: compose_resolutions returns the sealed record's octets.
        CWFTest::Fixtures::write_file_bytes("$run/resolutions", $octets);
    };
    $flags->(['f1', 'applied']);
    is_deeply([CWF::TaskState::finding_resolution_refusal($wf, 'g')],
              ['finding-unresolved', {route => 'fix'}], 'all applied: route fix');
    $flags->(['f1', 'applied'], ['f2', 'raised']);
    is_deeply([CWF::TaskState::finding_resolution_refusal($wf, 'g')],
              ['finding-unresolved', {route => 'owner'}], 'a raised flag: route owner');
    $flags->(['f1', 'backlog', 'Z' x 22]);
    is_deeply([CWF::TaskState::finding_resolution_refusal($wf, 'g')],
              ['finding-unresolved', {route => 'owner'}], 'a backlog flag with no entry: route owner');

    # TC-4.18: every finding backlogged, its entry present → closes, asking nothing;
    # the entry later removed → refuses again.
    my $uid = 'A' x 22;
    write_file("$dir/../BACKLOG.md", "# Backlog\n\n## Task: One\n\n### UID: $uid\n\nbody\n");
    $flags->(['f1', 'backlog', $uid]);
    is_deeply([CWF::TaskState::finding_resolution_refusal($wf, 'g')], [],
              'TC-4.18: all findings backlogged with their entries: closes');
    is(closure_refusal($wf, 'g'), undef, '...and closure passes');
    write_file("$dir/../BACKLOG.md", "# Backlog\n");
    is_deeply([CWF::TaskState::finding_resolution_refusal($wf, 'g')],
              ['finding-unresolved', {route => 'owner'}], 'TC-4.18: the entry removed: refuses again');
    unlink "$dir/../BACKLOG.md" or die "unlink BACKLOG.md: $!";

    # Staged, then deleted from disk: not "no flags yet" (round-1 security finding).
    $flags->(['f1', 'raised']);
    git_in($dir, 'add', '--', "$run/resolutions") == 0 or die 'git add';
    unlink "$run/resolutions" or die;
    ok(!eval { CWF::TaskState::finding_resolution_refusal($wf, 'g'); 1 },
       'a staged resolutions record deleted from disk dies');
    like($@, qr/deleted after it was staged/, '...naming it');

    # Committed, then removed from index and disk: HEAD still knows it (round 3).
    $flags->(['f1', 'raised']);
    git_in($dir, 'add', '--', "$run/resolutions") == 0 or die 'git add';
    git_in($dir, '-c', 'user.email=t@e', '-c', 'user.name=t', '-c', 'commit.gpgsign=false',
           'commit', '-q', '-m', 'r') == 0
        or die 'git commit';
    git_in($dir, 'rm', '-q', '--cached', '--', "$run/resolutions") == 0 or die 'git rm';
    unlink "$run/resolutions" or die;
    ok(!eval { CWF::TaskState::finding_resolution_refusal($wf, 'g'); 1 },
       'a committed record removed from index and disk still dies');
    like($@, qr/deleted after it was staged/, '...because HEAD answers, not because git failed');

    # A repository planted inside the review tree cannot answer for the real one.
    mkdir "$run/.git" or die;
    ok(!eval { CWF::TaskState::finding_resolution_refusal($wf, 'g'); 1 },
       'a nested .git in the run directory dies');
    like($@, qr/nested repository/, '...naming it');
    rmdir "$run/.git" or die;

    # A HEAD that is born but cannot be read is no answer: it dies. The commit
    # object is moved aside (one commit, so it is loose), found through git.
    my $git = sub {
        my ($out, $code) = CWF::Common::capture_git({ chdir => $dir }, @_);
        die "git @_ failed" if $code;
        chomp $out;
        return $out;
    };
    my $head_obj = $git->('rev-parse', 'HEAD');
    my $obj = $git->('rev-parse', '--path-format=absolute', '--git-path',
                     'objects/' . substr($head_obj, 0, 2) . '/' . substr($head_obj, 2));
    # The object goes into an alternate store, and GIT_ALTERNATE_OBJECT_DIRECTORIES
    # names it: the check removes the variable, so HEAD stays unreadable. Were the
    # variable inherited, git would read the object there and answer instead.
    my $alt = tempdir(CLEANUP => 1) . '/objects';
    make_path("$alt/" . substr($head_obj, 0, 2));
    my $moved = "$alt/" . substr($head_obj, 0, 2) . '/' . substr($head_obj, 2);
    File::Copy::move($obj, $moved) or die "move $obj: $!";
    {
        local $ENV{GIT_ALTERNATE_OBJECT_DIRECTORIES} = $alt;
        ok(!eval { CWF::TaskState::finding_resolution_refusal($wf, 'g'); 1 },
           'git failing on a born HEAD dies, an inherited alternate store notwithstanding');
        like($@, qr/cannot read HEAD/, '...at the HEAD read, not an earlier check');
    }
    File::Copy::move($moved, $obj) or die;

    # An inherited variable that redirects refs or objects cannot point the check
    # at another store (round 5): HEAD still answers. (A missing alternate
    # directory is ignored by git, so alternates are shown just above instead.)
    for my $var (qw(GIT_COMMON_DIR GIT_OBJECT_DIRECTORY)) {
        local $ENV{$var} = '/nonexistent-cwf';
        ok(!eval { CWF::TaskState::finding_resolution_refusal($wf, 'g'); 1 },
           "an inherited $var is ignored");
        like($@, qr/deleted after it was staged/, '...HEAD still answers');
    }

    # A repository found that does not track the task is not the task's. The
    # index is copied aside and put back, so the fixture is exactly as it was.
    my $index = $git->('rev-parse', '--path-format=absolute', '--git-path', 'index');
    File::Copy::copy($index, "$index.saved") or die "copy $index: $!";
    git_in("$dir/..", 'rm', '-q', '-r', '--cached', '--', $dir) == 0 or die 'git rm';
    ok(!eval { CWF::TaskState::finding_resolution_refusal($wf, 'g'); 1 },
       'a repository that does not track the task dies');
    like($@, qr/does not track the task/, '...naming it');
    rename "$index.saved", $index or die "restore $index: $!";

    $flags->(['f1', 'applied']);
    my ($ok, $why) = CWF::IO::append_text("$run/resolutions", 'x', create => 1);
    $ok or die "append: $why";
    ok(!eval { CWF::TaskState::finding_resolution_refusal($wf, 'g'); 1 }, 'an untrusted record dies');
    like($@, qr/cannot be trusted \(record-field-invalid\)/, '...naming its cause');
    my ($class, $detail) = closure_refusal($wf, 'g');
    is_deeply([$class, $detail->{route}], ['finding-unresolved', 'unreadable'],
              'closure refuses it, naming the cause');
    like(closure_refusal_explain($class, $detail), qr/cannot be trusted|not rewritten/,
         '...and the explanation says so');

    my ($wf2, $dir2, $key2, $digest2) =
        rounded_wf(letter => 'g', lenses => [[security => 'no findings'], [robustness => 'capture-absent']]);
    is(closure_refusal($wf2, 'g'), 'round-not-terminal', 'a launched lens not terminal refuses');
    CWF::TaskState::code_review_disposition_set($wf2, kind => 'waived', round => $key2,
                                                round_digest => $digest2, reason => 'partial ok');
    is(closure_refusal($wf2, 'g'), undef, 'a Waived record clears round-not-terminal');
};

# ===========================================================================
# Task 302.5: round_shape and the status walk's per-phase audit (TC-S2).
# ===========================================================================

# Rewrite one run's round file with other lenses (a round rewritten after an
# owner answer, or an older round differing from the latest).
sub rewrite_round {
    my ($dir, $letter, $key, $lenses) = @_;
    my ($family, $phase) = $letter eq 'g' ? ('changeset', 'testing-exec')
                                          : ('changeset', 'implementation-exec');
    my ($octets, $why) = CWF::TaskState::compose_round(family => $family, task => '1',
        letter => $letter, lenses => $lenses, start => 'a' x 40, end => 'b' x 40);
    die "compose_round: $why" unless defined $octets;
    write_file("$dir/$family-reviews/$phase/$key/round", $octets);
    return ($octets =~ /^digest ([0-9a-f]{12})$/m)[0];
}

sub write_resolutions {
    my ($dir, $key, @flags) = @_;
    my ($octets, $why) = CWF::TaskState::compose_resolutions(task => '1', letter => 'g', key => $key,
        flags => [map { [security => CWF::TaskState::finding_key($_->[0]), @$_[1 .. $#$_]] } @flags]);
    die "compose_resolutions: $why" unless defined $octets;
    write_file("$dir/changeset-reviews/testing-exec/$key/resolutions", $octets);
}

sub audit { return [CWF::TaskState::phase_review_audit($_[0])] }

subtest 'TC-S2: round_shape' => sub {
    my $s = sub { CWF::TaskState::round_shape({lenses => {@_}}) };
    is($s->(security => 'findings', robustness => 'no findings'), 'terminal', 'every lens terminal');
    is($s->(security => 'findings', robustness => 'capture-absent'), 'partial', 'some terminal');
    is($s->(security => 'error'), 'evidence-free', 'none terminal');
    is($s->(), 'evidence-free', 'an empty lens set is evidence-free, never a vacuous terminal');
};

subtest 'TC-S2: phase_review_audit — shapes, flags, unverified rounds' => sub {
    my %shape = (terminal => [[security => 'findings']],
                 partial => [[security => 'no findings'], [robustness => 'capture-absent']],
                 'evidence-free' => [[security => 'capture-absent']]);
    for my $want (sort keys %shape) {
        my ($wf) = rounded_wf(letter => 'g', lenses => $shape{$want});
        is(audit($wf)->[0][0]{shape}, $want, "shape $want");
    }

    my ($wf, $dir, $key) = rounded_wf(letter => 'g', lenses => [[security => 'findings']], epochs => [100, 200]);
    my ($rounds, $why, $owner) = @{ audit($wf) };
    is_deeply([map { $_->{key} } @$rounds], [('c' x 12) . '-100', $key], 'every round, in run order');
    ok(!defined $why && !defined $owner, 'no enumeration failure, no owner record');
    is_deeply([map { $_->{flags_owed} } @$rounds], [0, 1], 'flags owed on the latest round only');
    ok(!defined $rounds->[1]{resolutions} && !defined $rounds->[1]{resolutions_why},
       'an absent resolutions record is undef, not zero counts');

    my $uid = 'B' x 22;
    write_resolutions($dir, $key, ['f1', 'applied'], ['f2', 'backlog', $uid]);
    is_deeply(audit($wf)->[0][1]{resolutions}, {applied => 1, raised => 0, declined => 0, backlog => [$uid]},
              'flags counted, the backlog UID named');
    my ($ok, $why) = CWF::IO::append_text("$dir/changeset-reviews/testing-exec/$key/resolutions",
                                          'x', create => 1);
    $ok or die "append: $why";
    is(audit($wf)->[0][1]{resolutions_why}, 'record-field-invalid', 'an unreadable record names its cause');

    ($ok, $why) = CWF::IO::append_text("$dir/changeset-reviews/testing-exec/$key/round",
                                       'x', create => 1);
    $ok or die "append: $why";
    my $r = audit($wf)->[0][1];
    ok(!defined $r->{shape} && $r->{why} eq 'record-field-invalid', 'a tampered round: no shape, its reason');
    is($r->{flags_owed}, 0, '...and no flags owed: the gate asks for none');

    my ($wa) = rounded_wf(letter => 'g');
    (my $pa = $wa) =~ s/g-testing-exec/a-task-plan/;
    write_file($pa, slurp($wa));
    ok(!eval { CWF::TaskState::phase_review_audit($pa); 1 }, 'a letter with no round family croaks');

    my ($wf3, $dir3, $key3) = rounded_wf(letter => 'g');
    CWF::TaskState::code_review_disposition_set($wf3, kind => 're-review', round => $key3);
    chmod 0000, "$dir3/changeset-reviews/testing-exec" or die;
    my $got = audit($wf3);
    chmod 0700, "$dir3/changeset-reviews/testing-exec";
    is_deeply($got, [undef, 'enumeration-failed', {kind => 're-review', round => $key3,
              unverified => 'enumeration-failed'}], 'enumeration failure keeps the owner slot');
    File::Path::remove_tree("$dir3/changeset-reviews");
    is_deeply(audit($wf3)->[2], {kind => 're-review', round => $key3, unverified => 'no-runs'},
              'no runs: no-runs');
};

subtest 'TC-S2: phase_review_audit — owner records against the gate\'s answer' => sub {
    my ($wf, $dir, $key, $digest) = rounded_wf(letter => 'g', lenses => [[security => 'findings']]);
    CWF::TaskState::code_review_disposition_set($wf, kind => 'waived', round => $key,
                                                round_digest => $digest, reason => 'accepted');
    my ($rounds, undef, $owner) = @{ audit($wf) };
    is_deeply($owner, {kind => 'waived', round => $key, binds => 1}, 'a waiver that binds');
    is($rounds->[0]{flags_owed}, 0, '...clears the flags owed');
    is_deeply([CWF::TaskState::finding_resolution_refusal($wf, 'g')], [], '...as the gate agrees');

    rewrite_round($dir, 'g', $key, [[security => 'findings'], [robustness => 'findings']]);
    ($rounds, undef, $owner) = @{ audit($wf) };
    is($owner->{binds}, 0, 'the round rewritten after it: does not bind');
    is($rounds->[0]{flags_owed}, 1, '...and flags are still owed');

    my ($wf2, $dir2, $key2) = rounded_wf(letter => 'g', lenses => [[security => 'findings']]);
    CWF::TaskState::code_review_disposition_set($wf2, kind => 're-review', round => $key2);
    write_file("$dir2/changeset-reviews/testing-exec/$key2/round", "junk\n");
    is(audit($wf2)->[2]{binds}, 1, 'a Re-review with no digest over an unverified round binds');

    my ($wf3, $dir3, $key3, $digest3) = rounded_wf(letter => 'g', lenses => [[security => 'findings']]);
    CWF::TaskState::code_review_disposition_set($wf3, kind => 'waived', round => $key3,
                                                round_digest => $digest3, reason => 'accepted');
    write_file("$dir3/changeset-reviews/testing-exec/$key3/round", "junk\n");
    is(audit($wf3)->[2]{binds}, 0, 'a Waived over an unverified round does not bind');
    is_deeply([CWF::TaskState::finding_resolution_refusal($wf3, 'g')], [],
              'the gate: no usable latest record is (), not a die');

    # A disposition that does not verify gets no judgement, and still owes flags.
    my ($wf4, $dir4, $key4, $digest4) = rounded_wf(letter => 'g', lenses => [[security => 'findings']]);
    CWF::TaskState::code_review_disposition_set($wf4, kind => 'waived', round => $key4,
                                                round_digest => $digest4, reason => 'accepted');
    write_file($wf4, slurp($wf4) =~ s/accepted/accepteX/r);
    my ($r4, undef, $o4) = @{ audit($wf4) };
    ok($o4 && !exists $o4->{binds} && !exists $o4->{unverified}, 'a tampered disposition: no judgement');
    is($r4->[0]{flags_owed}, 1, '...and flags still owed');
    ok(!eval { CWF::TaskState::finding_resolution_refusal($wf4, 'g'); 1 },
       'the gate dies on it, as before');
    write_file("$dir4/changeset-reviews/testing-exec/$key4/round", "junk\n");
    is_deeply([CWF::TaskState::finding_resolution_refusal($wf4, 'g')], [],
              'no usable latest record under an unverifiable disposition: (), not a die');

    my ($wf5) = rounded_wf(letter => 'g', lenses => [[security => 'findings']]);
    chmod 0000, $wf5 or die;
    my $o5 = eval { audit($wf5)->[2] };
    chmod 0600, $wf5;
    ok(!$o5 || (!exists $o5->{binds}), 'an unreadable phase file gets no judgement');
};

subtest 'TC-S2: flags_owed follows the gate' => sub {
    my %case = (
        'an f- round'        => [f => [[security => 'findings']]],
        'a clean g- round'   => [g => [[security => 'no findings']]],
        'a partial g- round' => [g => [[security => 'findings'], [robustness => 'capture-absent']]],
    );
    for my $name (sort keys %case) {
        my ($wf) = rounded_wf(letter => $case{$name}[0], lenses => $case{$name}[1]);
        is(audit($wf)->[0][0]{flags_owed}, 0, "$name: none owed");
    }
};

subtest 'TC-4.15: every new class explains its route in plain words' => sub {
    my %d = ('post-round-change' => {files => 1, worktree => 1, index => 0},
             'round-end-unusable' => {reason => 'record-absent'},
             'post-round-probe-failed' => {cause => 'the probe exited 1'},
             'round-not-terminal' => {},
             'third-round-needs-owner' => {rounds => 2});
    for my $c (sort keys %d) {
        my $m = closure_refusal_explain($c, $d{$c});
        unlike($m, qr/unrecognised class/, "$c has a body");
        unlike($m, qr/narrow|anchor/i, "$c: no CwF-internal jargon");
    }
    like(closure_refusal_explain('post-round-probe-failed', $d{'post-round-probe-failed'}),
         qr/Do not retry/, 'a failed probe tells the agent to stop, not retry');
    for my $route (qw(flag owner fix)) {
        my $m = closure_refusal_explain('finding-unresolved', {route => $route});
        like($m, { flag => qr/cwf-record-finding-resolution/, owner => qr/waive|re-review/,
                   fix => qr/fix round/ }->{$route}, "finding-unresolved, route $route");
    }
};

# Both entry points, against the real probe: an edit after the round refuses
# with exit 4; once it is in a fix round, closure passes (TC-4.1, TC-4.4).
subtest 'TC-4.1/4.4: both entry points refuse post-round content, and pass after' => sub {
    my $helpers = "$FindBin::Bin/../.cwf/scripts/command-helpers";
    my ($repo, $task, $files) = make_repo(type => 'chore', slug => 'gated',
        config => qq({ "versioning": { "major_minor": "v1.0" } }\n));
    wf_file($task, 'a-task-plan.md', status => 'Finished', body => "- **Branch**: chore/1-gated\n");
    my $wf = "$task/f-implementation-exec.md";
    wf_file($task, 'f-implementation-exec.md', status => 'In Progress');
    write_file("$repo/a.txt", "a0\n");
    git_in($repo, 'add', '-A');
    git_in($repo, 'commit', '-q', '-m', 'work');
    write_file("$repo/a.txt", "a1\n");

    my $epoch = 1_700_000_000;
    my $round = sub {
        my (@lenses) = @_ ? @_ : ([security => 'no findings']);
        my ($rc, $err, $out) = run($repo, "$helpers/security-review-changeset",
                                   '--phase-stem=implementation-exec');
        die "producer: $err" unless $rc == 0;
        my ($art) = $out =~ /wrote \d+ lines to (\S+)/;
        my ($recs) = CWF::Common::context_records_of($art, 'window-record');
        my $wr = $recs->{'window-record'};
        my (undef, $start) = CWFTest::Fixtures::run_cmd({ chdir => $repo }, 'git', 'rev-parse',
                                                        "$wr->{window}^{tree}");
        chomp $start;
        my $key = substr($wr->{window}, 0, 12) . '-' . ++$epoch;    # later round, later epoch
        my $run = "$task/changeset-reviews/implementation-exec/$key";
        make_path($run);
        my ($octets) = CWF::TaskState::compose_round(family => 'changeset', task => '1', letter => 'f',
            start => $start, end => $wr->{end}, lenses => \@lenses);
        # Bytes: compose_round returns the sealed record's octets.
        CWFTest::Fixtures::write_file_bytes("$run/round", $octets);
        wf_file($task, 'f-implementation-exec.md', status => 'In Progress',
                roster => join(',', map { $_->[0] } @lenses),
                body => "Run key: `$key`\n\n" . join '', map {
                    '## ' . ucfirst($_->[0]) . " Review\n\n**State**: $_->[1]\n\n" } @lenses);
        git_in($repo, 'add', '--', $run);
        return $run;
    };
    $round->();
    write_file("$repo/a.txt", "a2\n");
    my ($rc, $err) = run($repo, $SET_STATUS, $wf, 'Finished');
    is($rc, 4, 'cwf-set-status: exit 4 on an edit after the round');
    like($err, qr/content changed after the last review round/, '...naming it plainly');
    ($rc, $err) = run($repo, $CHECKPOINT, $task, 'f', 'because', '--co-developed-by=Test Model test-model');
    is($rc, 4, 'cwf-checkpoint-commit: exit 4 as well');

    my $run = $round->();
    ($rc, $err) = run($repo, $SET_STATUS, $wf, 'Finished');
    is($rc, 0, 'after the fix round, closure passes') or diag $err;
    ($rc) = run($repo, $SET_STATUS, $wf, 'In Progress');
    $rc == 0 or die 'reopen';

    # TC-4.9/4.10: the round file deleted after a terminal round (equally, lens
    # states recorded with no round file) refuses; one more round clears it.
    # The deleted round is still the latest run, and the gate never falls back
    # to an earlier round in its place (Task 303.5, FR6), so its own decline
    # refuses: round-end-unusable, even with an earlier verifiable round on disk.
    git_in($repo, 'rm', '-q', '--cached', '--', "$run/round") == 0 or die 'git rm';
    unlink "$run/round" or die "unlink $run/round: $!";
    ($rc, $err) = run($repo, $SET_STATUS, $wf, 'Finished');
    is($rc, 4, 'TC-4.9: a deleted round file refuses with exit 4');
    is(closure_refusal($wf, 'f'), 'round-end-unusable', '...as the latest round, not an earlier one');
    $round->();
    ($rc, $err) = run($repo, $SET_STATUS, $wf, 'Finished');
    is($rc, 0, 'TC-4.10: one more round clears it') or diag $err;

    # TC-4.11: a PARTIAL round, then an edit → refused.
    $round->([security => 'no findings'], [robustness => 'capture-absent']);
    write_file("$repo/a.txt", "a3\n");
    ($rc, $err) = run($repo, $SET_STATUS, $wf, 'Finished');
    is($rc, 4, 'TC-4.11: an edit after a partial round refuses with exit 4');
};

done_testing();
