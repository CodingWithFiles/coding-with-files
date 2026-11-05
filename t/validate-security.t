#!/usr/bin/env perl
#
# validate-security.t - Unit tests for CWF::Validate::Security
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use Digest::SHA qw(sha256_hex);
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";

use File::Path qw(remove_tree);
use CWFTest::Fixtures qw(create_git_repo permissions_enforced mode_guard isolate_git
                         write_file write_file_bytes run_cmd repo_root);
use CWFTest::GitHooks qw(write_hashes);
use JSON::PP ();

CWFTest::Fixtures::tap_utf8();

my $REPO_ROOT = repo_root();

BEGIN { use_ok('CWF::Validate::Security', qw(validate)) }

sub file_sha256 {
    my ($path) = @_;
    # Bytes: the manifest's sha256 is over the file's octets.
    return sha256_hex(CWFTest::Fixtures::must_read_bytes($path));
}

#==============================================================================
# validate()
#==============================================================================

subtest 'validate() - missing script-hashes.json returns violation' => sub {
    plan tests => 2;

    my $tmp = tempdir(CLEANUP => 1);
    my @v = validate($tmp);

    is(scalar @v, 1, 'one violation for missing hashes file');
    is($v[0]{field}, 'file', 'violation field = file');
};

subtest 'validate() - valid hash and permissions → no violations' => sub {
    plan tests => 1;

    my $tmp = tempdir(CLEANUP => 1);
    make_path("$tmp/.cwf/security");
    make_path("$tmp/.cwf/scripts");

    my $script = "$tmp/.cwf/scripts/test-script";
    write_file($script, "#!/bin/sh\necho hello\n");
    chmod 0755, $script;

    my $sha = file_sha256($script);
    my $json = sprintf(
        '{"scripts":{"test-script":{"path":".cwf/scripts/test-script","sha256":"%s","permissions":"0755"}}}',
        $sha
    );
    write_file("$tmp/.cwf/security/script-hashes.json", $json);

    my @v = validate($tmp);
    is(scalar @v, 0, 'correct hash + permissions → no violations');
};

subtest 'validate() - wrong SHA256 returns violation' => sub {
    plan tests => 2;

    my $tmp = tempdir(CLEANUP => 1);
    make_path("$tmp/.cwf/security");
    make_path("$tmp/.cwf/scripts");

    my $script = "$tmp/.cwf/scripts/test-script2";
    write_file($script, "#!/bin/sh\necho hello\n");
    chmod 0755, $script;

    my $wrong_sha = 'a' x 64;
    my $json = sprintf(
        '{"scripts":{"test-script2":{"path":".cwf/scripts/test-script2","sha256":"%s","permissions":"0755"}}}',
        $wrong_sha
    );
    write_file("$tmp/.cwf/security/script-hashes.json", $json);

    my @v = validate($tmp);
    ok(@v > 0, 'wrong hash → violation');
    is($v[0]{field}, 'sha256', 'violation field = sha256');
};

subtest 'validate() - missing file returns existence violation' => sub {
    plan tests => 1;

    my $tmp = tempdir(CLEANUP => 1);
    make_path("$tmp/.cwf/security");

    my $json = '{"scripts":{"missing":{"path":".cwf/scripts/nonexistent","sha256":"aabbcc","permissions":"0755"}}}';
    write_file("$tmp/.cwf/security/script-hashes.json", $json);

    my @v = validate($tmp);
    ok((grep { $_->{field} eq 'existence' } @v), 'missing file → existence violation');
};

#==============================================================================
# Ceiling permission check (recorded perms are an upper bound)
#==============================================================================

# Build a single-entry tree with a sha-correct script at $on_disk_perms and
# recorded $recorded_perms; return validate()'s violations.
sub ceiling_violations {
    my ($recorded_perms, $on_disk_perms) = @_;
    my $tmp = tempdir(CLEANUP => 1);
    make_path("$tmp/.cwf/security");
    make_path("$tmp/.cwf/scripts");

    my $script = "$tmp/.cwf/scripts/test-script";
    write_file($script, "#!/bin/sh\necho hello\n");
    chmod $on_disk_perms, $script;

    my $sha = file_sha256($script);
    my $json = sprintf(
        '{"scripts":{"test-script":{"path":".cwf/scripts/test-script","sha256":"%s","permissions":"%s"}}}',
        $sha, $recorded_perms
    );
    write_file("$tmp/.cwf/security/script-hashes.json", $json);
    return validate($tmp);
}

subtest 'TC-A1: over-permissive flags (recorded 0444, on disk 0666)' => sub {
    plan tests => 4;

    my @v = ceiling_violations('0444', 0666);
    my @perm = grep { $_->{field} eq 'permissions' } @v;
    is(scalar @perm, 1, 'one permissions violation');
    is($perm[0]{actual},   '0666', 'actual mode reported as 0666');
    is($perm[0]{expected}, '0444', 'recorded mode reported as 0444');
    ok(!(grep { $_->{field} ne 'permissions' } @v), 'no other violations (sha intact)');
};

subtest 'TC-A2: under-permissive allowed (recorded 0500, on disk 0400)' => sub {
    plan tests => 1;

    my @v = ceiling_violations('0500', 0400);
    is(scalar @v, 0, 'less permissive than recorded → no violation (the inversion)');
};

subtest 'TC-A3: setuid acquisition flags (recorded 0500, on disk 04500)' => sub {
    plan tests => 3;

    for my $high (04500, 02500, 01500) {
        my @perm = grep { $_->{field} eq 'permissions' } ceiling_violations('0500', $high);
        ok(scalar @perm >= 1,
            sprintf('high bit 0%o not in recorded → ceiling violation', $high & 07000));
    }
};

subtest 'TC-A4: exact recorded → no violation' => sub {
    plan tests => 1;

    my @v = ceiling_violations('0500', 0500);
    is(scalar @v, 0, 'mode equal to recorded → no violation');
};

subtest 'TC-A5: unrecorded entry (no permissions key) unaffected at 0777' => sub {
    plan tests => 1;

    my $tmp = tempdir(CLEANUP => 1);
    make_path("$tmp/.cwf/security");
    make_path("$tmp/.cwf/lib");

    my $lib = "$tmp/.cwf/lib/Thing.pm";
    write_file($lib, "package Thing; 1;\n");
    chmod 0777, $lib;

    my $sha = file_sha256($lib);
    my $json = sprintf(
        '{"lib":{"Thing":{"path":".cwf/lib/Thing.pm","sha256":"%s"}}}',
        $sha
    );
    write_file("$tmp/.cwf/security/script-hashes.json", $json);

    my @perm = grep { $_->{field} eq 'permissions' } validate($tmp);
    is(scalar @perm, 0, 'entry without permissions key → no permissions check');
};

subtest 'TC-A6: ceiling hint points at excess/fix-security, not chmod <recorded>' => sub {
    plan tests => 2;

    my ($perm) = grep { $_->{field} eq 'permissions' } ceiling_violations('0444', 0666);
    like($perm->{fix}, qr/fix-security/, 'hint references fix-security');
    unlike($perm->{fix}, qr/chmod 0444/, 'hint does not instruct chmod to recorded');
};

#==============================================================================
# Restrictive drift (reported, never a violation)
#==============================================================================

subtest 'TC-A7: below the ceiling is reported, and stays out of the violations' => sub {
    plan tests => 4;

    my @v = ceiling_violations('0500', 0400);
    is(scalar @v, 0, 'still no violation — the ceiling model is unchanged');

    my @drift = CWF::Validate::Security::under_permissive_files();
    is(scalar @drift, 1, 'the entry is collected as restrictive drift');
    is($drift[0]{actual},   0400, 'reports the mode it found');
    is($drift[0]{recorded}, 0500, 'and the mode it expected');
};

subtest 'TC-A8: a converged tree reports no drift' => sub {
    plan tests => 2;

    my @v = ceiling_violations('0500', 0500);
    is(scalar @v, 0, 'no violation');
    is(scalar CWF::Validate::Security::under_permissive_files(), 0,
       'and nothing reported — exact recorded mode is not drift');
};

subtest 'TC-A9: the accumulator is reset per validate() call' => sub {
    plan tests => 1;

    ceiling_violations('0500', 0400);          # populates it
    ceiling_violations('0500', 0500);          # must clear it
    is(scalar CWF::Validate::Security::under_permissive_files(), 0,
       'a second call does not inherit the first call\'s drift');
};

#==============================================================================
# Git hook dispatcher: verified_paths, the .githooks/ dest exception, and the
# validate check of the .githooks/ copies (Task 283.1, TC-V1..V9)
#==============================================================================

{
    local %ENV = %ENV;
    isolate_git(tempdir(CLEANUP => 1));

    subtest 'TC-V1: verified_paths maps each verified path to its sha256' => sub {
        my $data = { s => {
            a => { path => 'x/a', sha256 => 'f' x 64 },
            b => { path => 'x/b', sha256 => '' },
        } };
        my $v = CWF::Validate::Security::verified_paths($data);
        is($v->{'x/a'}, 'f' x 64, 'recorded entry maps to its sha256');
        ok(!exists $v->{'x/b'}, 'empty digest is absent');
        ok($v->{'x/a'} ? 1 : 0, 'truthiness lookup still answers 1');
    };

    # Run both mirrors over a one-entry manifest; returns (security.pm refused?,
    # cwf-apply-artefacts refused?).
    my $allowlist = sub {
        my ($entry) = @_;
        my $src = tempdir(CLEANUP => 1);
        write_file("$src/.cwf/install-manifest.json", JSON::PP->new->encode(
            { schema_version => 1, artefacts => [ $entry ] }));
        my @v = grep { $_->{field} =~ /\Aartefact:/ }
                CWF::Validate::Security::validate_install_manifest($src);
        my $git = tempdir(CLEANUP => 1);
        my ($exit) = run_cmd({}, "$REPO_ROOT/.cwf/scripts/command-helpers/cwf-apply-artefacts",
                             $git, $src, '--dry-run');
        return (scalar @v, $exit == 3 ? 1 : 0);
    };

    subtest 'TC-V2: the git-hooks entry may write .githooks/' => sub {
        my ($sec, $apply) = $allowlist->({ id => 'git-hooks', kind => 'hooks-dispatch',
            source => '.cwf/templates/install/githooks/', dest => '.githooks/' });
        is($sec, 0, 'Security.pm accepts it');
        is($apply, 0, 'cwf-apply-artefacts accepts it');
    };

    subtest 'TC-V3: any other entry may not' => sub {
        for my $e ({ id => 'cwf-rules-bundle', kind => 'hooks-dispatch', dest => '.githooks/' },
                   { id => 'claude-md-preamble', kind => 'tree', dest => '.githooks/' },
                   { id => 'git-hooks', kind => 'tree', dest => '.githooks/' }) {
            my ($sec, $apply) = $allowlist->($e);
            is($sec, 1, "Security.pm refuses $e->{id}/$e->{kind}");
            is($apply, 1, "cwf-apply-artefacts refuses $e->{id}/$e->{kind}");
        }
    };

    my $STUB = "#!/bin/sh\n# cwf-git-hook-stub\nexec .cwf/scripts/command-helpers/cwf-git-hook-dispatch \"\${0##*/}\" \"\$@\"\n";
    my $PART = "#!/bin/sh\necho cwf\n";

    # A repo using .githooks, with the stub template, one CwF part template, and
    # their copies in place.
    my $hooks_repo = sub {
        my $repo = create_git_repo(tempdir(CLEANUP => 1)) or BAIL_OUT('no git repo');
        write_file("$repo/.cwf/templates/install/githooks/hook-stub", $STUB, 0400);
        write_file("$repo/.cwf/templates/install/githooks/post-checkout.d/10-cwf-x", $PART, 0400);
        write_hashes($repo);
        write_file("$repo/.githooks/post-checkout", $STUB, 0500);
        write_file("$repo/.githooks/post-checkout.d/10-cwf-x", $PART, 0500);
        run_cmd({ chdir => $repo }, 'git', 'config', 'core.hooksPath', '.githooks');
        return $repo;
    };
    my $gh = sub { grep { index($_->{file}, '/.githooks') >= 0 } validate($_[0]) };

    subtest 'TC-V4: matching copies → no violation' => sub {
        my $repo = $hooks_repo->();
        my @v = validate($repo);
        is(scalar @v, 0, 'clean') or diag explain \@v;
    };

    subtest 'TC-V5: edited stub or CwF part → violation' => sub {
        my $repo = $hooks_repo->();
        write_file("$repo/.githooks/post-checkout", "$STUB# edited\n", 0500);
        my @v = $gh->($repo);
        is(scalar @v, 1, 'one violation');
        is($v[0]{field}, 'sha256', 'edited stub is a sha256 violation');

        $repo = $hooks_repo->();
        write_file("$repo/.githooks/post-checkout.d/10-cwf-x", "$PART# edited\n", 0500);
        @v = $gh->($repo);
        is(scalar @v, 1, 'edited CwF part is a violation');
        like($v[0]{file}, qr{post-checkout\.d/10-cwf-x\z}, 'names the part');
    };

    subtest 'TC-V6: a project\'s own files are not checked' => sub {
        my $repo = $hooks_repo->();
        write_file("$repo/.githooks/pre-commit", "#!/bin/sh\nexit 0\n", 0700);
        write_file("$repo/.githooks/README", "notes\n", 0600);
        write_file("$repo/.githooks/.post-checkout.Ab12Cd", $STUB . 'partial', 0600);
        write_file("$repo/.githooks/post-checkout.d/50-project", "#!/bin/sh\n", 0700);
        write_file("$repo/.githooks/not-a-hook.d/10-cwf-x", "#!/bin/sh\n", 0700);
        my @v = $gh->($repo);
        is(scalar @v, 0, 'no violation') or diag explain \@v;
    };

    subtest 'TC-V7: symlinked stub or symlinked .d → violation' => sub {
        my $repo = $hooks_repo->();
        write_file("$repo/elsewhere", $STUB, 0500);
        unlink "$repo/.githooks/post-checkout";
        symlink("$repo/elsewhere", "$repo/.githooks/post-checkout") or die $!;
        my @v = $gh->($repo);
        is(scalar @v, 1, 'marked symlink stub is a violation');

        $repo = $hooks_repo->();
        rename("$repo/.githooks/post-checkout.d", "$repo/real.d") or die $!;
        symlink("$repo/real.d", "$repo/.githooks/post-checkout.d") or die $!;
        @v = $gh->($repo);
        is(scalar @v, 1, 'CwF part through a symlinked .d is a violation');
    };

    # Task 283.2 (FR13) changed this on purpose: with the path .githooks, no
    # .githooks/ means git runs nothing of CwF's, and validate says so.
    subtest 'TC-V8/O6: no .githooks/ → a missing violation per copy' => sub {
        my $repo = $hooks_repo->();
        remove_tree("$repo/.githooks");
        my @v = validate($repo);
        is(scalar @v, 2, 'one per expected copy') or diag explain \@v;
        is_deeply([ map { $_->{field} } @v ], [qw(existence existence)], 'existence violations');
        like($v[0]{fix}, qr/cwf-manage update/, 'naming cwf-manage update');
        like($v[1]{file}, qr{\.githooks/post-checkout\.d/10-cwf-x\z}, 'naming the copy');
    };

    subtest 'O6: the stub present, the part absent → one missing violation' => sub {
        my $repo = $hooks_repo->();
        unlink "$repo/.githooks/post-checkout.d/10-cwf-x";
        my @v = $gh->($repo);
        is(scalar @v, 1, 'one violation') or diag explain \@v;
        is($v[0]{field}, 'existence', 'missing');
    };

    subtest 'O6: a modified part → sha256, reviewed before restoring' => sub {
        my $repo = $hooks_repo->();
        write_file("$repo/.githooks/post-checkout.d/10-cwf-x", "$PART# edited\n", 0500);
        my @v = $gh->($repo);
        is($v[0]{field}, 'sha256', 'sha256');
        like($v[0]{fix}, qr/review the difference first; restore with cwf-manage update only once you know why it differs/,
             'review-first advice');
    };

    subtest 'O6: a project\'s unmarked file at the stub path → one conflict, not sha256' => sub {
        my $repo = $hooks_repo->();
        write_file("$repo/.githooks/post-checkout", "#!/bin/sh\necho mine\n", 0700);
        my @v = $gh->($repo);
        is(scalar @v, 1, 'one violation') or diag explain \@v;
        is($v[0]{field}, 'githooks', 'a githooks violation');
        like($v[0]{actual} . $v[0]{fix}, qr/conflict.*INSTALL\.md/s, 'a conflict, pointing to INSTALL.md');

        write_file("$repo/.githooks/post-checkout", "#!/bin/sh\n"
            . CWF::GitHooks::dispatch_line('post-checkout') . "\n", 0700);
        is(scalar($gh->($repo)), 0, 'the same file calling the dispatcher: clean');
    };

    subtest 'O7 guard: what the expected set cannot name is still checked' => sub {
        my $repo = $hooks_repo->();
        write_file("$repo/.githooks/pre-commit", $STUB . "# old\n", 0500);
        write_file("$repo/.githooks/post-checkout.d/11-cwf-unrecorded", $PART, 0500);
        my @v = $gh->($repo);
        is(scalar @v, 2, 'a marked stub for a hook with no part, and an unrecorded CwF part')
            or diag explain \@v;
        is_deeply([ sort map { $_->{field} } @v ], [qw(sha256 sha256)], 'as sha256 violations, as before');
    };

    subtest 'TC-V9: the check runs only when core.hooksPath is .githooks' => sub {
        my $repo = $hooks_repo->();
        write_file("$repo/.githooks/post-checkout", "$STUB# edited\n", 0500);
        run_cmd({ chdir => $repo }, 'git', 'config', '--unset', 'core.hooksPath');
        my @v = $gh->($repo);
        is(scalar @v, 0, 'unset: not checked');
        run_cmd({ chdir => $repo }, 'git', 'config', 'core.hooksPath', '.git/hooks');
        is(scalar(@v = $gh->($repo)), 0, 'elsewhere: not checked');
        run_cmd({ chdir => $repo }, 'git', 'config', 'core.hooksPath', "$repo/.githooks/");
        is(scalar(@v = $gh->($repo)), 1, 'absolute path to .githooks: checked');
    };

    subtest 'TC-V10: an unreadable .d is a violation, not a clean result' => sub {
        my $repo = $hooks_repo->();
        my $d = "$repo/.githooks/post-checkout.d";
        plan skip_all => 'chmod 0000 does not deny this process' unless permissions_enforced($d);
        my $guard = mode_guard($d);
        chmod 0000, $d;
        my @v = $gh->($repo);
        is(scalar @v, 1, 'one violation');
        like($v[0]{actual}, qr/unreadable/, 'names it unreadable');
    };
}

# Task 303.1.2: a .cwf/version or manifest the strict read refuses is a
# violation. Skipping would turn the SHA pin off and still report OK.
subtest 'install manifest: an unreadable version file or manifest is a violation' => sub {
    my $mk = sub {
        my $src = tempdir(CLEANUP => 1);
        write_file("$src/.cwf/install-manifest.json",
                   JSON::PP->new->encode({ schema_version => 1, artefacts => [] }));
        return $src;
    };
    my $src = $mk->();
    write_file_bytes("$src/.cwf/version", "cwf_install_manifest_sha=" . ('0' x 64) . "\n\xff\n");   # not UTF-8
    my @v = CWF::Validate::Security::validate_install_manifest($src);
    ok((grep { $_->{actual} =~ /unreadable: invalid-utf8/ } @v), 'a non-UTF-8 .cwf/version');

    $src = $mk->();
    write_file("$src/real", "cwf_install_manifest_sha=" . ('0' x 64) . "\n");
    symlink("$src/real", "$src/.cwf/version") or die $!;
    @v = CWF::Validate::Security::validate_install_manifest($src);
    ok((grep { $_->{actual} =~ /unreadable: symlink/ } @v), 'a symlinked .cwf/version');

    $src = tempdir(CLEANUP => 1);
    write_file("$src/m.json", JSON::PP->new->encode({ schema_version => 1, artefacts => [] }));
    make_path("$src/.cwf");
    symlink("$src/m.json", "$src/.cwf/install-manifest.json") or die $!;
    @v = CWF::Validate::Security::validate_install_manifest($src);
    ok((grep { $_->{actual} =~ /unreadable: symlink/ } @v), 'a symlinked manifest');

    for my $case (['[]', 'an array'], ['null', 'null'], ['{not json', 'not JSON']) {
        $src = tempdir(CLEANUP => 1);
        write_file("$src/.cwf/install-manifest.json", $case->[0]);
        @v = CWF::Validate::Security::validate_install_manifest($src);
        my $want = $case->[1] eq 'not JSON' ? '(parse error)' : '(not a JSON object)';
        is(join(',', map { $_->{actual} } @v), $want, "a manifest holding $case->[1]: $want");
    }
};

# The owner-only manifest invariant that D1 and the drift report both rest on
# lives in t/validate-security-coverage.t — the file whose stated job is
# guarding script-hashes.json as repo data, and which already owns the one
# manifest reader. This file drives the module against synthetic fixtures.

done_testing();
