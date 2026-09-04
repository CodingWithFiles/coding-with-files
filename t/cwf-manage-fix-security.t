#!/usr/bin/env perl
#
# cwf-manage-fix-security.t — Integration tests for the `fix-security` subcommand.
#
# Each test copies the repo's .cwf/ into a tempdir, mutates the fixture, then
# runs `perl -I$tmp/.cwf/lib $tmp/.cwf/scripts/cwf-manage fix-security`
# (cwd = $tmp) and asserts on exit code, captured combined output, and
# resulting filesystem state.
#
use strict;
use warnings;
use Test::More;
use FindBin;
use File::Spec;
use File::Temp qw(tempdir);
use Cwd qw(getcwd);
use Fcntl qw(:mode);
use JSON::PP qw(decode_json);

my $REPO_ROOT = File::Spec->rel2abs(File::Spec->catdir($FindBin::Bin, '..'));

# Reads the recorded `permissions` value for an entry from script-hashes.json
# and returns it as an octal integer (e.g. "0700" → 0700). Source of truth
# for every chmod and assertion in this test — no magic numbers.
sub _read_recorded_perms {
    my ($tmp, $entry_name) = @_;
    my $hashes = "$tmp/.cwf/security/script-hashes.json";
    open my $fh, '<', $hashes or die "$hashes: $!";
    local $/;
    my $json = decode_json(<$fh>);
    close $fh;
    my $perms = $json->{scripts}{$entry_name}{permissions}
        or die "no permissions recorded for $entry_name";
    return oct($perms);
}

# Bootstrap: ensure cwf-manage is executable before we exec it directly.
# Mirrors /cwf-init step 1a — chmod to recorded perms (read from JSON, no
# magic numbers). Idempotent; skips when user-x is already set.
sub _ensure_cwf_manage_executable {
    my ($tmp) = @_;
    my $cwf_manage = "$tmp/.cwf/scripts/cwf-manage";
    my $current = (stat($cwf_manage))[2] & 07777;
    return if $current & S_IXUSR;
    chmod _read_recorded_perms($tmp, 'cwf-manage'), $cwf_manage
        or die "chmod $cwf_manage: $!";
}

# _provision_extra_manifest_paths($tmp)
# build_fixture copies .cwf/ wholesale (the cwf-manage runtime tree), but the
# hash manifest also tracks paths *outside* .cwf/ (currently .claude/agents/*.md).
# cmd_validate/cmd_fix_security resolve every manifest path against the fixture
# git root ("$git_root/$rel"), so those files must exist there too or they read
# as missing. Copy each manifest-tracked path whose top segment is not ".cwf".
#
# Read $REPO_ROOT's manifest (byte-identical to the copy just made under $tmp;
# reading $REPO_ROOT keeps this independent of copy ordering — do NOT "align" it
# with _read_recorded_perms's $tmp read). Manifest paths are repo-controlled,
# integrity-tracked, repo-relative strings (no "..", no absolute) — the same
# trust cmd_fix_security places in them at cwf-manage:743. cp -p preserves perms
# (umask-independence) and yields byte-identical content, so the fixture
# satisfies the existence / SHA256 / perm-ceiling checks.
sub _provision_extra_manifest_paths {
    my ($tmp) = @_;
    my $manifest = "$REPO_ROOT/.cwf/security/script-hashes.json";
    open my $fh, '<', $manifest or die "$manifest: $!";
    local $/;
    my $data = decode_json(<$fh>);
    close $fh;

    for my $section (sort keys %$data) {
        my $entries = $data->{$section};
        next unless ref $entries eq 'HASH';          # skip scalar sections (version, last_updated)
        for my $name (sort keys %$entries) {
            my $entry = $entries->{$name};
            next unless ref $entry eq 'HASH' && exists $entry->{path};
            my $rel = $entry->{path};
            next if $rel =~ m{^\.cwf/};               # .cwf/ already copied wholesale
            # Fail closed: $rel is integrity-tracked + repo-relative today; guard
            # anyway so a future/untrusted manifest can't escape $tmp via the cp.
            die "refusing unsafe manifest path: $rel"
                if $rel =~ m{(?:^/|(?:^|/)\.\.(?:/|$))};
            my $src = "$REPO_ROOT/$rel";
            my $dst = "$tmp/$rel";
            (my $dir = $dst) =~ s{/[^/]+$}{};
            my $mrc = system("mkdir", "-p", $dir);
            die "mkdir -p $dir failed (rc=$mrc)" if $mrc != 0;
            my $crc = system("cp", "-p", $src, $dst);
            die "cp -p $rel into fixture failed (rc=$crc)" if $crc != 0;
        }
    }
}

# build_fixture()
# Returns a fresh tempdir with a working .cwf/ copied from the repo, plus a
# minimal git repo (cwf-manage's find_git_root requires .git/).
sub build_fixture {
    my $tmp = tempdir(CLEANUP => 1);
    # -p preserves perms (without it, perms are ANDed with the user's umask,
    # which would drop 0755 to 0700 under umask 077 and produce false-positive
    # permission violations).
    my $rc = system("cp", "-rp", "$REPO_ROOT/.cwf", "$tmp/.cwf");
    die "cp .cwf failed (rc=$rc)" if $rc != 0;
    system("git", "-C", $tmp, "init", "-q") == 0 or die "git init failed";
    _provision_extra_manifest_paths($tmp);
    return $tmp;
}

# Run a cwf-manage subcommand against the fixture, returning ($exit_code, $output).
# The bootstrap helper ensures cwf-manage is executable before exec.
sub _run_cwf_manage {
    my ($tmp, $subcmd) = @_;
    _ensure_cwf_manage_executable($tmp);
    my $cwd = getcwd();
    chdir $tmp or die "chdir $tmp: $!";
    my $output = `.cwf/scripts/cwf-manage $subcmd 2>&1`;
    my $rc = $? >> 8;
    chdir $cwd or die "chdir back: $!";
    return ($rc, $output);
}

sub run_fix_security     { _run_cwf_manage($_[0], 'fix-security') }
sub run_fix_security_dry { _run_cwf_manage($_[0], 'fix-security --dry-run') }
sub run_validate         { _run_cwf_manage($_[0], 'validate')     }

sub strip_perms_recursive {
    my ($dir) = @_;
    my $rc = system("find", $dir, "-type", "f", "-exec", "chmod", "0644", "{}", ";");
    die "chmod 0644 failed" if $rc != 0;
}

sub file_perms {
    my ($path) = @_;
    return (stat($path))[2] & 07777;
}

sub append_byte {
    my ($path) = @_;
    # Source scripts ship read-only (0500); make writable before appending so
    # the mutation does not die "Permission denied" on a copied 0500 fixture.
    chmod((stat($path))[2] & 07777 | 0200, $path) if -e $path;
    open my $fh, '>>', $path or die "append $path: $!";
    print $fh "X";
    close $fh;
}

sub slurp {
    my ($path) = @_;
    open my $fh, '<:raw', $path or die "read $path: $!";
    local $/;
    my $c = <$fh>;
    close $fh;
    return $c;
}

#==============================================================================

subtest 'TC-1: clean install — no-op, exit 0' => sub {
    plan tests => 3;
    my $tmp = build_fixture();
    my ($rc, $out) = run_fix_security($tmp);
    is($rc, 0, 'exit 0 on clean install');
    like($out, qr{repaired 0 file}i, 'reports zero repairs');
    my ($vrc) = run_validate($tmp);
    is($vrc, 0, 'validate still passes after no-op');
};

subtest 'TC-2: stripped perms, sha intact — clamp to ceiling, validate passes' => sub {
    plan tests => 5;
    my $tmp = build_fixture();
    strip_perms_recursive("$tmp/.cwf/scripts");   # all scripts → 0644

    # Sanity: pre-validate must fail on permissions (0644 carries g/o-read
    # excess over a 0500/0700 ceiling).
    my ($pre_rc, $pre_out) = run_validate($tmp);
    isnt($pre_rc, 0, 'pre-validate fails (perms over ceiling)');
    like($pre_out, qr{permissions}, 'pre-validate names "permissions" field');

    my ($rc, $out) = run_fix_security($tmp);
    is($rc, 0, 'fix-security exits 0 after repair');

    # Post-validate must pass — clamp lands every stripped script ≤ its ceiling.
    my ($post_rc) = run_validate($tmp);
    is($post_rc, 0, 'post-validate passes');

    # Clamp a non-bootstrap 0500-recorded script: 0644 & 0500 = 0400 (excess
    # g/o-read stripped, owner-x NOT raised). Recorded perms read from JSON, no
    # magic numbers. (cwf-manage is excluded — the executable-bootstrap helper
    # restores it to recorded before the run, so it never exercises the clamp.)
    my $vt = "$tmp/.cwf/scripts/command-helpers/cwf-version-tag";
    is(file_perms($vt), 0644 & _read_recorded_perms($tmp, 'cwf-version-tag'),
       'stripped script clamped to (0644 & recorded), not raised to recorded');
};

subtest 'TC-3: sha mismatch — refuse, no chmod, recovery hint' => sub {
    plan tests => 6;
    my $tmp = build_fixture();
    # Tamper a script that fix-security itself does NOT depend on at runtime.
    # Cannot tamper cwf-manage here because we run cwf-manage to detect the tamper.
    my $target = "$tmp/.cwf/scripts/command-helpers/cwf-set-status";
    append_byte($target);
    chmod 0644, $target;

    my ($rc, $out) = run_fix_security($tmp);
    is($rc, 1, 'exit 1 on sha mismatch');
    like($out, qr{sha256}, 'output names sha256 field');
    like($out, qr{cwf-set-status}, 'output names tampered file');
    like($out, qr{git pull}, 'recovery hint mentions git pull');
    like($out, qr{cwf-manage update}, 'recovery hint mentions cwf-manage update');

    is(file_perms($target), 0644, 'tampered file perms unchanged (no chmod attempted)');
};

subtest 'TC-4: missing tracked file — refuse, recovery hint, best-effort fix on others' => sub {
    plan tests => 6;
    my $tmp = build_fixture();
    my $missing = "$tmp/.cwf/scripts/command-helpers/task-stack";
    unlink $missing or die "unlink $missing: $!";

    # Strip a non-bootstrap file's perms so fix-security's chmod path is exercised
    # on a target other than cwf-manage (which the bootstrap helper restores).
    my $other = "$tmp/.cwf/scripts/command-helpers/cwf-version-tag";
    chmod 0644, $other;

    my ($rc, $out) = run_fix_security($tmp);
    is($rc, 1, 'exit 1 on missing file');
    like($out, qr{existence}, 'output names existence field');
    like($out, qr{task-stack}, 'output names missing file');
    like($out, qr{git pull}, 'recovery hint mentions git pull');
    like($out, qr{cwf-manage update}, 'recovery hint mentions cwf-manage update');

    # Best-effort: the still-present file should have been clamped (excess
    # stripped, never raised): 0644 & recorded.
    is(file_perms($other), 0644 & _read_recorded_perms($tmp, 'cwf-version-tag'),
       'other file clamped (best-effort fix despite unfixable peer)');
};

subtest 'TC-5: mixed — repair fixable, refuse unfixable' => sub {
    plan tests => 5;
    my $tmp = build_fixture();
    # File A: strip perms, sha intact. Use a non-bootstrap script so fix-security's
    # chmod path is exercised on a target the bootstrap helper does not touch.
    my $fileA = "$tmp/.cwf/scripts/command-helpers/cwf-version-tag";
    chmod 0644, $fileA;
    # File B: tamper
    my $fileB = "$tmp/.cwf/scripts/command-helpers/task-stack";
    append_byte($fileB);

    my ($rc, $out) = run_fix_security($tmp);
    is($rc, 1, 'exit 1 because of unfixable B');
    like($out, qr{cwf-version-tag}, 'output mentions repaired A');
    like($out, qr{task-stack},      'output mentions unfixable B');

    is(file_perms($fileA), 0644 & _read_recorded_perms($tmp, 'cwf-version-tag'), 'fixable A clamped');
    # B sha mismatch — no chmod attempted, content unchanged
    like(slurp($fileB), qr{X$}, 'tampered B content unchanged');
};

subtest 'TC-6: unparseable hashes file — exit 1, recovery hint' => sub {
    plan tests => 4;
    my $tmp = build_fixture();
    my $hashes = "$tmp/.cwf/security/script-hashes.json";
    open my $fh, '>', $hashes or die "overwrite hashes: $!";
    print $fh "not-json\n";
    close $fh;

    my ($rc, $out) = run_fix_security($tmp);
    is($rc, 1, 'exit 1 on unparseable hashes file');
    like($out, qr{script-hashes\.json}, 'output names hashes file');
    like($out, qr{git pull}, 'recovery hint mentions git pull');
    like($out, qr{cwf-manage update}, 'recovery hint mentions cwf-manage update');
};

subtest 'TC-7: idempotency — second run is a no-op' => sub {
    plan tests => 3;
    my $tmp = build_fixture();
    strip_perms_recursive("$tmp/.cwf/scripts");

    # First run repairs
    my ($rc1) = run_fix_security($tmp);
    is($rc1, 0, 'first run exits 0');

    # Second run: nothing to do
    my ($rc2, $out2) = run_fix_security($tmp);
    is($rc2, 0, 'second run exits 0');
    like($out2, qr{repaired 0 file}i, 'second run reports zero repairs');
};

subtest 'TC-9: over-permissive — excess stripped to ceiling' => sub {
    plan tests => 3;
    my $tmp = build_fixture();
    # Non-bootstrap 0500-recorded script bumped over its ceiling (owner-w).
    my $file = "$tmp/.cwf/scripts/command-helpers/cwf-version-tag";
    my $recorded = _read_recorded_perms($tmp, 'cwf-version-tag');
    chmod 0700, $file;

    my ($rc, $out) = run_fix_security($tmp);
    is($rc, 0, 'fix-security exits 0');
    # 0700 ⊇ 0500, so clamp lands exactly on recorded (excess owner-w stripped).
    is(file_perms($file), 0700 & $recorded, 'clamped to ceiling (0700 & recorded)');
    my ($vrc) = run_validate($tmp);
    is($vrc, 0, 'validate passes after clamp');
};

subtest 'TC-10: under-permissive — left untouched, validate passes' => sub {
    plan tests => 4;
    my $tmp = build_fixture();
    # 0400 is strictly less permissive than a 0500 ceiling → allowed, no-op.
    my $file = "$tmp/.cwf/scripts/command-helpers/cwf-version-tag";
    chmod 0400, $file;

    my ($rc, $out) = run_fix_security($tmp);
    is($rc, 0, 'fix-security exits 0');
    like($out, qr{repaired 0 file}i, 'reports zero repairs (under-permissive is allowed)');
    is(file_perms($file), 0400, 'file left at 0400 (not raised to recorded)');
    my ($vrc) = run_validate($tmp);
    is($vrc, 0, 'validate passes (less permissive than ceiling is OK)');
};

# Recorded permissions are a CEILING, so the assertion over them has to be a
# ceiling test: no bit outside the recorded mask. TC-8 used to assert a FLOOR
# (`actual & recorded == recorded`) — the exact inverse of the model the rest of
# this file tests, and it passed only because a `umask 0022` checkout happened
# to leave 0444-recorded files at 0444. Under `umask 0077` the same files land
# at 0400 and a floor assertion fails on a tree that is entirely correct.
#
# Defined here rather than in t/lib/CWFTest/Fixtures.pm: it has exactly one
# consumer, Fixtures.pm does not load Test::More, and a shared assertion would
# need `local $Test::Builder::Level` to report the caller's line.
# ONE expression, called from both the assertion and the pin below. Not two
# copies of the same arithmetic: a pin that re-types the expression proves that
# Perl's `&` and `~` work, and stays green while the assertion it exists to
# guard is quietly broken — including by the `perms & (~$recorded == 0)`
# precedence trap the backlog cluster names twice.
sub ceiling_excess { return $_[0] & ~$_[1] & 07777 }

sub assert_ceiling {
    my ($actual, $recorded, $label) = @_;
    # Report the caller's line, not this one — the TC-8 loop below would
    # otherwise blame every failure on the same line inside here.
    local $Test::Builder::Level = $Test::Builder::Level + 1;
    is(ceiling_excess($actual, $recorded), 0, $label);
}

# The assertion has to be seen to BITE, or a tautology would pass just as well.
# A standing negative through the SAME sub pins that permanently, rather than
# demonstrating it once in a run nobody repeats: 0666 carries bits far outside
# any owner-only recorded mode, so the excess must be non-zero.
subtest 'the ceiling assertion discriminates (bite pin)' => sub {
    plan tests => 2;
    isnt(ceiling_excess(0666, 0400), 0,
         'a 0666 file has excess over an 0400 ceiling — the assertion bites');
    is(ceiling_excess(0400, 0400), 0,
       'and the same expression is quiet on a compliant file');
};

# TC-8 pins _provision_extra_manifest_paths directly, independent of TC-1's
# broader "validate passes" path. Re-derives the non-.cwf/ manifest set the
# same way the fixture helper does and asserts each path was provisioned
# (exists, byte-identical, perms within the recorded ceiling). Asserts on the
# derived set (≥1, today the 10 .claude/agents/*.md) — never a hard-coded
# count — so it stays correct if the manifest gains or loses a non-.cwf/ path.
subtest 'TC-8: fixture provisions non-.cwf/ manifest paths (drift pin)' => sub {
    my $tmp = build_fixture();

    my $manifest = "$REPO_ROOT/.cwf/security/script-hashes.json";
    open my $fh, '<', $manifest or die "$manifest: $!";
    local $/;
    my $data = decode_json(<$fh>);
    close $fh;

    my @entries;
    for my $section (sort keys %$data) {
        my $sec = $data->{$section};
        next unless ref $sec eq 'HASH';
        for my $name (sort keys %$sec) {
            my $entry = $sec->{$name};
            next unless ref $entry eq 'HASH' && exists $entry->{path};
            next if $entry->{path} =~ m{^\.cwf/};
            push @entries, $entry;
        }
    }

    ok(@entries >= 1, 'manifest tracks at least one non-.cwf/ path');

    for my $entry (@entries) {
        my $rel = $entry->{path};
        my $dst = "$tmp/$rel";
        ok(-e $dst, "provisioned: $rel exists in fixture")
            or next;
        is(slurp($dst), slurp("$REPO_ROOT/$rel"),
           "provisioned: $rel byte-identical to repo");
        next unless defined $entry->{permissions};
        assert_ceiling(file_perms($dst), oct($entry->{permissions}),
           "provisioned: $rel perms are within recorded ceiling $entry->{permissions}");
    }
};

# FR4: restrictive drift is reported, never repaired upward, and never blocking.
# The expectation is COMPUTED from the manifest (`0600 & recorded`), not written
# as a literal — the same idiom the clamp assertions above use, and the reason
# this test survived the recorded-value change that landed alongside it.
subtest 'FR4: a file below its ceiling is reported, not raised' => sub {
    plan tests => 4;
    my $tmp = build_fixture();
    my $file     = "$tmp/.cwf/scripts/command-helpers/cwf-version-tag";
    my $recorded = _read_recorded_perms($tmp, 'cwf-version-tag');
    chmod 0400, $file or die "chmod: $!";

    my ($vrc, $vout) = run_validate($tmp);
    is($vrc, 0, 'restrictive drift does not change the exit code');
    like($vout, qr{BELOW their recorded permissions},
         'validate reports the drift in its own words');
    unlike($vout, qr{more permissive than recorded},
           'and does not reuse the violation wording');

    my ($rc) = run_fix_security($tmp);
    is(file_perms($file), 0400 & $recorded,
       'fix-security leaves it where it is — a clamp never raises');
};

# --- Task 159 FR2: fix-security --dry-run + unknown-arg rejection -------------

# e-testing-plan TC-5: --dry-run previews a fixable perms repair without
# mutating the filesystem, exits 0, and does not claim "validate: OK".
subtest 'FR2 dry-run: fixable perms previewed, not mutated (exit 0)' => sub {
    plan tests => 7;
    my $tmp = build_fixture();
    # Non-bootstrap target so the executable-bootstrap helper does not touch it.
    my $file = "$tmp/.cwf/scripts/command-helpers/cwf-version-tag";
    chmod 0644, $file;

    my ($rc, $out) = run_fix_security_dry($tmp);
    is($rc, 0, 'dry-run exits 0 when only would-be repairs exist');
    is(file_perms($file), 0644, 'target perms UNCHANGED (no chmod in dry-run)');
    like($out, qr{\[dry-run\]}, 'output carries [dry-run] marker');
    like($out, qr{would chmod}, 'output says "would chmod" not "chmod"');
    like($out, qr{cwf-version-tag}, 'names the file it would repair');
    unlike($out, qr{validate: OK}, 'does NOT falsely claim validate: OK');

    # Sanity: the live path still repairs the same fixture (dry-run left it dirty).
    my ($rc2) = run_fix_security($tmp);
    is($rc2, 0, 'live fix-security after dry-run repairs (exit 0)');
};

# e-testing-plan TC-6: a sha256-mismatch entry is surfaced as unfixable under
# --dry-run exactly as in the live path (pre-chmod gate), exit 1, no mutation.
subtest 'FR2 dry-run: sha256 mismatch still surfaced unfixable (exit 1)' => sub {
    plan tests => 4;
    my $tmp = build_fixture();
    my $target = "$tmp/.cwf/scripts/command-helpers/cwf-set-status";
    append_byte($target);
    chmod 0644, $target;

    my ($rc, $out) = run_fix_security_dry($tmp);
    is($rc, 1, 'dry-run exits 1 on a genuine unfixable (sha mismatch)');
    like($out, qr{sha256}, 'names the sha256 field');
    like($out, qr{cwf-set-status}, 'names the tampered file');
    like(slurp($target), qr{X$}, 'tampered file content unchanged under dry-run');
};

# e-testing-plan TC-7: unknown arguments fail closed; --dry-run is stripped
# before the leftover check so it is never itself flagged.
subtest 'FR2 fix-security rejects unknown arguments' => sub {
    plan tests => 4;
    my $tmp = build_fixture();

    my ($rc1, $out1) = _run_cwf_manage($tmp, 'fix-security bogus');
    isnt($rc1, 0, 'bare unknown arg exits non-zero');
    like($out1, qr{unknown argument 'bogus'}, 'names the offending token "bogus"');

    my ($rc2, $out2) = _run_cwf_manage($tmp, 'fix-security --dry-run extra');
    isnt($rc2, 0, '--dry-run + unknown arg exits non-zero');
    like($out2, qr{unknown argument 'extra'},
        'flags "extra" (not --dry-run), proving --dry-run was stripped first');
};

done_testing();
