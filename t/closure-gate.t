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
use FindBin;
use Cwd qw(cwd);
use POSIX ();
use lib "$FindBin::Bin/../.cwf/lib";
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
    open my $fh, '>:encoding(UTF-8)', $path or die "write $path: $!";
    print $fh $text;
    close $fh;
    return $path;
}

sub slurp {
    my ($path) = @_;
    open my $fh, '<:raw', $path or die "read $path: $!";
    local $/;
    my $t = <$fh>;
    close $fh;
    return $t // '';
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
    my ($v, $why) = off_record_evidence_get([split /^/, slurp_lines($f)]);
    ok(defined $v,  'reads back');
    is($why, undef, 'with no failure class');

    off_record_evidence_set($f, 'a different reason entirely');
    my @hits = grep { /^- \*\*Off-record evidence\*\*:/ } split /^/, slurp_lines($f);
    is(scalar @hits, 1, 'exactly one marker line survives a second write');
    like($hits[0], qr/a different reason entirely/, 'and it carries the newer value');
};

sub slurp_lines {
    my ($path) = @_;
    open my $fh, '<', $path or die "read $path: $!";
    local $/;
    my $t = <$fh>;
    close $fh;
    return $t;
}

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
    my ($v0, $w0) = off_record_evidence_get([split /^/, slurp_lines($clean)]);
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
        my ($v, $w) = off_record_evidence_get([split /^/, slurp_lines($f)]);
        is($v, undef, "$class: no value");
        is($w, $class, "$class: the class is named");
        push @whys, $w;
    }

    # A digest with no reason after it is malformed, not empty — the reason is
    # the one field that makes the exemption auditable.
    my $noreason = scratch_wf(marker_raw => '- **Off-record evidence**: ' . ('a' x 12) . "\n");
    my (undef, $w2) = off_record_evidence_get([split /^/, slurp_lines($noreason)]);
    is($w2, '<malformed>', 'a digest with no reason is malformed');

    # Sited outside ## Task Reference. Reading it as ABSENT would make
    # relocating the line the way to clear a marker's own validation.
    my $out = scratch_wf();
    write_file($out, slurp_lines($out) . "\n## Elsewhere\n- **Off-record evidence**: "
                   . ('a' x 12) . " $secret\n");
    my (undef, $w3) = off_record_evidence_get([split /^/, slurp_lines($out)]);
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
    my ($v, $w) = off_record_evidence_get([split /^/, slurp_lines($f)]);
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

    write_file($f, slurp_lines($f) . "\nan unrelated later edit\n");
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
    my $src = slurp_lines($SET_STATUS);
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
    write_file($f3, slurp_lines($f3) =~ s/\*\*State\*\*: no findings/**State**: no findings — all clear/r);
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
    write_file($fence, slurp_lines($fence) . "\n```\nan unclosed fence\n");
    is(closure_refusal($fence, 'f'), REFUSAL_UNDECIDABLE_FENCE,
       'an unclosed fence answers before the halt');

    my $edited = scratch_wf(roster => $ROSTER,
                            body => exec_block(state => {all_of('no findings')}));
    sealed_disposition($edited, 'halted');
    my $t = slurp_lines($edited);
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

    my $task_dir = "$repo/implementation-guide/$num-$type-do-a-thing";
    make_path($task_dir);

    require CWF::WorkflowFiles::V21;
    my $files = CWF::WorkflowFiles::V21::get_workflow_files($type);
    wf_file($task_dir, $_, status => 'Backlog') for @$files;

    git_in($repo, 'checkout', '-q', '-b', "$type/$num-do-a-thing");
    return ($repo, $task_dir, $files);
}

# Run a helper with cwd inside $dir, capturing both streams. cwd matters: the
# config search and find_git_root both start from it.
sub run {
    my ($dir, @cmd) = @_;
    my $orig = cwd();
    chdir $dir or die "chdir: $!";
    my ($out_f, $err_f) = ("$dir/.run.out", "$dir/.run.err");
    my $pid = fork;
    die 'fork' unless defined $pid;
    if ($pid == 0) {
        open(STDOUT, '>', $out_f) or POSIX::_exit(127);
        open(STDERR, '>', $err_f) or POSIX::_exit(127);
        exec(@cmd) or POSIX::_exit(127);
    }
    waitpid($pid, 0);
    my $rc = $? >> 8;
    chdir $orig;
    my $out = -f $out_f ? slurp_lines($out_f) : '';
    my $err = -f $err_f ? slurp_lines($err_f) : '';
    unlink $out_f, $err_f;
    return ($rc, $err // '', $out // '');
}

done_testing();
