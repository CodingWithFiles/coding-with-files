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
    off_record_evidence_get
    ROUND_COMPLETE ROUND_EVIDENCE_FREE ROUND_PARTIAL ROUND_NONE ROUND_UNDECIDABLE
);
use CWF::WorkflowFiles qw(phase_letter_of);
CWFTest::Fixtures::tap_utf8();

my $SET_STATUS = "$FindBin::Bin/../.cwf/scripts/command-helpers/cwf-set-status";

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

# ---------------------------------------------------------------------------
# Group E — the refusal classes, and the two enforcement points
# ---------------------------------------------------------------------------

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
# The no-false-refusal matrix (c- Validation)
#
# The failure mode with the highest operational cost: a gate that fires on a
# legitimate round trains the owner to reach for the exemption, which is worse
# than no gate at all.
# ---------------------------------------------------------------------------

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
    my ($rounds, $why) = @{ audit($wf) };
    is_deeply([map { $_->{key} } @$rounds], [('c' x 12) . '-100', $key], 'every round, in run order');
    ok(!defined $why, 'no enumeration failure');
    is_deeply([map { $_->{flags_owed} } @$rounds], [0, 1], 'flags owed on the latest round only');
    ok(!defined $rounds->[1]{resolutions} && !defined $rounds->[1]{resolutions_why},
       'an absent resolutions record is undef, not zero counts');

    my $uid = 'B' x 22;
    write_resolutions($dir, $key, ['f1', 'applied'], ['f2', 'backlog', $uid]);
    is_deeply(audit($wf)->[0][1]{resolutions}, {applied => 1, raised => 0, declined => 0, backlog => [$uid]},
              'flags counted, the backlog UID named');
    my $ok;
    ($ok, $why) = CWF::IO::append_text("$dir/changeset-reviews/testing-exec/$key/resolutions",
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

done_testing();
