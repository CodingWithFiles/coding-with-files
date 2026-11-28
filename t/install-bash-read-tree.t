#!/usr/bin/env perl
#
# install-bash-read-tree.t — Task 185. The read-tree laydown method.
#
#   TC-1 (AC1): merge-free laydown; each dest prefix tree == mapped source tree;
#               exec mode preserved; laydown is staged, not committed by CWF.
#   TC-2 (AC3): CWF_METHOD=subtree refused with guidance; nothing laid down.
#   TC-3 (AC2): CWF_METHOD=copy installs and records cwf_method=copy.
#   TC-4 (AC9): forced reinstall is deterministic — a stale file under a prefix
#               is gone and the tree matches a clean install; no merge commit.
#   TC-5 (AC8): read-tree path refuses an escaping source symlink, fail-closed,
#               nothing materialised.
#   TC-11:      a second forced read-tree install is idempotent (same tree).
#
use strict;
use warnings;
use utf8;
use Test::More;
use FindBin;
use File::Spec;
use File::Temp qw(tempdir tempfile);
use Cwd qw(getcwd);

my $REPO_ROOT = File::Spec->rel2abs(File::Spec->catdir($FindBin::Bin, '..'));
my $INSTALL   = "$REPO_ROOT/scripts/install.bash";
use lib "$FindBin::Bin/../.cwf/lib";
use CWF::IO ();
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(read_file);
use File::Find ();
use CWF::Upstream ();
use CWF::ArtefactHelpers ();
CWFTest::Fixtures::tap_utf8();

local $ENV{GIT_AUTHOR_NAME}     = 'CWF Test';
local $ENV{GIT_AUTHOR_EMAIL}    = 'test@example.invalid';
local $ENV{GIT_COMMITTER_NAME}  = 'CWF Test';
local $ENV{GIT_COMMITTER_EMAIL} = 'test@example.invalid';

my (undef, $bash_ok) = CWFTest::Fixtures::run_cmd({}, 'bash', '-c', 'echo "$BASH_VERSINFO"');
chomp $bash_ok;
plan skip_all => 'bash 4+ required for install.bash' unless defined $bash_ok && $bash_ok >= 4;

# Task 256: install.bash arms the agent-scope permitted set under $HOME, and that
# write is CREATE-ONCE — an unpinned $HOME would consume the maintainer's one
# write and leave the real host unre-seedable.
local $ENV{HOME} = tempdir(CLEANUP => 1);

# --- harness (mirrors t/install-bash-reinstall.t) -----------------------------

sub run {
    my (%a) = @_;
    my ($rc, $out) = CWFTest::Fixtures::run_cmd(
        { ($a{dir} ? (chdir => $a{dir}) : ()), stderr => 'merge' }, @{$a{cmd}});
    return ($rc, $out);
}

sub cp_rp { system('cp', '-rp', $_[0], $_[1]) == 0 or die "cp -rp $_[0] $_[1]: $?"; }

sub write_file {
    my ($path, $content) = @_;
    chmod((stat($path))[2] & 07777 | 0200, $path) if -e $path;
    CWFTest::Fixtures::write_file($path, $content);
}


sub git_ok {
    my ($dir, @args) = @_;
    my ($rc, $out) = run(cmd => ['git', '-C', $dir, @args]);
    die "git @args failed (rc=$rc): $out" if $rc != 0;
    $out =~ s/\s+\z//;
    return $out;
}

sub build_upstream {
    my ($dir) = @_;
    system('mkdir', '-p', $dir) == 0 or die "mkdir $dir";
    git_ok($dir, 'init', '-q');
    cp_rp("$REPO_ROOT/scripts",        "$dir/scripts");
    cp_rp("$REPO_ROOT/.cwf",           "$dir/.cwf");
    CWFTest::Fixtures::strip_runtime_files($dir);
    system('mkdir', '-p', "$dir/.claude");
    cp_rp("$REPO_ROOT/.claude/skills", "$dir/.claude/skills");
    cp_rp("$REPO_ROOT/.claude/rules",  "$dir/.claude/rules");
    cp_rp("$REPO_ROOT/.claude/agents", "$dir/.claude/agents");
    git_ok($dir, 'add', '-A');
    git_ok($dir, 'commit', '-q', '-m', 'release v0.0.1');
    git_ok($dir, 'tag', 'v0.0.1');
    return $dir;
}

sub fresh_consumer {
    my ($consumer) = @_;
    system('mkdir', '-p', $consumer) == 0 or die "mkdir $consumer";
    git_ok($consumer, 'init', '-q');
    write_file("$consumer/README.md", "consumer\n");
    git_ok($consumer, 'add', 'README.md');
    git_ok($consumer, 'commit', '-q', '-m', 'initial');
    return $consumer;
}

sub do_install {
    my ($consumer, $upstream, %opt) = @_;
    local $ENV{CWF_METHOD} = $opt{method} // 'read-tree';
    local $ENV{CWF_SOURCE} = "file://$upstream";
    local $ENV{CWF_REF}    = $opt{ref} // 'v0.0.1';
    local $ENV{CWF_FORCE}  = $opt{force} ? '1' : '0';
    return run(cmd => ['bash', $INSTALL], dir => $consumer);
}

# Commit everything install.bash staged/wrote, mimicking the consumer's commit.
sub commit_install { git_ok($_[0], 'add', '-A'); git_ok($_[0], 'commit', '-q', '-m', 'Add CWF'); }

# Tree SHA of a subtree currently in the INDEX (no commit needed). Used for
# determinism/idempotence checks that must not be confounded by post_install's
# .cwf/version timestamp (write the index to a tree, then resolve the subtree).
sub staged_subtree {
    my ($repo, $sub) = @_;
    git_ok($repo, 'add', '-A');
    my $tree = git_ok($repo, 'write-tree');
    return git_ok($repo, 'rev-parse', "$tree:$sub");
}

# The source→dest prefix map install_read_tree reproduces.
my %MAP = map { @$_ } CWF::Upstream::source_pairs();

#==============================================================================

subtest 'TC-1 (AC1): read-tree laydown is merge-free + tree-exact' => sub {
    my $base     = tempdir(CLEANUP => 1);
    my $upstream = build_upstream("$base/upstream");
    my $consumer = fresh_consumer("$base/consumer");
    my $head_before = git_ok($consumer, 'rev-parse', 'HEAD');

    my ($rc, $out) = do_install($consumer, $upstream, method => 'read-tree');
    is($rc, 0, 'read-tree install succeeds') or diag $out;

    # Laydown is staged, NOT committed by CWF: HEAD is unchanged.
    is(git_ok($consumer, 'rev-parse', 'HEAD'), $head_before,
       'CWF created no commit — laydown left staged for the user');
    isnt(git_ok($consumer, 'diff', '--cached', '--name-only'), '',
       'laydown is present in the index');

    commit_install($consumer);

    # Each dest prefix tree SHA equals its MAPPED source subtree tree SHA. The
    # .cwf prefix is exempt from strict tree equality because post_install
    # writes .cwf/version (provenance) after the laydown — its laydown fidelity
    # is checked via a sentinel blob instead.
    for my $src (sort keys %MAP) {
        next if $src eq '.cwf';
        my $dest = $MAP{$src};
        my $st = git_ok($upstream, 'rev-parse', "v0.0.1:$src");
        my $dt = git_ok($consumer, 'rev-parse', "HEAD:$dest");
        is($dt, $st, "$dest tree == mapped source $src (tree-identity preserved)");
    }
    is(git_ok($consumer, 'rev-parse', 'HEAD:.cwf/scripts/cwf-manage'),
       git_ok($upstream, 'rev-parse', 'v0.0.1:.cwf/scripts/cwf-manage'),
       '.cwf laid down faithfully (sentinel blob identical to source)');

    # Executable mode preserved (git 100755) on a laid-down script.
    like(git_ok($consumer, 'ls-files', '-s', '.cwf/scripts/cwf-manage'),
         qr/^100755 /, 'executable bit preserved on .cwf/scripts/cwf-manage');

    # Merge-free.
    is(git_ok($consumer, 'rev-list', '--merges', "$head_before..HEAD"), '',
       'no merge commit introduced');
    my $parents = git_ok($consumer, 'rev-list', '--parents', '-n1', 'HEAD');
    my @p = split /\s+/, $parents;
    is(scalar(@p) - 1, 1, 'laydown commit has exactly one parent');
};

subtest 'TC-2 (AC3): subtree is refused with guidance' => sub {
    my $base     = tempdir(CLEANUP => 1);
    my $upstream = build_upstream("$base/upstream");
    my $consumer = fresh_consumer("$base/consumer");

    my ($rc, $out) = do_install($consumer, $upstream, method => 'subtree');
    isnt($rc, 0, 'CWF_METHOD=subtree exits non-zero');
    like($out, qr/subtree is deprecated/, 'message explains the deprecation');
    like($out, qr/read-tree/, 'message names read-tree (primary)');
    like($out, qr/copy/,      'message names copy (fallback)');
    ok(! -e "$consumer/.cwf", 'no .cwf laid down — refused at method validation');
};

subtest 'TC-3 (AC2): copy installs and records cwf_method=copy' => sub {
    my $base     = tempdir(CLEANUP => 1);
    my $upstream = build_upstream("$base/upstream");
    my $consumer = fresh_consumer("$base/consumer");

    my ($rc, $out) = do_install($consumer, $upstream, method => 'copy');
    is($rc, 0, 'copy install succeeds') or diag $out;
    like(read_file("$consumer/.cwf/version") // '', qr/^cwf_method=copy$/m,
         '.cwf/version records cwf_method=copy');
};

subtest 'TC-4 (AC9) + TC-11: forced reinstall is deterministic and idempotent' => sub {
    my $base     = tempdir(CLEANUP => 1);
    my $upstream = build_upstream("$base/upstream");
    my $consumer = fresh_consumer("$base/consumer");

    # First clean install, committed; record the canonical .cwf-skills tree
    # (no post_install mutation, so it is deterministic across installs — unlike
    # .cwf, which carries the version timestamp).
    my ($rc1, $o1) = do_install($consumer, $upstream, method => 'read-tree');
    is($rc1, 0, 'initial read-tree install succeeds') or diag $o1;
    commit_install($consumer);
    my $clean_skills = git_ok($consumer, 'rev-parse', 'HEAD:.cwf-skills');

    # Plant a stale tracked file under a prefix, commit it.
    write_file("$consumer/.cwf/STALE.txt", "leftover from an older install\n");
    git_ok($consumer, 'add', '-A');
    git_ok($consumer, 'commit', '-q', '-m', 'stale file');
    my $base_head = git_ok($consumer, 'rev-parse', 'HEAD');

    # Forced reinstall: the unconditional clear must drop the stale file.
    my ($rc2, $o2) = do_install($consumer, $upstream, method => 'read-tree', force => 1);
    is($rc2, 0, 'forced reinstall succeeds') or diag $o2;

    ok(! -e "$consumer/.cwf/STALE.txt", 'stale file removed by the unconditional clear');
    is(staged_subtree($consumer, '.cwf-skills'), $clean_skills,
       '.cwf-skills tree byte-identical to a clean install (deterministic)');
    commit_install($consumer);
    is(git_ok($consumer, 'rev-list', '--merges', "$base_head..HEAD"), '',
       'forced reinstall introduces no merge commit');

    # TC-11: a further forced reinstall is idempotent (staged tree unchanged).
    my ($rc3, $o3) = do_install($consumer, $upstream, method => 'read-tree', force => 1);
    is($rc3, 0, 'second forced reinstall succeeds') or diag $o3;
    is(staged_subtree($consumer, '.cwf-skills'), $clean_skills,
       're-run is idempotent — .cwf-skills tree still matches the clean install');
};

subtest 'TC-5 (AC8): read-tree refuses an escaping source symlink (fail-closed)' => sub {
    my $base     = tempdir(CLEANUP => 1);
    my $upstream = build_upstream("$base/upstream");
    my $consumer = fresh_consumer("$base/consumer");

    # Plant an out-of-tree symlink under the upstream's .cwf/ and re-point the tag.
    symlink('/etc/passwd', "$upstream/.cwf/leak") or die "symlink: $!";
    git_ok($upstream, 'add', '-A');
    git_ok($upstream, 'commit', '-q', '-m', 'plant escaping symlink');
    git_ok($upstream, 'tag', '-f', 'v0.0.1');

    my ($rc, $out) = do_install($consumer, $upstream, method => 'read-tree');
    isnt($rc, 0, 'read-tree install aborts on an escaping source symlink');
    like($out, qr/out-of-tree symlink/, 'guard message surfaced');
    ok(! -e "$consumer/.cwf", 'nothing materialised — refused before laydown (fail-closed)');
};

# --- Task 292 -----------------------------------------------------------------

sub porcelain { git_ok($_[0], 'status', '--porcelain', '--', '.cwf/version') }

subtest 'Task 292 TC-1/TC-2: read-tree reinstall stages .cwf/version' => sub {
    for my $ignored (0, 1) {
        my $base     = tempdir(CLEANUP => 1);
        my $upstream = build_upstream("$base/upstream");
        my $consumer = fresh_consumer("$base/consumer");
        my ($rc1, $o1) = do_install($consumer, $upstream);
        is($rc1, 0, 'initial install succeeds') or diag $o1;
        commit_install($consumer);
        if ($ignored) {
            write_file("$consumer/.gitignore", ".cwf/version\n");
            git_ok($consumer, 'add', '.gitignore');
            git_ok($consumer, 'commit', '-q', '-m', 'ignore version');
        }
        my $tag = $ignored ? ' (gitignored)' : '';
        my ($rc2, $o2) = do_install($consumer, $upstream, force => 1);
        is($rc2, 0, "forced read-tree reinstall succeeds$tag") or diag $o2;
        # Clean when both installs land in the same second (same timestamp).
        like(porcelain($consumer), qr/\A(?:M  \.cwf\/version)?\z/,
             "one staged entry for .cwf/version, never D + ??$tag");
        is(git_ok($consumer, 'diff', '--', '.cwf/version'), '',
           "staged content equals the worktree file$tag");
    }
};

subtest 'Task 292 TC-3: copy reinstall leaves .cwf/version tracked-modified' => sub {
    my $base     = tempdir(CLEANUP => 1);
    my $upstream = build_upstream("$base/upstream");
    my $consumer = fresh_consumer("$base/consumer");
    my ($rc1, $o1) = do_install($consumer, $upstream, method => 'copy');
    is($rc1, 0, 'initial copy install succeeds') or diag $o1;
    commit_install($consumer);
    my ($rc2, $o2) = do_install($consumer, $upstream, method => 'copy', force => 1);
    is($rc2, 0, 'forced copy reinstall succeeds') or diag $o2;
    # Unmodified when both installs land in the same second (same timestamp).
    like(porcelain($consumer), qr/\A(?: M \.cwf\/version)?\z/, '.cwf/version modified, not deleted');
    is(git_ok($consumer, 'ls-files', '--', '.cwf/version'), '.cwf/version', 'and still tracked');
};

subtest 'Task 292 TC-4: a fresh install sits within every recorded ceiling' => sub {
    require POSIX;
    for my $mask (0077, 0022) {
        for my $method (qw(read-tree copy)) {
            my $old = POSIX::umask($mask);
            my $base     = tempdir(CLEANUP => 1);
            my $upstream = build_upstream("$base/upstream");
            my $consumer = fresh_consumer("$base/consumer");
            my ($rc, $out) = do_install($consumer, $upstream, method => $method);
            my $what = sprintf '%s under umask %04o', $method, $mask;
            is($rc, 0, "$what installs") or diag $out;
            my ($frc, $fout) = run(cmd => ['.cwf/scripts/cwf-manage', 'fix-security', '--dry-run'],
                                   dir => $consumer);
            POSIX::umask($old);
            is($frc, 0, "$what: fix-security finds nothing unfixable") or diag $fout;
            like($fout, qr/would repair 0 file\(s\)/, "$what: no file above its ceiling")
                or diag $fout;
        }
    }
};

subtest 'Task 292 TC-5: a failed clamp is fatal and names the recovery' => sub {
    my $base     = tempdir(CLEANUP => 1);
    my $upstream = build_upstream("$base/upstream");
    my $consumer = fresh_consumer("$base/consumer");
    # Alter a recorded file without its manifest: a release inconsistent with
    # itself (a source that changes both is not detectable here).
    my $f = "$upstream/.cwf/scripts/command-helpers/cwf-active-hours";
    write_file($f, read_file($f) . "# tampered\n");
    git_ok($upstream, 'add', '-A');
    git_ok($upstream, 'commit', '-q', '-m', 'tampered');
    git_ok($upstream, 'tag', '-f', 'v0.0.1');
    my ($rc, $out) = do_install($consumer, $upstream);
    isnt($rc, 0, 'install fails');
    like($out, qr/fix-security failed/, 'names fix-security');
    like($out, qr/fails its own manifest/, 'names the cause, not just a reinstall');
    like($out, qr/earlier install registered.*do not start Claude Code/s,
         'does not claim earlier hook registrations are inert');
    like($out, qr/CWF_FORCE=1/, 'names the reinstall');
    ok(!-e "$consumer/.cwf/version", 'no version recorded');
    ok(!-e "$consumer/.claude/settings.json", 'nothing registered: no settings merge');
    is(join(',', glob("$consumer/.claude/*/cwf-*")), '', 'and no skill, rule or agent links');
};

subtest 'Task 292 TC-13: a read-only .claude target refuses, then a re-run completes' => sub {
    plan skip_all => 'mode bits do not bind root' if $> == 0;
    my $base     = tempdir(CLEANUP => 1);
    my $upstream = build_upstream("$base/upstream");
    my $consumer = fresh_consumer("$base/consumer");
    write_file("$consumer/.claude/settings.json", "{}\n");
    chmod 0400, "$consumer/.claude/settings.json" or die $!;
    my ($rc, $out) = do_install($consumer, $upstream);
    isnt($rc, 0, 'install refuses');
    like($out, qr/'\.claude\/settings\.json' \(not writable\)/, 'names the path and reason');
    like($out, qr/outside Claude Code/, 'names the remedy');
    unlike($out, qr/disable|dangerouslyDisableSandbox|allow/i, 'no bypass advice');
    ok(!-e "$consumer/.cwf", 'tree untouched: no .cwf/');
    chmod 0600, "$consumer/.claude/settings.json" or die $!;
    my ($rc2, $out2) = do_install($consumer, $upstream);
    is($rc2, 0, 'the same command completes once the target is writable') or diag $out2;
    ok(-e "$consumer/.cwf/version", 'and records the version');
};

# Task 309 (e- TC-13): the keepalive refs that keep the release commit, and
# the one it replaced, reachable for an upgrade task's review.
sub ref_of {
    my ($repo, $ref) = @_;
    my ($rc, $out) = run(cmd => ['git', '-C', $repo, 'rev-parse', '-q', '--verify', $ref]);
    $out =~ s/\s+\z//;
    return $rc ? undef : $out;
}

subtest 'Task 309 TC-13: release and previous refs, both methods' => sub {
    for my $method ('read-tree', 'copy') {
        my $base     = tempdir(CLEANUP => 1);
        my $upstream = build_upstream("$base/upstream");
        my $r1 = git_ok($upstream, 'rev-parse', 'v0.0.1^{commit}');
        write_file("$upstream/.cwf/templates/x309", "x\n");
        git_ok($upstream, 'add', '-A');
        git_ok($upstream, 'commit', '-q', '-m', 'release v0.0.2');
        git_ok($upstream, 'tag', 'v0.0.2');
        my $r2 = git_ok($upstream, 'rev-parse', 'v0.0.2^{commit}');
        my $consumer = fresh_consumer("$base/consumer");

        my ($rc, $out) = do_install($consumer, $upstream, method => $method);
        is($rc, 0, "$method: first install") or diag $out;
        is(ref_of($consumer, 'refs/cwf/install/release'), $r1, "$method: release names the release");
        is(ref_of($consumer, 'refs/cwf/install/previous'), undef, "$method: no previous on a first install");
        unlike($out, qr/NOTE: (?:could not keep|release commit not)/, "$method: and logs nothing about it");
        commit_install($consumer);

        ($rc, $out) = do_install($consumer, $upstream, method => $method, ref => 'v0.0.2', force => 1);
        is($rc, 0, "$method: update") or diag $out;
        is(ref_of($consumer, 'refs/cwf/install/release'), $r2, "$method: release moves to the new one");
        is(ref_of($consumer, 'refs/cwf/install/previous'), $r1, "$method: previous names the one it replaced");
        commit_install($consumer);

        ($rc, $out) = do_install($consumer, $upstream, method => $method, ref => 'v0.0.2', force => 1);
        is($rc, 0, "$method: same-release re-run") or diag $out;
        is(ref_of($consumer, 'refs/cwf/install/previous'), $r1, "$method: keeps previous");

        git_ok($consumer, 'gc', '-q', '--prune=now');
        ok(ref_of($consumer, "$_^{commit}"), "$method: $_ survives gc") for $r1, $r2;
    }
};

subtest 'Task 309 TC-13: a rejecting reference-transaction hook does not fail the install' => sub {
    my $base     = tempdir(CLEANUP => 1);
    my $upstream = build_upstream("$base/upstream");
    my $consumer = fresh_consumer("$base/consumer");
    write_file("$consumer/.git/hooks/reference-transaction", "#!/bin/sh\nexit 1\n");
    chmod 0700, "$consumer/.git/hooks/reference-transaction";
    my ($rc, $out) = do_install($consumer, $upstream);
    is($rc, 0, 'install completes') or diag $out;
    ok(-e "$consumer/.cwf/version", 'and records the version');
    is(ref_of($consumer, 'refs/cwf/install/release'), git_ok($upstream, 'rev-parse', 'v0.0.1^{commit}'),
       'the hook does not run: the ref is written');
};

# The bash check is a twin of CWF::ArtefactHelpers: run each refusal branch
# through install.bash and require the Perl predicate's exact message.
subtest 'Task 292: the bash .claude check matches its Perl twin on every branch' => sub {
    my @T = qw(.claude .claude/settings.json .claude/skills .claude/rules .claude/agents);
    my $base     = tempdir(CLEANUP => 1);
    my $upstream = build_upstream("$base/upstream");
    my %case = (
        symlink => sub { system('mkdir', '-p', "$_[0]/.claude") == 0 or die;
                         symlink tempdir(CLEANUP => 1), "$_[0]/.claude/skills" or die $! },
        kind    => sub { system('mkdir', '-p', "$_[0]/.claude/settings.json") == 0 or die;
                         write_file("$_[0]/.claude/rules", "x\n") },
        absent  => sub { system('mkdir', '-p', "$_[0]/.claude") == 0 or die;
                         chmod 0500, "$_[0]/.claude" or die $! },
    );
    for my $name (sort keys %case) {
        next if $name eq 'absent' && $> == 0;
        my $consumer = fresh_consumer("$base/$name");
        $case{$name}->($consumer);
        my @bad = CWF::ArtefactHelpers::claude_targets_unwritable($consumer, @T);
        ok(@bad, "$name: the Perl twin refuses");
        my ($rc, $out) = do_install($consumer, $upstream);
        chmod 0700, "$consumer/.claude";
        is($rc, 1, "$name: install.bash refuses");
        my ($err) = $out =~ /(\[CWF\] ERROR: cannot write under \.claude\/:.*?Nothing was changed\.\n)/s;
        is($err, CWF::ArtefactHelpers::claude_targets_message(@bad), "$name: same message as Perl");
        ok(!-e "$consumer/.cwf", "$name: tree untouched");
    }
};

#==============================================================================
# Task 313.3: kept files, the release check, owner-only laydown, index restore
#==============================================================================

# An installed, committed consumer holding the kept files: the runtime files
# untracked, one tool-check layer committed.
sub consumer_with_kept {
    my ($base, $upstream, $method) = @_;
    my $c = fresh_consumer("$base/consumer-$method");
    my ($rc, $out) = do_install($c, $upstream, method => $method);
    die "install failed: $out" if $rc;
    commit_install($c);
    system('mkdir', '-p', "$c/.cwf/tool-check/bash", "$c/.cwf/tool-check/b?sh") == 0 or die;
    write_file("$c/.cwf/task-stack", "1-feature-x\n");
    write_file("$c/.cwf/tool-check/bash/settings.json", "{\"rules\":[]}\n");
    write_file("$c/.cwf/tool-check/b?sh/settings.local.json", "{}\n");
    git_ok($c, 'add', '-f', '--', '.cwf/tool-check/bash/settings.json');
    git_ok($c, 'commit', '-q', '-m', 'owner layer');
    return $c;
}

sub kept_state {
    my ($c) = @_;
    return {
        stack   => CWFTest::Fixtures::read_file("$c/.cwf/task-stack"),
        layer   => CWFTest::Fixtures::read_file("$c/.cwf/tool-check/bash/settings.json"),
        local   => CWFTest::Fixtures::read_file("$c/.cwf/tool-check/b?sh/settings.local.json"),
        tracked => git_ok($c, 'ls-files', '-s', '--', '.cwf/tool-check', '.cwf/task-stack'),
    };
}

for my $method ('read-tree', 'copy') {
    subtest "Task 313.3 (AC2): kept files survive a reinstall ($method)" => sub {
        my $base     = tempdir(CLEANUP => 1);
        my $upstream = build_upstream("$base/upstream");
        my $c        = consumer_with_kept($base, $upstream, $method);
        my $before   = kept_state($c);
        my $tmp      = tempdir(CLEANUP => 1);
        my ($rc, $out);
        { local $ENV{TMPDIR} = $tmp;
          ($rc, $out) = do_install($c, $upstream, method => $method, force => 1); }
        is($rc, 0, 'reinstall succeeds') or diag $out;
        is_deeply(kept_state($c), $before, 'same bytes, same tracked state');
        opendir(my $dh, $tmp) or die; my @left = grep { !/\A\.\.?\z/ } readdir $dh; closedir $dh;
        is_deeply(\@left, [], 'nothing left in the temporary directory');
        my $blob = git_ok($c, 'hash-object', '--', '.cwf/task-stack');
        my ($has) = run(cmd => ['git', '-C', $c, 'cat-file', '-e', $blob]);
        isnt($has, 0, 'no copy of the untracked task stack in the git directory');
        my @copies;
        File::Find::find({ no_chdir => 1, wanted => sub {
            return if $File::Find::name =~ m{/\.git(?:/|\z)} || -l $_ || !-f _;
            return if $File::Find::name eq "$c/.cwf/task-stack";
            push @copies, $File::Find::name
                if -s _ == length $before->{stack}
                && CWFTest::Fixtures::read_file($_) eq $before->{stack};
        } }, $c);
        is_deeply(\@copies, [], 'no copy of the task stack elsewhere in the repository');
        is(git_ok($c, 'diff', '--cached', '--name-only', '--', '.cwf/tool-check'), '',
           'no staged change to the committed layer');
        ok(-e "$c/.cwf/scripts/cwf-manage", 'the release is laid down');
    };

    subtest "Task 313.3 (AC6): owner-only laydown, umask restored ($method)" => sub {
        my $base     = tempdir(CLEANUP => 1);
        my $upstream = build_upstream("$base/upstream");
        my $c        = fresh_consumer("$base/c");
        my $readme   = (stat "$c/README.md")[2] & 07777;
        my $old = umask 022;
        my ($rc, $out) = do_install($c, $upstream, method => $method);
        umask $old;
        is($rc, 0, 'install succeeds') or diag $out;
        my @wide;
        File::Find::find({ no_chdir => 1, wanted => sub {
            # .cwf/version is written after the laydown, under the process umask.
            return if -l $_ || $_ eq "$c/.cwf/version";
            push @wide, $File::Find::name if ((lstat $_)[2] & 077);
        } }, map { "$c/$_" } grep { -d "$c/$_" } '.cwf', '.cwf-skills', '.cwf-rules', '.cwf-agents');
        is_deeply(\@wide, [], 'no laid-down entry has a group or other bit');
        is((stat "$c/README.md")[2] & 07777, $readme, 'a file outside the four directories keeps its mode');
        is(umask, $old, 'the process umask is unchanged');
        ($rc, $out) = run(cmd => ['git', '-C', $c, 'add', '-A']);
        is($rc, 0, 'git add succeeds') or diag $out;
        ($rc, $out) = run(cmd => ['git', '-C', $c, 'commit', '-q', '-m', 'x']);
        is($rc, 0, 'git commit succeeds') or diag $out;
    };

    subtest "Task 313.3 (AC3): a release carrying a kept path is refused ($method)" => sub {
        my $base     = tempdir(CLEANUP => 1);
        my $upstream = build_upstream("$base/upstream");
        system('mkdir', '-p', "$upstream/.cwf/tool-check/bash") == 0 or die;
        write_file("$upstream/.cwf/tool-check/bash/settings.local.json", "{}\n");
        git_ok($upstream, 'add', '-f', '-A');
        git_ok($upstream, 'commit', '-q', '-m', 'bad');
        git_ok($upstream, 'tag', 'v0.0.2');
        my $c = consumer_with_kept($base, $upstream, $method);
        my $tree = staged_subtree($c, '.cwf');
        my ($rc, $out) = do_install($c, $upstream, method => $method, force => 1, ref => 'v0.0.2');
        is($rc, 5, 'exit 5');
        like($out, qr{\.cwf/tool-check/bash/settings\.local\.json}, 'names the path');
        is(staged_subtree($c, '.cwf'), $tree, 'tree unchanged');
    };
}

subtest 'Task 313.3: a stopped laydown that lost the index entries still restores them' => sub {
    my $base     = tempdir(CLEANUP => 1);
    my $upstream = build_upstream("$base/upstream");
    my $c        = consumer_with_kept($base, $upstream, 'read-tree');
    my $before   = kept_state($c);
    # What a run stopped after the clear leaves: the prefixes gone from the index.
    git_ok($c, 'rm', '-r', '--cached', '-q', '--', '.cwf');
    my ($rc, $out) = do_install($c, $upstream, method => 'read-tree', force => 1);
    is($rc, 0, 'the re-run succeeds') or diag $out;
    is_deeply(kept_state($c), $before, 'the committed layer is tracked again, unchanged');
};

subtest 'Task 313.3: a failing index restore stops the laydown' => sub {
    my $base     = tempdir(CLEANUP => 1);
    my $upstream = build_upstream("$base/upstream");
    my $c        = consumer_with_kept($base, $upstream, 'read-tree');
    # A git wrapper that fails `update-index`: install.bash calls bare git.
    my $bin = "$base/bin";
    mkdir $bin or die;
    my ($real) = grep { -x $_ && !-d $_ } map { "$_/git" } File::Spec->path;
    write_file("$bin/git", "#!/bin/sh\n[ \"\$1\" = update-index ] && exit 1\nexec '$real' \"\$@\"\n");
    chmod 0700, "$bin/git" or die;
    local $ENV{PATH} = "$bin:$ENV{PATH}";
    my ($rc, $out) = do_install($c, $upstream, method => 'read-tree', force => 1);
    isnt($rc, 0, 'the install fails');
    like($out, qr/cannot restore the index entries of kept files/, 'and says why');
};

done_testing();
