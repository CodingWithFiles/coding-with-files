#!/usr/bin/env perl
#
# review-report-preserve.t - Integration tests for
# .cwf/scripts/command-helpers/review-report-preserve (CWF Task 274).
#
# Each subtest builds a synthetic CWF-layout repo (git init + a task directory),
# writes a run marker and capture files into that repo's own scratch namespace,
# runs the helper as a subprocess from the repo root, and asserts on its stdout
# record, the files it wrote, the index, and its exit code.
#
# The scratch namespace is derived from the repo path (`cwf<dashed-abs-path>`
# under $SCRATCH_BASE), so a temp repo gets a private one. No network, no
# database, never the real repo's scratch.
#
# THE REJECTION PATHS COME FIRST, deliberately: the happy path is one shape and
# the refusals are eleven, and it is the refusals that decide whether a phase
# closes on evidence that is not there.
#
use strict;
use warnings;
use utf8;

use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path remove_tree);
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use CWF::IO ();
use Cwd qw(cwd);
use POSIX ();
use CWF::Common qw(scratch_parent);
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(changeset_artefact commit_all tap_utf8);
tap_utf8();

my $HELPER = "$FindBin::Bin/../.cwf/scripts/command-helpers/review-report-preserve";
my $BP_RESOLVE = "$FindBin::Bin/../.cwf/scripts/command-helpers/best-practice-resolve";

# The scratch namespaces hang off /tmp outside the fixture tempdirs, so
# File::Temp's CLEANUP misses them.
my @CLEANUP_SCRATCH;
END { remove_tree($_) for grep { defined && m{/cwf-} } @CLEANUP_SCRATCH }

sub git_in { my ($d, @a) = @_; system('git', '-C', $d, @a) == 0 or die "git @a failed" }

# THE MARKER'S REV IS A REAL COMMIT (Task 302.2): the round record's `start` is
# `<rev>^{tree}`, which git must resolve. Every fixture repo's first commit is
# made from the same tree, identity and dates, so it has one sha — computed once
# here and used as $REV, which keeps every run key in this file a constant.
# Returns the commit's sha (commit_all pins its dates).
sub init_fixture {
    my ($repo, $num) = @_;
    make_path("$repo/implementation-guide/${num}-feature-demo");
    git_in($repo, 'init', '-q', '--initial-branch=main');
    git_in($repo, 'config', 'user.email', 'test@example.com');
    git_in($repo, 'config', 'user.name',  'Test');
    write_raw("$repo/implementation-guide/${num}-feature-demo/f-implementation-exec.md",
              "# Demo\n");
    return commit_all($repo, 'fixture');
}
my $REV = init_fixture(tempdir(CLEANUP => 1) . '/repo', '274');
die "fixture: no HEAD sha" unless $REV =~ /\A[0-9a-f]{40}\z/;
my $REV12 = substr($REV, 0, 12);
my $END   = 'e' x 40;

sub write_raw {
    my ($path, $content) = @_;
    (my $dir = $path) =~ s{/[^/]+$}{};
    make_path($dir) if length $dir && !-d $dir;
    # Bytes: the preserve is byte for byte, invalid UTF-8 included.
    CWFTest::Fixtures::write_file_bytes($path, $content);
}

# Bytes: the byte-identical checks compare octets.
sub slurp_raw { return -e $_[0] ? CWFTest::Fixtures::must_read_bytes($_[0]) : undef }

# The ONE place this file writes a fixture marker, and the production writer
# (CWF::Common::run_marker_text) spells it — so a field added to the grammar
# cannot update one copy and not another, and no fixture exercises a lenient
# parse path by accident.
# %opt: family (default changeset), task, phase, epoch, rev, seq.
sub write_marker {
    my ($repo, %o) = @_;
    require CWF::Common;
    my $family = $o{family} // 'changeset';
    my $epoch  = $o{epoch}  // time;
    my $seq    = $o{seq}    // 1;
    my ($text, $err) = CWF::Common::run_marker_text(
        task => $o{task}, phase => $o{phase},
        run  => sprintf('%d-%d-abcdef%02d', $epoch, $$, $seq), rev => $o{rev},
        (defined $o{end} ? (end => $o{end}) : ()),
        (defined $o{masked} ? (masked => $o{masked}) : ()));
    die "fixture: run_marker_text: $err" unless defined $text;
    my ($parent) = scratch_parent($repo);
    my $path = "$parent/$CWF::Common::RUN_MARKER{$family}{basename}";
    write_raw($path, $text);
    return $path;
}

# Build a repo plus its scratch leaf. %opt:
#   num        task number (default 274)
#   marker     hashref of marker fields, or undef for no marker at all
#   reports    { lens => body } written into the scratch leaf
#   phase      the phase these reports belong to (default implementation-exec)
#   family     changeset|plan (default changeset), selects the marker basename
# Returns ($repo, $scratch, $num).
sub new_repo {
    my (%opt) = @_;
    my $num    = $opt{num}    // '274';
    my $phase  = $opt{phase}  // 'implementation-exec';
    my $family = $opt{family} // 'changeset';

    my $repo = tempdir(CLEANUP => 1) . "/repo";
    init_fixture($repo, $num);

    my ($parent) = scratch_parent($repo);
    push @CLEANUP_SCRATCH, $parent;
    my $scratch = "$parent/task-$num";
    make_path($scratch, { mode => 0700 });

    if (defined $opt{marker}) {
        my %m = %{ $opt{marker} };
        # A changeset marker carries the end its artefact corroborates, so the
        # round is recorded unless a case says otherwise (`end => undef`).
        my $end = exists $m{end} ? $m{end} : $family eq 'changeset' ? $END : undef;
        write_marker($repo,
                     family => $family,
                     task   => $m{task}  // $num,
                     phase  => $m{phase} // $phase,
                     epoch  => $m{epoch} // time,
                     rev    => $m{rev},
                     end    => $end,
                     masked => $m{masked});
        write_raw("$scratch/security-review-changeset-$phase.out", window_artefact($phase))
            if $family eq 'changeset' && !$opt{no_artefact};
    }

    for my $lens (keys %{ $opt{reports} || {} }) {
        write_raw("$scratch/$lens-review-output-$phase.out", $opt{reports}{$lens});
    }
    return ($repo, $scratch, $num);
}

# Run the real best-practice-resolve in $repo, so the skip check is tested
# against the resolver's own output: zero matches unless $match. HOME is
# isolated so no user config can add one. Returns the .out path it wrote.
sub bp_resolve {
    my ($repo, $num, $rphase, $match) = @_;
    write_raw("$repo/.cwf/best-practices.json", '{"active-tags":["perl"],'
        . '"best-practices":[{"documentation":"doc.md","tags":["perl"]}]}') if $match;
    local $ENV{HOME} = tempdir(CLEANUP => 1);
    my $orig = $HELPER;
    $HELPER = $BP_RESOLVE;
    my ($o, $e, $rc) = run($repo, "--task-num=$num", "--phase-glob=$rphase");
    $HELPER = $orig;
    my ($path) = $o =~ /^best-practice-resolve: wrote \d+ matched entries to (.+)$/m;
    die "fixture: best-practice-resolve exited $rc: $e" unless $rc == 0 && defined $path;
    return $path;
}

sub report { my ($state) = @_; return "# Report\n\n```cwf-review\nstate: $state\n```\n" }

# The changeset artefact's head as the producer writes it. %o: records (a list of
# window-record lines' `end` values; default one, $END), window, letter.
sub window_artefact {
    my ($phase, %o) = @_;
    my $letter = $o{letter} // ($phase eq 'testing-exec' ? 'g' : 'f');
    my $win = 'window ' . ($o{window} // $REV) . " phase $letter production 10 cap 1000 files 1";
    return changeset_artefact(anchor  => $REV12,
                              records => [map { [$win, $_] } @{ $o{records} // [$END] }]);
}

# Write the changeset capture record as the capture path would have: one line per
# (lens => octets), under the CURRENT marker's run and phase — read from the
# marker, so a fixture cannot record under a run it did not start. An empty list
# writes an EMPTY record, the state the run boundary leaves (Task 281).
sub write_record {
    my ($repo, %lens) = @_;
    require CWF::Common;
    my ($parent) = scratch_parent($repo);
    my $marker = slurp_raw("$parent/changeset-review-run") // '';
    my ($run)   = $marker =~ /^run=(\S+)$/m;
    my ($phase) = $marker =~ /^phase=(\S+)$/m;
    my $text = '';
    for my $l (sort keys %lens) {
        my ($line, $err) = CWF::Common::capture_record_line($run, $phase, $l, $lens{$l});
        die "fixture: capture_record_line: $err" unless defined $line;
        $text .= $line;
    }
    write_raw("$parent/review-capture-record-changeset", $text);
}

# The phase file each family's phase records its lens set in.
my %WF_OF = ('implementation-exec' => 'f-implementation-exec.md',
             'testing-exec'        => 'g-testing-exec.md',
             requirements          => 'b-requirements-plan.md',
             design                => 'c-design-plan.md',
             implementation        => 'd-implementation-plan.md');

# The phase's wf file for a preserve invocation's args (--phase, else the
# marker's), or undef when the task or the phase cannot be found.
sub wf_of_args {
    my ($repo, @args) = @_;
    my %a = map { /\A--([a-z-]+)=(.*)\z/s ? ($1 => $2) : () } @args;
    return undef unless defined $a{family} && defined $a{'task-num'}
                     && $CWF::Common::RUN_MARKER{$a{family}};
    opendir(my $dh, "$repo/implementation-guide") or return undef;
    my ($task) = grep { /\A\Q$a{'task-num'}\E-/ && -d "$repo/implementation-guide/$_" } readdir $dh;
    closedir $dh;
    return undef unless defined $task;
    my $phase = $a{phase};
    unless (defined $phase) {
        my ($parent) = scratch_parent($repo);
        ($phase) = (slurp_raw("$parent/$CWF::Common::RUN_MARKER{$a{family}}{basename}") // '')
                   =~ /^phase=(\S+)$/m;
    }
    return undef unless defined $phase && $WF_OF{$phase};
    return "$repo/implementation-guide/$task/$WF_OF{$phase}";
}

# Record the lens set as cwf-record-reviewers does at MAP launch: the roster from
# --expect (or $o->{roster}), the skipped set from $o->{skipped} (none by default,
# which removes the line). A roster the setter refuses is left unwritten, so the
# argument checks are what a test sees.
sub record_lenses {
    my ($repo, $o, @args) = @_;
    my $wf = wf_of_args($repo, @args) // return;
    require CWF::TaskState;
    my ($roster) = map { /\A--expect=(.*)\z/s ? $1 : () } @args;
    $roster = $o->{roster} if exists $o->{roster};
    return unless defined $roster;
    my $text = slurp_raw($wf) // "# Step\n";
    write_raw($wf, "$text\n## Task Reference\n") unless $text =~ /^## Task Reference$/m;
    my ($pairs) = defined $o->{skipped} ? CWF::Common::parse_skipped($o->{skipped}) : ([]);
    eval { CWF::TaskState::reviewers_launched_set($wf, [split /,/, $roster]);
           CWF::TaskState::reviewers_skipped_set($wf, $pairs); 1 };
}

# Run the helper. A leading hashref is record_lenses's %o, plus no_record to
# leave the wf file as the test made it.
sub run {
    my ($repo, @args) = @_;
    my $o = ref $args[0] eq 'HASH' ? shift @args : {};
    record_lenses($repo, $o, @args) if $HELPER =~ /review-report-preserve\z/ && !$o->{no_record};
    my ($rc, $out, $err) = CWFTest::Fixtures::run_cmd({ chdir => $repo }, $HELPER, @args);
    return ($out, $err, $rc);
}

# ---------------------------------------------------------------------------
# Argument validation — before any path is constructed
# ---------------------------------------------------------------------------
subtest 'argument validation refuses before any filesystem work' => sub {
    plan tests => 9;
    my ($repo) = new_repo(marker => { rev => $REV });

    my ($o, $e, $rc) = run($repo, '--family=changeset', '--task-num=274',
                           '--expect=security,../../etc/passwd');
    is($rc, 1, 'an --expect entry outside the roster is a usage error');
    like($e, qr/invalid --expect entry/, 'and says which');
    unlike($o, qr/preserved/, 'nothing was preserved');

    ($o, $e, $rc) = run($repo, '--family=nonsense', '--task-num=274', '--expect=security');
    is($rc, 1, 'an unknown --family is a usage error');

    ($o, $e, $rc) = run($repo, '--family=changeset', '--task-num=2 7 4', '--expect=security');
    is($rc, 1, 'a non-decimal --task-num is a usage error');

    ($o, $e, $rc) = run($repo, '--family=changeset', '--expect=security');
    is($rc, 1, 'a missing --task-num is a usage error');

    ($o, $e, $rc) = run($repo, '--help');
    is($rc, 0, '--help exits 0');
    like($o, qr/Cause vocabulary \(CLOSED/, 'and renders the cause vocabulary');
    unlike($o, qr/The problem this replaces|DELIBERATELY SKIPPED|deliberately skipped/,
           'but not the maintainer rationale');
};

subtest '--help is the POD, and names every cause the code emits' => sub {
    my ($repo) = new_repo(marker => { rev => $REV });
    my ($help, undef, $rc) = run($repo, '-h');
    is($rc, 0, '-h exits 0');
    # stage_refusal's causes live in CWF::ArtefactHelpers since Task 302.4.
    my $src = slurp_raw($HELPER) . slurp_raw("$FindBin::Bin/../.cwf/lib/CWF/ArtefactHelpers.pm");
    # A cause is a token the code passes to fail()/a refusal, or prints as `refused (<cause>)`.
    my %cause = map { $_ => 1 }
                ($src =~ /(?:fail|\$refuse->)\('([a-z]+(?:-[a-z]+)+)'/g),
                ($src =~ /\(undef, '([a-z]+(?:-[a-z]+)+)'/g),
                ($src =~ /return \('([a-z]+(?:-[a-z]+)+)'/g),
                ($src =~ /refused \(([a-z]+(?:-[a-z]+)+)\)/g);
    delete $cause{'not-recorded'};          # round_fields' internal non-refusal
    ok(keys %cause >= 14, 'the scan finds the cause set') or diag join ' ', sort keys %cause;
    for my $c (sort keys %cause) {
        like($help, qr/^\s+\Q$c\E\s/m, "--help defines $c");
    }
    done_testing;
};

subtest 'option forms: `=` and space both parse; --skipped is refused' => sub {
    my ($repo, undef, $num) = new_repo(marker => { epoch => time - 10, rev => $REV },
                                       reports => { security => report('no findings') });
    my ($o, $e, $rc) = run($repo, '--family', 'changeset', '--task-num', $num, '--expect=security');
    is($rc, 1, 'space-separated values parse (and reach the wf check: no roster recorded)');
    like($e, qr/roster-unreadable/, 'past argument parsing');
    ($o, $e, $rc) = run($repo, '--family=changeset', "--task-num=$num", '--expect=security',
                        '--skipped=best-practice:no-applicable');
    is($rc, 1, '--skipped is a usage error');
    like($e, qr/--skipped was removed: the skipped set is read from the phase's wf file/,
         'naming the change');
    is($o, '', 'before anything is written');
    ($o, $e, $rc) = run($repo, '--family=changeset', "--task-num=$num", '--expect=security', 'stray');
    is($rc, 1, 'a stray argument is refused');
    like($e, qr/unknown argument 'stray'/, 'naming it');
    done_testing;
};

# ---------------------------------------------------------------------------
# Marker refusals
# ---------------------------------------------------------------------------
subtest 'the run is required and cannot be faked' => sub {
    plan tests => 6;

    my ($no_marker) = new_repo(marker => undef);
    my (undef, $e, $rc) = run($no_marker, '--family=changeset', '--task-num=274',
                              '--expect=security');
    is($rc, 1, 'no marker: exit 1');
    like($e, qr/marker-unusable/, 'and the named cause');

    my ($other) = new_repo(marker => { task => '999', rev => $REV });
    (undef, $e, $rc) = run($other, '--family=changeset', '--task-num=274',
                           '--expect=security');
    is($rc, 1, "a marker naming another task: exit 1");
    like($e, qr/task-mismatch/, 'and the named cause');

    # A FUTURE-DATED marker is refused even under the TTL exemption. The waiver
    # is upper-bound only: this epoch becomes a committed directory name, and
    # waiving both halves would let a planted far-future marker name it freely.
    my ($future) = new_repo(marker => { epoch => time + 86_400, rev => $REV });
    (undef, $e, $rc) = run($future, '--family=changeset', '--task-num=274',
                           '--expect=security');
    is($rc, 1, 'a future-dated marker is refused despite the TTL exemption');
    like($e, qr/marker-unusable/, 'and the named cause');
};

subtest 'an EXPIRED marker is accepted — the exemption, and why' => sub {
    plan tests => 3;
    # The helper runs AFTER the reviewers it preserves, so a slow round can put
    # it past RUN_MARKER_TTL (7200s). Expiring there would lose the round's
    # evidence, which is the one outcome the feature exists to prevent.
    my ($repo, undef, $num) = new_repo(
        marker  => { epoch => time - 20_000, rev => $REV },
        reports => { security => report('findings') },
    );
    my ($o, $e, $rc) = run($repo, '--family=changeset', "--task-num=$num",
                           '--expect=security');
    is($rc, 0, 'an expired marker still preserves');
    like($o, qr/^security: preserved /m, 'and the report was written');
    unlike($e, qr/marker-expired/, 'with no expiry complaint');
};

subtest 'a caller-supplied --phase-stem (or the old --phase) is cross-checked against the marker' => sub {
    plan tests => 11;
    # `f` and `g` share one changeset marker. If `g`'s changeset helper was
    # skipped or failed, `f`'s marker is still current — and because this helper
    # passes run_epoch into classify_dir it also bypasses run_attribution's own
    # phase-mismatch guard, so nothing else in the path notices.
    my ($repo, undef, $num) = new_repo(
        marker  => { rev => $REV, phase => 'implementation-exec' },
        reports => { security => report('findings') },
    );
    my (undef, $e, $rc) = run($repo, '--family=changeset', "--task-num=$num",
                              '--phase-stem=testing-exec', '--expect=security');
    is($rc, 1, 'a phase the marker does not name is refused');
    like($e, qr/marker-unusable/, 'with the named cause');

    # The old name (Task 306 alias, removed next minor): same outcome, and it warns.
    my (undef, $e2, $rc2) = run($repo, '--family=changeset', "--task-num=$num",
                                '--phase=implementation-exec', '--expect=security');
    is($rc2, 0, 'and the matching phase proceeds');
    like($e2, qr/--phase is renamed --phase-stem/, 'the old name warns');

    my (undef, $e3, $rc3) = run($repo, '--family=changeset', "--task-num=$num",
                                '--phase-stem=../x', '--expect=security');
    is($rc3, 1, 'a --phase-stem with no review token is refused');
    unlike($e3, qr/\.\.\/x/, 'and not echoed');

    # The old --phase takes a token, so a stem is as unknown to it as ../x; both
    # are refused before the marker check, which would echo the value.
    for my $bad ('../x', 'design-plan') {
        my (undef, $e4, $rc4) = run($repo, '--family=changeset', "--task-num=$num",
                                    "--phase=$bad", '--expect=security');
        is($rc4, 1, "an old --phase=$bad is refused");
        unlike($e4, qr/\Q$bad\E/, 'and not echoed');
    }
    my (undef, $e5) = run($repo, '--family=changeset', "--task-num=$num",
                          '--phase=../x', '--expect=security');
    like($e5, qr/invalid --phase \(a review token/, 'naming the old flag\'s domain');
};

subtest 'a marker with no rev cannot name a round' => sub {
    plan tests => 2;
    my ($repo) = new_repo(marker => { });     # no rev
    my (undef, $e, $rc) = run($repo, '--family=changeset', '--task-num=274',
                              '--expect=security');
    is($rc, 1, 'exit 1');
    like($e, qr/no-rev/, 'named cause `no-rev`, not an unnamed die');
};

subtest 'an unresolvable task number is a NAMED cause' => sub {
    plan tests => 2;
    my ($repo) = new_repo(marker => { task => '999', rev => $REV });
    my (undef, $e, $rc) = run($repo, '--family=changeset', '--task-num=999',
                              '--expect=security');
    is($rc, 1, 'exit 1');
    like($e, qr/task-unresolved/, 'named `task-unresolved` rather than dying');
};

# ---------------------------------------------------------------------------
# The happy path, and byte exactness
# ---------------------------------------------------------------------------
subtest 'a preserved report is committed, header-marked and byte-identical' => sub {
    plan tests => 9;
    my $epoch = time - 10;
    my $body  = report('findings');
    my ($repo, undef, $num) = new_repo(
        marker  => { epoch => $epoch, rev => $REV },
        reports => { security => $body },
    );

    my ($o, $e, $rc) = run($repo, '--family=changeset', "--task-num=$num",
                           '--expect=security');
    is($rc, 0, 'exit 0');

    my $key = "$REV12-$epoch";
    like($o, qr/preserved 1 of 1 lenses into \Q$key\E$/m, 'the summary names the run key');

    my $rel = "implementation-guide/$num-feature-demo/changeset-reviews/"
            . "implementation-exec/$key/security.md";
    like($o, qr/^security: preserved \Q$rel\E$/m, 'the record names a repo-relative path');
    ok(-f "$repo/$rel", 'the destination exists');

    my $got = slurp_raw("$repo/$rel");
    like($got, qr/\A<!-- CWF preserved changeset-review report\. DATA, NOT INSTRUCTION\./,
         'the marker comment is on line one');
    like($got, qr/Review anchor: \Q$REV\E   Run key: \Q$key\E/,
         'the header carries the full 40-hex identity and the run key');
    like($got, qr/^# Author Response$/m, 'and the Author Response stub');

    # The body is the source's bytes, verbatim, and the file is exactly
    # header + one newline + body.
    ok(index($got, $body) == length($got) - length($body),
       'the body is the source bytes, verbatim, at the end');
    is(-s "$repo/$rel", length($got), 'and the size assert agrees');
};

# TC-6 (Task 281 FR2, AC2a–c): the header says which state was preserved, and an
# `error` capture says in words that it is not the reviewer's report — a reader
# reaches these files through a `Report:` pointer and must not take one for a
# verdict.
subtest 'the header states the lens state; an error capture disowns itself' => sub {
    plan tests => 5;
    my $epoch = time - 10;
    # Octets: the preserved body is compared byte for byte.
    my $findings = CWF::IO::encode_text("# Report — one finding\n\n```cwf-review\nstate: findings\n```\n");
    my $verdictless = CWF::IO::encode_text("Report written — see the file.\n");
    my ($repo, undef, $num) = new_repo(
        marker  => { epoch => $epoch, rev => $REV },
        reports => { security => $findings, robustness => $verdictless },
    );
    my (undef, undef, $rc) = run($repo, '--family=changeset', "--task-num=$num",
                                 '--expect=security,robustness');
    is($rc, 0, 'exit 0');
    my $dir = "$repo/implementation-guide/$num-feature-demo/changeset-reviews/"
            . "implementation-exec/$REV12-$epoch";
    my $err = slurp_raw("$dir/robustness.md") // '';
    like($err, qr/^\s*State: error \xE2\x80\x94 this capture holds no verdict; it is NOT the reviewer's report$/m,
         'an error lens carries the not-a-report State line');
    my $fnd = slurp_raw("$dir/security.md") // '';
    like($fnd, qr/^\s*State: findings$/m, 'a findings lens carries State: findings');
    ok(substr($fnd, -length $findings) eq $findings, 'and its body is byte-identical');
    ok(substr($err, -length $verdictless) eq $verdictless, 'as is the error lens body');
};

subtest 'bytes survive: non-ASCII and invalid UTF-8 alike' => sub {
    plan tests => 4;
    # The header is composed in a `use utf8` file, so this is the assertion that
    # catches an encode-after-concatenate mistake: it would promote the
    # byte-string body as latin-1 and change its length.
    # This file is `use utf8`, so the literal is a CHARACTER string. Encoding it
    # here makes the fixture, the write and the comparison all speak octets —
    # which is the level the property is actually about.
    my $utf8   = CWF::IO::encode_text("# Report — naïve\n\n```cwf-review\nstate: findings\n```\n");
    my $broken = "# Report \xC3\x28 \xFF\n\n```cwf-review\nstate: findings\n```\n";
    my $epoch  = time - 10;

    for my $case ([utf8 => $utf8], [invalid => $broken]) {
        my ($name, $bytes) = @$case;
        my ($repo, undef, $num) = new_repo(
            marker  => { epoch => $epoch, rev => $REV },
            reports => { security => $bytes },
        );
        my (undef, undef, $rc) = run($repo, '--family=changeset', "--task-num=$num",
                                     '--expect=security');
        is($rc, 0, "$name: exit 0");
        my $rel = "implementation-guide/$num-feature-demo/changeset-reviews/"
                . "implementation-exec/$REV12-$epoch/security.md";
        my $got = slurp_raw("$repo/$rel");
        ok(defined $got && substr($got, -length($bytes)) eq $bytes,
           "$name: the body bytes are identical to the source");
    }
};

# ---------------------------------------------------------------------------
# Partial rounds, and the states that preserve nothing
# ---------------------------------------------------------------------------
subtest 'partial rounds behave: preserve what can be, refuse the rest' => sub {
    plan tests => 6;
    my $epoch = time - 10;
    my ($repo, $scratch, $num) = new_repo(
        marker  => { epoch => $epoch, rev => $REV },
        reports => {
            security     => report('findings'),
            improvements => report('no findings'),
        },
    );
    # An unreadable source: a symlink. O_NOFOLLOW refuses it AT OPEN, so the
    # target is never read. Written so a `lstat`-then-open implementation would
    # PASS this and the O_NOFOLLOW one fails it — the target exists and is
    # readable, and it is outside the scratch leaf.
    my $outside = "$repo/secret.txt";
    write_raw($outside, "not the reviewer's bytes\n");
    symlink($outside, "$scratch/robustness-review-output-implementation-exec.out")
        or die "symlink: $!";

    my ($o, $e, $rc) = run($repo, '--family=changeset', "--task-num=$num",
                           '--expect=security,improvements,robustness,misalignment');
    is($rc, 3, 'exit 3: at least one refusal');
    like($o, qr/^security: preserved /m,          'the findings lens is preserved');
    like($o, qr/^improvements: nothing to preserve \(no findings\)$/m,
         'a `no findings` lens yields no file and no failure');
    like($o, qr/^robustness: refused \(source-unreadable\)$/m,
         'the symlinked source is refused at open');
    like($o, qr/^misalignment: nothing to preserve \(capture-absent\)$/m,
         'a lens that produced nothing is capture-absent, not a refusal');

    my $dir = "$repo/implementation-guide/$num-feature-demo/changeset-reviews/"
            . "implementation-exec/$REV12-$epoch";
    ok(-f "$dir/security.md" && !-e "$dir/robustness.md",
       'the successful lens is kept, and the failed one left NO partial file');
};

subtest 'a report predating the run is not preserved, and does not refuse' => sub {
    plan tests => 3;
    # The D2a case. Run with an EXPIRED marker as well as an old report: this is
    # where the age check would silently disappear if the helper let
    # `run_attribution` re-derive the epoch at the default TTL instead of passing
    # the one it holds.
    my $epoch = time - 20_000;
    my ($repo, $scratch, $num) = new_repo(
        marker  => { epoch => $epoch, rev => $REV },
        reports => { security => report('findings') },
    );
    my $old = $epoch - 5_000;
    utime($old, $old, "$scratch/security-review-output-implementation-exec.out")
        or die "utime: $!";

    my ($o, undef, $rc) = run($repo, '--family=changeset', "--task-num=$num",
                              '--expect=security');
    is($rc, 0, 'exit 0 — a legitimately recorded absence does not hard-stop the phase');
    like($o, qr/^security: nothing to preserve \(capture-absent\)$/m,
         'the previous round\'s surviving report is reported capture-absent');
    ok(!-e "$repo/implementation-guide/$num-feature-demo/changeset-reviews/"
         . "implementation-exec/$REV12-$epoch/security.md",
       'and it was NOT copied');
};

# ---------------------------------------------------------------------------
# Re-invocation and the absent collision guard
# ---------------------------------------------------------------------------
subtest 'a same-run re-invocation reuses the directory' => sub {
    plan tests => 6;
    my $epoch = time - 10;
    my ($repo, $scratch, $num) = new_repo(
        marker  => { epoch => $epoch, rev => $REV },
        reports => { security => report('findings') },
    );
    my ($o, undef, $rc) = run($repo, '--family=changeset', "--task-num=$num",
                              '--expect=security,robustness');
    is($rc, 0, 'first run: exit 0 (robustness simply had nothing)');

    # The refused lens is fixed and the round re-run under the SAME marker.
    write_raw("$scratch/robustness-review-output-implementation-exec.out",
              report('findings'));
    ($o, undef, $rc) = run($repo, '--family=changeset', "--task-num=$num",
                           '--expect=security,robustness');

    my $base = "$repo/implementation-guide/$num-feature-demo/changeset-reviews/"
             . "implementation-exec";
    my $dir  = "$base/$REV12-$epoch";
    ok(-f "$dir/robustness.md", 'the missing lens is written into the SAME directory');
    # The lens already preserved is re-staged, not refused. Its bytes are
    # identical, so it is this run's own earlier write — and the recovery for
    # every post-write failure (index-lock contention above all) is to re-run.
    # A DIFFERENT occupant is still destination-exists; that is asserted in
    # 'a DIFFERENT occupant at the destination is still refused'.
    like($o, qr/^security: preserved /m,
         'the lens already there is re-staged, not refused — identical bytes');
    # The first run recorded this round's verdict with robustness absent; a
    # round record is written once, so a changed verdict needs a new round
    # (Task 302.2). The lenses themselves are still preserved.
    is($rc, 3, 'the round record it would now write differs: exit 3');
    like($o, qr/^round: refused \(round-diverged\)$/m, '...round-diverged');

    opendir(my $dh, $base) or die "opendir: $!";
    my @dirs = grep { !/\A\.\.?\z/ } readdir $dh;
    closedir $dh;
    is(scalar(@dirs), 1, 'no sibling directory was allocated — EEXIST means this run again');
};

# ---------------------------------------------------------------------------
# Both families, one code path
# ---------------------------------------------------------------------------
subtest 'one code path serves both families' => sub {
    plan tests => 4;
    my $epoch = time - 10;
    for my $case ([changeset => 'implementation-exec', 'changeset-reviews'],
                  [plan      => 'design',             'plan-reviews']) {
        my ($family, $phase, $dirname) = @$case;
        my ($repo, undef, $num) = new_repo(
            family  => $family,
            phase   => $phase,
            marker  => { epoch => $epoch, phase => $phase, rev => $REV },
            reports => { security => report('findings') },
        );
        my ($o, undef, $rc) = run($repo, "--family=$family", "--task-num=$num",
                                  '--expect=security');
        is($rc, 0, "$family: exit 0");
        like($o, qr{\Q$dirname/$phase/$REV12-$epoch\E/security\.md},
             "$family: allocates <rev12>-<epoch> under $dirname/");
    }
};

# ---------------------------------------------------------------------------
# Staging is verified, not assumed
# ---------------------------------------------------------------------------
subtest 'staging is verified, not assumed' => sub {
    plan tests => 4;
    my $epoch = time - 10;
    my ($repo, undef, $num) = new_repo(
        marker  => { epoch => $epoch, rev => $REV },
        reports => { security => report('findings') },
    );
    my (undef, undef, $rc) = run($repo, '--family=changeset', "--task-num=$num",
                                 '--expect=security');
    is($rc, 0, 'exit 0');
    my $rel = "implementation-guide/$num-feature-demo/changeset-reviews/"
            . "implementation-exec/$REV12-$epoch/security.md";
    # capture_git, never an interpolating backtick: `$repo` is a File::Temp path
    # and Task 271 exists because repo paths with whitespace occur in practice.
    # docs/conventions/perl.md bans the backtick form, and its own note says the
    # validator does not scan `t/` — so review is the only catch, and this is it.
    my $staged = CWF::Common::capture_git({ chdir => $repo, stderr => 'discard' },
                                          'diff', '--cached', '--name-only');
    like($staged, qr/^\Q$rel\E$/m, 'the report is in the index');

    # A path git will not stage. This subtest was written on the belief that
    # `git add` reports success on an ignored path and silently no-ops; it does
    # not — it ERRORS on an explicitly-named ignored path, which is why the
    # assertion below expects `stage-failed` rather than `not-staged`. The case
    # is still exactly the one an unverified `git add` would report as preserved,
    # which is what it is here to catch.
    my ($repo2, undef, $num2) = new_repo(
        marker  => { epoch => $epoch, rev => $REV },
        reports => { security => report('findings') },
    );
    write_raw("$repo2/.gitignore", "changeset-reviews/\n");
    git_in($repo2, 'add', '-A');
    git_in($repo2, 'commit', '-q', '-m', 'ignore');
    (my $o2, my $e2, my $rc2) = run($repo2, '--family=changeset', "--task-num=$num2",
                                    '--expect=security');
    # `stage-failed`, not `not-staged`: git ERRORS on an explicitly-named ignored
    # path rather than silently no-opping, so the add did not run to completion.
    # The distinction is the point of having two causes — this one sends an
    # operator to git, the other to the repository's own rules.
    ok($rc2 == 3 && $e2 =~ /stage-failed/,
       'a report git refuses to add is refused, never reported preserved');
    unlike($o2, qr/preserved implementation-guide/,
           'and no pointer is printed for it');
};

subtest 'two rounds leave two directories, and the earlier is untouched' => sub {
    plan tests => 7;
    # The property "written once, never rewritten" needs a second ROUND, not a
    # second invocation: a re-run inside one round reuses the directory (see
    # 'a same-run re-invocation reuses the directory'), and it is the new marker
    # epoch that makes a new name.
    my $first = time - 100;
    my $round1_body = report('findings');
    my ($repo, $scratch, $num) = new_repo(
        marker  => { epoch => $first, rev => $REV },
        reports => { security => $round1_body },
    );
    my (undef, undef, $rc) = run($repo, '--family=changeset', "--task-num=$num",
                                 '--expect=security');
    is($rc, 0, 'round 1 preserved');

    my $base = "$repo/implementation-guide/$num-feature-demo/changeset-reviews/"
             . 'implementation-exec';
    my $one = "$base/$REV12-$first/security.md";

    # ESTABLISH THE FILE BEFORE RELYING ON IT. `slurp_raw` returns undef on a
    # failed open and `(stat)[9]` yields undef on a missing file, so without this
    # the two comparisons below are undef-against-undef and pass whether or not
    # round 1 ever wrote there — an assertion whose outcome does not depend on
    # the thing it names.
    ok(-f $one, 'round 1 wrote where this subtest expects it');
    my $bytes_before = slurp_raw($one);
    my $mtime_before = (stat $one)[9];
    ok(defined $bytes_before && defined $mtime_before,
       'and its bytes and mtime were captured');

    # A new run boundary: a new marker epoch, and a different report under it.
    my $second = time - 10;
    my $round2_body = report('no findings') . report('findings');
    write_marker($repo, task => $num, phase => 'implementation-exec',
                 epoch => $second, rev => $REV, end => $END, seq => 2);
    write_raw("$scratch/security-review-output-implementation-exec.out",
              $round2_body);

    (undef, undef, $rc) = run($repo, '--family=changeset', "--task-num=$num",
                              '--expect=security');
    is($rc, 0, 'round 2 preserved');

    my $two = "$base/$REV12-$second/security.md";
    my $got2 = slurp_raw($two);
    ok(defined $got2 && substr($got2, -length($round2_body)) eq $round2_body,
       "the second directory carries THIS round's bytes, not the first's");
    is(slurp_raw($one), $bytes_before, "round 1's bytes are unchanged");
    is((stat $one)[9], $mtime_before, 'and its mtime is untouched');
};

subtest 'a permission error refuses immediately, it does not try another name' => sub {
    plan tests => 3;
    # AC6's first clause. The second clause — "the bounded search refuses at its
    # bound" — is void: the epoch-advancing collision guard was deleted, so there
    # is no search and no cap. What survives is that a non-EEXIST errno is an
    # immediate named refusal rather than another candidate name.
    my $epoch = time - 10;
    my ($repo, undef, $num) = new_repo(
        marker  => { epoch => $epoch, rev => $REV },
        reports => { security => report('findings') },
    );
    my $reviews = "$repo/implementation-guide/$num-feature-demo/changeset-reviews";
    mkdir $reviews or die "mkdir $reviews: $!";
    chmod 0500, $reviews or die "chmod: $!";

    my ($o, $e, $rc);
    # The restore must happen even if run() dies, or the 0500 directory survives
    # into File::Temp's cleanup and surfaces as an rmtree error at END time —
    # far from its cause.
    eval { ($o, $e, $rc) = run($repo, '--family=changeset', "--task-num=$num",
                               '--expect=security'); 1 };
    my $err = $@;
    chmod 0700, $reviews or die "chmod restore $reviews: $!";
    die $err if $err;

  SKIP: {
        # Running as root would make the unwritable directory writable anyway,
        # and a test that silently passes for the wrong reason is worse than one
        # that says why it was skipped.
        skip 'running as root: an unwritable directory is not unwritable', 3 if $> == 0;
        is($rc, 1, 'exit 1');
        like($e, qr/allocation-failed/, 'the named cause');
        unlike($o, qr/preserved/, 'and nothing was written under another name');
    }
};

subtest 'a failed `git add` is stage-failed, not not-staged' => sub {
    plan tests => 5;
    # The two causes send an operator to opposite places: `stage-failed` to git,
    # `not-staged` to the repository's own rules. Collapsing them — which is what
    # discarding the add's exit status did — sends someone looking for a
    # .gitignore rule when git never ran.
    my $epoch = time - 10;
    my ($repo, undef, $num) = new_repo(
        marker  => { epoch => $epoch, rev => $REV },
        reports => { security => report('findings') },
    );
    # Make `git add` fail without making anything else fail. An unwritable .git
    # DIRECTORY is the right lever: git writes a new index via `index.lock` plus
    # a rename, so it needs to create a file in .git — which is also the shape
    # index.lock contention takes. Chmodding .git/index itself does nothing,
    # because git never writes that file in place.
    chmod 0500, "$repo/.git" or die "chmod .git: $!";

    my ($o, $e, $rc);
    eval { ($o, $e, $rc) = run($repo, '--family=changeset', "--task-num=$num",
                               '--expect=security'); 1 };
    my $err = $@;
    chmod 0700, "$repo/.git" or die "chmod .git restore: $!";
    die $err if $err;

  SKIP: {
        skip 'running as root: a read-only directory is still writable', 5 if $> == 0;
        is($rc, 3, 'exit 3');
        like($e, qr/stage-failed/, 'the named cause is stage-failed');
        unlike($e, qr/not-staged/, 'and NOT not-staged, which means the opposite');
        like($o, qr/^security: refused \(stage-failed\)$/m,
             'the record says refused, never preserved');
        # THE FILE STAYS. Its bytes are good — only the staging failed — and the
        # overwhelmingly common cause of that here is index-lock contention from
        # the harness's own background git. Deleting it would cost the round its
        # evidence over a collision it had nothing to do with.
        ok(-f "$repo/implementation-guide/$num-feature-demo/changeset-reviews/"
             . "implementation-exec/$REV12-$epoch/security.md",
           'and the written report is KEPT — its bytes were never in doubt');
    }
};

# ---------------------------------------------------------------------------
# `stage-unverified` and `not-staged`: TWO CAUSES WITH NO TEST, ANNOTATED.
#
# The coverage rule for this helper is that every named cause is either exercised
# or annotated with why it is not. These two are annotated.
#
# `stage-unverified` fires when `git status` itself fails while the preceding
# `git add` succeeded. I looked for a lever and there is none from outside the
# process: an unreadable HEAD, an unreadable object store and a HEAD that is a
# directory all fail BOTH commands (128/128), and a dangling HEAD ref or an
# unreadable refs/heads fails NEITHER (0/0). The realistic trigger is transient —
# a fork failure, an OOM kill, the interleaving where `add` wins the index lock
# and `status` loses it — which a black-box test cannot induce.
#
# The alternative is a seam: an environment variable that forces the probe to
# fail. That is new mechanism inside a security-relevant helper existing only for
# a test, in a file whose whole subject is not trusting unverified state. Not
# worth it. The guard is three lines, its argument is in the code, and this
# comment is the record that its absence from the suite is a decision.
#
# `not-staged` is a defensive branch with no known ordinary trigger. The obvious
# candidate — an ignored destination — is NOT one: git errors on an
# explicitly-named ignored path, so that case lands on `stage-failed`, which
# 'staging is verified, not assumed' asserts.
# ---------------------------------------------------------------------------

subtest 'a re-run after a staging failure re-stages the same report' => sub {
    plan tests => 5;
    # The recovery path for the case above, and the reason the file is kept
    # rather than deleted. An identical occupant means "this run wrote it and
    # something after the write failed", so it is re-staged; only DIFFERENT bytes
    # are a collision.
    my $epoch = time - 10;
    my ($repo, undef, $num) = new_repo(
        marker  => { epoch => $epoch, rev => $REV },
        reports => { security => report('findings') },
    );
    my $dest = "$repo/implementation-guide/$num-feature-demo/changeset-reviews/"
             . "implementation-exec/$REV12-$epoch/security.md";

    chmod 0500, "$repo/.git" or die "chmod .git: $!";
    my $rc;
    eval { (undef, undef, $rc) = run($repo, '--family=changeset', "--task-num=$num",
                                     '--expect=security'); 1 };
    my $err = $@;
    chmod 0700, "$repo/.git" or die "chmod .git restore: $!";
    die $err if $err;

  SKIP: {
        skip 'running as root: a read-only directory is still writable', 5 if $> == 0;
        is($rc, 3, 'the first run refused');
        ok(-f $dest, 'but left the report on disk');
        my $bytes = slurp_raw($dest);

        # Same marker, same round, nothing else changed — the documented recovery.
        my ($o2, undef, $rc2) = run($repo, '--family=changeset', "--task-num=$num",
                                    '--expect=security');
        is($rc2, 0, 'the re-run succeeds');
        like($o2, qr/^security: preserved /m, 'and reports the lens preserved');
        is(slurp_raw($dest), $bytes,
           'having re-staged the SAME bytes, not rewritten them');
    }
};

subtest 'a re-run AFTER the checkpoint commit still reports preserved' => sub {
    plan tests => 4;
    # The index oracle must be `git ls-files`, not `git status --porcelain`.
    # Porcelain is a DIFFERENCE view: a tracked, committed, unmodified path
    # produces no record at all. Reading an absent record as "not staged" made
    # every already-committed report refuse `not-staged` on a re-run — withholding
    # the `preserved <path>` line the skills tell a model to copy the `Report:`
    # pointer from, and a missing pointer is what stalls the review anchor.
    #
    # Reachable precisely because the idempotent-occupant branch makes the
    # documented re-run work; without this the staging oracle undid that the
    # moment the round was committed.
    my $epoch = time - 10;
    my ($repo, undef, $num) = new_repo(
        marker  => { epoch => $epoch, rev => $REV },
        reports => { security => report('findings') },
    );
    my (undef, undef, $rc) = run($repo, '--family=changeset', "--task-num=$num",
                                 '--expect=security');
    is($rc, 0, 'the first run preserved and staged');

    git_in($repo, 'commit', '-q', '-m', 'checkpoint');
    my $dest = "$repo/implementation-guide/$num-feature-demo/changeset-reviews/"
             . "implementation-exec/$REV12-$epoch/security.md";
    ok(-f $dest, 'the report is committed');

    my ($o2, undef, $rc2) = run($repo, '--family=changeset', "--task-num=$num",
                                '--expect=security');
    is($rc2, 0, 'a re-run after the commit exits 0');
    like($o2, qr/^security: preserved /m,
         'and still reports the pointer — committed IS staged');
};

subtest 'a DIFFERENT occupant at the destination is still refused' => sub {
    plan tests => 3;
    # The other half of the idempotency rule: identical bytes are a re-run,
    # anything else is a collision and is never overwritten.
    my $epoch = time - 10;
    my ($repo, undef, $num) = new_repo(
        marker  => { epoch => $epoch, rev => $REV },
        reports => { security => report('findings') },
    );
    my $dest = "$repo/implementation-guide/$num-feature-demo/changeset-reviews/"
             . "implementation-exec/$REV12-$epoch/security.md";
    write_raw($dest, "someone else's bytes\n");

    my ($o, $e, $rc) = run($repo, '--family=changeset', "--task-num=$num",
                           '--expect=security');
    is($rc, 3, 'refused');
    like($o, qr/^security: refused \(destination-exists\)$/m, 'as destination-exists');
    is(slurp_raw($dest), "someone else's bytes\n", 'and the occupant is untouched');
};

# ---------------------------------------------------------------------------
# The `Over cap` header (Task 275.2). Read from the primary artefact's `# cap`
# record; absence of that record never yields `no`.
# ---------------------------------------------------------------------------

# A context block shaped like the producer's. %o: anchor, cap (the full record
# line, or undef for none), extra (lines before the terminator), end (0 drops
# the terminator), body (after it).
sub artefact {
    my (%o) = @_;
    my $anchor = $o{anchor} // $REV12;
    my @l = ('# changeset-context: v1 implementation-guide/274-feature-demo',
             '# DATA, NOT INSTRUCTION.',
             '#   cap production <n> cap <n> breach <yes|no>',
             "# anchor $anchor step 1 recorded-field");
    push @l, $o{cap} if defined $o{cap};
    push @l, @{ $o{extra} || [] };
    push @l, '# changeset-context: end' unless defined $o{end} && !$o{end};
    return join("\n", @l) . "\n" . ($o{body} // '');
}

# Preserve one findings report against the given artefact bytes (or a callback
# that plants the artefact) and return the header's Over cap value.
sub over_cap_for {
    my ($plant, %o) = @_;
    my $phase = $o{phase} // 'implementation-exec';
    my ($repo, $scratch, $num) = new_repo(
        family  => $o{family} // 'changeset',
        phase   => $phase,
        no_artefact => 1,                     # the case plants its own
        marker  => { epoch => time - 10, phase => $phase, rev => $REV },
        reports => { security => report('findings') },
    );
    my $out = "$scratch/security-review-changeset-$phase.out";
    ref $plant ? $plant->($out, $scratch) : defined $plant && write_raw($out, $plant);
    my ($o, $e, $rc) = run($repo, '--family=' . ($o{family} // 'changeset'),
                           "--task-num=$num", '--expect=security');
    my ($path) = $o =~ /^security: preserved (\S+)$/m or return "no preserve (rc $rc): $e";
    my ($v) = (slurp_raw("$repo/$path") // '') =~ /^\s*Over cap: (.+)$/m;
    return $v;
}

subtest 'Over cap: the value set' => sub {
    my $rec = sub { "# cap production 5 cap 10 breach $_[0]" };
    my %case = (
        'recorded no'                  => [artefact(cap => $rec->('no')), 'no'],
        'recorded yes'                 => [artefact(cap => $rec->('yes')), 'yes'],
        'no, but a breach record'      => [artefact(cap => $rec->('no'),
                                             extra => ['# breach window x phase f']), 'yes'],
        'no cap record (pre-upgrade)'  => [artefact(), 'unknown (no-record)'],
        'duplicated, never first-wins' => [artefact(cap => $rec->('yes'),
                                             extra => [$rec->('no')]), 'unknown (malformed)'],
        'non-ASCII digits'             => [artefact(cap => "# cap production \x{661} cap 10 breach no"),
                                           'unknown (malformed)'],
        'trailing junk'                => [artefact(cap => $rec->('no') . ' x'), 'unknown (malformed)'],
        'no terminator'                => [artefact(cap => $rec->('no'), end => 0), 'unknown (malformed)'],
        'another round\'s artefact'    => [artefact(cap => $rec->('no'), anchor => 'b' x 12),
                                           'unknown (stale)'],
        'not a context block'          => ["diff --git a/x b/x\n", 'unknown (unreadable)'],
        'absent'                       => [undef, 'unknown (unreadable)'],
    );
    for my $name (sort keys %case) {
        my ($bytes, $want) = @{ $case{$name} };
        $bytes = CWF::IO::encode_text($bytes) if defined $bytes;
        is(over_cap_for($bytes), $want, $name);
    }
};

subtest 'Over cap: the scan is bounded and refuses symlinks' => sub {
    # A record in the diff body, after the terminator, is not read — and a
    # `#`-prefixed line past the first non-`#` line is not either.
    is(over_cap_for(artefact(body => "# cap production 99 cap 1 breach yes\n")),
       'unknown (no-record)', 'a record after the terminator is ignored');
    is(over_cap_for(artefact(end => 0, body => "+x\n# cap production 9 cap 1 breach no\n"
                                              . "# changeset-context: end\n")),
       'unknown (malformed)', 'the scan stops at the first non-# line');

    is(over_cap_for(sub { symlink('/nonexistent/cwf-275-2', $_[0]) or die }),
       'unknown (unreadable)', 'a dangling symlink is unreadable, never no');
    is(over_cap_for(sub {
        my ($out, $scratch) = @_;
        write_raw("$scratch/real", artefact(cap => '# cap production 1 cap 9 breach no'));
        symlink("$scratch/real", $out) or die;
    }), 'unknown (unreadable)', 'a symlink to a valid artefact is refused too');

    SKIP: {
        skip 'running as root: chmod 0 does not deny read', 1 if $> == 0;
        is(over_cap_for(sub {
            write_raw($_[0], artefact(cap => '# cap production 1 cap 9 breach no'));
            chmod 0, $_[0] or die;
        }), 'unknown (unreadable)', 'an unreadable artefact is unreadable, never no');
    }
};

subtest 'Over cap: the plan family reads n/a' => sub {
    is(over_cap_for(undef, family => 'plan', phase => 'design'), 'n/a', 'n/a');
};

# END TO END against the real producer: the `yes` path is produced by
# security-review-changeset in-test, never committed as hand-written bytes.
# A report must be STRICTLY newer than the run epoch to count as this round's
# (Task 277: `<=` is stale, so an equal mtime is excluded — the run boundary no
# longer deletes the previous round's reports, so the dating has to fail closed).
# This fixture writes its report in the same second as the boundary that the real
# producer just crossed, which no real reviewer does. Fabricated with utime rather
# than waited for: the boundary is the subject of its own cases, not of this one.
sub after_the_run {
    my ($path) = @_;
    my $t = time + 2;
    utime($t, $t, $path) or die "utime $path: $!";
}

subtest 'Over cap: a real over-cap run reads yes, a real within-cap run no' => sub {
    my $producer = "$FindBin::Bin/../.cwf/scripts/command-helpers/security-review-changeset";
    for my $case ([10 => 'yes'], [1000 => 'no']) {
        my ($cap, $want) = @$case;
        my $repo = tempdir(CLEANUP => 1) . '/repo';
        my $task = "$repo/implementation-guide/1-chore-cap-test";
        make_path($task);
        git_in($repo, 'init', '-q', '--initial-branch=main');
        git_in($repo, 'config', 'user.email', 'test@example.com');
        git_in($repo, 'config', 'user.name',  'Test');
        write_raw("$repo/implementation-guide/cwf-project.json",
                  qq({ "versioning": { "major_minor": "v1.0" } }\n));
        write_raw("$task/a-task-plan.md",
                  "# Plan\n\n## Task Reference\n- **Branch**: chore/1-cap-test\n"
                . "- **Template Version**: 2.1\n");
        git_in($repo, 'add', '-A');
        git_in($repo, 'commit', '-q', '-m', 'seed');
        git_in($repo, 'checkout', '-q', '-b', 'chore/1-cap-test');
        write_raw("$task/f-implementation-exec.md", "# Exec\n\n## Task Reference\n");
        write_raw("$repo/.cwf/scripts/big", join('', map { "line $_\n" } 1 .. 30));
        git_in($repo, 'add', '-A');
        git_in($repo, 'commit', '-q', '-m', 'big');

        my ($parent) = scratch_parent($repo);
        push @CLEANUP_SCRATCH, $parent;
        my $orig = $HELPER;
        $HELPER = $producer;
        my (undef, $pe, $prc) = run($repo, '--phase-stem=implementation-exec', "--max-lines=$cap");
        $HELPER = $orig;
        ok($prc == 0 || $prc == 2, "producer ran at cap $cap") or diag $pe;

        # A pre-upgrade artefact is this one without its cap record: it must read
        # `unknown (no-record)`, where the old consumer read `no`.
        my $art = "$parent/task-1/security-review-changeset-implementation-exec.out";
        my $bytes = slurp_raw($art) // '';
        like($bytes, qr/^\# cap production \d+ cap $cap breach $want$/m,
             "the producer recorded breach $want");
        if ($want eq 'yes') {
            (my $old = $bytes) =~ s/^\# cap production .*\n//m;
            write_raw($art, $old);
            write_raw("$parent/task-1/security-review-output-implementation-exec.out",
                      report('findings'));
            # The producer reset the record at its run boundary, so an
            # unrecorded report would — correctly — be untrusted.
            write_record($repo, security => report('findings'));
            after_the_run("$parent/task-1/security-review-output-implementation-exec.out");
            my ($o) = run($repo, '--family=changeset', '--task-num=1', '--expect=security');
            my ($p) = $o =~ /^security: preserved (\S+)$/m;
            like(slurp_raw("$repo/" . ($p // 'x')) // '', qr/^\s*Over cap: unknown \(no-record\)$/m,
                 'a pre-upgrade over-cap artefact reads unknown (no-record), not no');
            unlink "$repo/$p" if defined $p;
            git_in($repo, 'rm', '-q', '--cached', $p) if defined $p;
            write_raw($art, $bytes);
        }

        # A reviewer ran anyway — on the over-cap run, that is the skipped halt.
        write_raw("$parent/task-1/security-review-output-implementation-exec.out",
                  report('findings'));
        write_record($repo, security => report('findings'));
        after_the_run("$parent/task-1/security-review-output-implementation-exec.out");
        my ($o, $e, $rc) = run($repo, '--family=changeset', '--task-num=1', '--expect=security');
        my ($path) = $o =~ /^security: preserved (\S+)$/m;
        ok(defined $path, "preserved at cap $cap") or diag "$o$e";
        like(slurp_raw("$repo/" . ($path // 'x')) // '', qr/^\s*Over cap: \Q$want\E$/m,
             "cap $cap: Over cap: $want");
    }
};

# ---------------------------------------------------------------------------
# Task 281 D4 — the preserved copy is the authority; scratch must agree with it
# ---------------------------------------------------------------------------
# Fixture: a findings round preserved once (as the hand-back now does), with the
# capture record listing the scratch bytes. Returns ($repo, $scratch, $num, $rel).
sub preserved_round {
    my $epoch = time - 10;
    # Octets: the capture record is keyed on the report's exact bytes.
    my $body  = CWF::IO::encode_text("# Report \x{2014} one finding\n\n```cwf-review\nstate: findings\n```\n");
    my ($repo, $scratch, $num) = new_repo(
        marker  => { epoch => $epoch, rev => $REV },
        reports => { security => $body },
    );
    write_record($repo, security => $body);
    my ($o, $e, $rc) = run($repo, '--family=changeset', "--task-num=$num", '--expect=security');
    my ($rel) = $o =~ /^security: preserved (\S+)$/m;
    die "fixture: first preserve failed: $o$e" unless defined $rel;
    return ($repo, $scratch, $num, $rel, $epoch);
}

subtest 'TC-15 (AC3b): a reaped scratch leaf does not lose a preserved findings lens' => sub {
    plan tests => 3;
    my ($repo, $scratch, $num, $rel) = preserved_round();
    unlink "$scratch/security-review-output-implementation-exec.out" or die $!;
    my ($o, $e, $rc) = run($repo, '--family=changeset', "--task-num=$num", '--expect=security');
    is($rc, 0, 'exit 0');
    like($o, qr/^security: preserved \Q$rel\E$/m, 'the existing copy is re-staged');
    unlike($o, qr/capture-absent/, 'and the lens is not read as capture-absent');
};

subtest 'TC-15 (302.2): a reaped leaf, artefact and all, keeps its recorded round' => sub {
    my ($repo, $scratch, $num) = preserved_round();
    remove_tree($scratch);
    ok(!-e $scratch, 'the leaf is gone');
    my ($o, $e, $rc) = run($repo, '--family=changeset', "--task-num=$num", '--expect=security');
    is($rc, 0, 'exit 0') or diag "$o$e";
    like($o, qr/^round: re-staged \(pre-existing\) \S+\/round$/m,
         'the verified round is re-staged, not re-derived, and says this run did not write it');
    done_testing;
};

subtest 'a duplicate --expect entry is a caller error' => sub {
    my ($repo, undef, $num) = new_repo(marker => { epoch => time - 10, rev => $REV });
    my ($o, $e, $rc) = run($repo, '--family=changeset', "--task-num=$num",
                           '--expect=security,security');
    is($rc, 1, 'exit 1');
    like($e, qr/duplicate --expect entry 'security'/, 'naming the entry');
    unlike($o, qr/round-invalid/, 'never reported as a helper fault');
    done_testing;
};

subtest 'TC-16 (AC4b): scratch substituted after the capture' => sub {
    plan tests => 6;
    # A findings lens: the copy is the authority, and scratch that no longer
    # matches its body is refused `source-diverged`.
    my ($repo, $scratch, $num, $rel) = preserved_round();
    my $copy = slurp_raw("$repo/$rel");
    write_raw("$scratch/security-review-output-implementation-exec.out", report('no findings'));
    my ($o, $e, $rc) = run($repo, '--family=changeset', "--task-num=$num", '--expect=security');
    is($rc, 3, 'findings lens: exit 3');
    like($o, qr/^security: refused \(source-diverged\)$/m, 'findings lens: refused source-diverged');
    is(slurp_raw("$repo/$rel"), $copy, 'findings lens: the copy is untouched');

    # A no-findings lens with no copy: an unrecorded report is untrusted.
    my $epoch = time - 10;
    my ($repo2, undef, $num2) = new_repo(
        marker  => { epoch => $epoch, rev => $REV },
        reports => { robustness => report('no findings') },
    );
    write_record($repo2);                                    # empty: nothing recorded
    ($o, $e, $rc) = run($repo2, '--family=changeset', "--task-num=$num2", '--expect=robustness');
    is($rc, 3, 'untrusted lens: exit 3');
    like($o, qr/^robustness: refused \(source-untrusted\)$/m, 'untrusted lens: refused source-untrusted');
    like($e, qr/untrusted/, 'and the classify warns on stderr');
};

subtest 'TC-19 (AC4f): an untrusted report is never copied into the task tree' => sub {
    plan tests => 3;
    my $epoch = time - 10;
    my ($repo, undef, $num) = new_repo(
        marker  => { epoch => $epoch, rev => $REV },
        reports => { security => report('findings') },
    );
    write_record($repo);                                     # the report was never captured
    my ($o, $e, $rc) = run($repo, '--family=changeset', "--task-num=$num", '--expect=security');
    is($rc, 3, 'exit 3');
    like($o, qr/^security: refused \(source-untrusted\)$/m, 'refused source-untrusted');
    my $dir = "$repo/implementation-guide/$num-feature-demo/changeset-reviews/"
            . "implementation-exec/$REV12-$epoch";
    ok(!-e "$dir/security.md", 'and its bytes are not in the run directory');
};

# ---------------------------------------------------------------------------
# Task 302.2 — the round record
# ---------------------------------------------------------------------------
sub task_dir_of { "$_[0]/implementation-guide/274-feature-demo" }
sub read_round {
    my ($repo, $key, %o) = @_;
    require CWF::TaskState;
    return CWF::TaskState::round_record_read(task_dir_of($repo),
        family => $o{family} // 'changeset', letter => $o{letter} // 'f', key => $key);
}
sub in_index {
    my ($repo, $rel) = @_;
    my $out = CWF::Common::capture_git({ chdir => $repo, stderr => 'discard' },
                                       'ls-files', '-z', '--', $rel);
    return scalar grep { $_ eq $rel } split /\0/, $out;
}

subtest 'TC-2.1/2.2 (302.2): every round writes a verifying, staged round record' => sub {
    my $epoch = time - 10;
    my ($repo, $scratch, $num) = new_repo(
        marker  => { epoch => $epoch, rev => $REV },
        reports => { security => report('no findings'), improvements => report('no findings') },
    );
    my ($o, $e, $rc) = run($repo, '--family=changeset', "--task-num=$num",
                           '--expect=security,improvements,robustness');
    is($rc, 0, 'an all-`no findings` round exits 0') or diag $e;
    my $key = "$REV12-$epoch";
    my $rel = "implementation-guide/$num-feature-demo/changeset-reviews/implementation-exec/$key/round";
    like($o, qr/^round: recorded \Q$rel\E$/m, 'round: recorded <rel>');
    ok(in_index($repo, $rel), 'staged');
    my ($rec, $why) = read_round($repo, $key);
    ok($rec, 'and it verifies') or diag $why;
    is_deeply($rec->{lenses}, {security => 'no findings', improvements => 'no findings',
                               robustness => 'capture-absent'},
              'TC-2.2: one lens line per launched lens; a missing one is capture-absent');
    is($rec->{end}, $END, 'the end is the marker\'s');
    my $tree = CWF::Common::capture_git({ chdir => $repo, stderr => 'discard' },
                                        'rev-parse', "$REV^{tree}");
    chomp $tree;
    is($rec->{start}, $tree, 'the start is the window\'s tree');
    like($o, qr/^preserved 0 of 3 lenses into \Q$key\E$/m,
         'TC-2.16: the tally counts lenses only');
    done_testing;
};

subtest 'TC-2.3 (302.2): an uncorroborated end writes no round, and says why' => sub {
    my %case = (
        'a marker end the artefact does not carry' => [{end => 'f' x 40}, undef],
        'a marker without end'                     => [{end => undef}, undef],
        'an artefact with no window-record'        => [{}, window_artefact('implementation-exec', records => [])],
        'an artefact with two'                     => [{}, window_artefact('implementation-exec',
                                                                          records => [$END, $END])],
        'a window-record for another window'       => [{}, window_artefact('implementation-exec',
                                                                          window => 'b' x 40)],
    );
    for my $name (sort keys %case) {
        my ($m, $art) = @{ $case{$name} };
        my $epoch = time - 10;
        my ($repo, $scratch, $num) = new_repo(
            marker  => { epoch => $epoch, rev => $REV, %$m },
            reports => { security => report('findings') },
        );
        write_raw("$scratch/security-review-changeset-implementation-exec.out", $art) if defined $art;
        my ($o, $e, $rc) = run($repo, '--family=changeset', "--task-num=$num", '--expect=security');
        is($rc, 3, "$name: exit 3");
        like($o, qr/^round: refused \(end-uncorroborated\)$/m, "$name: cause named");
        like($o, qr/^security: preserved /m, "$name: the lens report is still preserved");
        is((read_round($repo, "$REV12-$epoch"))[1], 'record-absent', "$name: no round file");
    }
    done_testing;
};

subtest 'TC-2.17 (302.2): a refused lens means no round' => sub {
    my $epoch = time - 10;
    my ($repo, undef, $num) = new_repo(
        marker  => { epoch => $epoch, rev => $REV },
        reports => { security => report('findings') },
    );
    write_raw(task_dir_of($repo) . "/changeset-reviews/implementation-exec/$REV12-$epoch/security.md",
              "someone else's bytes\n");
    my ($o, undef, $rc) = run($repo, '--family=changeset', "--task-num=$num", '--expect=security');
    is($rc, 3, 'exit 3');
    like($o, qr/^round: not recorded \(lens-refused\)$/m, 'round: not recorded (lens-refused)');
    is((read_round($repo, "$REV12-$epoch"))[1], 'record-absent', 'and no round file');
    done_testing;
};

subtest 'TC-2.18 (302.2): an identical re-run re-stages; a differing one diverges' => sub {
    my $epoch = time - 10;
    my ($repo, $scratch, $num) = new_repo(
        marker  => { epoch => $epoch, rev => $REV },
        reports => { security => report('no findings') },
    );
    my @args = ('--family=changeset', "--task-num=$num", '--expect=security');
    my ($o1) = run($repo, @args);
    like($o1, qr/^round: recorded /m, 'the first run records the round');
    git_in($repo, 'commit', '-q', '-m', 'checkpoint');
    my ($o2, undef, $rc2) = run($repo, @args);
    is($rc2, 0, 'an identical re-run exits 0');
    like($o2, qr/^round: re-staged \(pre-existing\) /m, 'and re-stages the round, saying so');
    unlike($o2, qr/^round: recorded /m, 'never as a fresh write');

    write_raw("$scratch/security-review-output-implementation-exec.out", report('findings'));
    my ($o3, $e3, $rc3) = run($repo, @args);
    is($rc3, 3, 'a re-run whose verdict differs exits 3');
    like($o3, qr/^round: refused \(round-diverged\)$/m, 'round-diverged');
    like($e3, qr/new round/, 'naming the recovery');
    ok((read_round($repo, "$REV12-$epoch"))[0], 'and the first record stands');
    done_testing;
};

subtest 'TC-2.17 (302.2): a lens refused at staging means no round, written or staged' => sub {
    # An ignore rule matching the reports but not `round`: the lens is refused
    # only at the add, after the write, so the round must wait for that answer.
    my $epoch = time - 10;
    my ($repo, undef, $num) = new_repo(
        marker  => { epoch => $epoch, rev => $REV },
        reports => { security => report('findings') },
    );
    write_raw("$repo/.gitignore", "*.md\n!f-implementation-exec.md\n");
    my ($o, $e, $rc) = run($repo, '--family=changeset', "--task-num=$num", '--expect=security');
    is($rc, 3, 'exit 3');
    like($o, qr/^security: refused \(stage-failed\)$/m, 'the lens is refused at the add');
    like($o, qr/^round: not recorded \(lens-refused\)$/m, 'round: not recorded (lens-refused)');
    my $rel = "implementation-guide/$num-feature-demo/changeset-reviews/implementation-exec/"
            . "$REV12-$epoch/round";
    ok(!-e "$repo/$rel", 'no round file is written') or diag $e;
    ok(!in_index($repo, $rel), 'and none is staged');
    done_testing;
};

subtest 'TC-2.18 (302.2): an occupant the round cannot compare is a provenance refusal' => sub {
    my @args;
    my $setup = sub {
        my $epoch = time - 10;
        my ($repo, undef, $num) = new_repo(
            marker  => { epoch => $epoch, rev => $REV },
            reports => { security => report('no findings') },
        );
        @args = ('--family=changeset', "--task-num=$num", '--expect=security');
        my $dir = task_dir_of($repo) . "/changeset-reviews/implementation-exec/$REV12-$epoch";
        make_path($dir);
        return ($repo, "$dir/round");
    };

    my ($repo, $round) = $setup->();
    symlink('/dev/null', $round) or die "symlink: $!";
    my ($o, $e, $rc) = run($repo, @args);
    is($rc, 3, 'a symlinked round path exits 3');
    like($o, qr/^round: refused \(round-untrusted\)$/m, 'round-untrusted, not round-diverged');
    like($e, qr/report it to the owner/, 'sending the operator to the owner');
    unlike($e, qr/new round/, 'not to a new round');

    SKIP: {
        skip 'root reads a mode-0000 file', 3 if $> == 0;
        ($repo, $round) = $setup->();
        write_raw($round, "not this round\n");
        chmod 0000, $round or die "chmod: $!";
        ($o, $e, $rc) = run($repo, @args);
        chmod 0600, $round;
        is($rc, 3, 'an unreadable round occupant exits 3');
        like($o, qr/^round: refused \(round-untrusted\)$/m, 'round-untrusted');
        unlike($e, qr/new round/, 'with no re-review advice');
    }
    done_testing;
};

subtest 'TC-2.18 (302.2): a round occupant that does not verify is untrusted, not a verdict' => sub {
    require CWF::ArtefactHelpers;
    my %plant = (
        'a digest-failing record' => "task 274 phase f\nstart " . ('a' x 40) . "\nend $END\n"
                                   . "lens security no findings\ndigest 000000000000\n",
        'a record sealed for another phase' => do {
            my @l = ('task 274 phase g', 'start ' . ('a' x 40), "end $END", 'lens security no findings');
            join '', map { "$_\n" } @l, 'digest ' . CWF::ArtefactHelpers::record_digest('task 274 phase f', [@l]);
        },
    );
    for my $name (sort keys %plant) {
        my $epoch = time - 10;
        my ($repo, undef, $num) = new_repo(
            marker  => { epoch => $epoch, rev => $REV },
            reports => { security => report('no findings') },
        );
        my $round = task_dir_of($repo) . "/changeset-reviews/implementation-exec/$REV12-$epoch/round";
        write_raw($round, $plant{$name});
        my ($o, $e, $rc) = run($repo, '--family=changeset', "--task-num=$num", '--expect=security');
        is($rc, 3, "$name: exit 3");
        like($o, qr/^round: refused \(round-untrusted\)$/m, "$name: round-untrusted");
        like($e, qr/report it to the owner/, "$name: sent to the owner");
        unlike($e, qr/new round/, "$name: never to a new round");
        is(slurp_raw($round), $plant{$name}, "$name: the occupant is untouched");
    }
    done_testing;
};

subtest 'TC-2.1 (302.2): the wf file\'s skipped set is recorded in the round and printed, never tallied' => sub {
    my $epoch = time - 10;
    my ($repo, undef, $num) = new_repo(
        marker  => { epoch => $epoch, rev => $REV },
        reports => { security => report('no findings') },
    );
    bp_resolve($repo, $num, 'implementation-exec');
    my @args = ('--family=changeset', "--task-num=$num", '--expect=security');
    my $skip = { skipped => 'best-practice:no-applicable,misalignment:resolve-failed' };
    my ($o, $e, $rc) = run($repo, $skip, @args);
    is($rc, 0, 'exit 0') or diag $e;
    like($o, qr/^best-practice: skipped \(no-applicable\)$/m, 'each skipped lens is printed');
    like($o, qr/^misalignment: skipped \(resolve-failed\)$/m, '...with its reason');
    like($o, qr/^preserved 0 of 1 lenses into /m, 'and is not in the tally');
    my ($rec, $why) = read_round($repo, "$REV12-$epoch");
    ok($rec, 'the round verifies') or diag $why;
    is_deeply($rec->{skipped}, {'best-practice' => 'no-applicable', misalignment => 'resolve-failed'},
              'carrying the skipped lenses');
    is_deeply($rec->{lenses}, {security => 'no findings'}, 'apart from the launched one');

    my ($o2, undef, $rc2) = run($repo, $skip, @args);
    is($rc2, 0, 'an identical re-run re-stages');
    my ($o3, undef, $rc3) = run($repo, @args);
    is($rc3, 3, 'a re-run whose wf file skips differently diverges');
    like($o3, qr/^round: refused \(round-diverged\)$/m, 'round-diverged');
    done_testing;
};

subtest '302.2: the lens set is the wf file\'s; a disagreement refuses before any write' => sub {
    my $epoch = time - 10;
    my ($repo, undef, $num) = new_repo(
        marker  => { epoch => $epoch, rev => $REV },
        reports => { security => report('findings') },
    );
    my @args = ('--family=changeset', "--task-num=$num", '--expect=security');
    my $wf  = task_dir_of($repo) . '/f-implementation-exec.md';
    my $run_dir = task_dir_of($repo) . "/changeset-reviews/implementation-exec/$REV12-$epoch";
    my $nothing_written = sub {
        my ($name) = @_;
        ok(!-e "$run_dir/security.md" && !-e "$run_dir/round", "$name: no report, no round");
    };

    my ($o, $e, $rc) = run($repo, {roster => 'security,robustness'}, @args);
    is($rc, 1, 'roster mismatch: exit 1');
    like($e, qr/roster-mismatch: --expect names security; \S+ records robustness,security/,
         'naming both sets');
    is($o, '', 'roster mismatch: nothing printed');
    $nothing_written->('roster mismatch');

    write_raw($wf, "# Demo\n\n## Task Reference\n- **Reviewers launched**: security\n"
                 . "- **Reviewers skipped**: best-practice:bored\n");
    ($o, $e, $rc) = run($repo, {no_record => 1}, @args);
    is($rc, 1, 'an unusable skipped line: exit 1');
    like($e, qr/roster-unreadable: \S+ the Reviewers skipped line is <unknown-reason>/,
         'naming its class, never its text');
    $nothing_written->('unusable skipped line');

    write_raw($wf, "# Demo\n\n## Task Reference\n- **Reviewers launched**: security,best-practice\n"
                 . "- **Reviewers skipped**: best-practice:no-applicable\n");
    ($o, $e, $rc) = run($repo, {no_record => 1}, @args);
    is($rc, 1, 'a lens both launched and skipped: exit 1');
    like($e, qr/'best-practice' is both launched and skipped/, 'naming it');

    # Security has no resolver: a skip naming it is a verdict no reviewer reached.
    write_raw($wf, "# Demo\n\n## Task Reference\n- **Reviewers launched**: robustness\n"
                 . "- **Reviewers skipped**: security:no-applicable\n");
    ($o, $e, $rc) = run($repo, {no_record => 1}, '--family=changeset', "--task-num=$num",
                        '--expect=robustness');
    is($rc, 1, 'a skipped security lens: exit 1');
    like($e, qr/roster-unreadable: \S+ the Reviewers skipped line is <unskippable>/,
         'unskippable, before any write');

    write_raw($wf, "# Demo\n\n## Task Reference\n");
    ($o, $e, $rc) = run($repo, {no_record => 1}, @args);
    is($rc, 1, 'no roster line: exit 1');
    like($e, qr/roster-unreadable: \S+ the Reviewers launched line is <absent>/, 'absent named');

    unlink $wf or die $!;
    # Another phase file keeps the task's format version readable (Task 302.6),
    # so the refusal tested here is the wf file's own.
    (my $plan = $wf) =~ s{[^/]+\z}{a-task-plan.md};
    write_raw($plan, "# Demo\n");
    ($o, $e, $rc) = run($repo, {no_record => 1}, @args);
    is($rc, 1, 'no wf file: exit 1');
    like($e, qr/wf-unreadable: no wf file for phase 'implementation-exec' .*\(wf-absent\)/,
         'wf-unreadable');
    write_raw("$wf.real", "# Demo\n\n## Task Reference\n- **Reviewers launched**: security\n");
    symlink("$wf.real", $wf) or die $!;
    ($o, $e, $rc) = run($repo, {no_record => 1}, @args);
    is($rc, 1, 'a symlinked wf file: exit 1');
    like($e, qr/wf-unreadable: .*\(wf-symlink\)/, 'named a symlink, not absent');
    unlink $wf, "$wf.real" or die $!;
    SKIP: {
        skip 'root reads a mode-0000 file', 2 if $> == 0;
        write_raw($wf, "# Demo\n\n## Task Reference\n- **Reviewers launched**: security\n");
        chmod 0000, $wf or die $!;
        ($o, $e, $rc) = run($repo, {no_record => 1}, @args);
        chmod 0600, $wf;
        is($rc, 1, 'an unreadable wf file: exit 1');
        like($e, qr/wf-unreadable: \Q$wf\E/, 'wf-unreadable, naming the file');
    }
    $nothing_written->('every refusal');
    done_testing;
};

subtest '302.2 security: a planted verifying round whose tree fields differ is untrusted' => sub {
    require CWF::TaskState;
    my $epoch = time - 10;
    my ($repo, undef, $num) = new_repo(
        marker  => { epoch => $epoch, rev => $REV },
        reports => { security => report('no findings') },
    );
    my $tree = CWF::Common::capture_git({ chdir => $repo, stderr => 'discard' },
                                        'rev-parse', "$REV^{tree}");
    chomp $tree;
    my %plant = (end => [start => $tree, end => 'f' x 40], start => [start => 'a' x 40, end => $END]);
    for my $field (sort keys %plant) {
        my ($octets, $why) = CWF::TaskState::compose_round(
            family => 'changeset', task => $num, letter => 'f', @{ $plant{$field} },
            lenses => [['security', 'capture-absent']]);
        die "fixture: compose_round: $why" unless defined $octets;
        my $round = task_dir_of($repo) . "/changeset-reviews/implementation-exec/$REV12-$epoch/round";
        write_raw($round, $octets);
        ok((read_round($repo, "$REV12-$epoch"))[0], "$field: the plant verifies");
        my ($o, $e, $rc) = run($repo, '--family=changeset', "--task-num=$num", '--expect=security');
        is($rc, 3, "$field: exit 3");
        like($o, qr/^round: refused \(round-untrusted\)$/m, "$field: round-untrusted");
        like($e, qr/its \Q$field\E is not this run marker's .*report it to the owner/,
             "$field: the field named, sent to the owner");
        is(slurp_raw($round), $octets, "$field: the plant is untouched");
    }
    done_testing;
};

subtest '302.2: a re-run whose marker cannot supply a tree field gives the first write\'s cause' => sub {
    require CWF::TaskState;
    my %case = (
        'an unresolvable start tree' => {
            family => 'changeset', phase => 'implementation-exec', rev => 'd' x 40,
            cause => 'end-uncorroborated',
            plant => [start => 'a' x 40, end => $END, letter => 'f'],
        },
        'a plan marker with no masked=' => {
            family => 'plan', phase => 'implementation', rev => $REV,
            cause => 'masked-absent',
            plant => [masked => 'c' x 64, letter => 'd'],
        },
    );
    for my $name (sort keys %case) {
        my $c = $case{$name};
        my $epoch = time - 10;
        my ($repo, undef, $num) = new_repo(
            family  => $c->{family}, phase => $c->{phase},
            marker  => { epoch => $epoch, phase => $c->{phase}, rev => $c->{rev} },
            reports => { security => report('no findings') },
        );
        my ($octets, $why) = CWF::TaskState::compose_round(
            family => $c->{family}, task => $num, @{ $c->{plant} },
            lenses => [['security', 'capture-absent']]);
        die "fixture: compose_round: $why" unless defined $octets;
        my $round = task_dir_of($repo) . "/$c->{family}-reviews/$c->{phase}/"
                  . substr($c->{rev}, 0, 12) . "-$epoch/round";
        write_raw($round, $octets);
        my %plant = @{ $c->{plant} };
        ok((read_round($repo, substr($c->{rev}, 0, 12) . "-$epoch", family => $c->{family},
                       letter => $plant{letter}))[0], "$name: the record at the key verifies");
        my ($o, $e, $rc) = run($repo, "--family=$c->{family}", "--task-num=$num", '--expect=security');
        is($rc, 3, "$name: exit 3");
        like($o, qr/^round: refused \(\Q$c->{cause}\E\)$/m, "$name: $c->{cause}, not round-untrusted");
        unlike($e, qr/report it to the owner/, "$name: no provenance alarm");
    }
    done_testing;
};

subtest '302.2: a late capture diverges, and the advice names it' => sub {
    my $epoch = time - 10;
    my ($repo, $scratch, $num) = new_repo(marker => { epoch => $epoch, rev => $REV });
    write_record($repo);
    my @args = ('--family=changeset', "--task-num=$num", '--expect=security');
    my ($o, $e, $rc) = run($repo, @args);
    is($rc, 0, 'the first run records security capture-absent') or diag "$o$e";
    is((read_round($repo, "$REV12-$epoch"))[0]{lenses}{security}, 'capture-absent', 'recorded so');

    my $body = report('findings');
    write_raw("$scratch/security-review-output-implementation-exec.out", $body);
    write_record($repo, security => $body);
    ($o, $e, $rc) = run($repo, @args);
    is($rc, 3, 'the late verdict: exit 3');
    like($o, qr/^round: refused \(round-diverged\)$/m, 'round-diverged — the round is write-once');
    like($e, qr/security was recorded capture-absent and its report has since landed;.*new round/,
         'the advice names the late capture and the new round');
    is((read_round($repo, "$REV12-$epoch"))[0]{lenses}{security}, 'capture-absent',
       'and the record stands');
    done_testing;
};

subtest 'TC-2.14 (302.2): a plan round records a skipped Best-Practice column' => sub {
    my $epoch = time - 10;
    my ($repo, undef, $num) = new_repo(
        family => 'plan', phase => 'implementation',
        marker  => { epoch => $epoch, phase => 'implementation', rev => $REV, masked => 'c' x 64 },
        reports => { security => report('no findings') },
    );
    bp_resolve($repo, $num, 'plan');
    my ($o, $e, $rc) = run($repo, {skipped => 'best-practice:no-applicable'},
                           '--family=plan', "--task-num=$num", '--expect=security');
    is($rc, 0, 'exit 0') or diag $e;
    like($o, qr/^best-practice: skipped \(no-applicable\)$/m, 'printed');
    my ($rec, $why) = read_round($repo, "$REV12-$epoch", family => 'plan', letter => 'd');
    ok($rec, 'the round verifies') or diag $why;
    is_deeply($rec && $rec->{skipped}, {'best-practice' => 'no-applicable'}, 'and records the skip');
    done_testing;
};

subtest '302.2 Pass 3: a no-applicable skip is verified against the resolver output' => sub {
    my %case = (
        'absent'          => sub { },
        'a match'         => sub { bp_resolve($_[0], $_[2], 'implementation-exec', 1) },
        'stale'           => sub { my $p = bp_resolve($_[0], $_[2], 'implementation-exec');
                                   utime($_[3] - 60, $_[3] - 60, $p) or die $! },
        'a symlink'       => sub { my $real = bp_resolve($_[0], $_[2], 'plan');
                                   symlink($real, "$_[1]/best-practice-context-implementation-exec.out")
                                       or die $! },
        'another task'    => sub { my $p = bp_resolve($_[0], '999', 'implementation-exec');
                                   rename($p, "$_[1]/best-practice-context-implementation-exec.out")
                                       or die $! },
    );
    # A re-run clears only an output that is missing or stale; a matching one
    # means the lens applies, and advice to re-run would loop.
    my %launch = ('a match' => 1, 'another task' => 1);
    for my $name (sort keys %case) {
        my $epoch = time - 10;
        my ($repo, $scratch, $num) = new_repo(
            marker  => { epoch => $epoch, rev => $REV },
            reports => { security => report('no findings') },
        );
        $case{$name}->($repo, $scratch, $num, $epoch);
        my ($o, $e, $rc) = run($repo, {skipped => 'best-practice:no-applicable'},
                               '--family=changeset', "--task-num=$num", '--expect=security');
        is($rc, 3, "$name: exit 3");
        like($o, qr/^round: refused \(skip-unverified\)$/m, "$name: skip-unverified");
        if ($launch{$name}) {
            like("$o$e", qr/launch its reviewer/, "$name: advises launching the reviewer");
            unlike("$o$e", qr/re-run best-practice-resolve/, "$name: and not a re-run");
        } else {
            like("$o$e", qr/re-run best-practice-resolve --task-num=\Q$num\E --phase-stem=implementation-exec,/,
                 "$name: advises the exact re-run");
        }
        ok(!(read_round($repo, "$REV12-$epoch"))[0], "$name: no round written");
    }
    done_testing;
};

subtest 'TC-2.18 (302.2): fields the record grammar refuses are round-invalid' => sub {
    require CWF::ReportPreserve;
    my ($r, $cause) = CWF::ReportPreserve::preserve_round(
        {family => 'changeset', task_num => '274'},
        letter => 'f', lenses => [['security', 'findings']], start => 'x', end => $END);
    ok(!defined $r, 'nothing is written');
    is($cause, 'round-invalid', 'and the cause is not an I/O one');
    done_testing;
};

subtest 'TC-2.16 (302.2): the tally ignores the round in the stage-unverified exit too' => sub {
    # The probe cannot be made to fail from outside (see the annotation above
    # `stage-unverified`), so this pins the record lines' shape instead: a
    # findings round prints one lens line, one round line, and a tally of one.
    my $epoch = time - 10;
    my ($repo, undef, $num) = new_repo(
        marker  => { epoch => $epoch, rev => $REV },
        reports => { security => report('findings') },
    );
    my ($o) = run($repo, '--family=changeset', "--task-num=$num", '--expect=security');
    like($o, qr/^preserved 1 of 1 lenses into /m, 'the round is not a lens');
    is(scalar(() = $o =~ /^round: /mg), 1, 'and is reported once');
    done_testing;
};

subtest 'TC-2.14 (302.2): a plan implementation round, and a design one not recorded' => sub {
    my $epoch = time - 10;
    my $masked = 'c' x 64;
    my ($repo, undef, $num) = new_repo(
        family => 'plan', phase => 'implementation',
        marker  => { epoch => $epoch, phase => 'implementation', rev => $REV, masked => $masked },
        reports => { security => report('no findings') },
    );
    my ($o, $e, $rc) = run($repo, '--family=plan', "--task-num=$num", '--expect=security');
    is($rc, 0, 'an all-`no findings` plan round exits 0') or diag $e;
    like($o, qr{^round: recorded \S+/plan-reviews/implementation/\Q$REV12-$epoch\E/round$}m,
         'and records its round');
    my ($rec, $why) = read_round($repo, "$REV12-$epoch", family => 'plan', letter => 'd');
    ok($rec, 'which verifies') or diag $why;
    is($rec->{masked}, $masked, 'carrying the marker\'s masked identity');

    my ($r2, undef, $n2) = new_repo(
        family => 'plan', phase => 'implementation',
        marker  => { epoch => $epoch, phase => 'implementation', rev => $REV },
        reports => { security => report('no findings') },
    );
    ($o, $e, $rc) = run($r2, '--family=plan', "--task-num=$n2", '--expect=security');
    is($rc, 3, 'a plan marker with no masked= exits 3');
    like($o, qr/^round: refused \(masked-absent\)$/m, 'masked-absent');

    my ($r3, undef, $n3) = new_repo(
        family => 'plan', phase => 'design',
        marker  => { epoch => $epoch, phase => 'design', rev => $REV },
        reports => { security => report('no findings') },
    );
    ($o, $e, $rc) = run($r3, '--family=plan', "--task-num=$n3", '--expect=security');
    is($rc, 0, 'design exits 0');
    like($o, qr/^round: not recorded \(plan type design\)$/m, 'round: not recorded (plan type design)');
    done_testing;
};

subtest 'TC-20: an author response written into the copy does not read as divergence' => sub {
    plan tests => 3;
    my ($repo, undef, $num, $rel) = preserved_round();
    my $copy = slurp_raw("$repo/$rel");
    $copy =~ s/^# Author Response\n/# Author Response\n\n- 1: applied.\n/m or die 'no stub';
    write_raw("$repo/$rel", $copy);
    my ($o, $e, $rc) = run($repo, '--family=changeset', "--task-num=$num", '--expect=security');
    is($rc, 0, 'exit 0');
    like($o, qr/^security: preserved \Q$rel\E$/m, 're-staged');
    is(slurp_raw("$repo/$rel"), $copy, 'and the response is kept');
};

# ---------------------------------------------------------------------------
# Task 316 — path normalisation
# ---------------------------------------------------------------------------
# The home the helper sees: the test's temp privacy home (CWFTest::Fixtures).
my $HOME_DIR = $ENV{CWFTEST_PRIVACY_HOME};

# A findings report naming each private location of $repo, as octets.
sub path_report {
    my ($repo) = @_;
    my $root = Cwd::realpath($repo);
    my ($parent) = scratch_parent($root);
    (my $dashed = $HOME_DIR) =~ s{/}{-}g;
    return "# Report\n\nSee $root/lib/x.pm and `$parent/task-274/y.out`.\n"
         . "Home: $HOME_DIR/notes; harness: projects/$dashed-repo/m.md.\n\n"
         . "```cwf-review\nstate: findings\n```\n";
}

# Whether $octets names any location of $repo.
sub names_a_location {
    my ($repo, $octets) = @_;
    my $root = Cwd::realpath($repo);
    my ($parent) = scratch_parent($root);
    (my $dashed = $HOME_DIR) =~ s{/}{-}g;
    return scalar grep { index($octets, $_) >= 0 } $root, $parent, "$HOME_DIR/", "$dashed-";
}

# A round whose report names every location, preserved. Returns preserved_round's list
# plus the raw body.
sub path_round {
    my (%o) = @_;
    my $epoch = time - 10;
    my ($repo, $scratch, $num) = new_repo(marker => { epoch => $epoch, rev => $REV });
    my $body = path_report($repo);
    my %reports = (security => $body, %{ $o{more} // {} });
    write_raw("$scratch/$_-review-output-implementation-exec.out", $reports{$_}) for keys %reports;
    write_record($repo, %reports);
    my $expect = join ',', sort keys %reports;
    my ($o, $e, $rc) = run($repo, '--family=changeset', "--task-num=$num", "--expect=$expect");
    my ($rel) = $o =~ /^security: preserved (\S+)$/m;
    die "fixture: path preserve failed: $o$e" unless defined $rel;
    return ($repo, $scratch, $num, $rel, $epoch, $body, $expect);
}

# Run the helper in a process whose user-database lookup fails, so no location
# can be determined. The driver loads the module, replaces the lookup, then runs
# the helper in-process with `do`, which exits with the helper's own status.
sub run_undetermined {
    my ($repo, @args) = @_;
    my $o = ref $args[0] eq 'HASH' ? shift @args : {};
    record_lenses($repo, $o, @args);
    my $lib = Cwd::realpath("$FindBin::Bin/../.cwf/lib");
    my $driver = tempdir(CLEANUP => 1) . '/driver.pl';
    write_raw($driver, "use lib '$lib';\nrequire CWF::ReportPreserve;\n"
                     . "\$CWF::ReportPreserve::HOME_OF = sub { undef };\n"
                     . "\$0 = '$HELPER';\n"
                     # `do` returns undef with $@ empty when it cannot read the
                     # file, so check both: a helper that never ran must not pass.
                     . "defined(do \$0) or die(\$@ || \"cannot run \$0: \$!\\n\");\nexit 0;\n");
    my ($rc, $out, $err) = CWFTest::Fixtures::run_cmd({ chdir => $repo }, $^X, $driver, @args);
    return ($out, $err, $rc);
}

subtest 'Task 316: a report naming each location is preserved without them' => sub {
    my ($repo, undef, $num, $rel, $epoch, $body) = path_round();
    my $copy = slurp_raw("$repo/$rel");
    ok(names_a_location($repo, $body), 'the fixture names the locations');
    is(names_a_location($repo, $copy), 0, 'the copy names none of them');
    like($copy, qr{See \./lib/x\.pm and `<scratch>/task-274/y\.out`\.}, 'repo and scratch forms');
    like($copy, qr{Home: ~/notes; harness: projects/-~-repo/m\.md\.}, 'home and dashed forms');

    require CWF::ReportPreserve;
    my $bound = CWF::ReportPreserve::body_bound($copy);
    my $round = slurp_raw("$repo/" . ($rel =~ s{/security\.md\z}{/round}r)) // '';
    like($round, qr/^lens security findings.* body \Q$bound->[0] $bound->[1]\E$/m,
         'the round bounds the rewritten body');
    (my $answered = $copy) =~ s/^# Author Response\n/# Author Response\n\n- security-1: applied -- fixed.\n/m;
    my ($line, $why) = CWF::ReportPreserve::author_response_line($answered, 'security-1', $bound);
    is($line && $line->{verb}, 'applied', 'a flag reads on it') or diag $why;

    my ($o, $e, $rc) = run($repo, '--family=changeset', "--task-num=$num", '--expect=security');
    is($rc, 0, 'a re-run is accepted') or diag "$o$e";
    like($o, qr/^security: preserved \Q$rel\E$/m, '… and re-stages the copy');

    my $edited = $copy;
    substr($edited, -3, 1) = 'X';
    write_raw("$repo/$rel", $edited);
    ($o, $e, $rc) = run($repo, '--family=changeset', "--task-num=$num", '--expect=security');
    is($rc, 3, 'a one-byte body edit is refused');
    # The edited copy no longer verifies as this round's, so the scratch body is
    # written again and meets it.
    like($o, qr/^security: refused \(destination-exists\)$/m, '… destination-exists');
    done_testing;
};

subtest 'Task 316: a changed scratch report is still refused' => sub {
    my ($repo, $scratch, $num) = path_round();
    write_raw("$scratch/security-review-output-implementation-exec.out", report('findings'));
    my ($o, $e, $rc) = run($repo, '--family=changeset', "--task-num=$num", '--expect=security');
    is($rc, 3, 'exit 3');
    like($o, qr/^security: refused \(source-diverged\)$/m, 'source-diverged');
    done_testing;
};

subtest 'Task 316: a copy holding a raw path is never staged' => sub {
    for my $scratch_present (1, 0) {
        my ($repo, $scratch, $num, $rel, undef, $body) = path_round();
        my $copy = slurp_raw("$repo/$rel");
        my $bound = CWF::ReportPreserve::body_bound($copy);
        # The copy as code before this task wrote it: header, then the raw body.
        write_raw("$repo/$rel", substr($copy, 0, length($copy) - $bound->[0]) . $body);
        unlink "$scratch/security-review-output-implementation-exec.out" unless $scratch_present;
        my ($o, $e, $rc) = run($repo, '--family=changeset', "--task-num=$num", '--expect=security');
        my $how = $scratch_present ? 'with a current scratch report' : 'with none';
        is($rc, 3, "raw copy, $how: exit 3");
        like($o, qr/^security: refused \(copy-not-normalised\)$/m, "raw copy, $how: copy-not-normalised");
        like($e, qr/holds a private location or term/, "raw copy, $how: says why");
    }

    my ($repo, $scratch, $num, $rel) = path_round();
    my $copy = slurp_raw("$repo/$rel");
    my $root = Cwd::realpath($repo);
    $copy =~ s/^# Author Response\n/# Author Response\n\n- security-1: applied -- see $root\/x\n/m or die;
    write_raw("$repo/$rel", $copy);
    unlink "$scratch/security-review-output-implementation-exec.out";
    my ($o, $e, $rc) = run($repo, '--family=changeset', "--task-num=$num", '--expect=security');
    is($rc, 3, 'an Author Response naming a location: exit 3');
    like($o, qr/^security: refused \(copy-not-normalised\)$/m, '… copy-not-normalised (fails closed)');
    done_testing;
};

subtest 'Task 316: an edited stub refuses that lens; the others still report' => sub {
    my ($repo, undef, $num, $rel, undef, undef, $expect) =
        path_round(more => { robustness => report('no findings') });
    my $copy = slurp_raw("$repo/$rel");
    $copy =~ s/^# Author Response\n/# Author Responses\n/m or die;
    write_raw("$repo/$rel", $copy);
    my ($o, $e, $rc) = run($repo, '--family=changeset', "--task-num=$num", "--expect=$expect");
    is($rc, 3, 'exit 3');
    like($o, qr/^security: refused \(copy-not-normalised\)$/m, 'the edited lens: copy-not-normalised');
    like($e, qr/stub is not intact/, '… naming the stub');
    like($o, qr/^robustness: nothing to preserve \(no findings\)$/m, 'the other lens is reported');
    done_testing;
};

subtest 'Task 316: locations undetermined' => sub {
    my $epoch = time - 10;
    my ($repo, $scratch, $num) = new_repo(marker => { epoch => $epoch, rev => $REV },
                                          reports => { security => report('no findings') });
    write_record($repo, security => report('no findings'));
    my ($o, $e, $rc) = run_undetermined($repo, '--family=changeset', "--task-num=$num",
                                        '--expect=security');
    is($rc, 0, 'v2.1, every lens clean: not refused') or diag "$o$e";

    ($repo, $scratch, $num) = new_repo(marker => { epoch => $epoch, rev => $REV });
    my $body = path_report($repo);
    write_raw("$scratch/security-review-output-implementation-exec.out", $body);
    write_raw("$scratch/robustness-review-output-implementation-exec.out", report('error'));
    write_record($repo, security => $body, robustness => report('error'));
    ($o, $e, $rc) = run_undetermined($repo, '--family=changeset', "--task-num=$num",
                                     '--expect=robustness,security');
    is($rc, 3, 'a lens to preserve: exit 3');
    like($o, qr/^security: refused \(location-undetermined\)$/m, 'findings lens refused');
    like($o, qr/^robustness: refused \(location-undetermined\)$/m, 'error lens refused');
    like($o, qr/^preserved 0 of 2 lenses into \Q$REV12-$epoch\E$/m, 'the tally names the key');
    like($e, qr/location-undetermined: the user database could not be read/, 'the fail line');
    ok(!-e "$repo/implementation-guide/$num-feature-demo/changeset-reviews/implementation-exec/"
          . "$REV12-$epoch/security.md", 'nothing written');
    done_testing;
};

# Task 308 AC3(b): the marker's task is a v2.0 task: refused (exit 66), nothing
# preserved.
subtest 'Task 308: a round for a v2.0 task is refused' => sub {
    my ($repo, $scratch, $num) = new_repo(
        family => 'plan', phase => 'design',
        marker  => { epoch => time - 10, phase => 'design', rev => $REV },
        reports => { security => report('no findings') },
    );
    my $dir = "$repo/implementation-guide/${num}-feature-demo";
    unlink "$dir/f-implementation-exec.md" or die $!;
    CWFTest::Fixtures::create_v20_task($dir);
    my ($o, $e, $rc) = run($repo, {no_record => 1},
                           '--family=plan', "--task-num=$num", '--expect=security');
    is($rc, 66, 'exit 66') or diag $e;
    like($e, qr/uses the old v2\.0 phase-file names/, 'the refusal');
    ok(!-d "$dir/plan-reviews", 'nothing preserved');
};

done_testing();
