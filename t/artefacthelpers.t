#!/usr/bin/env perl
#
# artefacthelpers.t — Unit tests for CWF::ArtefactHelpers shared module.
#
use strict;
use warnings;
use utf8;
use Test::More;
use FindBin;
use File::Spec;
use File::Find ();
use File::Path qw(make_path);
use File::Temp qw(tempdir);
use Cwd ();
use POSIX ();
use lib File::Spec->rel2abs("$FindBin::Bin/../.cwf/lib");
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures ();

# read_json_file, atomic_write_json, atomic_write_text and read_file_raw moved
# into CWF::IO as read_json, write_json, write_bytes and read_bytes (Task
# 303.1.2); their tests are ported here under their names.
use CWF::IO qw(read_json write_json read_bytes write_bytes);
use CWF::ArtefactHelpers qw(
    validate_write_path_allowlist
    compute_file_sha256
    begin_review_run
    claude_targets_unwritable
    claude_targets_message
);
use CWF::Common ();
CWFTest::Fixtures::tap_utf8();

# read_json_file --------------------------------------------------------------
{
    my $tmp = tempdir(CLEANUP => 1);
    my $path = "$tmp/in.json";
    CWFTest::Fixtures::write_file($path, '{"a":1,"b":[2,3]}');
    my ($obj) = read_json($path);
    is_deeply($obj, { a => 1, b => [2, 3] }, 'read_json_file decodes JSON');
}

{
    my $tmp = tempdir(CLEANUP => 1);
    my $path = "$tmp/missing.json";
    is((read_json($path))[1], 'absent', 'read_json_file dies on missing file');
}

{
    my $tmp = tempdir(CLEANUP => 1);
    my $path = "$tmp/bad.json";
    CWFTest::Fixtures::write_file($path, '{not json');
    is((read_json($path))[1], 'invalid-json', 'read_json_file dies on bad JSON');
}

# Task 294 D4: atomic_write_text takes octets ----------------------------------

subtest 'TC-E1: a wide-character string is refused, and nothing is left behind' => sub {
    my $tmp = tempdir(CLEANUP => 1);
    my @warned;
    local $SIG{__WARN__} = sub { push @warned, @_ };
    eval { write_bytes("$tmp/out.txt", "caf\x{e9} \x{2014}", mode => 0600) };
    like($@, qr/not bytes; encode it first/, 'croaks naming the contract');
    opendir my $d, $tmp or die $!;
    is_deeply([grep { !/\A\.\.?\z/ } readdir $d], [], 'no target and no temp file');
    is_deeply(\@warned, [], 'no Wide character warning');
};

subtest 'TC-E2/E3: octets are written exactly' => sub {
    my $tmp = tempdir(CLEANUP => 1);
    my $octets = CWF::IO::encode_text("caf\x{e9} \x{2014}");
    write_bytes("$tmp/u.txt", $octets, mode => 0600);
    is((read_bytes("$tmp/u.txt"))[0], "caf\xc3\xa9 \xe2\x80\x94", 'UTF-8 octets unchanged');
    write_bytes("$tmp/a.txt", "plain ascii\n", mode => 0600);
    is((read_bytes("$tmp/a.txt"))[0], "plain ascii\n", 'ASCII unchanged');
};

subtest 'TC-E4/E5: atomic_write_json writes UTF-8 its readers decode' => sub {
    my $tmp = tempdir(CLEANUP => 1);
    my @warned;
    local $SIG{__WARN__} = sub { push @warned, @_ };
    write_json("$tmp/u.json", { k => "caf\x{e9} \x{2014}" }, mode => 0600);
    is_deeply(\@warned, [], 'no Wide character warning');
    my $raw = (read_bytes("$tmp/u.json"))[0];
    like($raw, qr/\xc3\xa9/, 'é as c3 a9');
    like($raw, qr/\xe2\x80\x94/, '— as e2 80 94');
    is(JSON::PP->new->utf8->decode($raw)->{k}, "caf\x{e9} \x{2014}", 'round-trips through ->utf8');
    write_json("$tmp/a.json", { b => [1, 'x'], a => 'y' }, mode => 0600);
    is((read_bytes("$tmp/a.json"))[0], qq({\n  "a" : "y",\n  "b" : [\n    1,\n    "x"\n  ]\n}\n),
       'ASCII output byte-identical to the pre-change encoder');
};

# atomic_write_text + atomic_write_json --------------------------------------
{
    my $tmp = tempdir(CLEANUP => 1);
    my $path = "$tmp/out.json";
    write_json($path, { x => [1,2], y => 'z' }, mode => 0600);
    ok(-f $path, 'atomic_write_json writes file');
    my ($obj) = read_json($path);
    is_deeply($obj, { x => [1,2], y => 'z' }, 'round-trips structure');
    my $perms = (stat($path))[2] & 07777;
    is($perms, 0600, 'atomic_write_json passes mode through');
}

{
    my $tmp = tempdir(CLEANUP => 1);
    my $path = "$tmp/sub/dir/out.txt";
    write_bytes($path, "hello\n", mode => 0600);
    ok(-f $path, 'atomic_write_text creates intermediate dirs');
    # Bytes: write_bytes's output, octet for octet.
    my $content = CWFTest::Fixtures::must_read_bytes($path);
    is($content, "hello\n", 'atomic_write_text writes content');
}

{
    my $tmp = tempdir(CLEANUP => 1);
    my $path = "$tmp/perm.txt";
    write_bytes($path, "x", mode => 0600);
    my $perms = (stat($path))[2] & 07777;
    is($perms, 0600, 'atomic_write_text honours mode opt');
}

# mode is REQUIRED, and its absence is the inverse of what this suite used to
# assert. The old default (0644) was wider than every recorded ceiling under an
# owner-only manifest, so a caller that forgot `mode` silently published a
# group- and world-readable file. There is no default now; forgetting is a
# croak at the caller's line.
{
    my $tmp = tempdir(CLEANUP => 1);
    eval { write_bytes("$tmp/no-mode.txt", "x"); 1 };
    like($@, qr/'mode' is required/, 'atomic_write_text croaks when mode omitted');
    ok(!-e "$tmp/no-mode.txt", 'nothing written when mode omitted');

    eval { write_json("$tmp/no-mode.json", {}); 1 };
    like($@, qr/'mode' is required/, 'atomic_write_json croaks when mode omitted');
}

# `exists`, not truth: mode => 0 is a legal (if unusual) request.
{
    my $tmp  = tempdir(CLEANUP => 1);
    my $path = "$tmp/zero.txt";
    write_bytes($path, "x", mode => 0);
    is((stat($path))[2] & 07777, 0, 'mode => 0 is accepted, not read as absent');
    chmod 0600, $path;  # restore so CLEANUP can unlink
}

# A string mode is refused rather than numified: '0600' numifies to DECIMAL 600
# (0o1130), which is not what the caller wrote.
{
    my $tmp = tempdir(CLEANUP => 1);
    eval { write_bytes("$tmp/str.txt", "x", mode => '0600'); 1 };
    like($@, qr/mode/, "atomic_write_text croaks on the string '0600'");
    ok(!-e "$tmp/str.txt", 'nothing written for a string mode');
}

# Value checks: setuid/setgid/sticky are never accepted from a caller, and a
# mode with bits outside 07777 is a caller error rather than something to mask
# away silently.
{
    my $tmp = tempdir(CLEANUP => 1);
    eval { write_bytes("$tmp/suid.txt", "x", mode => 04755); 1 };
    like($@, qr/mode/, 'atomic_write_text croaks on a setuid mode');

    eval { write_bytes("$tmp/wide.txt", "x", mode => 010000); 1 };
    like($@, qr/mode/, 'atomic_write_text croaks on bits outside 07777');
}

# The unlikely inputs, named rather than assumed. `undef` is the one the design
# invites: the required-ness check is `exists`, not truth, precisely so mode => 0
# survives — which is also what lets mode => undef reach the resolver.
{
    my $tmp = tempdir(CLEANUP => 1);

    eval { write_bytes("$tmp/u.txt", "x", mode => undef); 1 };
    like($@, qr/not undef/, 'mode => undef croaks rather than reaching chmod');
    ok(!-e "$tmp/u.txt", 'nothing written for an undef mode');

    eval { write_bytes("$tmp/e.txt", "x", mode => ''); 1 };
    like($@, qr/mode/, 'mode => "" croaks');

    eval { write_bytes("$tmp/n.txt", "x", mode => -1); 1 };
    like($@, qr/mode/, 'a negative mode croaks');

    # "0 but true" is Perl's one string that is numerically 0 and boolean true.
    eval { write_bytes("$tmp/zbt.txt", "x", mode => '0 but true'); 1 };
    like($@, qr/mode/, 'the string "0 but true" croaks');

    eval { write_bytes("$tmp/r.txt", "x", mode => {}); 1 };
    like($@, qr/reference/, 'a reference mode croaks');

    eval { write_bytes("$tmp/typo.txt", "x", mode => 'preserv'); 1 };
    like($@, qr/preserve/, "a near-miss typo does not resolve to a mode");
}

# mode => 'preserve' -----------------------------------------------------------
{
    my $tmp  = tempdir(CLEANUP => 1);
    my $path = "$tmp/keep.txt";
    CWFTest::Fixtures::write_file($path, '');
    chmod 0640, $path or die "chmod: $!";
    write_bytes($path, "new\n", mode => 'preserve');
    is((stat($path))[2] & 07777, 0640, "'preserve' keeps 0640");
}

{
    # It PRESERVES: a wide destination stays wide. Narrowing here would make the
    # name a lie, and would silently rewrite host-owned files CwF does not own.
    my $tmp  = tempdir(CLEANUP => 1);
    my $path = "$tmp/wide.txt";
    CWFTest::Fixtures::write_file($path, '');
    chmod 0666, $path or die "chmod: $!";
    write_bytes($path, "new\n", mode => 'preserve');
    is((stat($path))[2] & 07777, 0666, "'preserve' keeps 0666 rather than narrowing it");
}

{
    my $tmp  = tempdir(CLEANUP => 1);
    my $path = "$tmp/created.txt";
    write_bytes($path, "new\n", mode => 'preserve');
    is((stat($path))[2] & 07777, 0600, "'preserve' on an absent destination creates 0600");
}

SKIP: {
    skip 'symlink() unsupported here', 2 unless eval { symlink('', ''); 1 };
    my $tmp = tempdir(CLEANUP => 1);
    CWFTest::Fixtures::write_file("$tmp/target.txt", '');
    chmod 0666, "$tmp/target.txt" or die "chmod: $!";
    symlink("$tmp/target.txt", "$tmp/link.txt") or die "symlink: $!";

    eval { write_bytes("$tmp/link.txt", "x", mode => 'preserve'); 1 };
    like($@, qr/symlink/i, "'preserve' refuses a symlinked destination");
    ok(-l "$tmp/link.txt", 'the symlink is left in place');
}

{
    my $tmp = tempdir(CLEANUP => 1);
    make_path("$tmp/adir");
    eval { write_bytes("$tmp/adir", "x", mode => 'preserve'); 1 };
    like($@, qr/regular file/i, "'preserve' refuses a non-regular destination");
}

# The other half of the scoping decision: the refusals above belong to
# 'preserve' ALONE. Two call sites (security-review-changeset's run marker and
# plan-mechanical-check's) document a reliance on the temp+rename REPLACING a
# pre-planted symlink; making the refusal unconditional would turn that
# defence into an availability defect.
SKIP: {
    skip 'symlink() unsupported here', 3 unless eval { symlink('', ''); 1 };
    my $tmp = tempdir(CLEANUP => 1);
    CWFTest::Fixtures::write_file("$tmp/target.txt", '');
    symlink("$tmp/target.txt", "$tmp/planted.txt") or die "symlink: $!";

    ok(eval { write_bytes("$tmp/planted.txt", "x", mode => 0600); 1 },
       'a numeric mode still replaces a planted symlink');
    ok(!-l "$tmp/planted.txt", 'the destination is a regular file afterwards');
    is((stat("$tmp/planted.txt"))[2] & 07777, 0600, 'and carries the requested mode');
}

# validate_write_path_allowlist ----------------------------------------------
{
    my @ok = ('.cwf/foo', '.cwf-rules/x.md', 'CLAUDE.md');
    my @prefixes = ('.cwf/', '.cwf-rules/', 'CLAUDE.md');
    for my $p (@ok) {
        ok(eval { validate_write_path_allowlist($p, \@prefixes) },
           "write: accepts $p");
    }
}

{
    my @prefixes = ('.cwf/');
    eval { validate_write_path_allowlist('/etc/passwd', \@prefixes) };
    like($@, qr/absolute/, 'write: rejects absolute path');

    eval { validate_write_path_allowlist('.cwf/../etc/passwd', \@prefixes) };
    like($@, qr/'\.\.'/, 'write: rejects path containing ..');

    eval { validate_write_path_allowlist('../etc/passwd', \@prefixes) };
    like($@, qr/'\.\.'/, 'write: rejects leading ..');

    eval { validate_write_path_allowlist('not/allowed', \@prefixes) };
    like($@, qr/allowed prefix/, 'write: rejects path outside allowlist');

    eval { validate_write_path_allowlist(undef, \@prefixes) };
    like($@, qr/undef/, 'write: rejects undef');

    eval { validate_write_path_allowlist('', \@prefixes) };
    like($@, qr/empty/, 'write: rejects empty');
}

# compute_file_sha256 ---------------------------------------------------------
{
    my $tmp = tempdir(CLEANUP => 1);
    my $path = "$tmp/empty";
    # Bytes: the sha256 is over the file's octets (none).
    CWFTest::Fixtures::write_file_bytes($path, '');
    my $sha = compute_file_sha256($path);
    is($sha, 'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
       'empty-file SHA256 matches well-known constant');
}

{
    is(compute_file_sha256('/no/such/file/anywhere'), '',
       'returns empty string for missing file');
}

# read_file_raw ---------------------------------------------------------------
{
    my $tmp = tempdir(CLEANUP => 1);
    my $path = "$tmp/raw.bin";
    my $bytes = "\x00\x01\xff\nhello";
    # Bytes: a binary blob, read back byte-for-byte.
    CWFTest::Fixtures::write_file_bytes($path, $bytes);
    is((read_bytes($path))[0], $bytes, 'read_file_raw preserves bytes');
}

# `'preserve'` never narrows, and that is safe only because of WHO calls it:
# every current destination is host- or project-owned. It is the mirror image of
# `exact` in cwf-manage — may-raise vs never-narrow — and `exact` got a
# call-site pin in this same change, so this one gets the matching pin rather
# than prose alone. The realistic mistake is nearby: `_install_file` writes
# `.cwf-rules/*.md` about eighty lines from the two `'preserve'` sites in the
# same file, with a near-identical wrapper, and `.cwf-rules/` has no recorded
# `permissions` anywhere in script-hashes.json — so a widened mode on that path
# would be seen by neither the ceiling check, nor the clamp, nor the drift
# report. Copying the neighbouring shape instead of the right one must be a red
# test, not a silent widening.
#
# Scans .cwf/lib as well as .cwf/scripts, for the same reason the `exact`
# detector does: a lift-into-a-module refactor must not defeat it.
subtest "mode => 'preserve' has exactly the known call sites" => sub {
    my $repo = File::Spec->rel2abs("$FindBin::Bin/..");
    my @sources;
    for my $dir ("$repo/.cwf/scripts", "$repo/.cwf/lib") {
        next unless -d $dir;
        File::Find::find({ no_chdir => 1,
                           wanted   => sub { push @sources, $_ if -f $_ && !-l $_ } },
                         $dir);
    }
    ok(@sources >= 1, 'found sources to scan');

    my (@sites, @indirect);
    for my $f (sort @sources) {
        next if $f =~ m{/CWF/(?:ArtefactHelpers|IO)\.pm$};   # the definitions, not calls
        my $src = CWFTest::Fixtures::must_read_text($f);
        # Drop comment lines first — several of them quote the value in prose —
        # then match across lines, because two call sites wrap their argument
        # list. `[^;]` cannot cross a statement boundary, so a comment-free
        # mention elsewhere in the file cannot be paired with this call.
        $src =~ s/^[ \t]*#.*$//mg;
        my $rel = File::Spec->abs2rel($f, $repo);
        # BOTH quote styles: `_resolve_mode` compares with `eq`, so "preserve"
        # and 'preserve' are the same request at runtime and must be the same
        # request to this detector. A stylistic difference must not be enough to
        # add another site while the count stays where it is.
        push @sites, $rel
            while $src =~ /(?:atomic_write_(?:text|json)|write_(?:bytes|text|json))\s*\([^;]*?mode\s*=>\s*['"]preserve['"]/gs;

        # The other bypass: `my $m = 'preserve'; … mode => $m` never contains the
        # literal at the call. A variable-valued mode is not itself wrong — no
        # current call site uses one — but it is invisible to the count above, so
        # its appearance has to be a deliberate act with a red test attached.
        push @indirect, $rel
            while $src =~ /(?:atomic_write_(?:text|json)|write_(?:bytes|text|json))\s*\([^;]*?mode\s*=>\s*\$/gs;
    }

    is(scalar @sites, 11, "exactly 11 'preserve' call sites")
        or diag("sites: @sites");
    like("@sites", qr{CWF/Privacy\.pm},            'the in-place privacy fix (Task 317)');
    like("@sites", qr{CWF/PhaseSetHistory\.pm},    'the phase-set approvals writer (Task 286)');
    like("@sites", qr{CWF/PhaseBaseline\.pm},      'the phase baseline writer (Task 287)');
    like("@sites", qr{cwf-apply-artefacts},        'the line-additive/container writers');
    like("@sites", qr{cwf-claude-settings-merge},  'the settings merge');
    like("@sites", qr{CWF/Backlog\.pm},            'the backlog/changelog writer');
    like("@sites", qr{CWF/TaskState\.pm},          'the workflow-file writer');
    like("@sites", qr{CWF/Versioning\.pm},         'the version bump (Task 303.1: was the umask)');
    like("@sites", qr{cwf-manage},                 'the .cwf/version rewrite (Task 303.1: was an in-place truncate)');
    like("@sites", qr{cwf-version-seed},           'the project config seed (Task 311)');
    is(scalar @indirect, 0, 'no caller passes mode through a variable')
        or diag("indirect: @indirect");

    # The scan must be seen to have SCANNED. A whole-tree grep whose green result
    # is indistinguishable from a grep that matched nothing is not a control —
    # this phase produced two such pins and both were silently wrong until run.
    my $literal = grep { m{/cwf-apply-artefacts$} } @sources;
    ok($literal, 'the scan reached a file known to hold a call site');
};

# begin_review_run — the review run boundary (Task 273) ----------------------
#
# EVERY case here localises $CWF::Common::SCRATCH_BASE to a tempdir. Nothing may
# touch the live scratch parent: Task 272 destroyed five reviewer reports with a
# test that invoked a run-boundary helper for real, and this sub IS that
# boundary.
{
    my $RUN_OLD = '1700000000-1-aaaaaaa1';

    my $setup = sub {
        my $base = tempdir(CLEANUP => 1);
        local $CWF::Common::SCRATCH_BASE = $base;
        my ($parent) = CWF::Common::scratch_parent();
        make_path("$parent/task-273", { mode => 0700 });
        return ($base, $parent, "$parent/task-273");
    };
    my $spit = sub {
        my ($p, $t) = @_;
        CWFTest::Fixtures::write_file($p, $t);
    };
    my $slurp = sub {
        my ($p) = @_;
        my ($t) = CWF::IO::read_text($p);
        return undef unless defined $t;
        return $t;
    };

    # -- TC-1/TC-2 (Task 277, FR1): the boundary PRESERVES reports ------------
    # This was the sweep test. The sweep is gone (Task 277) — the account is in
    # begin_review_run's own header, above. `extra_sweep` still removes what it
    # names; that is not a report.
    {
        my ($base, $parent, $leaf) = $setup->();
        local $CWF::Common::SCRATCH_BASE = $base;
        $spit->("$leaf/security-review-output-implementation-exec.out", "round one\n");
        $spit->("$leaf/security-review-output-testing-exec.out",        "other phase\n");
        $spit->("$leaf/security-review-changeset-implementation-exec.out", "the diff\n");
        $spit->("$leaf/security-review-changeset-implementation-exec-docs.out", "docs\n");
        my ($run, $err) = begin_review_run(
            family => 'changeset', task => '273',
            phase => 'implementation-exec', scratch => $leaf,
            extra_sweep => ['security-review-changeset-implementation-exec-docs.out']);
        ok(defined $run, 'boundary succeeded') or diag($err);
        is($slurp->("$leaf/security-review-output-implementation-exec.out"), "round one\n",
           'TC-2: the previous round\'s report survives the changeset boundary');
        ok(-e "$leaf/security-review-output-testing-exec.out",
           'the OTHER phase\'s report is untouched');
        ok(-e "$leaf/security-review-changeset-implementation-exec.out",
           'the changeset artefact itself is not a report and is untouched');
        ok(!-e "$leaf/security-review-changeset-implementation-exec-docs.out",
           'extra_sweep entries are still removed');
    }
    {
        # TC-1, the plan family — a separate caller of the same sub, so one
        # family passing is not evidence for the other.
        my ($base, $parent, $leaf) = $setup->();
        local $CWF::Common::SCRATCH_BASE = $base;
        $spit->("$leaf/security-review-output-design.out", "plan round one\n");
        my ($run, $err) = begin_review_run(
            family => 'plan', task => '273',
            phase => 'design', scratch => $leaf);
        ok(defined $run, 'plan boundary succeeded') or diag($err);
        is($slurp->("$leaf/security-review-output-design.out"), "plan round one\n",
           'TC-1: the previous round\'s report survives the plan boundary');
    }

    # -- TC-8 (Task 281 D4, Task 318 D3): the boundary compacts THIS family's
    # capture record — an aged line goes, leaving it empty here — and leaves the
    # other family's alone. Empty rather than absent, so a record missing
    # mid-run is itself a signal.
    {
        my ($base, $parent, $leaf) = $setup->();
        local $CWF::Common::SCRATCH_BASE = $base;
        $spit->("$parent/review-capture-record-changeset", "run=1-1-abcdef01 old\n");
        $spit->("$parent/review-capture-record-plan",      "plan line\n");
        my ($run, $err) = begin_review_run(
            family => 'changeset', task => '273',
            phase => 'implementation-exec', scratch => $leaf);
        ok(defined $run, 'boundary succeeded') or diag($err);
        my $rec = "$parent/review-capture-record-changeset";
        ok(-f $rec && !-l $rec, 'TC-8: the family\'s record exists as a regular file');
        is(-s $rec, 0, 'TC-8: and is empty');
        is((stat $rec)[2] & 07777, 0600, 'TC-8: mode 0600');
        is($slurp->("$parent/review-capture-record-plan"), "plan line\n",
           'TC-8: the other family\'s record is untouched');

        # A phase outside the family writes no marker, so it resets nothing.
        $spit->($rec, "kept\n");
        begin_review_run(family => 'changeset', task => '273',
                         phase => 'design', scratch => $leaf);
        is($slurp->($rec), "kept\n", 'TC-8: a non-admitted phase resets nothing');

        # A run start that fails forming its marker must leave the previous
        # run's record: emptied with no new run, that run's genuine reports
        # would read as plants to every later verifier.
        my ($bad, $berr) = begin_review_run(family => 'changeset', task => 'not-a-task',
                                            phase => 'implementation-exec', scratch => $leaf);
        ok(!defined $bad && defined $berr, 'TC-8: a malformed task fails the run start');
        is($slurp->($rec), "kept\n", 'TC-8: and the previous run\'s record is left intact');
    }

    # -- `rev` is recorded when supplied, and absent is not an error (Task 274)
    # The identity of the bytes under review is PASSED IN by the caller that
    # knows it, never re-derived downstream: re-deriving at preserve time would
    # date the report against bytes nobody reviewed.
    {
        my ($base, $parent, $leaf) = $setup->();
        local $CWF::Common::SCRATCH_BASE = $base;
        my $rev = 'c' x 40;
        my ($run, $err) = begin_review_run(
            family => 'changeset', task => '274',
            phase => 'implementation-exec', scratch => $leaf, rev => $rev);
        ok(defined $run, 'boundary succeeded with a rev') or diag($err);
        my ($info, $merr) = CWF::Common::read_run_marker('changeset');
        is($info && $info->{rev}, $rev, 'the marker carries it') or diag($merr);
    }
    {
        my ($base, $parent, $leaf) = $setup->();
        local $CWF::Common::SCRATCH_BASE = $base;
        # Absent `rev` is NOT a write-time error. It becomes a `no-rev` refusal
        # at preserve time, where it is actionable; failing the run boundary over
        # it would take down a MAP for a field the MAP does not use.
        my ($run, $err) = begin_review_run(
            family => 'changeset', task => '274',
            phase => 'implementation-exec', scratch => $leaf);
        ok(defined $run, 'and succeeds without one') or diag($err);
        my ($info) = CWF::Common::read_run_marker('changeset');
        ok($info && !exists $info->{rev}, 'writing no rev line at all');
    }

    # -- a planted symlink at a report path is LEFT, not quietly removed ------
    # `unlink` never follows a symlink, so the target was never at risk and
    # asserting its survival would prove nothing — an earlier draft of this test
    # did exactly that and stayed green with the guard deleted. What the guard
    # actually decides is whether the sweep silently tidies the planted link
    # away. It must not: the link stays, the classifier meets it with
    # O_NOFOLLOW, and the reviewer's slot classifies `error` rather than
    # `missing`. Surface, never smooth.
    {
        my ($base, $parent, $leaf) = $setup->();
        local $CWF::Common::SCRATCH_BASE = $base;
        my $outside = "$parent/precious";
        my $link    = "$leaf/security-review-output-implementation-exec.out";
        $spit->($outside, "must survive\n");
        if (symlink($outside, $link)) {
            my ($run, $err) = begin_review_run(
                family => 'changeset', task => '273',
                phase => 'implementation-exec', scratch => $leaf);
            ok(defined $run, 'boundary still succeeds') or diag($err);
            ok(-l $link, 'the planted symlink is left in place, not swept away');
            ok(-e $outside, 'and its target was never touched');
        }
        else {
            pass('symlink unsupported — skipped') for 1 .. 3;
        }
    }

    # -- THE LEDGER IS COMPACTED, NEVER TRUNCATED -----------------------------
    # This is the case that would have caught wiping the ledger at the boundary.
    # A run-A entry must still be readable after a run-B boundary, because that
    # entry is the ONLY evidence that a reviewer still running from run A does
    # not belong to run B. Truncate here and `foreign-run` becomes reachable
    # only from planted fixtures.
    {
        my ($base, $parent, $leaf) = $setup->();
        local $CWF::Common::SCRATCH_BASE = $base;
        my $now = 1_700_000_100;
        my $ledger = scalar(CWF::Common::run_ledger_path());
        $spit->($ledger, scalar(CWF::Common::ledger_entry_text('agent-A', $RUN_OLD)));
        my ($run_b, $err) = begin_review_run(
            family => 'changeset', task => '273', phase => 'implementation-exec',
            scratch => $leaf, now => $now);
        ok(defined $run_b, 'run B boundary succeeded') or diag($err);
        is(scalar(CWF::Common::read_ledger_entry($ledger, 'agent-A')), $RUN_OLD,
           'run A\'s launch record SURVIVES run B\'s boundary');
        isnt($run_b, $RUN_OLD, 'and run B minted a different run id to compare it against');
    }

    # -- expired entries ARE dropped, by their own run epoch ------------------
    {
        my ($base, $parent, $leaf) = $setup->();
        local $CWF::Common::SCRATCH_BASE = $base;
        my $ledger = scalar(CWF::Common::run_ledger_path());
        my $fresh = sprintf('%d-1-bbbbbbb2', 1_700_000_000);
        $spit->($ledger, scalar(CWF::Common::ledger_entry_text('agent-old', $RUN_OLD))
                       . scalar(CWF::Common::ledger_entry_text('agent-new', $fresh)));
        # `now` far past the old entry's epoch but the fresh one shares it, so
        # push only the clock: both are old at +retention+1 (Task 318).
        my (undef, $e1) = begin_review_run(
            family => 'changeset', task => '273', phase => 'implementation-exec',
            scratch => $leaf, now => 1_700_000_000 + CWF::Common::REVIEW_RETENTION() + 1);
        is($e1, undef, 'boundary succeeded');
        my (undef, $why) = CWF::Common::read_ledger($ledger);
        is($why, 'absent', 'a ledger holding nothing but expired entries is removed');
    }

    # -- a phase outside the family's set writes NO marker, and succeeds ------
    {
        my ($base, $parent, $leaf) = $setup->();
        local $CWF::Common::SCRATCH_BASE = $base;
        my ($run, $err) = begin_review_run(
            family => 'changeset', task => '273',
            phase => 'design-plan', scratch => $leaf);
        is($err, undef, 'a non-run-boundary phase is not an error');
        is($run, undef, 'and mints no run id');
        ok(!-e scalar(CWF::Common::run_marker_path('changeset')),
           'no marker is written for a phase that launches no reviewer MAP');
    }

    # -- the marker written is the one the reader accepts ---------------------
    {
        my ($base, $parent, $leaf) = $setup->();
        local $CWF::Common::SCRATCH_BASE = $base;
        my ($run) = begin_review_run(
            family => 'changeset', task => '273',
            phase => 'implementation-exec', scratch => $leaf);
        my ($info, $err) = CWF::Common::read_run_marker('changeset');
        ok(defined $info, 'the marker just written reads back') or diag($err);
        is($info->{run}, $run, 'and carries the run id the boundary returned');
        is($info->{task}, '273', 'naming this task');
        my @st = stat scalar(CWF::Common::run_marker_path('changeset'));
        is($st[2] & 07777, 0600, 'marker mode is 0600');
    }

    # -- ENOENT during the sweep is the desired end state, not a failure ------
    {
        my ($base, $parent, $leaf) = $setup->();
        local $CWF::Common::SCRATCH_BASE = $base;
        my (undef, $err) = begin_review_run(
            family => 'changeset', task => '273', phase => 'implementation-exec',
            scratch => $leaf, extra_sweep => ['never-existed.out']);
        is($err, undef, 'sweeping an absent file is success');
    }

    # -- Task 322: a symlink is left in place and never reported removed -----
    {
        my ($base, $parent, $leaf) = $setup->();
        symlink "$leaf/elsewhere", "$leaf/linked.out" or die "symlink: $!";
        like(CWF::ArtefactHelpers::unlink_guarded("$leaf/linked.out", 'stale changeset'),
             qr/stale changeset .*linked\.out: it is a symlink, left in place/,
             'unlink_guarded names a symlink it did not remove');
        ok(-l "$leaf/linked.out", 'and the symlink is still there');
    }

    # -- TC-35: the run boundary is fail-CLOSED ------------------------------
    # The capture path fails OPEN — losing a report is worse than trapping a
    # subagent. The BOUNDARY is the opposite: a marker that could not be written
    # silently disables capture for the whole MAP, so it must refuse loudly.
    # This is also the case that proves moving the exit-1 posture out of
    # begin_review_run and into its two callers preserved it: the sub returns a
    # reason, and both callers exit 1 on one.
    {
        my ($base, $parent, $leaf) = $setup->();
        local $CWF::Common::SCRATCH_BASE = $base;
        # A directory where the marker file belongs: atomic_write_text's rename
        # cannot replace it, so the write fails for a reason no caller could
        # have prevented.
        mkdir scalar(CWF::Common::run_marker_path('changeset')) or die $!;
        my $rec = scalar(CWF::Common::capture_record_path('changeset'));
        my $line = sprintf("run=%d-1-abcdef01 phase=implementation-exec reviewer=security sha256=%s\n",
                           time - 60, 'a' x 64);
        CWFTest::Fixtures::write_file($rec, $line);
        my ($run, $err) = begin_review_run(
            family => 'changeset', task => '273',
            phase => 'implementation-exec', scratch => $leaf);
        is($run, undef, 'no run id is returned when the marker could not be written');
        like($err, qr/cannot write run marker/,
             'and the reason names the failure, for the caller to exit 1 on');
        # Task 318: the record is compacted, never emptied, so a failed marker
        # write leaves the previous run's lines and its reports keep provenance.
        is(CWFTest::Fixtures::read_file($rec), $line, 'a failed marker write keeps the record');
    }

    # -- an unreadable scratch leaf refuses rather than proceeding ------------
    {
        my ($base, $parent, $leaf) = $setup->();
        local $CWF::Common::SCRATCH_BASE = $base;
        my (undef, $err) = begin_review_run(
            family => 'changeset', task => '273',
            phase => 'implementation-exec', scratch => "$leaf/nope");
        like($err, qr/cannot read scratch dir/,
             'a boundary that could not sweep says so, rather than marking the run');
    }
}

# claude_targets_unwritable (Task 292) ----------------------------------------
{
    my @T = qw(.claude .claude/settings.json .claude/skills .claude/rules .claude/agents);
    my $tree = sub {
        my $r = tempdir(CLEANUP => 1);
        make_path("$r/.claude/skills", "$r/.claude/rules", "$r/.claude/agents");
        CWFTest::Fixtures::write_file("$r/.claude/settings.json", "{}\n");
        return $r;
    };
    my $reasons = sub { join ',', map { "$_->[0]=$_->[1]" } @_ };

    is($reasons->(claude_targets_unwritable($tree->(), @T)), '',
       'a writable .claude tree yields no refusal');
    is($reasons->(claude_targets_unwritable(tempdir(CLEANUP => 1), @T)), '',
       'a repo with no .claude at all yields no refusal (fresh install)');

    {
        my $r = $tree->();
        unlink "$r/.claude/settings.json";
        make_path("$r/.claude/settings.json");
        is($reasons->(claude_targets_unwritable($r, @T)),
           '.claude/settings.json=is not a regular file',
           'a directory where settings.json should be is refused by kind');
    }
    {
        my $r = $tree->();
        rmdir "$r/.claude/skills";
        my $elsewhere = tempdir(CLEANUP => 1);
        symlink $elsewhere, "$r/.claude/skills" or die $!;
        is($reasons->(claude_targets_unwritable($r, @T)), '.claude/skills=is a symlink',
           'a symlinked skills dir is refused, not written through');
    }
    {
        my $r = $tree->();
        unlink "$r/.claude/settings.json";
        symlink "$r/elsewhere.json", "$r/.claude/settings.json" or die $!;
        is($reasons->(claude_targets_unwritable($r, @T)),
           '.claude/settings.json=is a symlink', 'a symlinked settings.json is refused');
    }

    SKIP: {
        skip 'mode bits do not bind root', 2 if $> == 0;
        {
            my $r = $tree->();
            chmod 0400, "$r/.claude/settings.json";
            is($reasons->(claude_targets_unwritable($r, @T)),
               '.claude/settings.json=not writable', 'a 0400 settings.json is refused');
        }
        {
            my $r = $tree->();
            rmdir "$r/.claude/agents";
            chmod 0500, "$r/.claude";
            is($reasons->(claude_targets_unwritable($r, @T)),
               '.claude=not writable,.claude/agents=cannot be created',
               'an absent target under a read-only .claude is refused');
            chmod 0700, "$r/.claude";
        }
    }

    my $msg = claude_targets_message(['.claude/settings.json', 'not writable']);
    like($msg, qr/'\.claude\/settings\.json' \(not writable\)/, 'message names the path and reason');
    like($msg, qr/sandbox.*outside Claude Code.*make it writable/,
         'a read-only target gets the sandbox and the file-mode remedy');
    unlike($msg, qr/symlink|Wrong kind/, 'no remedy for a cause not present');
    unlike($msg, qr/disable|dangerouslyDisableSandbox|allow/i,
           'message gives no sandbox-bypass advice');

    $msg = claude_targets_message(['.claude/skills', 'is a symlink'],
        ['.claude/rules', 'is not a directory'], ['.claude/agents', 'is not a directory']);
    like($msg, qr/A symlink: replace it/, 'a symlink gets its own remedy');
    is(scalar(() = $msg =~ /Wrong kind/g), 1, 'one remedy line per cause, however many paths share it');
    unlike($msg, qr/outside Claude Code/, 'no sandbox remedy where a re-run would fail the same way');
}

# Task 302.4 TC-L1: the lifted stage(). It runs in the caller's cwd, as its
# callers run from the repository root.
subtest 'stage: lock retry, literal pathspec, ls-files confirmation' => sub {
    my $repo = tempdir(CLEANUP => 1);
    CWF::IO::run_quiet('git', 'init', '-q', $repo) == 0 or die 'git init';
    CWFTest::Fixtures::write_file("$repo/$_", "x\n") for 'a.txt', '*.txt', 'ign.log';
    CWFTest::Fixtures::write_file("$repo/.gitignore", "*.log\n");
    my $cwd = Cwd::getcwd();
    chdir $repo or die "chdir: $!";

    my $st = CWF::ArtefactHelpers::stage('*.txt');
    ok($st->{in_index}{'*.txt'}, 'the literal path is staged');
    ok(!$st->{in_index}{'a.txt'}, 'and the glob matched nothing else');

    $st = CWF::ArtefactHelpers::stage('ign.log');
    ok(!$st->{in_index}{'ign.log'}, 'an ignored path is not confirmed');
    my ($cause) = CWF::ArtefactHelpers::stage_refusal('ign.log', $st);
    is($cause, 'stage-failed', 'and git add failing names stage-failed');

    # A lock released within the one-second retry window is retried through.
    CWFTest::Fixtures::write_file("$repo/.git/index.lock", '');
    my $pid = fork() // die "fork: $!";
    if ($pid == 0) {
        select(undef, undef, undef, 0.4);
        unlink "$repo/.git/index.lock";
        POSIX::_exit(0);
    }
    $st = CWF::ArtefactHelpers::stage('a.txt');
    waitpid $pid, 0;
    ok($st->{in_index}{'a.txt'}, 'index.lock contention is retried once and succeeds');

    # A lock that persists fails after exactly one retry, naming git's diagnostic.
    CWFTest::Fixtures::write_file("$repo/.git/index.lock", '');
    CWFTest::Fixtures::write_file("$repo/b.txt", '');
    $st = CWF::ArtefactHelpers::stage('b.txt');
    unlink "$repo/.git/index.lock";
    ($cause, my $detail) = CWF::ArtefactHelpers::stage_refusal('b.txt', $st);
    is($cause, 'stage-failed', 'a held lock is stage-failed');
    like($detail, qr/index\.lock/, 'and the merged diagnostic names the lock');

    chdir $cwd or die;
    done_testing;
};

# ---------------------------------------------------------------------------
# Task 318: retention-based compaction under locks, the archive, the reaper
# ---------------------------------------------------------------------------
{
    my $RET = CWF::Common::REVIEW_RETENTION();
    my $NOW = time - 600;
    my $fresh = sub {
        my $base = tempdir(CLEANUP => 1);
        local $CWF::Common::SCRATCH_BASE = $base;
        my ($parent) = CWF::Common::scratch_parent();
        make_path("$parent/task-318", { mode => 0700 });
        return ($base, $parent, "$parent/task-318");
    };
    my $rline = sub { my ($run, $lens) = @_;
        sprintf("run=%s phase=implementation-exec reviewer=%s sha256=%s\n", $run, $lens // 'security', 'a' x 64) };
    my $boundary = sub { my ($leaf, @log) = @_;
        my @lines;
        my @r = begin_review_run(family => 'changeset', task => '318', phase => 'implementation-exec',
                                 scratch => $leaf, now => $NOW, log => sub { push @lines, $_[0] }, @log);
        return (\@lines, @r);
    };
    local $CWF::ArtefactHelpers::LEDGER_COMPACT_BOUND  = 0.2;
    local $CWF::ArtefactHelpers::CAPTURE_COMPACT_BOUND = 0.2;
    local $CWF::IO::FLOCK_POLL = 0.01;

    subtest '318: the record is compacted by retention, never reset' => sub {
        my ($base, $parent, $leaf) = $fresh->();
        local $CWF::Common::SCRATCH_BASE = $base;
        my $rec = scalar CWF::Common::capture_record_path('changeset');
        my $held  = sprintf('%d-1-abcdef01', $NOW - 2 * 86400);
        my $aged  = sprintf('%d-1-abcdef02', $NOW - $RET - 1);
        my $other = sprintf('%d-1-abcdef03', $NOW - 100);
        CWFTest::Fixtures::write_file($rec, $rline->($held) . $rline->($aged) . $rline->($other, 'privacy'));
        my ($log, $run, $err) = $boundary->($leaf);
        ok($run, 'boundary 1') or diag($err);
        ($log, $run, $err) = $boundary->($leaf);
        ok($run, 'boundary 2') or diag($err);
        is(CWFTest::Fixtures::read_file($rec), $rline->($held) . $rline->($other, 'privacy'),
           'a held report\'s line survives two boundaries; only the aged one went');
    };

    subtest '318: an unusable capture record is replaced, empty, and logged' => sub {
        for my $case (['symlink', sub { symlink '/dev/null', $_[0] or die "symlink: $!" }],
                      ['invalid-utf8', sub { CWFTest::Fixtures::write_file_bytes($_[0], "run=\xff\n") }]) {
            my ($what, $plant) = @$case;
            my ($base, $parent, $leaf) = $fresh->();
            local $CWF::Common::SCRATCH_BASE = $base;
            my $rec = scalar CWF::Common::capture_record_path('changeset');
            $plant->($rec);
            my ($log, $run, $err) = $boundary->($leaf);
            ok($run, "$what: the boundary ran") or diag($err);
            ok(!-l $rec && -f $rec && -z $rec, "$what: the record is a plain, empty file");
            ok((grep { /capture record was unusable \(\Q$what\E\)/ } @$log), "$what: and the boundary says so");
        }
    };

    # AC3 (NFR5): many rounds stay bounded, and capture still works after them.
    subtest '318 AC3: a seeded run of many rounds stays under every bound' => sub {
        my ($base, $parent, $leaf) = $fresh->();
        local $CWF::Common::SCRATCH_BASE = $base;
        my $rec    = scalar CWF::Common::capture_record_path('changeset');
        my $ledger = scalar CWF::Common::run_ledger_path();
        my ($r, $l) = ('', '');
        for my $i (1 .. 2000) {
            my $run = sprintf('%d-%d-abcdef01', $NOW - $RET - 10 * $i, $i);
            $r .= $rline->($run);
            $l .= CWF::Common::ledger_entry_text("agent-$i", $run);
            make_path("$parent/review-runs/$run", { mode => 0700 }) if $i <= 200;
        }
        my $young = sprintf('%d-1-abcdef02', $NOW - 60);
        $r .= $rline->($young);
        $l .= CWF::Common::ledger_entry_text('agent-young', $young);
        CWFTest::Fixtures::write_file($rec, $r);
        CWFTest::Fixtures::write_file($ledger, $l);
        my ($log, $run, $err) = $boundary->($leaf);
        ok($run, 'the boundary ran') or diag($err);
        cmp_ok(-s $rec,    '<=', $CWF::Common::RECORD_MAX_BYTES, 'the capture record is under its bound');
        cmp_ok(-s $ledger, '<=', $CWF::Common::RECORD_MAX_BYTES, 'the ledger is under its bound');
        is(CWFTest::Fixtures::read_file($rec), $rline->($young), 'only the young record line is kept');
        opendir(my $dh, "$parent/review-runs") or die "opendir: $!";
        my @left = grep { CWF::Common::is_run_id($_) } readdir $dh;
        closedir $dh;
        is(scalar(grep { $_ ne $run } @left), 0, 'every aged run folder was swept');
        ok(scalar CWF::Common::append_record($rec, $rline->($run)), 'and the record still takes a capture line');
    };

    subtest '318: the ledger keeps every line younger than retention, either family' => sub {
        my ($base, $parent, $leaf) = $fresh->();
        local $CWF::Common::SCRATCH_BASE = $base;
        my $ledger = scalar CWF::Common::run_ledger_path();
        my $young = sprintf('%d-1-abcdef01', $NOW - 3 * 3600);   # past the join limit
        my $plan  = sprintf('%d-1-abcdef02', $NOW - 60);          # the other family's open round
        my $text = CWF::Common::ledger_entry_text('agent-a', $young)
                 . CWF::Common::ledger_entry_text('agent-p', $plan);
        CWFTest::Fixtures::write_file($ledger, $text);
        $boundary->($leaf);
        is(CWFTest::Fixtures::read_file($ledger), $text, 'nothing younger than retention dropped');
    };

    # Task 348: dropping an aged launch line while its reviewer's resume line
    # stays would turn the resume line into the launch.
    subtest '348: compaction keeps or drops a reviewer whole' => sub {
        my $aged   = sprintf('%d-1-abcdef01', $NOW - $RET - 1);
        my $young  = sprintf('%d-1-abcdef02', $NOW - 60);
        my $resumed = CWF::Common::ledger_entry_text('agent-r', $aged)
                    . CWF::Common::ledger_entry_text('agent-r', $young);
        my $gone    = CWF::Common::ledger_entry_text('agent-g', $aged) x 2;
        my $filler  = join '', map { scalar CWF::Common::ledger_entry_text("agent-$_", $aged) } 1 .. 20;
        for my $case (['readable', undef], ['oversize', 1000]) {
            my ($what, $max) = @$case;
            my ($base, $parent, $leaf) = $fresh->();
            local $CWF::Common::SCRATCH_BASE = $base;
            local $CWF::Common::RECORD_MAX_BYTES = $max // $CWF::Common::RECORD_MAX_BYTES;
            my $ledger = scalar CWF::Common::run_ledger_path();
            CWFTest::Fixtures::write_file($ledger, $gone . $filler . $resumed);
            my (undef, $why) = CWF::Common::read_ledger($ledger);
            is($why, $max ? 'oversize' : undef, "$what: the fixture reads as meant");
            my ($log, $run, $err) = $boundary->($leaf);
            ok($run, "$what: the boundary ran") or diag($err);
            is(CWFTest::Fixtures::read_file($ledger), $resumed, "$what: only the resumed reviewer is left, whole");
            is(scalar CWF::Common::read_ledger_entry($ledger, 'agent-r'), $aged,
               "$what: and it still resolves to its launch run");
        }
    };

    subtest '318: a held lock skips compaction and logs it' => sub {
        my ($base, $parent, $leaf) = $fresh->();
        local $CWF::Common::SCRATCH_BASE = $base;
        my $rec = scalar CWF::Common::capture_record_path('changeset');
        my $aged = sprintf('%d-1-abcdef02', $NOW - $RET - 1);
        CWFTest::Fixtures::write_file($rec, $rline->($aged));
        my $lock = scalar CWF::Common::capture_lock_path('changeset');
        my $pid = CWFTest::Fixtures::held_by_child(sub {
            my ($held) = @_;
            CWF::IO::with_flock($lock, 'sh', undef, sub { $held->(); sleep 5 });
        });
        my ($log, $run) = $boundary->($leaf);
        kill 'TERM', $pid; waitpid $pid, 0;
        ok($run, 'the boundary still opens the run');
        is(CWFTest::Fixtures::read_file($rec), $rline->($aged), 'the record was not rewritten unlocked');
        like("@$log", qr/capture-record compaction skipped: its lock is held/, 'logged');
    };

    subtest '318: a planted lock file is replaced and logged; a directory is unusable' => sub {
        for my $which (qw(ledger capture)) {
            for my $plant (qw(fifo symlink dir)) {
                my ($base, $parent, $leaf) = $fresh->();
                local $CWF::Common::SCRATCH_BASE = $base;
                my $lock = $which eq 'ledger' ? scalar CWF::Common::run_ledger_lock_path()
                                              : scalar CWF::Common::capture_lock_path('changeset');
                my $file = $which eq 'ledger' ? scalar CWF::Common::run_ledger_path()
                                              : scalar CWF::Common::capture_record_path('changeset');
                my $aged = sprintf('%d-1-abcdef02', $NOW - $RET - 1);
                CWFTest::Fixtures::write_file($file, $which eq 'ledger'
                    ? scalar CWF::Common::ledger_entry_text('agent-x', $aged) . CWF::Common::ledger_entry_text('agent-y', sprintf('%d-1-abcdef03', $NOW))
                    : $rline->($aged));
                if    ($plant eq 'fifo')    { POSIX::mkfifo($lock, 0600) or die }
                elsif ($plant eq 'symlink') { symlink("$base/target", $lock) or die }
                else                        { mkdir $lock or die }
                my ($log, $run, $err) = $boundary->($leaf);
                ok($run, "$which/$plant: the run opens") or diag($err);
                if ($plant eq 'dir') {
                    like("@$log", qr/capture-lock-unusable: the lock file \Q$lock\E/, "$which/$plant: unusable, named");
                    unlike(CWFTest::Fixtures::read_file($file) // '', qr/^$/, "$which/$plant: not compacted");
                } else {
                    like("@$log", qr/lock file \Q$lock\E was unusable \(\w[\w-]*\) — replaced/, "$which/$plant: replaced, logged");
                    ok(-f $lock && !-l $lock, "$which/$plant: now a regular file");
                    unlike(CWFTest::Fixtures::read_file($file) // '', qr/abcdef02/, "$which/$plant: compacted after the retry");
                }
                ok(!-e "$base/target", "$which/$plant: no symlink target created");
            }
        }
    };

    subtest '318: young lines past the bound are kept and the size logged' => sub {
        my ($base, $parent, $leaf) = $fresh->();
        local $CWF::Common::SCRATCH_BASE = $base;
        local $CWF::Common::RECORD_MAX_BYTES = 200;
        my $rec = scalar CWF::Common::capture_record_path('changeset');
        my $text = join '', map { $rline->(sprintf('%d-1-abcdef%02d', $NOW - $_, $_)) } 1 .. 5;
        CWFTest::Fixtures::write_file($rec, $text);
        my ($log) = $boundary->($leaf);
        is(CWFTest::Fixtures::read_file($rec), $text, 'none dropped');
        like("@$log", qr/capture record holds \d+ bytes of lines younger than retention, over its 200-byte read bound/,
             'the size logged');
    };

    subtest '318: archive, marker symlink, unreadable ledger, reaper' => sub {
        my ($base, $parent, $leaf) = $fresh->();
        local $CWF::Common::SCRATCH_BASE = $base;
        my $marker = scalar CWF::Common::run_marker_path('changeset');
        symlink("$base/elsewhere", $marker) or die;
        my $ledger = scalar CWF::Common::run_ledger_path();
        CWFTest::Fixtures::write_file($ledger, "garbage\n");
        my $old = sprintf('%d-1-abcdef09', $NOW - $RET - 1);
        make_path("$parent/review-runs/$old", { mode => 0700 });
        CWFTest::Fixtures::write_file("$parent/review-runs/$old/security-review-output-implementation-exec.out", "x");
        my ($log, $run, $err) = $boundary->($leaf);
        ok($run, 'opened') or diag($err);
        like("@$log", qr/run marker \Q$marker\E was a symlink — replaced/, 'the marker symlink replaced, logged');
        ok(!-l $marker && !-e "$base/elsewhere", 'and not written through');
        like("@$log", qr/launch ledger was unreadable \(malformed\) — deleted/, 'the unreadable ledger deleted, logged');
        ok(-f "$parent/review-runs/$run/marker", 'the marker archived in its run directory');
        is(CWFTest::Fixtures::read_file("$parent/review-runs/$run/marker"),
           CWFTest::Fixtures::read_file($marker), 'byte for byte');
        ok(!-e "$parent/review-runs/$old", 'an aged run directory reaped');
        like("@$log", qr/held report security-review-output-implementation-exec\.out of review run \Q$old\E removed at retention/,
             'its held report logged');
    };

    subtest '318: a failed archive fails the boundary' => sub {
        my ($base, $parent, $leaf) = $fresh->();
        local $CWF::Common::SCRATCH_BASE = $base;
        CWFTest::Fixtures::write_file("$parent/review-runs", 'not a directory');
        my $marker = scalar CWF::Common::run_marker_path('changeset');
        # The sweep replaces the planted entry first, so plant inside a fresh run
        # id the boundary cannot predict: make review-runs/ unwritable instead.
        my ($log, $run, $err) = $boundary->($leaf);
        ok($run, 'a planted review-runs/ is swept, then the archive works') or diag($err);
        SKIP: {
            skip 'permission bits not enforced here', 2 if $> == 0;
            chmod 0500, "$parent/review-runs" or die;
            my (undef, $run2, $err2) = $boundary->($leaf);
            chmod 0700, "$parent/review-runs";
            ok(!$run2, 'an archive that cannot be written fails the boundary');
            like($err2, qr/cannot archive run marker/, 'naming it');
        }
    };

    subtest '318 FR5: a launch append during compaction is kept' => sub {
        my ($base, $parent, $leaf) = $fresh->();
        local $CWF::Common::SCRATCH_BASE = $base;
        local $CWF::ArtefactHelpers::LEDGER_COMPACT_BOUND = 5;
        my $ledger = scalar CWF::Common::run_ledger_path();
        my $lock = scalar CWF::Common::run_ledger_lock_path();
        my $young = sprintf('%d-1-abcdef01', $NOW);
        CWFTest::Fixtures::write_file($ledger, scalar CWF::Common::ledger_entry_text('agent-a', $young));
        # A launch holding the shared lock mid-append: compaction waits for it.
        my $pid = CWFTest::Fixtures::held_by_child(sub {
            my ($held) = @_;
            CWF::IO::with_flock($lock, 'sh', undef, sub {
                $held->();
                select undef, undef, undef, 0.3;
                CWF::IO::append_text($ledger, scalar CWF::Common::ledger_entry_text('agent-b', $young));
            });
        });
        $boundary->($leaf);
        waitpid $pid, 0;
        like(CWFTest::Fixtures::read_file($ledger), qr/agent-b/, 'the concurrent append survived');
    };
}

done_testing();
