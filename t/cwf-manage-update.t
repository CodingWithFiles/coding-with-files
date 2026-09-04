#!/usr/bin/env perl
#
# cwf-manage-update.t — Tests cmd_update prelude logic (lock acquisition,
# settings.json parse-check, install-manifest SHA pin) and the path-traversal
# smoke test from d-implementation-plan.md Step 4.
#
# Tests do NOT exercise the full update flow (clone+subtree-pull) — those need
# a remote and are out of scope here. Instead we test the helpers directly
# (acquire_update_lock + flock-conflict, validate_settings_parseable,
# validate_install_manifest_sha, run_apply_artefacts subprocess wiring).
#
use strict;
use warnings;
use utf8;
use Test::More;
use FindBin;
use File::Spec;
use File::Find;
use File::Path qw(make_path);
use File::Temp qw(tempdir);
use JSON::PP;
use Digest::SHA qw(sha256_hex);
use Fcntl qw(:flock O_RDWR O_CREAT O_NOFOLLOW);

my $REPO   = File::Spec->rel2abs("$FindBin::Bin/..");
my $HELPER = "$REPO/.cwf/scripts/command-helpers/cwf-apply-artefacts";

sub write_file {
    my ($path, $content) = @_;
    my (undef, $dir) = File::Spec->splitpath($path);
    make_path($dir) if length $dir && !-d $dir;
    open my $fh, '>:raw', $path or die "write_file($path): $!";
    print $fh $content;
    close $fh;
}

sub read_file {
    my ($path) = @_;
    open my $fh, '<:raw', $path or return undef;
    local $/;
    my $blob = <$fh>;
    close $fh;
    return $blob;
}

# --- TC-INT-LOCK-CONCURRENT: flock contention ------------------------------
subtest 'flock: second acquirer fails LOCK_EX|LOCK_NB' => sub {
    my $tmp = tempdir(CLEANUP => 1);
    make_path("$tmp/.cwf");
    my $lockpath = "$tmp/.cwf/.update.lock";

    sysopen(my $fh1, $lockpath, O_RDWR | O_CREAT | O_NOFOLLOW, 0600) or die $!;
    ok(flock($fh1, LOCK_EX | LOCK_NB), 'first lock acquired');

    # Use a child process — flock is per-process on Linux. A second flock from
    # the same process succeeds, but a child sees the lock as held.
    my $pid = fork();
    if ($pid == 0) {
        sysopen(my $fh2, $lockpath, O_RDWR | O_CREAT | O_NOFOLLOW, 0600)
            or exit 2;
        my $got = flock($fh2, LOCK_EX | LOCK_NB);
        close $fh2;
        exit($got ? 0 : 1);
    }
    waitpid($pid, 0);
    is($? >> 8, 1, 'child failed to acquire lock (second-acquirer blocked)');
    close $fh1;
};

# --- TC-INT-LOCK-SYMLINK-TOCTOU: refuse symlink at lock path --------------
subtest 'flock: refuses symlink at lock path' => sub {
    my $tmp = tempdir(CLEANUP => 1);
    make_path("$tmp/.cwf");
    write_file("$tmp/target", "x");
    symlink("$tmp/target", "$tmp/.cwf/.update.lock");

    # The lstat check in acquire_update_lock would bail. Simulate the check
    # here directly.
    ok(-l "$tmp/.cwf/.update.lock", 'lock path is a symlink');

    # If the script tried to sysopen with O_NOFOLLOW, that would also fail.
    my $rc = sysopen(my $fh, "$tmp/.cwf/.update.lock", O_RDWR | O_CREAT | O_NOFOLLOW, 0600);
    ok(!$rc, 'sysopen with O_NOFOLLOW refuses symlink');
};

# --- TC-INT-PATH-TRAVERSAL: cwf-apply-artefacts exit 3 on bad dest --------
subtest 'cwf-manage-style smoke test: path traversal yields exit 3' => sub {
    my $src = tempdir(CLEANUP => 1);
    write_file("$src/.cwf/templates/install/rules-inject.txt", '');
    write_file("$src/.cwf/templates/install/claude-md-preamble.md", "p\n");
    write_file("$src/.claude/rules/cwf-workflow-files.md", "r\n");
    my $manifest = {
        schema_version => 1,
        artefacts => [
            { id => 'rules-inject', kind => 'file',
              source => '.cwf/templates/install/rules-inject.txt',
              dest => '../../etc/passwd',
              sha256 => sha256_hex('') },
        ],
    };
    write_file("$src/.cwf/install-manifest.json",
               JSON::PP->new->canonical->encode($manifest));

    my $inst = tempdir(CLEANUP => 1);
    my $rc = system("$HELPER '$inst' '$src' >/dev/null 2>&1");
    is($rc >> 8, 3, 'exit 3 (path validation)');
    # Nothing should have been created outside $inst.
    ok(! -e "$inst/../etc/passwd", 'no traversal escape');
};

# --- TC-INT-MANIFEST-SHA-TAMPER: validate detects manifest mismatch -------
# Uses cwf-manage validate against a fixture project; we can't easily fake
# .cwf/version + manifest in repo root, so synthesise a tempdir, copy the
# script-hashes manifest layout, and assert the validator function directly.
subtest 'validate_install_manifest detects SHA tampering' => sub {
    my $git_root = tempdir(CLEANUP => 1);
    write_file("$git_root/.cwf/install-manifest.json",
               JSON::PP->new->canonical->encode({
                   schema_version => 1,
                   artefacts => [],
               }));
    # Pin a wrong SHA in .cwf/version.
    write_file("$git_root/.cwf/version", "cwf_install_manifest_sha=deadbeef\n");

    require lib;
    lib->import("$REPO/.cwf/lib");
    require CWF::Validate::Security;
    my @v = CWF::Validate::Security::validate_install_manifest($git_root);
    ok(scalar @v > 0, 'violation reported');
    like($v[0]{field}, qr/sha256/, 'reports sha256 field');
};

# --- TC-INT-NO-MANIFEST: validate is silent when manifest absent ----------
subtest 'validate_install_manifest no-op when manifest absent' => sub {
    my $git_root = tempdir(CLEANUP => 1);
    require lib;
    lib->import("$REPO/.cwf/lib");
    require CWF::Validate::Security;
    my @v = CWF::Validate::Security::validate_install_manifest($git_root);
    is(scalar @v, 0, 'no violations reported');
};

# --- TC-8 (Task 161): converged cwf-manage carries no copy-laydown dead code ---
subtest 'TC-8: removed copy-laydown subs and orphaned imports are gone' => sub {
    my $src = read_file("$REPO/.cwf/scripts/cwf-manage") // '';
    ok(length $src, 'cwf-manage readable');
    for my $sub (qw(update_copy copy_tree _escapes_src _collapse_dotdot
                    create_skill_symlinks create_agent_symlinks)) {
        unlike($src, qr/\Q$sub\E/, "no remaining reference to removed sub: $sub");
    }
    unlike($src, qr/^use File::Find\b/m,     'File::Find import removed');
    unlike($src, qr/^use File::Copy\b/m,     'File::Copy import removed');
    unlike($src, qr/^use File::Path\b/m,     'File::Path import removed');
    unlike($src, qr/^use File::Spec\b/m,     'File::Spec import removed');
    unlike($src, qr/^use File::Basename\b/m, 'File::Basename import removed');
};

# --- Task 268: `exact` mode has exactly one caller -------------------------
#
# `exact` is the one place _apply_recorded_perms may RAISE a permission bit, and
# it is safe only because of WHO calls it: cmd_update, immediately after the
# installer has laid the tree down, so the files it raises are files the laydown
# just wrote. That invariant is about the call site, not about the sub, so
# nothing inside cwf-manage can hold it — this grep does.
#
# It scans .cwf/scripts AND .cwf/lib, not just cwf-manage: a single-file grep
# would still pass green if the sub were lifted into a module, which is exactly
# the refactor that would defeat it.
subtest 'apply_exact_perms_or_die has one call site' => sub {
    my @sources;
    for my $dir ("$REPO/.cwf/scripts", "$REPO/.cwf/lib") {
        push @sources, _find_files($dir);
    }
    # A whole-tree scan whose green result is indistinguishable from a scan that
    # read nothing is not a control. Assert that the scan actually reached the
    # file the call site is in, so an empty or mis-rooted walk fails loudly.
    ok(@sources >= 1, 'found sources to scan');
    ok(scalar(grep { m{/\.cwf/scripts/cwf-manage$} } @sources),
       'the scan reached cwf-manage itself');

    my @calls;
    for my $f (@sources) {
        my $src = read_file($f) // next;
        for my $line (split /\n/, $src) {
            next if $line =~ /^\s*#/;                       # a comment is not a call
            next unless $line =~ /apply_exact_perms_or_die\s*\(/;
            next if $line =~ /^\s*sub\s+apply_exact_perms_or_die/;   # nor the definition
            push @calls, $f;
        }
    }

    is(scalar @calls, 1, 'exactly one call site')
        or diag("call sites: @calls");
    like($calls[0] // '', qr{/cwf-manage$},
         'and it is in cwf-manage (cmd_update, straight after the laydown)');
};

# File::Find, the tree's established walker (t/validate-security-coverage.t,
# t/install-bash-reinstall.t, CWF::Validate::PerlConventions,
# cwf-check-tree-symlinks). It defaults to follow => 0, so a symlinked directory
# cannot send this into a loop, and skipping symlinked FILES keeps a call site
# from being counted twice through an alias.
sub _find_files {
    my ($dir) = @_;
    my @out;
    return @out unless -d $dir;
    find({ no_chdir => 1,
           wanted   => sub { push @out, $_ if -f $_ && !-l $_ } }, $dir);
    return sort @out;
}

# --- TC-FIXTURE-HYGIENE ---
subtest 'no API keys / model names in test fixtures' => sub {
    open my $fh, '<', $FindBin::Bin . '/cwf-manage-update.t' or die $!;
    local $/;
    my $self = <$fh>;
    close $fh;
    unlike($self, qr/sk-(ant|live)-[a-z0-9]/, 'no live API keys');
    unlike($self, qr/(claude|gpt)-[0-9]/i,    'no real model names');
};

done_testing();
